<#
.SYNOPSIS
    Test upgrading Tenant Agent MSI
.DESCRIPTION
    - Installs new version MSI over previous installation
    - Verifies config and data persistence
#>

$ErrorActionPreference = "Stop"

$msiPath = Join-Path "..\dist\tenant-agent-1.2.0.msi"

if (!(Test-Path $msiPath)) {
    throw "MSI not found: $msiPath"
}

Write-Host "Upgrading Tenant Agent MSI..."
Start-Process "msiexec.exe" -ArgumentList "/i `"$msiPath`" REINSTALL=ALL REINSTALLMODE=vomus /qn /norestart" -Wait

# -------------------------
# Verify upgrade
# -------------------------
$configFile = "C:\ProgramData\TenantAgent\config\agent.json"
$dataFolder = "C:\ProgramData\TenantAgent\data"

if (Test-Path $configFile) {
    Write-Host "✅ Config file exists: $configFile"
} else {
    Write-Host "❌ Config file missing!"
}

if (Test-Path $dataFolder) {
    Write-Host "✅ Data folder exists: $dataFolder"
} else {
    Write-Host "❌ Data folder missing!"
}

# Check service
$serviceName = "TenantAgent"
$service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($service) {
    Write-Host "✅ Service '$serviceName' status after upgrade: $($service.Status)"
} else {
    Write-Host "❌ Service '$serviceName' not found after upgrade"
}
