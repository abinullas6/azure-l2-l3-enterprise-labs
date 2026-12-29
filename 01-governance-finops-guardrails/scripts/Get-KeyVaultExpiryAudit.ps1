param(
  [Parameter(Mandatory = $true)][string]$VaultName,
  [int]$DaysThreshold = 60
)
$cutoff = (Get-Date).AddDays($DaysThreshold)
Get-AzKeyVaultSecret -VaultName $VaultName | Where-Object { $_.Expires -and $_.Expires -le $cutoff } |
  Select-Object Name, Expires, @{N="Type";E={"Secret"}} | Format-Table -AutoSize
Get-AzKeyVaultCertificate -VaultName $VaultName | Where-Object { $_.Expires -and $_.Expires -le $cutoff } |
  Select-Object Name, Expires, @{N="Type";E={"Certificate"}} | Format-Table -AutoSize
