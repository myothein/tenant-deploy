# Requires WiX Toolset v6 and .NET 8+
param(
    [string]$Configuration = "Release",
    [string]$Version = "1.0.0",
    [string]$Platform = "x64"
)

Write-Host "🚀 Building Tenant Agent Installer v$Version" -ForegroundColor Cyan
Write-Host "WiX Toolset v6.0 | .NET $(dotnet --version)" -ForegroundColor Gray

# Clean output directories
$outputDir = ".\output"
$publishDir = "$outputDir\publish"
$msiDir = "$outputDir\msi"

Remove-Item -Recurse -Force $outputDir -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $publishDir | Out-Null
New-Item -ItemType Directory -Force -Path $msiDir | Out-Null

# Create directory structure
$directories = @(
    "config",
    "data",
    "logs\agent",
    "logs\agentctl"
)

foreach ($dir in $directories) {
    New-Item -ItemType Directory -Force -Path "$publishDir\$dir" | Out-Null
}

# Create sample binaries (Replace with your actual build)
Write-Host "📦 Creating sample binaries..." -ForegroundColor Yellow

# Create tenant-agent.exe (C# console app)
@"
using System;

namespace TenantAgent
{
    internal class Program
    {
        static void Main(string[] args)
        {
            Console.WriteLine("==================================");
            Console.WriteLine("Tenant Agent v$Version");
            Console.WriteLine("==================================");
            Console.WriteLine("Status: Running");
            Console.WriteLine("PID: " + System.Diagnostics.Process.GetCurrentProcess().Id);
            Console.WriteLine("==================================");
            Console.WriteLine("Press Ctrl+C to exit");
            
            // Keep running
            while (true)
            {
                System.Threading.Thread.Sleep(1000);
            }
        }
    }
}
"@ | Out-File "$publishDir\tenant-agent.cs" -Encoding UTF8

# Compile tenant-agent.exe
$tenantAgentExe = "$publishDir\tenant-agent.exe"
dotnet new console -n TenantAgentTemp -o "$publishDir\temp" --force 2>&1 | Out-Null
Copy-Item "$publishDir\tenant-agent.cs" -Destination "$publishDir\temp\Program.cs" -Force
dotnet publish "$publishDir\temp\TenantAgentTemp.csproj" -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o "$publishDir\temp\publish" 2>&1 | Out-Null
Copy-Item "$publishDir\temp\publish\TenantAgentTemp.exe" -Destination $tenantAgentExe -Force
Remove-Item -Recurse -Force "$publishDir\temp" -ErrorAction SilentlyContinue

# Create agentctl.exe (PowerShell wrapper)
$agentctlContent = @'
# PowerShell script wrapped as .exe
Param(
    [string]$Command = "menu"
)

$Version = "1.0.0"
$ServiceName = "TenantAgent"

function Show-Menu {
    Clear-Host
    Write-Host "==================================" -ForegroundColor Cyan
    Write-Host "    TENANT AGENT CONTROL v$Version" -ForegroundColor Cyan
    Write-Host "==================================" -ForegroundColor Cyan
    
    # Check service status
    try {
        $service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
        if ($service.Status -eq "Running") {
            Write-Host "    🟢 RUNNING" -ForegroundColor Green
        } else {
            Write-Host "    🔴 STOPPED" -ForegroundColor Red
        }
    } catch {
        Write-Host "    ⚪ NOT INSTALLED" -ForegroundColor Gray
    }
    
    Write-Host "==================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "1. Start Service"
    Write-Host "2. Stop Service"
    Write-Host "3. Restart Service"
    Write-Host "4. Service Status"
    Write-Host "----------------------------------"
    Write-Host "5. Open Logs"
    Write-Host "6. Open Config"
    Write-Host "----------------------------------"
    Write-Host "7. Install Service"
    Write-Host "8. Uninstall Service"
    Write-Host "----------------------------------"
    Write-Host "9. Exit"
    Write-Host ""
}

function Start-ServiceMenu {
    Show-Menu
    $choice = Read-Host "Select option (1-9)"
    
    switch ($choice) {
        "1" { Start-ServiceHandler }
        "2" { Stop-ServiceHandler }
        "3" { Restart-ServiceHandler }
        "4" { Get-ServiceStatusHandler }
        "5" { Open-LogsHandler }
        "6" { Open-ConfigHandler }
        "7" { Install-ServiceHandler }
        "8" { Uninstall-ServiceHandler }
        "9" { exit 0 }
        default { 
            Write-Host "Invalid option!" -ForegroundColor Red
            Start-Sleep 2
            Start-ServiceMenu
        }
    }
}

# Add handler functions here...

if ($Command -eq "menu") {
    Start-ServiceMenu
} else {
    Write-Host "Agent CLI v$Version"
    Write-Host "Use 'agentctl menu' for interactive mode"
}
'@

# Create agentctl.ps1
$agentctlContent | Out-File "$publishDir\agentctl.ps1" -Encoding UTF8

# Create agentctl.exe using PowerShell to EXE converter or compile
# For now, create a simple batch file that calls PowerShell
@"
@echo off
powershell.exe -ExecutionPolicy Bypass -File "%~dp0agentctl.ps1" %*
"@ | Out-File "$publishDir\agentctl.cmd" -Encoding ASCII

