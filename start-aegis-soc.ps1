$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$backend = Join-Path $root "backend"
$frontend = Join-Path $root "frontend"
$agent = Join-Path $root "endpoint-agent"
$backendPython = Join-Path $backend ".venv\Scripts\python.exe"
$agentPython = Join-Path $agent ".venv\Scripts\python.exe"
$node = (Get-Command node -ErrorAction Stop).Source
$nextCli = Join-Path $frontend "node_modules\next\dist\bin\next"
$backendEnv = Join-Path $backend ".env"
$agentConfig = Join-Path $agent "config\agent.json"

if (-not (Test-Path $backendPython) -or -not (Test-Path $agentPython) -or -not (Test-Path $nextCli) -or -not (Test-Path $backendEnv) -or -not (Test-Path $agentConfig)) {
    throw "Setup is incomplete. Run .\setup-aegis.ps1 first and review the configuration files."
}
if (-not (Select-String -Path $backendEnv -Pattern '^AEGIS_OPERATOR_PASSWORD_HASH=scrypt\$' -Quiet)) {
    throw "Operator password hash is missing. Follow README.md to generate AEGIS_OPERATOR_PASSWORD_HASH in backend\.env."
}
$enrollmentLine = Get-Content $backendEnv | Where-Object { $_ -match '^AEGIS_ENROLLMENT_CODE=' } | Select-Object -First 1
$backendPairingCode = if ($enrollmentLine) { ($enrollmentLine -replace '^AEGIS_ENROLLMENT_CODE=', '').Trim().Trim('"').Trim("'") } else { "" }
$agentSettings = Get-Content $agentConfig -Raw | ConvertFrom-Json
if ($backendPairingCode.Length -lt 16 -or $agentSettings.pairing_code -ne $backendPairingCode) {
    throw "Enrollment code mismatch or too short. Set a private AEGIS_ENROLLMENT_CODE (at least 16 characters) in backend\.env and copy the exact value to endpoint-agent\config\agent.json pairing_code."
}

$processes = @()
$backendProcess = Start-Process -FilePath $backendPython -ArgumentList @("-m", "uvicorn", "app.main:app", "--host", "127.0.0.1", "--port", "8000") -WorkingDirectory $backend -PassThru
$processes += $backendProcess
$backendReady = $false
for ($attempt = 0; $attempt -lt 30; $attempt++) {
    try {
        $health = Invoke-RestMethod -Uri "http://127.0.0.1:8000/api/health" -TimeoutSec 2
        if ($health.status -eq "ok") { $backendReady = $true; break }
    } catch { }
    Start-Sleep -Seconds 1
}
if (-not $backendReady) {
    Stop-Process -Id $backendProcess.Id -Force -ErrorAction SilentlyContinue
    throw "AegisSOC backend did not become healthy. Check backend logs and dependencies."
}
$processes += Start-Process -FilePath $node -ArgumentList @($nextCli, "dev", "-p", "3000") -WorkingDirectory $frontend -PassThru
$processes += Start-Process -FilePath $agentPython -ArgumentList @("-m", "aegis_agent.main") -WorkingDirectory $agent -PassThru
$processIds = @($processes | ForEach-Object { $_.Id })
$processIds | ConvertTo-Json | Set-Content (Join-Path $root ".aegis-pids.json")

Write-Host "AegisSOC V2 started:" -ForegroundColor Cyan
Write-Host "Dashboard : http://localhost:3000"
Write-Host "API Docs  : http://127.0.0.1:8000/docs"
Write-Host "Endpoints : Dashboard -> Live Endpoints"
Write-Host "Stop     : Run .\stop-aegis-soc.ps1"
Write-Host "The endpoint agent is read-only. No containment actions are enabled."
Write-Host "The local SOC console requires the operator password configured in backend\.env."
Write-Host "Press Enter to leave these services running, or Ctrl+C to stop them."
try { [void](Read-Host) } catch { }
