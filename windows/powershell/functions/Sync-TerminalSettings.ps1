# Sync-TerminalSettings -> keep Windows Terminal's settings.json and the repo in step.
#
# How the two setups behave:
#
#   symlink  (install.ps1 run elevated)  Windows Terminal writes straight into the repo.
#                                        Nothing to do; this command just verifies the
#                                        link is still intact, because an app that saves
#                                        by write-temp-then-rename would silently replace
#                                        it with a regular file and stop syncing.
#
#   copy     (install.ps1 unelevated)    The two drift apart the moment you change
#                                        anything in the UI. Run this to capture those
#                                        changes into the repo before committing.
#
#   Sync-TerminalSettings           # report status, copy live -> repo if they differ
#   Sync-TerminalSettings -Restore  # opposite direction: repo -> live
#   Sync-TerminalSettings -Check    # report only, change nothing

function Sync-TerminalSettings {
	[CmdletBinding(SupportsShouldProcess)]
	param(
		[switch]$Restore,
		[switch]$Check
	)

	$live = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
	$repo = Join-Path (Split-Path -Parent $DotfilesPS) 'terminal\settings.json'

	foreach ($path in $live, $repo) {
		if (-not (Test-Path -LiteralPath $path)) {
			Write-Error "Not found: $path"
			return
		}
	}

	$item = Get-Item -LiteralPath $live -Force
	if ($item.LinkType) {
		$target = @($item.Target)[0]
		if ($target -eq $repo) {
			Write-Host "Linked ($($item.LinkType)) to the repo. Edits sync automatically." -ForegroundColor Green
			return
		}
		Write-Warning "Linked, but to $target instead of the repo."
		return
	}

	$same = (Get-FileHash -LiteralPath $live).Hash -eq (Get-FileHash -LiteralPath $repo).Hash
	if ($same) {
		Write-Host 'Not linked, but contents match. Nothing to sync.' -ForegroundColor Green
		Write-Host 'Run install.ps1 elevated to make this automatic.' -ForegroundColor DarkGray
		return
	}

	$from, $to = if ($Restore) { $repo, $live } else { $live, $repo }
	$label     = if ($Restore) { 'repo -> live' } else { 'live -> repo' }

	Write-Host "Out of sync. Newer: $(if ((Get-Item $live).LastWriteTime -gt (Get-Item $repo).LastWriteTime) { 'live' } else { 'repo' })" -ForegroundColor Yellow

	if ($Check) {
		Write-Host "Would copy $label. Re-run without -Check to apply." -ForegroundColor DarkGray
		return
	}

	if ($PSCmdlet.ShouldProcess($to, "Copy settings.json ($label)")) {
		Copy-Item -LiteralPath $from -Destination $to -Force
		Write-Host "Copied $label." -ForegroundColor Green
		if (-not $Restore) { Write-Host 'Review with: git -C $HOME\.dotfiles diff' -ForegroundColor DarkGray }
	}
}
