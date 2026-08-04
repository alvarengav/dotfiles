# Entry point for the PowerShell configuration.
#
# $PROFILE only dot-sources this file; everything else is loaded from here.
# Load order:
#   1. NN-*.ps1        per-topic configuration, in numeric order
#   2. functions/*.ps1 one function per file
#   3. local.ps1       per-machine values and overrides (not tracked by git)
#
# To add a function: create functions/my-function.ps1. This file never needs to change.

# $PSScriptRoot is the directory of this file as it was invoked. $PROFILE dot-sources
# it by real path, so this is the repo directory and the siblings below are found.
$DotfilesPS = $PSScriptRoot

foreach ($file in Get-ChildItem -Path (Join-Path $DotfilesPS '[0-9][0-9]-*.ps1') | Sort-Object Name) {
	. $file.FullName
}

foreach ($file in Get-ChildItem -Path (Join-Path $DotfilesPS 'functions\*.ps1') -ErrorAction SilentlyContinue) {
	. $file.FullName
}

# Same one-file-per-function convention, but untracked: for work- or machine-specific
# functions that should not be published. Guarded by Test-Path so it costs nothing when
# the directory does not exist.
$LocalFunctions = Join-Path $DotfilesPS 'functions.local'
if (Test-Path $LocalFunctions) {
	foreach ($file in Get-ChildItem -Path (Join-Path $LocalFunctions '*.ps1')) {
		. $file.FullName
	}
}

$LocalProfile = Join-Path $DotfilesPS 'local.ps1'
if (Test-Path $LocalProfile) { . $LocalProfile }
