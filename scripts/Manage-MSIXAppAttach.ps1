<#
.SYNOPSIS
    Stages and validates an MSIX App Attach CIM/VHDX image on an AVD Session Host.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$ImageUncPath,
    [Parameter(Mandatory)] [string]$PackageFolderName,
    [ValidateSet('Stage', 'Deregister')] [string]$Action = 'Stage'
)

$ErrorActionPreference = 'Stop'

if ($Action -eq 'Stage') {
    Write-Host "Mounting MSIX image: $ImageUncPath" -ForegroundColor Cyan
    $disk = Mount-DiskImage -ImagePath $ImageUncPath -NoDriveLetter -Access ReadOnly -PassThru
    $vol = $disk | Get-Disk | Get-Partition | Get-Volume
    $volGuid = $vol.UniqueId
    $manifestPath = Join-Path ($volGuid.TrimEnd('\')) "$PackageFolderName\AppxManifest.xml"

    if (-not (Test-Path $manifestPath)) {
        throw "AppxManifest.xml not found at $manifestPath"
    }
    Add-AppxPackage -Path $manifestPath -DisableDevelopmentMode -Register
    Write-Host "MSIX package registered from $volGuid" -ForegroundColor Green
} else {
    Dismount-DiskImage -ImagePath $ImageUncPath
    Write-Host "Dismounted MSIX image: $ImageUncPath" -ForegroundColor Yellow
}
