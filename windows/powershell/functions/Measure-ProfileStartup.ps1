# Measure-ProfileStartup -> find out what makes this shell slow to start.
#
# Two rules make these numbers trustworthy, and both are easy to get wrong:
#
#   1. Every measurement runs in a FRESH pwsh process. Modules cache once imported,
#      so timing the same import twice in one session reports ~800 ms then ~10 ms.
#      The second number is a lie.
#   2. It reports the MEDIAN of several runs. The first run of anything is cold
#      (disk cache, assembly loading), and antivirus adds random spikes.
#
# Read the output top-down: the floor is what pwsh costs with no profile at all, so
# anything above it is yours to fix. Then look for the biggest block and drill in.
#
#   Measure-ProfileStartup            # floor, total, and per-block breakdown
#   Measure-ProfileStartup -Runs 3    # faster, noisier
#   Measure-ProfileStartup -Blocks    # skip the slow total, per-block only

function Measure-ProfileStartup {
	[CmdletBinding()]
	param(
		[ValidateRange(1, 25)]
		[int]$Runs = 5,

		[switch]$Blocks,

		[string]$Path = $DotfilesPS
	)

	if (-not $Path -or -not (Test-Path $Path)) {
		throw 'Could not locate the profile directory. Pass -Path explicitly.'
	}

	# Median of $Runs, each in its own process. $Expression runs inside that process.
	function Measure-InFreshShell {
		param([string]$Expression)

		$samples = 1..$Runs | ForEach-Object {
			[double](pwsh -NoProfile -Command "(Measure-Command { $Expression }).TotalMilliseconds")
		}
		($samples | Sort-Object)[[int]($Runs / 2)]
	}

	# Wall clock of the whole process. This is ground truth: per-block numbers include
	# measurement overhead and will not sum to it exactly.
	function Measure-ShellStartup {
		param([string[]]$ShellArgs)

		$samples = 1..$Runs | ForEach-Object {
			(Measure-Command { pwsh @ShellArgs -Command 'exit' }).TotalMilliseconds
		}
		($samples | Sort-Object)[[int]($Runs / 2)]
	}

	$results = [System.Collections.Generic.List[object]]::new()

	if (-not $Blocks) {
		Write-Host 'Timing whole-shell startup...' -ForegroundColor DarkGray
		$floor = Measure-ShellStartup -ShellArgs @('-NoProfile')
		$total = Measure-ShellStartup -ShellArgs @()

		$results.Add([pscustomobject]@{ Item = 'pwsh -NoProfile (floor)'; Ms = [math]::Round($floor, 1) })
		$results.Add([pscustomobject]@{ Item = 'pwsh + profile (total)';  Ms = [math]::Round($total, 1) })
		$results.Add([pscustomobject]@{ Item = 'your config costs';       Ms = [math]::Round($total - $floor, 1) })
		$results.Add([pscustomobject]@{ Item = '---';                     Ms = $null })
	}

	Write-Host 'Timing each block in a fresh process...' -ForegroundColor DarkGray

	foreach ($file in Get-ChildItem (Join-Path $Path '[0-9][0-9]-*.ps1') | Sort-Object Name) {
		$ms = Measure-InFreshShell -Expression ". '$($file.FullName)'"
		$results.Add([pscustomobject]@{ Item = $file.Name; Ms = [math]::Round($ms, 1) })
	}

	foreach ($dir in 'functions', 'functions.local') {
		$full = Join-Path $Path $dir
		if (-not (Test-Path $full)) { continue }
		$count = (Get-ChildItem (Join-Path $full '*.ps1')).Count
		$ms = Measure-InFreshShell -Expression "Get-ChildItem '$full\*.ps1' | ForEach-Object { . `$_.FullName }"
		$results.Add([pscustomobject]@{ Item = "$dir/ ($count files)"; Ms = [math]::Round($ms, 1) })
	}

	$results | Format-Table -AutoSize

	Write-Host 'Next step: take the biggest block and time its individual lines the' -ForegroundColor DarkGray
	Write-Host 'same way. Then ask of each one: is this needed before the prompt' -ForegroundColor DarkGray
	Write-Host 'appears, or only when I use the feature?' -ForegroundColor DarkGray
}
