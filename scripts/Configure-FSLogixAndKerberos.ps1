<#
.SYNOPSIS
    Configures FSLogix Profile Containers on AVD Session Hosts with Entra Kerberos support.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$StorageAccountName,
    [Parameter(Mandatory)] [string]$ShareName = 'fslogix-profiles',
    [string]$SecondaryStorageAccountName = '',
    [int]$SizeInMBs = 30720
)

$ErrorActionPreference = 'Stop'

# Enable Entra Kerberos ticket retrieval on Windows 11 session hosts
$kerbPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa\Kerberos\Parameters'
if (-not (Test-Path $kerbPath)) { New-Item -Path $kerbPath -Force | Out-Null }
New-ItemProperty -Path $kerbPath -Name 'CloudKerberosTicketRetrievalEnabled' -Value 1 -PropertyType DWord -Force | Out-Null

# Configure FSLogix Profiles registry keys
$fslPath = 'HKLM:\SOFTWARE\FSLogix\Profiles'
if (-not (Test-Path $fslPath)) { New-Item -Path $fslPath -Force | Out-Null }

$primaryUnc = "\\$StorageAccountName.file.core.windows.net\$ShareName"

$props = @{
    'Enabled'                            = 1
    'DeleteLocalProfileWhenVHDShouldApply' = 1
    'FlipFlopProfileDirectoryName'       = 1
    'IsDynamic'                          = 1
    'SizeInMBs'                          = $SizeInMBs
    'VolumeType'                         = 'VHDX'
    'PreventLoginWithFailure'            = 1
    'PreventLoginWithTempProfile'        = 1
    'ProfileType'                        = 0
    'RoamSearch'                         = 2
    'InstallAppxPackages'                = 1
    'VHDCompactDisk'                     = 1
}

foreach ($k in $props.Keys) {
    $type = if ($props[$k] -is [string]) { 'String' } else { 'DWord' }
    New-ItemProperty -Path $fslPath -Name $k -Value $props[$k] -PropertyType $type -Force | Out-Null
}

if ([string]::IsNullOrWhiteSpace($SecondaryStorageAccountName)) {
    New-ItemProperty -Path $fslPath -Name 'VHDLocations' -Value @($primaryUnc) -PropertyType MultiString -Force | Out-Null
    Write-Host "Configured FSLogix VHDLocations -> $primaryUnc" -ForegroundColor Green
} else {
    $secondaryUnc = "\\$SecondaryStorageAccountName.file.core.windows.net\$ShareName"
    $ccd = "type=smb,connectionString=$primaryUnc;type=smb,connectionString=$secondaryUnc"
    New-ItemProperty -Path $fslPath -Name 'CCDLocations' -Value @($ccd) -PropertyType MultiString -Force | Out-Null
    Write-Host "Configured FSLogix Cloud Cache (CCDLocations) across primary & secondary shares." -ForegroundColor Green
}
