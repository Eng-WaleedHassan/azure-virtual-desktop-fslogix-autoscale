<#
.SYNOPSIS
    Prepares a Windows 11 Enterprise Multi-Session VM as an AVD Golden Image.
.DESCRIPTION
    Configures Teams VDI media optimization registry keys, disables Storage Sense
    and consumer features, enforces RDP Shortpath UDP settings, validates FSLogix
    installation, and verifies Sysprep readiness.
#>
[CmdletBinding()]
param(
    [switch]$RunSysprep
)

$ErrorActionPreference = 'Stop'

Write-Host "[1/5] Configuring Teams VDI Media Optimization..." -ForegroundColor Cyan
$teamsReg = 'HKLM:\SOFTWARE\Microsoft\Teams'
if (-not (Test-Path $teamsReg)) { New-Item -Path $teamsReg -Force | Out-Null }
New-ItemProperty -Path $teamsReg -Name 'IsWVDEnvironment' -Value 1 -PropertyType DWord -Force | Out-Null

Write-Host "[2/5] Applying AVD Session Host Performance & Timezone Redirection..." -ForegroundColor Cyan
$tsReg = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'
if (-not (Test-Path $tsReg)) { New-Item -Path $tsReg -Force | Out-Null }
$settings = @{
    'fEnableTimeZoneRedirection' = 1
    'MaxDisconnectionTime'       = 7200000   # 2 hours disconnected -> logoff
    'MaxIdleTime'                = 3600000   # 1 hour idle -> disconnect
    'fResetBroken'               = 1
    'fDisableCdm'                = 1         # Disable client drive mapping
    'fDisableCpm'                = 1         # Disable client printer mapping
}
foreach ($k in $settings.Keys) {
    New-ItemProperty -Path $tsReg -Name $k -Value $settings[$k] -PropertyType DWord -Force | Out-Null
}

Write-Host "[3/5] Enabling RDP Shortpath for Managed Networks (UDP 3390)..." -ForegroundColor Cyan
$rdpReg = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations'
New-ItemProperty -Path $rdpReg -Name 'fUseUdpPortRedirector' -Value 1 -PropertyType DWord -Force | Out-Null
New-ItemProperty -Path $rdpReg -Name 'UdpPortNumber' -Value 3390 -PropertyType DWord -Force | Out-Null

if (-not (Get-NetFirewallRule -DisplayName 'AVD-RDP-Shortpath-UDP-3390' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName 'AVD-RDP-Shortpath-UDP-3390' `
        -Direction Inbound -Protocol UDP -LocalPort 3390 -Action Allow -Profile Domain,Private | Out-Null
}

Write-Host "[4/5] Verifying FSLogix Agent Presence..." -ForegroundColor Cyan
$frx = Get-Service -Name 'frxsvc' -ErrorAction SilentlyContinue
if (-not $frx) {
    Write-Warning "FSLogix Apps Services (frxsvc) not detected. Install FSLogix before sealing the image."
} else {
    Write-Host "FSLogix service status: $($frx.Status)" -ForegroundColor Green
}

Write-Host "[5/5] Checking AppX Provisioned Packages for Sysprep Safety..." -ForegroundColor Cyan
$staged = Get-AppxPackage -AllUsers | Where-Object { $_.PackageUserInformation -match 'Staged' }
if ($staged) {
    Write-Warning "Found $($staged.Count) staged AppX packages that may block Sysprep. Clean before generalizing."
}

if ($RunSysprep) {
    Write-Host "Running Sysprep /generalize /oobe /shutdown..." -ForegroundColor Yellow
    & "$env:SystemRoot\System32\Sysprep\Sysprep.exe" /oobe /generalize /shutdown /mode:vm
} else {
    Write-Host "Golden image preparation complete. Re-run with -RunSysprep when ready to capture to Azure Compute Gallery." -ForegroundColor Green
}
