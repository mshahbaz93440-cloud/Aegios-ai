$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
& (Join-Path $root "check-system-requirements.ps1")

$python = Get-Command python -ErrorAction Stop
$npm = Get-Command npm -ErrorAction Stop

$backend = Join-Path $root "backend"
$backendVenv = Join-Path $backend ".venv"
if (-not (Test-Path $backendVenv)) { python -m venv $backendVenv }
$backendPython = Join-Path $backendVenv "Scripts\python.exe"
& $backendPython -m pip install --upgrade pip
& $backendPython -m pip install -r (Join-Path $backend "requirements-dev.txt")

$frontend = Join-Path $root "frontend"
Push-Location $frontend
try { npm install } finally { Pop-Location }

$agent = Join-Path $root "endpoint-agent"
$agentVenv = Join-Path $agent ".venv"
if (-not (Test-Path $agentVenv)) { python -m venv $agentVenv }
$agentPython = Join-Path $agentVenv "Scripts\python.exe"
& $agentPython -m pip install --upgrade pip
& $agentPython -m pip install -r (Join-Path $agent "requirements-dev.txt")

$envFile = Join-Path $backend ".env"
if (-not (Test-Path $envFile)) {
    Copy-Item (Join-Path $backend ".env.example") $envFile
    Write-Host "Created backend\.env. Set AEGIS_ENROLLMENT_CODE and generate AEGIS_OPERATOR_PASSWORD_HASH before running." -ForegroundColor Yellow
}
$agentConfig = Join-Path $agent "config\agent.json"
if (-not (Test-Path $agentConfig)) {
    Copy-Item (Join-Path $agent "config\agent.example.json") $agentConfig
    Write-Host "Created endpoint-agent\config\agent.json. Change pairing_code to match backend\.env." -ForegroundColor Yellow
}
Write-Host "Generate your operator hash: cd backend; .\.venv\Scripts\python.exe -m app.security.password" -ForegroundColor Cyan
Write-Host "Copy the generated hash into backend\.env as AEGIS_OPERATOR_PASSWORD_HASH; set AEGIS_SESSION_SECRET and match the endpoint pairing_code." -ForegroundColor Yellow
Write-Host "Setup completed. Review backend\.env and endpoint-agent\config\agent.json before starting." -ForegroundColor Green
