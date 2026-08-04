# which <command> -> path to the executable, or nothing when it does not exist.
function which {
	param(
		[Parameter(Mandatory, Position = 0)]
		[string]$Command
	)

	Get-Command -Name $Command -ErrorAction SilentlyContinue |
		Select-Object -ExpandProperty Source
}
