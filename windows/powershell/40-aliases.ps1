# Aliases. Anything longer than one line belongs in functions/.

Set-Alias vim nvim
Set-Alias g   git
Set-Alias iw  Invoke-WebRequest
Set-Alias pn  pnpm

# Tools that ship with Git for Windows; no separate install needed.
$GitUsrBin = 'C:\Program Files\Git\usr\bin'
if (Test-Path (Join-Path $GitUsrBin 'tig.exe'))  { Set-Alias tig  (Join-Path $GitUsrBin 'tig.exe') }
if (Test-Path (Join-Path $GitUsrBin 'less.exe')) { Set-Alias less (Join-Path $GitUsrBin 'less.exe') }
if (Test-Path (Join-Path $GitUsrBin 'grep.exe')) { Set-Alias grep (Join-Path $GitUsrBin 'grep.exe') }
