# Navigation: fzf (Ctrl+f files, Ctrl+r history) and zoxide (cd with memory).

if (Get-Module -ListAvailable -Name PSFzf) {
	Import-Module PSFzf
	Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+f' -PSReadlineChordReverseHistory 'Ctrl+r'
}

if (Get-Command zoxide -ErrorAction SilentlyContinue) {
	Invoke-Expression (& { (zoxide init powershell | Out-String) })
}
