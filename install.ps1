<#
.SYNOPSIS
	Install these dotfiles on the current machine.

.DESCRIPTION
	The script locates itself through $PSScriptRoot, so the repo can live at any path.
	All it does is bridge the fixed paths that programs read from to this repo:

	  SOURCE (in repo)                     ->  TARGET (fixed path)              METHOD
	  windows/powershell/profile.ps1       ->  $PROFILE                         stub
	  shared/git/gitconfig                 ->  ~/.gitconfig                     [include]
	  shared/nvim/                         ->  %LOCALAPPDATA%\nvim              junction
	  windows/terminal/settings.json       ->  WT LocalState\settings.json      symlink

	Nothing is copied: after installing, this repo's working tree IS your live config.
	Edit a file here, open a new shell, and the change is already in effect.

.PARAMETER Packages
	Besides the links, install scoop/winget/modules listed under windows/packages/.

.PARAMETER SkipLinks
	Packages only; leave profiles and links untouched.

.EXAMPLE
	.\install.ps1 -WhatIf
	Show everything it would do without changing anything. Run this first.

.EXAMPLE
	.\install.ps1
	Links only.

.EXAMPLE
	.\install.ps1 -Packages
	Links plus every dependency. Use this on a new machine.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
	[switch]$Packages,
	[switch]$SkipLinks
)

$ErrorActionPreference = 'Stop'

$Root       = $PSScriptRoot
$PSDotfiles = Join-Path $Root 'windows\powershell'

function Write-Step { param([string]$Message) Write-Host "==> $Message" -ForegroundColor Cyan }
function Write-Ok   { param([string]$Message) Write-Host "    [ok]   $Message" -ForegroundColor Green }
function Write-Skip { param([string]$Message) Write-Host "    [skip] $Message" -ForegroundColor DarkGray }
function Write-Warn { param([string]$Message) Write-Host "    [!!]   $Message" -ForegroundColor Yellow }

