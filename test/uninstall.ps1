<#
.SYNOPSIS
    Test uninstalling Tenant Agent MSI
.DESCRIPTION
    - Uninstalls the MSI
    - Verifies files and service removed
#>

$ErrorActionPreference = "Stop"

$msiProductCode = "{PUT-PRODUCT-CODE-HERE}"  # Replace with your ProductCode from Product.wxs

Write-Host "Uninstalling Tenant Agent MSI..."
Start-Process "msiexec.exe" -ArgumentList "/x $msiProductCode /qn /norestart" -Wait

# -------------------------
# Verify uninstallation
# -------------------------
$paths = @(
    "C:\Program Files\TenantAgent",
    "C:\ProgramData\TenantAgent"
)

foreach ($path in $paths) {
    if (Test-Path $path) {
        Write-Host "❌ Path still exists: $path"
    } else {
        Write-Host "✅ Path removed: $path"
    }
}

# Check service
$serviceName = "TenantAgent"
$service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($service) {
    Write-Host "❌ Service '$serviceName' still exists"
} else {
    Write-Host "✅ Service '$serviceName' removed"
}
