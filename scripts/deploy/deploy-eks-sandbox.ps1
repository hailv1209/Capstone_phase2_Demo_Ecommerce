param(
  [string]$BashPath = "bash"
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Resolve-Path (Join-Path $scriptDir "..\..")
$bashScript = Join-Path $repoRoot "scripts\deploy\deploy-eks-sandbox.sh"

function Test-Command($Name) {
  $null -ne (Get-Command $Name -ErrorAction SilentlyContinue)
}

if (Test-Command $BashPath) {
  & $BashPath $bashScript
  exit $LASTEXITCODE
}

if (Test-Command "wsl") {
  $wslPath = (wsl wslpath -a "$bashScript").Trim()
  wsl bash "$wslPath"
  exit $LASTEXITCODE
}

Write-Host "No bash executable was found." -ForegroundColor Red
Write-Host "Install Git Bash or WSL, then run:"
Write-Host "  bash scripts/deploy/deploy-eks-sandbox.sh"
exit 1
