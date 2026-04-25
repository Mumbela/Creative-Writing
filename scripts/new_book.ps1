param(
  [Parameter(Mandatory = $true)]
  [string]$Name
)

$Root = Split-Path -Parent $PSScriptRoot
& (Join-Path $Root 'build.ps1') NewBook -Name $Name
