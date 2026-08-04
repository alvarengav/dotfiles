# Prompt: oh-my-posh + git status + file icons.
#
# Each piece skips itself when the tool is missing, so the profile does not blow up
# on a freshly cloned machine (before running install.ps1 -Packages).

$OmpTheme = if ($env:POSH_THEMES_PATH) { Join-Path $env:POSH_THEMES_PATH 'kushal.omp.json' } else { $null }

if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
	if ($OmpTheme -and (Test-Path $OmpTheme)) {
		oh-my-posh init pwsh --config $OmpTheme | Invoke-Expression
	}
	else {
		oh-my-posh init pwsh | Invoke-Expression
	}
}

Import-Module posh-git       -ErrorAction SilentlyContinue
Import-Module Terminal-Icons -ErrorAction SilentlyContinue
