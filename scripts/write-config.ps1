<#
.SYNOPSIS
    Generates tenant-agent runtime config file.
.DESCRIPTION
    Copies default config template to ProgramData if it does not exist,
    optionally overwriting values from MSI properties or environment variables.
#>

param (
    [string]$InstallDir = "C:\Program Files\TenantAgent",
    [string]$DataDir    = "C:\ProgramData\TenantAgent",
    [switch]$ForceOverwrite  # Overwrite existing config if true
)

$ErrorActionPreference = "Stop"

$configTemplate = Join-Path $InstallDir "config\agent.template.json"
$configDest     = Join-Path $DataDir    "config\agent.json"

# -------------------------
# 1. Ensure ProgramData config folder exists
# -------------------------
$configFolder = Split-Path $configDest
if (!(Test-Path $configFolder)) {
    try {
        New-Item -ItemType Directory -Force -Path $configFolder | Out-Null
        Write-Host "[INFO] Created folder: $configFolder"
    } catch {
        Write-Error "[ERROR] Failed to create folder: $configFolder"
        throw
    }
}

# -------------------------
# 2. Ensure template exists
# -------------------------
if (!(Test-Path $configTemplate)) {
    throw "[ERROR] Config template not found: $configTemplate"
}

# -------------------------
# 3. Copy template if not exists or if forced
# -------------------------
if (!(Test-Path $configDest) -or $ForceOverwrite) {
    try {
        Copy-Item -Path $configTemplate -Destination $configDest -Force
        Write-Host "[INFO] Config generated at: $configDest"
    } catch {
        Write-Error "[ERROR] Failed to copy config template."
        throw
    }
} else {
    Write-Host "[INFO] Config already exists, skipping copy: $configDest"
}

# -------------------------
# 4. Optional: Merge MSI properties or environment variables
# -------------------------
try {
    $json = Get-Content $configDest -Raw | ConvertFrom-Json

    if ($env:TENANT_AGENT_LOGLEVEL) {
        $json.logging.level = $env:TENANT_AGENT_LOGLEVEL
        Write-Host "[INFO] Overridden logging.level from environment: $($env:TENANT_AGENT_LOGLEVEL)"
    }

    if ($env:TENANT_AGENT_SERVERURL) {
        $json.network.serverUrl = $env:TENANT_AGENT_SERVERURL
        Write-Host "[INFO] Overridden network.serverUrl from environment: $($env:TENANT_AGENT_SERVERURL)"
    }

    $json | ConvertTo-Json -Depth 10 -Compress | Set-Content -Force -Encoding UTF8

} catch {
    Write-Warning "[WARN] Failed to merge environment overrides: $_"
}

Write-Host "[INFO] write-config.ps1 completed successfully."
