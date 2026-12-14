<#
.SYNOPSIS
  Removes BlockWinSpace and puts the input-language hotkeys back the way they were.

.PARAMETER InstallDir
  Where it was installed. Default: %LOCALAPPDATA%\Programs\BlockWinSpace

.PARAMETER KeepHotkeys
  Leave the Alt+Shift / Ctrl+Shift settings as they are now.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\BlockWinSpace'),
    [switch]$KeepHotkeys
)
$ErrorActionPreference = 'Stop'
$TaskName  = 'BlockWinSpace'
$ToggleKey = 'HKCU:\Keyboard Layout\Toggle'

function Step($m) { Write-Host "==> $m" -ForegroundColor Cyan }

Step 'Stopping BlockWinSpace and removing the sign-in task'
Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
Get-Process -Name BlockWinSpace -ErrorAction SilentlyContinue | Stop-Process -Force

$backup = Join-Path $InstallDir 'hotkeys-backup.json'
if (-not $KeepHotkeys -and (Test-Path $backup)) {
    Step 'Restoring the previous input-language hotkeys'
    $saved = Get-Content $backup -Raw | ConvertFrom-Json
    foreach ($p in $saved.PSObject.Properties) {
        if ($null -eq $p.Value) { Remove-ItemProperty $ToggleKey -Name $p.Name -ErrorAction SilentlyContinue }   # was the Windows default
        else { Set-ItemProperty $ToggleKey -Name $p.Name -Value ([string]$p.Value) -Type String }
    }
    Add-Type -Namespace BWS -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint a, uint b, System.IntPtr c, uint d);'
    [void][BWS.Native]::SystemParametersInfo(0x5B, 0, [IntPtr]::Zero, 0)
} elseif (-not $KeepHotkeys) {
    Write-Warning 'No hotkey backup found; leaving the hotkey settings as they are.'
}

Step "Deleting $InstallDir"
Start-Sleep -Milliseconds 500
if (Test-Path $InstallDir) { Remove-Item $InstallDir -Recurse -Force }

Write-Host ''
Write-Host 'BlockWinSpace removed.' -ForegroundColor Green
