$ErrorActionPreference = "Continue"
Write-Host "AegisSOC system requirements" -ForegroundColor Cyan
foreach ($name in @("python", "node", "npm")) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { Write-Host "$name : $($cmd.Source)" -ForegroundColor Green }
    else { Write-Host "$name : NOT FOUND" -ForegroundColor Red }
}
if (Get-Command python -ErrorAction SilentlyContinue) { python --version }
if (Get-Command node -ErrorAction SilentlyContinue) { node --version }
if (Get-Command npm -ErrorAction SilentlyContinue) { npm --version }

if (Get-Command python -ErrorAction SilentlyContinue) {
    $py = python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')"
    if ([version]$py -lt [version]"3.10") { Write-Host "Python 3.10 or newer is required." -ForegroundColor Red }
}
if (Get-Command node -ErrorAction SilentlyContinue) {
    $nv = node -p "process.versions.node"
    if ([version]$nv -lt [version]"18.18") { Write-Host "Node.js 18.18 or newer is required (Node 20+ recommended)." -ForegroundColor Red }
}
