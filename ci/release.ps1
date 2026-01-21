<#
.SYNOPSIS
    Full release pipeline for Tenant Agent MSI
.DESCRIPTION
    - Bumps version (patch/minor/major)
    - Builds MSI
    - Runs install/upgrade/uninstall tests
    - Publishes MSI to release folder
#>

param(
    [ValidateSet("patch","minor","major")]
    [string]$BumpType = "patch"
)

$ErrorActionPreference = "Stop"

$rootDir     = Split-Path -Parent $MyInvocation.MyCommand.Definition
$ciDir       = $rootDir
$distDir     = Join-Path $rootDir "..\dist"
$releaseDir  = Join-Path $rootDir "..\release"

Write-Host "🚀 Starting Tenant Agent release pipeline"

# -------------------------
# 1️⃣ Bump version
# -------------------------
Write-Host "🔢 Bumping version ($BumpType)..."
$newVersion = & "$ciDir\version.ps1" -BumpType $BumpType
Write-Host "📦 Version set to $newVersion"

# -------------------------
# 2️⃣ Build MSI
# -------------------------
Write-Host "🏗️ Building MSI..."
& "$ciDir\build.ps1" -SignMSI

$msiName = "tenant-agent-$newVersion.msi"
$msiPath = Join-Path $distDir $msiName

if (!(Test-Path $msiPath)) {
    throw "MSI not found after build: $msiPath"
}

# -------------------------
# 3️⃣ Test MSI
# -------------------------
Write-Host "🧪 Running install test..."
& "$rootDir\..\test\install.ps1" -MsiPath $msiPath

Write-Host "🧪 Running upgrade test..."
& "$rootDir\..\test\upgrade.ps1" -MsiPath $msiPath

Write-Host "🧪 Running uninstall test..."
& "$rootDir\..\test\uninstall.ps1"

# -------------------------
# 4️⃣ Publish release
# -------------------------
if (!(Test-Path $releaseDir)) {
    New-Item -ItemType Directory -Path $releaseDir | Out-Null
}

$releasePath = Join-Path $releaseDir $msiName
Copy-Item $msiPath $releasePath -Force

Write-Host "✅ Release MSI ready:"
Write-Host "   $releasePath"

Write-Host "🎉 Release completed successfully"
