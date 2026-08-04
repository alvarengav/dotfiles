# PSReadLine: Emacs-style editing, no bell, history-based suggestions.

Set-PSReadLineOption -EditMode Emacs
Set-PSReadLineOption -BellStyle None

# Predictions need a real console. When output is redirected (e.g. `pwsh -Command ... | x`)
# PSReadLine throws a statement-terminating error, which -ErrorAction does not suppress,
# so this needs try/catch.
try { Set-PSReadLineOption -PredictionSource History } catch { }
