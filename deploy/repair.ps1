# ====================================================
# repair.ps1
# Called by MSI during repair
# ====================================================

$ErrorActionPreference = "Stop"

Write-Host "Starting TenantAgent repair script..."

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
# Restart tenant-agent service (idempotent)
# ----------------------------------------------------
Write-Host "Restarting tenant-agent service..."

& $AgentCtl stop
# Do NOT fail repair if stop fails
if ($LASTEXITCODE -ne 0) {
    Write-Host "Service stop skipped or failed (continuing repair)"
}

& $AgentCtl start
if ($LASTEXITCODE -ne 0) {
    Write-Error "agentctl start failed during repair"
    exit 1
}

Write-Host "TenantAgent repair completed successfully."
exit 0
