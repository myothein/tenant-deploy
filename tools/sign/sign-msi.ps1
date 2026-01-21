<#
.SYNOPSIS
    Signs a MSI file using a code-signing certificate
.DESCRIPTION
    This script signs the MSI with a PFX certificate and timestamps the signature.
.PARAMETER Path
    Path to the MSI file to sign
#>

param(
    [Parameter(Mandatory=$true)]
    [string]$Path
)

$ErrorActionPreference = "Stop"

# -------------------------
# Configuration
# -------------------------
$CertPath = "C:\Certs\TenantAgent.pfx"       # Path to your code-signing certificate
$CertPassword = "YOUR_CERT_PASSWORD"        # Certificate password

if (!(Test-Path $Path)) {
    throw "MSI file not found: $Path"
}

Write-Host "Signing MSI: $Path ..."

# Sign MSI using signtool
# Requires Windows SDK / signtool.exe installed
signtool sign `
    /f $CertPath `
    /p $CertPassword `
    /tr http://timestamp.digicert.com `
    /td sha256 `
    /fd sha256 `
    $Path

Write-Host "✅ MSI signed successfully."
