<#
.SYNOPSIS
    Upgrade Tenant Agent.
.DESCRIPTION
    Stops the service, replaces binaries, and restarts service.
#>

param (
    [string]$InstallDir = "C:\Program Files\TenantAgent",
    [string]$DataDir    = "C:\ProgramData\TenantAgent",
    [string]$ServiceName = "TenantAgent",
    [string]$NewBinDir  # Path to new binaries
)

$ErrorActionPreference = "Stop"

Write-Host "==============================="
Write-Host "[INFO] Upgrading Tenant Agent..."
Write-Host "==============================="

$nssm = Join-Path $InstallDir "bin\nssm.exe"
if (!(Test-Path $nssm)) { throw "[ERROR] NSSM not found: $nssm" }

$binDir = Join-Path $InstallDir "bin"
if (!(Test-Path $binDir)) { throw "[ERROR] Install bin directory not found: $binDir" }

# -------------------------
# 1. Stop service
# -------------------------
try {
    $svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq "Running") {
        Write-Host "[INFO] Stopping service '$ServiceName'..."
        & $nssm stop $ServiceName
        Start-Sleep -Seconds 3
        $svc.Refresh()
        Write-Host "[INFO] Service stopped."
    } else {
        Write-Host "[INFO] Service not running or does not exist."
    }
} catch {
    Write-Warning "[WARN] Failed to stop service: $_"
}

# -------------------------
# 2. Replace binaries
# -------------------------
if (Test-Path $NewBinDir) {
    try {
        Write-Host "[INFO] Replacing binaries from $NewBinDir..."
        Copy-Item -Path (Join-Path $NewBinDir "*") -Destination $binDir -Recurse -Force
        Write-Host "[INFO] Binaries updated successfully."
    } catch {
        Write-Error "[ERROR] Failed to copy binaries: $_"
        throw
    }
} else {
    Write-Error "[ERROR] New binaries not found at $NewBinDir"
    exit 1
}

# -------------------------
# 3. Start service
# -------------------------
try {
    Write-Host "[INFO] Starting service '$ServiceName'..."
    & $nssm start $ServiceName
    Start-Sleep -Seconds 3
    $svc = Get-Service -Name $ServiceName
    if ($svc.Status -eq "Running") {
        Write-Host "[INFO] Service restarted successfully."
    } else {
        Write-Warning "[WARN] Service did not reach running state after upgrade."
    }
} catch {
    Write-Error "[ERROR] Failed to start service: $_"
    throw
}

Write-Host "==============================="
Write-Host "[INFO] Tenant Agent upgrade complete!"
Write-Host "==============================="
