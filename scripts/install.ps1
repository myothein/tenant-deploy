<#
.SYNOPSIS
    Install Tenant Agent service and runtime folders.
.DESCRIPTION
    Creates ProgramData folders, copies default config,
    installs tenant-agent.exe as a Windows service using NSSM,
    and starts the service.
#>

param (
    [string]$InstallDir = "C:\Program Files\TenantAgent",
    [string]$DataDir    = "C:\ProgramData\TenantAgent",
    [string]$ServiceName = "TenantAgent"
)

$ErrorActionPreference = "Stop"

Write-Host "==============================="
Write-Host "[INFO] Installing Tenant Agent..."
Write-Host "==============================="

# -------------------------
# 1. Create ProgramData folders
# -------------------------
$folders = @(
    "$DataDir\config",
    "$DataDir\data",
    "$DataDir\logs\agent",
    "$DataDir\logs\agentctl"
)

foreach ($folder in $folders) {
    if (!(Test-Path $folder)) {
        try {
            New-Item -ItemType Directory -Force -Path $folder | Out-Null
            Write-Host "[INFO] Created folder: $folder"
        } catch {
            Write-Error "[ERROR] Failed to create folder: $folder"
            throw
        }
    } else {
        Write-Host "[INFO] Folder already exists: $folder"
    }
}

# -------------------------
# 2. Copy default config
# -------------------------
$configSrc  = Join-Path $InstallDir "config\agent.template.json"
$configDest = Join-Path $DataDir    "config\agent.json"

if (!(Test-Path $configSrc)) {
    throw "[ERROR] Config template not found: $configSrc"
}

if (!(Test-Path $configDest)) {
    try {
        Copy-Item -Path $configSrc -Destination $configDest -Force
        Write-Host "[INFO] Copied default config to $configDest"
    } catch {
        Write-Error "[ERROR] Failed to copy config template."
        throw
    }
} else {
    Write-Host "[INFO] Config already exists: $configDest"
}

# -------------------------
# 3. Install Windows service via NSSM
# -------------------------
$nssm = Join-Path $InstallDir "bin\nssm.exe"
$exe  = Join-Path $InstallDir "bin\tenant-agent.exe"

if (!(Test-Path $nssm)) { throw "[ERROR] NSSM not found: $nssm" }
if (!(Test-Path $exe))  { throw "[ERROR] tenant-agent.exe not found: $exe" }

$serviceExists = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue

if ($serviceExists) {
    Write-Host "[INFO] Service '$ServiceName' already installed. Skipping NSSM install."
} else {
    try {
        Write-Host "[INFO] Installing Windows service '$ServiceName'..."
        & $nssm install $ServiceName $exe
        & $nssm set $ServiceName Start SERVICE_AUTO_START
        & $nssm set $ServiceName AppDirectory "$InstallDir\bin"
        Write-Host "[INFO] Service '$ServiceName' installed."
    } catch {
        Write-Error "[ERROR] Failed to install service: $_"
        throw
    }
}

# -------------------------
# 4. Start the service
# -------------------------
try {
    $svc = Get-Service -Name $ServiceName
    if ($svc.Status -ne "Running") {
        Write-Host "[INFO] Starting service '$ServiceName'..."
        & $nssm start $ServiceName

        # Wait for service to be running
        Start-Sleep -Seconds 3
        $svc.Refresh()
        if ($svc.Status -eq "Running") {
            Write-Host "[INFO] Service '$ServiceName' started successfully."
        } else {
            Write-Warning "[WARN] Service '$ServiceName' did not reach running state."
        }
    } else {
        Write-Host "[INFO] Service '$ServiceName' is already running."
    }
} catch {
    Write-Error "[ERROR] Failed to start service: $_"
    throw
}

Write-Host "==============================="
Write-Host "[INFO] Tenant Agent installation complete!"
Write-Host "==============================="
