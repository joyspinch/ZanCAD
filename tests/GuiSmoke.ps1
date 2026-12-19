#requires -Version 7.4
param([string]$Executable = "$PSScriptRoot/../build/win-x64/ZanCAD.exe")

$ErrorActionPreference = 'Stop'
$binary = (Resolve-Path -LiteralPath $Executable).Path
$run = (New-Item -ItemType Directory -Path "$PSScriptRoot/../build/gui-smoke-$([guid]::NewGuid())").FullName
Write-Output "GUI test files in $run"
$settings = @{
    HOME = $run
    USERPROFILE = $run
    ZAN_UI_OUT = $run
    ZAN_UI_SCRIPT = "$PSScriptRoot/GuiSmoke.uis"
    ZAN_UI_DUMP = $null
    ZANCAD_OPEN = $null
    ZANCAD_RENDER_BACKEND = 'cpu'
    ZANCAD_EXEC = 'C;0,0;5'
}
$process = Start-Process -FilePath $binary -WorkingDirectory $run -WindowStyle Hidden -PassThru `
    -Environment $settings -RedirectStandardError "$run/stderr.log" -RedirectStandardOutput "$run/stdout.log"
if (!$process.WaitForExit(30000)) {
    $process.Kill()
    throw 'ZanCAD did not finish the UI script in 30 seconds'
}
if ($process.ExitCode -ne 0) { throw "ZanCAD exited with code $($process.ExitCode)" }
$results = Get-Content -LiteralPath "$run/results.log" -Raw
if ($results -notmatch 'DONE pass=\d+ fail=0 command_errors=0') { throw 'UI driver failed or did not finish' }

function Find-CadControl($Node, [string]$Name) {
    if ($Node.name -eq $Name) { return $Node }
    foreach ($child in $Node.kids) {
        $match = Find-CadControl $child $Name
        if ($null -ne $match) { return $match }
    }
}

function Assert-CadFrame([string]$Frame, [int]$Objects, [string]$Mode, [int]$Tab) {
    $tree = Get-Content -LiteralPath "$run/$Frame.json" -Raw | ConvertFrom-Json
    $view = Find-CadControl $tree.root 'cadview'
    $status = Find-CadControl $tree.root 'StatusLabel'
    $toggle = Find-CadControl $tree.root 'View3DToggle'
    $tabs = Find-CadControl $tree.root 'DocTabs'
    if (!$view.visible -or $view.w -le 0 -or $view.h -le 0) { throw "Missing viewport in $Frame" }
    if ($status.text -notmatch "·\s*$Objects\s" -or $toggle.text -ne $Mode -or $tabs.value -ne "$Tab") {
        throw "Unexpected state in $Frame ($($status.text), mode $($toggle.text), tab $($tabs.value))"
    }
    Write-Output "PASS $Frame ($Objects objects, $Mode, tab $Tab)"
}

Assert-CadFrame initial 1 2D 0
Assert-CadFrame undone 0 2D 0
Assert-CadFrame redone 1 2D 0
Assert-CadFrame mode3d 1 3D 0
Assert-CadFrame mode2d 1 2D 0
Assert-CadFrame new 0 2D 1
