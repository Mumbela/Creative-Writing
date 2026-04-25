param(
  [Parameter(Mandatory = $true)]
  [string]$Name
)

$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$DraftsDir = Join-Path $Root 'drafts'
$TemplateDir = Join-Path $DraftsDir 'book_template'
$TargetDir = Join-Path $DraftsDir $Name

if (-not (Test-Path -LiteralPath $TemplateDir)) {
  throw "Template directory not found: $TemplateDir"
}

if (Test-Path -LiteralPath $TargetDir) {
  throw "Target directory already exists: $TargetDir"
}

Copy-Item -LiteralPath $TemplateDir -Destination $TargetDir -Recurse
Write-Host "Created new book at $TargetDir"
