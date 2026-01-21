<#
.SYNOPSIS
    Uninstall Tenant Agent service.
.DESCRIPTION
    Stops the service, removes it using NSSM, optionally cleans runtime folders.
#>

param (
    [string]$InstallDir = "C:\Program Files\TenantAgent",
    [string]$DataDir    = "C:\ProgramData\TenantAgent",
    [string]$ServiceName = "TenantAgent",
    [switch]$RemoveData  # If passed, delete ProgramData folder
)

$ErrorActionPreference = "Stop"

Write-Host "==============================="
Write-Host "[INFO] Uninstalling Tenant Agent..."
Write-Host "==============================="

$nssm = Join-Path $InstallDir "bin\nssm.exe"
if (!(Test-Path $nssm)) {
    Write-Warning "[WARN] NSSM executable not found: $nssm. Skipping service removal."
}

# -------------------------
# 1. Stop service
# -------------------------
try {
    $svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq "Running") {
        Write-Host "[INFO] Stopping service '$ServiceName'..."
        & $nssm stop $ServiceName
        Start-Sleep -Seconds 3
        Write-Host "[INFO] Service stopped."
    } else {
        Write-Host "[INFO] Service not running or does not exist."
    }
} catch {
    Write-Warning "[WARN] Failed to stop service: $_"
}

# -------------------------
# 2. Remove service
# -------------------------
try {
    if (Get-Service -Name $ServiceName -ErrorAction SilentlyContinue) {
        Write-Host "[INFO] Removing service '$ServiceName'..."
        & $nssm remove $ServiceName confirm
        Start-Sleep -Seconds 2
        Write-Host "[INFO] Service removed."
    } else {
        Write-Host "[INFO] Service does not exist."
    }
} catch {
    Write-Warning "[WARN] Failed to remove service: $_"
}

# -------------------------
# 3. Optional: Remove ProgramData
# -------------------------
if ($RemoveData) {
    if (Test-Path $DataDir) {
        try {
            Write-Host "[INFO] Removing ProgramData folder: $DataDir"
            Remove-Item -Recurse -Force $DataDir
            Write-Host "[INFO] ProgramData removed."
        } catch {
            Write-Warning "[WARN] Failed to remove ProgramData folder: $_"
        }
    } else {
        Write-Host "[INFO] ProgramData folder does not exist."
    }
}

Write-Host "==============================="
Write-Host "[INFO] Tenant Agent uninstallation complete!"
Write-Host "==============================="