function Test-Elevated {
	$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
	return ([Security.Principal.WindowsPrincipal]$identity).IsInRole(
		[Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Move whatever sits at $Path aside, timestamped. Returns the backup path or $null.
function Backup-Item {
	param([Parameter(Mandatory)][string]$Path)

	if (-not (Test-Path -LiteralPath $Path)) { return $null }

	$item = Get-Item -LiteralPath $Path -Force
	# Links are removed rather than backed up: the real content lives elsewhere.
	if ($item.LinkType) {
		if ($PSCmdlet.ShouldProcess($Path, "Remove existing link ($($item.LinkType))")) {
			$item.Delete()
		}
		return $null
	}

	$stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
	$backup = "$Path.$stamp.dotfiles-backup"
	if ($PSCmdlet.ShouldProcess($Path, "Back up as $(Split-Path -Leaf $backup)")) {
		Move-Item -LiteralPath $Path -Destination $backup -Force
		Write-Warn "backed up: $backup"
	}
	return $backup
}

function Install-Link {
	param(
		[Parameter(Mandatory)][string]$Source,
		[Parameter(Mandatory)][string]$Target,
		[Parameter(Mandatory)][ValidateSet('Junction', 'SymbolicLink')][string]$Type
	)

	if (-not (Test-Path -LiteralPath $Source)) {
		Write-Warn "source missing, skipping: $Source"
		return
	}

	# Already points where it should: nothing to do.
	if (Test-Path -LiteralPath $Target) {
		$existing = Get-Item -LiteralPath $Target -Force
		if ($existing.LinkType -and $existing.Target) {
			$current = @($existing.Target)[0].TrimEnd('\')
			if ($current -eq $Source.TrimEnd('\')) {
				Write-Skip "$Target already points at the repo"
				return
			}
		}
	}

	# Both branches below replace whatever is at $Target with the repo version, so warn
	# first when the two differ. That difference is usually edits made through the app's
	# own UI that were never captured here. Checked before the branch because the
	# unelevated copy path overwrites just as thoroughly as the symlink path.
	$current = if (Test-Path -LiteralPath $Target) { Get-Item -LiteralPath $Target -Force } else { $null }
	if ($current -and -not $current.LinkType -and -not $current.PSIsContainer -and
		(Get-FileHash -LiteralPath $Target).Hash -ne (Get-FileHash -LiteralPath $Source).Hash) {
		Write-Warn 'The file being replaced differs from the repo version.'
		Write-Warn 'The repo version wins; the current one is kept in the backup.'
	}

	if ($Type -eq 'SymbolicLink' -and -not (Test-Elevated)) {
		Write-Warn "$Target needs a file symlink, which requires administrator rights."
		Write-Warn 'Copying the file instead. To link it for real:'
		Write-Warn "  gsudo pwsh -File `"$PSCommandPath`""
		Write-Warn '  (or turn on Developer Mode in Settings > System > For developers)'
		Backup-Item -Path $Target | Out-Null
		if ($PSCmdlet.ShouldProcess($Target, "Copy from $Source")) {
			New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Target) | Out-Null
			Copy-Item -LiteralPath $Source -Destination $Target -Force
			Write-Ok "$Target (copy, not a link)"
		}
		return
	}

	Backup-Item -Path $Target | Out-Null

	if ($PSCmdlet.ShouldProcess($Target, "Create $Type -> $Source")) {
		New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Target) | Out-Null
		New-Item -ItemType $Type -Path $Target -Target $Source -Force | Out-Null
		Write-Ok "$Target -> $Source"
	}
}

# ------------------------------------------------------------------ PowerShell profile

function Install-Profile {
	Write-Step 'PowerShell profile'

	$loader = Join-Path $PSDotfiles 'profile.ps1'
	$stub   = @"
# Generated by the dotfiles install.ps1. Do not edit.
# The real configuration lives in the repo; this file only loads it.
. "$loader"
"@

	# pwsh 7+ only (the "PowerShell" folder). Windows PowerShell 5.1 uses
	# "WindowsPowerShell" and is deliberately left out: this config assumes pwsh
	# (oh-my-posh init pwsh, PSReadLine predictions) and behaves differently on 5.1.
	# GetFolderPath honours Documents being redirected to OneDrive.
	$documents = [Environment]::GetFolderPath('MyDocuments')
	$targets = @(
		(Join-Path $documents 'PowerShell\Microsoft.PowerShell_profile.ps1')
	)

	foreach ($target in $targets) {
		if ((Test-Path -LiteralPath $target) -and
			((Get-Content -LiteralPath $target -Raw).Trim() -eq $stub.Trim())) {
			Write-Skip "$target already loads the repo"
			continue
		}

		Backup-Item -Path $target | Out-Null

		if ($PSCmdlet.ShouldProcess($target, 'Write stub that loads the repo')) {
			New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
			Set-Content -LiteralPath $target -Value $stub -Encoding utf8
			Write-Ok $target
		}
	}

	# local.ps1 holds everything that must not leave this machine.
	$local   = Join-Path $PSDotfiles 'local.ps1'
	$example = Join-Path $PSDotfiles 'local.ps1.example'
	if (-not (Test-Path -LiteralPath $local)) {
		if ($PSCmdlet.ShouldProcess($local, 'Create from local.ps1.example')) {
			Copy-Item -LiteralPath $example -Destination $local
			Write-Warn "created $local with placeholder values: edit it before using ssm-db"
		}
	}
	else {
		Write-Skip 'local.ps1 already exists (left untouched)'
	}
}

# ------------------------------------------------------------------------------- git

function Install-GitConfig {
	Write-Step 'Git configuration'

	# Uses [include] instead of replacing ~/.gitconfig, so identity and credential
	# helpers stay out of the repo.
	$shared = (Join-Path $Root 'shared\git\gitconfig') -replace '\\', '/'

	$existing = @(git config --global --get-all include.path 2>$null)
	if ($existing -contains $shared) {
		Write-Skip 'include.path already points at the repo'
		return
	}

	if ($PSCmdlet.ShouldProcess('~/.gitconfig', "Add include.path = $shared")) {
		git config --global --add include.path $shared
		Write-Ok "include.path -> $shared"
	}
}

# --------------------------------------------------------------------------- packages

function Install-Packages {
	Write-Step 'Packages'

	$dir = Join-Path $Root 'windows\packages'
	$readList = {
		param($file)
		$path = Join-Path $dir $file
		if (-not (Test-Path -LiteralPath $path)) { return @() }
		Get-Content -LiteralPath $path |
			ForEach-Object { $_.Trim() } |
			Where-Object { $_ -and -not $_.StartsWith('#') }
	}

	if (Get-Command scoop -ErrorAction SilentlyContinue) {
		$installedBuckets = @(scoop bucket list 6>$null | ForEach-Object { $_.Name })
		foreach ($bucket in & $readList 'scoop-buckets.txt') {
			if ($installedBuckets -contains $bucket) { Write-Skip "bucket $bucket"; continue }
			if ($PSCmdlet.ShouldProcess($bucket, 'scoop bucket add')) {
				scoop bucket add $bucket
			}
		}
		foreach ($app in & $readList 'scoop.txt') {
			if ($PSCmdlet.ShouldProcess($app, 'scoop install')) { scoop install $app }
		}
	}
	else {
		Write-Warn 'scoop is not installed; skipping its apps. https://scoop.sh'
	}

	if (Get-Command winget -ErrorAction SilentlyContinue) {
		foreach ($id in & $readList 'winget.txt') {
			if ($PSCmdlet.ShouldProcess($id, 'winget install')) {
				winget install --id $id --exact --accept-package-agreements --accept-source-agreements
			}
		}
	}
	else {
		Write-Warn 'winget is not available; skipping its packages.'
	}

	foreach ($module in & $readList 'psmodules.txt') {
		if (Get-Module -ListAvailable -Name $module) { Write-Skip "module $module"; continue }
		if ($PSCmdlet.ShouldProcess($module, 'Install-Module')) {
			Install-Module -Name $module -Scope CurrentUser -Force -AllowClobber
		}
	}

	Install-NerdFont
}

# The face configured in Windows Terminal ("CaskaydiaMono Nerd Font Mono") carries the
# glyphs the oh-my-posh prompt draws with. Without it the prompt renders as boxes.
#
# It is installed through oh-my-posh rather than scoop: oh-my-posh is already a
# dependency, installs fonts per-user without admin, and is what actually put the font
# on the machine this repo was built from.
function Install-NerdFont {
	Write-Step 'Nerd Font'

	$fontKey = 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
	$present = (Get-ItemProperty -Path $fontKey -ErrorAction SilentlyContinue).PSObject.Properties.Name |
		Where-Object { $_ -like '*Caskaydia*' }

	if ($present) {
		Write-Skip "CascadiaCode Nerd Font already installed ($($present.Count) faces)"
		return
	}

	if (-not (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
		Write-Warn 'oh-my-posh not on PATH yet; rerun -Packages after it installs.'
		return
	}

	if ($PSCmdlet.ShouldProcess('CascadiaCode Nerd Font', 'oh-my-posh font install')) {
		oh-my-posh font install CascadiaCode
	}
}

# ------------------------------------------------------------------------------- main

Write-Host ''
Write-Host "dotfiles: $Root" -ForegroundColor White
if (-not (Test-Elevated)) { Write-Host 'not elevated (file symlinks degrade to copies)' -ForegroundColor DarkGray }
Write-Host ''

if (-not $SkipLinks) {
	Install-Profile
	Install-GitConfig

	Write-Step 'Neovim'
	Install-Link -Source (Join-Path $Root 'shared\nvim') `
		-Target (Join-Path $env:LOCALAPPDATA 'nvim') `
		-Type Junction

	Write-Step 'Windows Terminal'
	$wtState = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState'
	if (Test-Path -LiteralPath $wtState) {
		Install-Link -Source (Join-Path $Root 'windows\terminal\settings.json') `
			-Target (Join-Path $wtState 'settings.json') `
			-Type SymbolicLink
	}
	else {
		Write-Warn 'Windows Terminal is not installed; skipping.'
	}
}

if ($Packages) { Install-Packages }

Write-Host ''
Write-Host 'Done. Open a new terminal to load the profile.' -ForegroundColor Green
if (-not $Packages -and -not $SkipLinks) {
	Write-Host 'On a new machine also run: .\install.ps1 -Packages' -ForegroundColor DarkGray
}
Write-Host ''
