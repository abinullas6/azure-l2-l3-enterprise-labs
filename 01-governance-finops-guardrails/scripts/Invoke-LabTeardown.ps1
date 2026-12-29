param(
  [Parameter(Mandatory = $true)][string]$ResourceGroupName,
  [switch]$WhatIf,
  [string]$LogRoot = ".\logs"
)
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Path $LogRoot -Force | Out-Null
$logFile = Join-Path $LogRoot ("teardown-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
Start-Transcript -Path $logFile -Force | Out-Null
try {
  $rg = Get-AzResourceGroup -Name $ResourceGroupName -ErrorAction Stop
  $resources = Get-AzResource -ResourceGroupName $ResourceGroupName
  Write-Output ("Found {0} resources in {1}" -f $resources.Count, $rg.ResourceGroupName)
  if ($WhatIf) {
    Write-Output "[WhatIf] Would remove resource group: $ResourceGroupName"
  } else {
    Remove-AzResourceGroup -Name $ResourceGroupName -Force | Out-Null
    Write-Output "Removed resource group: $ResourceGroupName"
  }
} finally {
  Stop-Transcript | Out-Null
}