# Copy nssm (you need to download nssm.exe and place it in deps folder)
if (Test-Path ".\deps\nssm.exe") {
    Copy-Item ".\deps\nssm.exe" -Destination "$publishDir\nssm.exe" -Force
    Write-Host "✓ Copied nssm.exe" -ForegroundColor Green
} else {
    # Create dummy nssm for testing
    @"
echo NSSM - Non-Sucking Service Manager v2.24
echo Usage: nssm install <servicename> <program> [arguments]
echo Usage: nssm start <servicename>
echo Usage: nssm stop <servicename>
"@ | Out-File "$publishDir\nssm.exe" -Encoding ASCII
    Write-Host "⚠ Created dummy nssm.exe (replace with real nssm)" -ForegroundColor Yellow
}

# Create VERSION.txt
$Version | Out-File "$publishDir\VERSION.txt" -Encoding UTF8

# Create control scripts
@"
# Agent Control Script
Write-Host "Tenant Agent Control v$Version"
Write-Host "Available commands:"
Write-Host "  .\agent-control.ps1 start"
Write-Host "  .\agent-control.ps1 stop"
Write-Host "  .\agent-control.ps1 restart"
Write-Host "  .\agent-control.ps1 status"
"@ | Out-File "$publishDir\agent-control.ps1" -Encoding UTF8

# Create install-service.ps1
@"
# Service Installation Script
param([switch]$Uninstall)

$ServiceName = "TenantAgent"
$ServicePath = "C:\Program Files\TenantAgent\bin\tenant-agent.exe"
$ServiceDescription = "Tenant Agent Service"

if ($Uninstall) {
    Write-Host "Uninstalling $ServiceName service..."
    sc.exe delete $ServiceName 2>`$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✓ Service uninstalled" -ForegroundColor Green
    } else {
        Write-Host "Service was not installed" -ForegroundColor Yellow
    }
} else {
    Write-Host "Installing $ServiceName service..."
    
    # Stop if exists
    sc.exe stop $ServiceName 2>`$null
    
    # Create service using nssm
    & "C:\Program Files\TenantAgent\bin\nssm.exe" install $ServiceName $ServicePath
    & "C:\Program Files\TenantAgent\bin\nssm.exe" set $ServiceName Description $ServiceDescription
    & "C:\Program Files\TenantAgent\bin\nssm.exe" set $ServiceName Start SERVICE_AUTO_START
    
    Write-Host "✓ Service installed" -ForegroundColor Green
    Write-Host "To start: sc start $ServiceName" -ForegroundColor Cyan
}
"@ | Out-File "$publishDir\install-service.ps1" -Encoding UTF8

# Create default config
$config = @{
    server = "https://api.tenant-platform.com"
    tenantId = ""
    apiKey = ""
    logLevel = "info"
    syncInterval = 300
    maxRetries = 3
    features = @{
        monitoring = $true
        reporting = $true
        autoUpdate = $false
    }
} | ConvertTo-Json -Depth 3

$config | Out-File "$publishDir\config\agent.json" -Encoding UTF8

# Create empty database
"SQLite format 3" | Out-File "$publishDir\data\outbox.db" -Encoding ASCII

Write-Host "✅ Package preparation complete!" -ForegroundColor Green
Write-Host ""

# Build MSI
Write-Host "🔨 Building MSI installer..." -ForegroundColor Cyan
try {
    # Restore WiX packages
    Write-Host "📦 Restoring WiX packages..." -ForegroundColor Gray
    dotnet restore tenant-deploy.wixproj --verbosity quiet 2>&1 | Out-Null
    
    # Build MSI
    Write-Host "⚙️  Compiling installer..." -ForegroundColor Gray
    dotnet build tenant-deploy.wixproj -c $Configuration -p:Platform=$Platform -p:Version=$Version --verbosity minimal
    
    if ($LASTEXITCODE -eq 0) {
        # Find and display MSI file
        $msiFiles = Get-ChildItem -Path ".\bin\$Configuration\" -Filter "*.msi" -Recurse
        if ($msiFiles) {
            foreach ($msi in $msiFiles) {
                $msiSize = [math]::Round($msi.Length / 1MB, 2)
                Write-Host ""
                Write-Host "🎉 BUILD SUCCESSFUL!" -ForegroundColor Green
                Write-Host "📦 MSI: $($msi.FullName)" -ForegroundColor Cyan
                Write-Host "📏 Size: ${msiSize} MB" -ForegroundColor Cyan
                Write-Host "🏷️  Version: $Version" -ForegroundColor Cyan
                Write-Host ""
                
                # Copy to output directory
                Copy-Item $msi.FullName -Destination $msiDir -Force
                Write-Host "✅ MSI copied to: $msiDir\" -ForegroundColor Green
            }
        } else {
            Write-Host "❌ MSI file not found in bin directory" -ForegroundColor Red
        }
    } else {
        Write-Host "❌ Build failed with exit code $LASTEXITCODE" -ForegroundColor Red
        exit 1
    }
} catch {
    Write-Host "❌ Build error: $_" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "📋 Summary:" -ForegroundColor Cyan
Write-Host "├── Source: $publishDir" -ForegroundColor Gray
Write-Host "├── Output: $msiDir" -ForegroundColor Gray
Write-Host "└── Platform: $Platform" -ForegroundColor Gray
Write-Host ""
Write-Host "💡 Next steps:" -ForegroundColor Yellow
Write-Host "1. Replace sample binaries with your actual executables" -ForegroundColor Gray
Write-Host "2. Add your GUID to UpgradeCode in Product.wxs" -ForegroundColor Gray
Write-Host "3. Customize UI with banner/dialog images" -ForegroundColor Gray
Write-Host "4. Test installation: msiexec /i output\msi\TenantAgent.msi" -ForegroundColor Gray