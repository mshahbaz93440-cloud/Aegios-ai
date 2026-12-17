$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$agent = Join-Path $root "endpoint-agent"
$python = Join-Path $agent ".venv\Scripts\python.exe"
if (-not (Test-Path $python)) { throw "Agent environment not found. Run .\setup-aegis.ps1 first." }
if (-not (Test-Path (Join-Path $agent "config\agent.json"))) { throw "Agent config missing. Run .\setup-aegis.ps1 first." }
Push-Location $agent
try { & $python -m aegis_agent.main } finally { Pop-Location }
