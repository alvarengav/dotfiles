# Navigation: fzf (Ctrl+f files, Ctrl+r history) and zoxide (cd with memory).

# PSFzf is NOT imported at startup: it costs ~434 ms and all it contributes here is
# two key bindings. These stubs import it on first press and forward to the real
# handler. Set-PsFzfOption then overwrites these bindings, so the cost is paid once,
# and only if the bindings are actually used.
function Import-PSFzfIfNeeded {
	if (Get-Module -Name PSFzf) { return }
	Import-Module PSFzf
	Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+f' -PSReadlineChordReverseHistory 'Ctrl+r'
}

Set-PSReadLineKeyHandler -Chord 'Ctrl+r' -Description 'fzf reverse history (loads PSFzf)' -ScriptBlock {
	Import-PSFzfIfNeeded
	# The handler is not exported, so it is called inside the module's own scope.
	& (Get-Module PSFzf) { Invoke-FzfPsReadlineHandlerHistory }
}

Set-PSReadLineKeyHandler -Chord 'Ctrl+f' -Description 'fzf provider select (loads PSFzf)' -ScriptBlock {
	Import-PSFzfIfNeeded
	& (Get-Module PSFzf) { Invoke-FzfPsReadlineHandlerProvider }
}

# zoxide stays eager: its init installs a prompt hook that records every directory you
# visit. Deferring it would silently stop that tracking, and it only costs ~77 ms.
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
	Invoke-Expression (& { (zoxide init powershell | Out-String) })
}
