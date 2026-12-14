<#
.SYNOPSIS
  Installs BlockWinSpace and turns off Windows' input-language switching shortcuts.

.DESCRIPTION
  1. Builds BlockWinSpace.exe from src\BlockWinSpace.cs with the C# compiler that ships
     with Windows (.NET Framework 4), so no SDK or download is needed.
  2. Copies it to the install folder and registers a scheduled task that starts it at
     sign-in. It blocks Win+Space (and Win+Shift+Space).
  3. Sets the Alt+Shift / Ctrl+Shift input-language hotkeys to "Not assigned" and applies
     that at once. The previous values are saved so uninstall.ps1 can put them back.

  No administrator rights needed. Run it again at any time to update or repair.

.PARAMETER InstallDir
  Where to put the program. Default: %LOCALAPPDATA%\Programs\BlockWinSpace

.PARAMETER KeepHotkeys
  Leave Alt+Shift / Ctrl+Shift alone; only block Win+Space.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\BlockWinSpace'),
    [switch]$KeepHotkeys
)
$ErrorActionPreference = 'Stop'
$TaskName  = 'BlockWinSpace'
$ToggleKey = 'HKCU:\Keyboard Layout\Toggle'
$HotkeyNames = 'Hotkey', 'Language Hotkey', 'Layout Hotkey'

function Step($m) { Write-Host "==> $m" -ForegroundColor Cyan }

# --- 1. Build -----------------------------------------------------------------------------
$src = Join-Path $PSScriptRoot 'src\BlockWinSpace.cs'
if (-not (Test-Path $src)) { throw "Source not found: $src" }
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { $csc = "$env:WINDIR\Microsoft.NET\Framework\v4.0.30319\csc.exe" }
if (-not (Test-Path $csc)) { throw 'The .NET Framework 4 C# compiler (csc.exe) was not found.' }

Step 'Building BlockWinSpace.exe'
$build = Join-Path ([IO.Path]::GetTempPath()) "BlockWinSpace-build-$PID.exe"
& $csc /nologo /target:winexe /optimize+ /r:System.Windows.Forms.dll "/out:$build" $src
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $build)) { throw "Compile failed (csc exit $LASTEXITCODE)." }

# --- 2. Install and register at sign-in ---------------------------------------------------
Step "Installing to $InstallDir"
Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
Get-Process -Name BlockWinSpace -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 500
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
$exe = Join-Path $InstallDir 'BlockWinSpace.exe'
Move-Item $build $exe -Force

Step "Registering sign-in task '$TaskName'"
$user = "$env:USERDOMAIN\$env:USERNAME"
Register-ScheduledTask -TaskName $TaskName -Force `
    -Description 'BlockWinSpace: stops Win+Space from switching keyboard/input language.' `
    -Action    (New-ScheduledTaskAction -Execute $exe) `
    -Trigger   (New-ScheduledTaskTrigger -AtLogOn -User $user) `
    -Settings  (New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                    -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew) `
    -Principal (New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited) | Out-Null
Start-ScheduledTask -TaskName $TaskName

# --- 3. Turn off Alt+Shift / Ctrl+Shift ---------------------------------------------------
if (-not $KeepHotkeys) {
    Step 'Turning off Alt+Shift and Ctrl+Shift language switching'
    $backup = Join-Path $InstallDir 'hotkeys-backup.json'
    if (-not (Test-Path $backup)) {   # keep the ORIGINAL values across re-installs
        if (-not (Test-Path $ToggleKey)) { New-Item -Path $ToggleKey -Force | Out-Null }
        $props = Get-ItemProperty $ToggleKey
        $saved = [ordered]@{}
        foreach ($n in $HotkeyNames) { $saved[$n] = $props.$n }   # $null = not set (Windows default)
        $saved | ConvertTo-Json | Set-Content $backup -Encoding UTF8
    }
    if (-not (Test-Path $ToggleKey)) { New-Item -Path $ToggleKey -Force | Out-Null }
    foreach ($n in $HotkeyNames) { Set-ItemProperty $ToggleKey -Name $n -Value '3' -Type String }   # 3 = Not assigned
    Add-Type -Namespace BWS -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint a, uint b, System.IntPtr c, uint d);'
    [void][BWS.Native]::SystemParametersInfo(0x5B, 0, [IntPtr]::Zero, 0)   # SPI_SETLANGTOGGLE: apply now
}

# --- Check --------------------------------------------------------------------------------
Start-Sleep -Seconds 2
$running = [bool](Get-Process -Name BlockWinSpace -ErrorAction SilentlyContinue)
Write-Host ''
Write-Host "BlockWinSpace installed. Running now: $running" -ForegroundColor Green
Write-Host "  Program : $exe"
Write-Host "  Task    : $TaskName (starts at sign-in)"
if (-not $KeepHotkeys) {
    $v = Get-ItemProperty $ToggleKey
    Write-Host ("  Hotkeys : Hotkey={0} 'Language Hotkey'={1} 'Layout Hotkey'={2}  (3 = Not assigned)" -f $v.Hotkey, $v.'Language Hotkey', $v.'Layout Hotkey')
}
if (-not $running) { Write-Warning 'The program is not running. Check the BlockWinSpace task in Task Scheduler.'; exit 1 }
