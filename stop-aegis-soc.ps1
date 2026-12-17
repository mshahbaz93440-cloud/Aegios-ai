$ErrorActionPreference = "SilentlyContinue"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$pidFile = Join-Path $root ".aegis-pids.json"
if (Test-Path $pidFile) {
    $ids = Get-Content $pidFile -Raw | ConvertFrom-Json
    foreach ($id in $ids) {
        $proc = Get-Process -Id ([int]$id) -ErrorAction SilentlyContinue
        if ($proc) { Stop-Process -Id ([int]$id) -Force; Write-Host "Stopped PID $id" }
    }
    Remove-Item $pidFile -Force
}
Write-Host "AegisSOC processes stopped where process IDs were recorded." -ForegroundColor Green
