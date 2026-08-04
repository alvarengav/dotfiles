# ll -> listing that includes hidden entries.
# (`Set-Alias ll ls` was a no-op: ls is already an alias for Get-ChildItem.)
function ll {
	param(
		[Parameter(Position = 0)]
		[string]$Path = '.'
	)

	Get-ChildItem -Path $Path -Force
}
