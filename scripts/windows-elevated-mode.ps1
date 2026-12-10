param(
    [switch]$Enable,
    [switch]$Disable,
    [switch]$Status
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') {
    throw 'Run this script on Windows.'
}

$taskName = 'HopscotElevated'
$normalTask = 'HopscotInteractive'
$exe = Join-Path $env:LOCALAPPDATA 'Programs\Hopscot\hopscot.exe'

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if ($Status -or (-not $Enable -and -not $Disable)) {
    $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($task) {
        Write-Host "$taskName is configured (State: $($task.State), RunLevel: $($task.Principal.RunLevel))."
    } else {
        Write-Host "$taskName is not configured (Hopscot runs in normal unelevated mode)."
    }
    exit 0
}

if (-not (Test-IsAdmin)) {
    throw "Run PowerShell as Administrator to register or remove $taskName."
}

Get-Process -Name hopscot -ErrorAction SilentlyContinue | Stop-Process -Force

if ($Disable) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Removed optional elevated task $taskName. Normal unelevated mode remains available."
    if (Get-ScheduledTask -TaskName $normalTask -ErrorAction SilentlyContinue) {
        Start-ScheduledTask -TaskName $normalTask
    }
    exit 0
}

if (-not (Test-Path $exe)) {
    throw "Hopscot executable not found at $exe. Install Hopscot first."
}

$user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$action = New-ScheduledTaskAction -Execute $exe -Argument 'daemon' -WorkingDirectory (Split-Path -Parent $exe)
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Seconds 0) -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName $taskName -Action $action -Principal $principal -Settings $settings -Force | Out-Null
Start-ScheduledTask -TaskName $taskName
Write-Host "Started Hopscot in optional elevated mode ($taskName). Note: UIPI still isolates the Windows Secure Desktop UAC prompt unless running as SYSTEM."
