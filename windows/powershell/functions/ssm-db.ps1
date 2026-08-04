# Tunnel to a database through AWS SSM port forwarding.
#
# Infrastructure details (hostnames, instance ID, AWS profile) do NOT live here:
# they are read from $DotfilesSsmConfig, defined in local.ps1, which git ignores.
# See local.ps1.example for the expected shape.
#
#   ssm-db                      -> dev on the default local port
#   ssm-db -env prod -port 3307
#   ssm-db -ListEnvironments
#   ssm-db -DryRun              -> print the command without running it

function ssm-db {
	[CmdletBinding()]
	param(
		[Alias('env')]
		[string]$Environment,

		[Alias('port')]
		[ValidateRange(1, 65535)]
		[int]$LocalPort,

		[Alias('remotePort')]
		[ValidateRange(1, 65535)]
		[int]$PortNumber,

		[Alias('profile')]
		[string]$AwsProfile,

		[Alias('instance')]
		[string]$Target,

		[Alias('host')]
		[string]$HostOverride,

		[switch]$ListEnvironments,
		[switch]$DryRun
	)

	# PowerShell resolves variables up the scope chain, so this finds the one
	# local.ps1 defined at global scope.
	$config = $DotfilesSsmConfig
	if (-not $config) {
		throw "ssm-db is not configured. Copy local.ps1.example to local.ps1 and set `$DotfilesSsmConfig."
	}

	$hosts = $config.Hosts
	if (-not $hosts -or $hosts.Count -eq 0) {
		throw "`$DotfilesSsmConfig.Hosts is empty. Define at least one environment in local.ps1."
	}

	if ($ListEnvironments) {
		Write-Host 'Available environments:'
		foreach ($key in $hosts.Keys | Sort-Object) {
			Write-Host (' - {0}: {1}' -f $key, $hosts[$key])
		}
		return
	}

	# Defaults come from local.ps1; explicit parameters win.
	if (-not $Environment) { $Environment = if ($config.DefaultEnvironment) { $config.DefaultEnvironment } else { 'dev' } }
	if (-not $LocalPort)   { $LocalPort   = if ($config.LocalPort)          { $config.LocalPort }          else { 15432 } }
	if (-not $PortNumber)  { $PortNumber  = if ($config.RemotePort)         { $config.RemotePort }         else { 3306 } }
	if (-not $AwsProfile)  { $AwsProfile  = $config.AwsProfile }
	if (-not $Target)      { $Target      = $config.Target }

	if (-not $Target) {
		throw "Missing instance ID. Set `$DotfilesSsmConfig.Target in local.ps1 or pass -instance."
	}

	$hostValue = if ([string]::IsNullOrWhiteSpace($HostOverride)) { $hosts[$Environment] } else { $HostOverride }

	if ([string]::IsNullOrWhiteSpace($hostValue)) {
		$known = ($hosts.Keys | Sort-Object) -join ', '
		throw "No host for environment '$Environment'. Known: $known. Or pass -host."
	}

	$paramsJson = @{
		portNumber      = @([string]$PortNumber)
		localPortNumber = @([string]$LocalPort)
		host            = @([string]$hostValue)
	} | ConvertTo-Json -Compress

	Write-Host ''
	Write-Host 'Opening AWS SSM tunnel with:'
	Write-Host (' - Environment: {0}' -f $Environment)
	Write-Host (' - Host:        {0}' -f $hostValue)
	Write-Host (' - Target:      {0}' -f $Target)
	Write-Host (' - Profile:     {0}' -f $AwsProfile)
	Write-Host (' - Local Port:  {0}' -f $LocalPort)
	Write-Host (' - Remote Port: {0}' -f $PortNumber)
	Write-Host ''

	if ($DryRun) {
		Write-Host 'DryRun. Command that would run:'
		Write-Host ("aws ssm start-session --target {0} --document-name AWS-StartPortForwardingSessionToRemoteHost --parameters '{1}' --profile {2}" -f $Target, $paramsJson, $AwsProfile)
		return
	}

	if (-not (Get-Command aws -ErrorAction SilentlyContinue)) {
		throw 'AWS CLI not found on PATH.'
	}

	aws ssm start-session `
		--target $Target `
		--document-name AWS-StartPortForwardingSessionToRemoteHost `
		--parameters $paramsJson `
		--profile $AwsProfile
}

Set-Alias sdb ssm-db
