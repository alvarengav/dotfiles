# Directory listings with file-type icons.
#
# Terminal-Icons is NOT imported at startup: it costs ~765 ms, the single largest item
# in shell startup, and all it changes is how listings render. So it is imported on the
# first listing instead. The first ls pays the cost; every later one is free.
#
# ls and dir are aliases, and aliases beat functions in PowerShell's command
# precedence, so they have to be repointed rather than shadowed. Scripts calling
# Get-ChildItem directly are deliberately left untouched.

function Import-TerminalIconsIfNeeded {
	if (Get-Module -Name Terminal-Icons) { return }
	Import-Module Terminal-Icons -ErrorAction SilentlyContinue
}

function Invoke-ListingWithIcons {
	Import-TerminalIconsIfNeeded
	Get-ChildItem @args
}

Set-Alias ls Invoke-ListingWithIcons -Force

# dir ships as an AllScope alias, and Set-Alias refuses to drop that option, so it has
# to be carried over explicitly.
Set-Alias dir Invoke-ListingWithIcons -Force -Option AllScope
