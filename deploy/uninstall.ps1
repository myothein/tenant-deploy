# ====================================================
# uninstall.ps1
# Called by MSI during uninstall
# ====================================================

$ErrorActionPreference = "Stop"

Write-Host "Starting TenantAgent uninstall script..."

# ----------------------------------------------------
# Resolve INSTALL ROOT (.. from deploy)
# ----------------------------------------------------
$ScriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Definition
$InstallDir = Split-Path -Parent $ScriptDir   # C:\Program Files\TenantAgent

$AgentCtl = Join-Path $InstallDir "bin\agentctl.exe"

if (-not (Test-Path $AgentCtl)) {
    Write-Host "agentctl.exe not found, skipping uninstall."
    exit 0
}

# ----------------------------------------------------
# Stop tenant-agent service (idempotent)
# ----------------------------------------------------
Write-Host "Stopping tenant-agent service..."
& $AgentCtl stop
if ($LASTEXITCODE -ne 0) {
    Write-Host "Service may already be stopped, continuing..."
}

# ----------------------------------------------------
# Uninstall tenant-agent service
# ----------------------------------------------------
Write-Host "Uninstalling tenant-agent service..."
& $AgentCtl uninstall
if ($LASTEXITCODE -ne 0) {
    Write-Host "Service may already be uninstalled, continuing..."
}

Write-Host "TenantAgent uninstall completed successfully."
exit 0
