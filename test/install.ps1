<#
.SYNOPSIS
    Test installing Tenant Agent MSI
.DESCRIPTION
    - Installs the MSI
    - Verifies that binaries and config are present
    - Checks service status
#>

$ErrorActionPreference = "Stop"

$msiPath = Join-Path "..\dist\tenant-agent-1.2.0.msi"

if (!(Test-Path $msiPath)) {
    throw "MSI not found: $msiPath"
}

Write-Host "Installing Tenant Agent MSI..."
Start-Process "msiexec.exe" -ArgumentList "/i `"$msiPath`" /qn /norestart" -Wait

# -------------------------
# Verify installation
# -------------------------
$programFiles = "C:\Program Files\TenantAgent\bin"
$configFile = "C:\ProgramData\TenantAgent\config\agent.json"
$dataFolder = "C:\ProgramData\TenantAgent\data"
$logsFolder = "C:\ProgramData\TenantAgent\logs"

$checkFiles = @(
    "$programFiles\tenant-agent.exe",
    "$programFiles\agentctl.exe",
    "$programFiles\nssm.exe",
    "$programFiles\VERSION.txt",
    $configFile
)

foreach ($file in $checkFiles) {
    if (!(Test-Path $file)) {
        Write-Host "❌ Missing file: $file"
    } else {
        Write-Host "✅ Found: $file"
    }
}

# Check folders
$checkFolders = @($dataFolder, "$logsFolder\agent", "$logsFolder\agentctl")
foreach ($folder in $checkFolders) {
    if (!(Test-Path $folder)) {
        Write-Host "❌ Missing folder: $folder"
    } else {
        Write-Host "✅ Folder exists: $folder"
    }
}

# Check service status
$serviceName = "TenantAgent"
$service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($service) {
    Write-Host "✅ Service '$serviceName' status: $($service.Status)"
} else {
    Write-Host "❌ Service '$serviceName' not installed"
}
