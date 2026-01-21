<#
.SYNOPSIS
    Updates the Tenant Agent version in package.json and Variables.wxi
.DESCRIPTION
    - Reads package.json version
    - Bumps patch/minor/major
    - Updates only ProductVersion in Variables.wxi
    - Returns new version for pipelines
#>

param(
    [ValidateSet("patch","minor","major")]
    [string]$BumpType = "patch"
)

$ErrorActionPreference = "Stop"

$rootDir           = Split-Path -Parent $MyInvocation.MyCommand.Definition
$packageJsonPath   = Join-Path $rootDir "..\package.json"
$variablesWxiPath  = Join-Path $rootDir "..\installer\Variables.wxi"

# -------------------------
# 1️⃣ Read package.json
# -------------------------
if (!(Test-Path $packageJsonPath)) {
    throw "package.json not found: $packageJsonPath"
}

$packageJson    = Get-Content $packageJsonPath -Raw | ConvertFrom-Json
$currentVersion = $packageJson.version

Write-Host "📦 Current version: $currentVersion"

# -------------------------
# 2️⃣ Validate version format (WiX-safe)
# -------------------------
if ($currentVersion -notmatch '^\d+\.\d+\.\d+$') {
    throw "Invalid version format. Expected Major.Minor.Patch (numeric only)"
}

$major, $minor, $patch = $currentVersion.Split('.') | ForEach-Object { [int]$_ }

switch ($BumpType) {
    "patch" { $patch++ }
    "minor" { $minor++; $patch = 0 }
    "major" { $major++; $minor = 0; $patch = 0 }
}

$newVersion = "$major.$minor.$patch"
Write-Host "🔢 New version: $newVersion"

# -------------------------
# 3️⃣ Update package.json (preserve structure)
# -------------------------
$packageJson.version = $newVersion

$packageJson |
    ConvertTo-Json -Depth 10 |
    Set-Content -Encoding UTF8 $packageJsonPath

Write-Host "✅ package.json updated"

# -------------------------
# 4️⃣ Update Variables.wxi safely
# -------------------------
if (!(Test-Path $variablesWxiPath)) {
    throw "Variables.wxi not found: $variablesWxiPath"
}

# Backup once
$backupPath = "$variablesWxiPath.bak"
if (!(Test-Path $backupPath)) {
    Copy-Item $variablesWxiPath $backupPath
}

$wxi = Get-Content $variablesWxiPath -Raw

if ($wxi -notmatch 'Name="ProductVersion"') {
    throw "ProductVersion variable not found in Variables.wxi"
}

$wxi = $wxi -replace `
    '(?<=Name="ProductVersion"\s+Value=")[^"]+',
    $newVersion

Set-Content -Path $variablesWxiPath -Value $wxi -Encoding UTF8

Write-Host "✅ Variables.wxi ProductVersion updated"

# -------------------------
# 5️⃣ Output version for pipeline
# -------------------------
Write-Output $newVersion
