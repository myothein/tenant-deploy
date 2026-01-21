# ====================================================
# install.ps1
# Called by MSI during installation
# ====================================================

$ErrorActionPreference = "Stop"

Write-Host "Starting TenantAgent installation script..."

# ----------------------------------------------------
# Resolve INSTALL ROOT (.. from deploy)
# ----------------------------------------------------
$ScriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Definition
$InstallDir = Split-Path -Parent $ScriptDir   # C:\Program Files\TenantAgent

$AgentCtl = Join-Path $InstallDir "bin\agentctl.exe"

if (-not (Test-Path $AgentCtl)) {
    Write-Error "agentctl.exe not found at $AgentCtl"
    exit 1
}

# ----------------------------------------------------
# ProgramData paths
# ----------------------------------------------------
$ProgramDataTenant = "C:\ProgramData\TenantAgent"

$ConfigDir = Join-Path $ProgramDataTenant "config"
$DataDir   = Join-Path $ProgramDataTenant "data"
$LogsDir   = Join-Path $ProgramDataTenant "logs"
$AgentLogs = Join-Path $LogsDir "agent"
$CtlLogs   = Join-Path $LogsDir "agentctl"

# ----------------------------------------------------
# Ensure runtime folders exist
# ----------------------------------------------------
$folders = @(
    $ProgramDataTenant,
    $ConfigDir,
    $DataDir,
    $AgentLogs,
    $CtlLogs
)

foreach ($f in $folders) {
    if (-not (Test-Path $f)) {
        Write-Host "Creating directory: $f"
        New-Item -ItemType Directory -Force -Path $f | Out-Null
    }
}

# ----------------------------------------------------
# Install tenant-agent service
# ----------------------------------------------------
Write-Host "Installing tenant-agent service..."
& $AgentCtl install
if ($LASTEXITCODE -ne 0) {
    Write-Error "agentctl install failed"
    exit 1
}

# ----------------------------------------------------
# Start service
# ----------------------------------------------------
Write-Host "Starting tenant-agent service..."
& $AgentCtl start
if ($LASTEXITCODE -ne 0) {
    Write-Error "agentctl start failed"
    exit 1
}

Write-Host "TenantAgent installation completed successfully."
exit 0
