# Prompt: oh-my-posh, plus git tab completion loaded on demand.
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

# posh-git is NOT imported at startup: it costs ~727 ms, and the git status it renders
# is already drawn by the oh-my-posh theme, which has its own git segment. The one
# thing posh-git uniquely provides is git tab completion, so it is imported the first
# time Tab is pressed on a git command. Registering this completer costs ~12 ms.
Register-ArgumentCompleter -Native -CommandName git -ScriptBlock {
	param($wordToComplete, $commandAst, $cursorPosition)

	if (-not (Get-Module -Name posh-git)) {
		Import-Module posh-git -ErrorAction SilentlyContinue
	}

	# Importing posh-git registers its own completer for subsequent presses, but this
	# invocation is already running, so delegate to posh-git explicitly.
	if (Get-Command Expand-GitCommand -ErrorAction SilentlyContinue) {
		Expand-GitCommand $commandAst.ToString()
	}
}
