#requires -Version 7.4
param([Parameter(Mandatory)][string]$Executable, [switch]$Model)
$ErrorActionPreference = 'Stop'
$binary = (Resolve-Path -LiteralPath $Executable).Path
$root = (New-Item -ItemType Directory -Path "$PSScriptRoot/../build/workbench-test-$([guid]::NewGuid())").FullName
Write-Output "Workbench test files in $root"
function Get-CadNode($Node, [string]$Name) {
    if ($Node.name -eq $Name) { return $Node }
    foreach ($child in $Node.kids) {
        $found = Get-CadNode $child $Name
        if ($null -ne $found) { return $found }
    }
}
function Get-FrameNode([string]$Frame, [string]$Name) {
    $utf8 = [System.Text.UTF8Encoding]::new($false, $true)
    $tree = [System.IO.File]::ReadAllText("$run/$Frame.json",$utf8) | ConvertFrom-Json
    $control = Get-CadNode $tree.root $Name
    if ($null -eq $control) { throw "Missing $Name in $Frame" }
    return $control
}
function Assert-Objects([string]$Frame,[int]$Count) {
    $state = (Get-FrameNode $Frame StatusLabel).text
    if ($state -notmatch "·\s*$Count\s") { throw "Unexpected count in $Frame ($state)" }
}
function Start-CadScenario([string]$Scenario, [string]$Commands, [string]$Url = '', [string]$InputScript = '', [string]$Drawing = '', [string]$ProfileDir = '') {
    $script:run = (New-Item -ItemType Directory -Path "$root/$Scenario").FullName
    $driver = "$PSScriptRoot/$Scenario.uis"
    if ($InputScript) {
        $driver = "$run/driver.uis"
        Set-Content -LiteralPath $driver -Value $InputScript -Encoding utf8
    }
    if (!$ProfileDir) { $ProfileDir = $run }
    $envs = @{
        HOME=$ProfileDir; USERPROFILE=$ProfileDir; ZAN_UI_OUT=$run; ZAN_UI_SCRIPT=$driver
        ZAN_UI_DUMP=$null; ZANCAD_OPEN=$Drawing; ZANCAD_RENDER_BACKEND='cpu'; ZANCAD_EXEC=$Commands
        ZANCAD_AI_URL=$Url; ZANCAD_AI_MODEL='local-test'; ZANCAD_AI_KEY=$null; LANG='zh_CN.UTF-8'; ZANCAD_LANG='zh'
    }
    $process = Start-Process -FilePath $binary -WorkingDirectory $run -WindowStyle Hidden -PassThru `
        -Environment $envs -RedirectStandardError "$run/stderr.log" -RedirectStandardOutput "$run/stdout.log"
    if (!$process.WaitForExit(30000)) { $process.Kill(); throw "Timeout running $Scenario" }
    $log = Get-Content -LiteralPath "$run/results.log" -Raw
    if ($process.ExitCode -ne 0 -or $log -notmatch 'DONE pass=\d+ fail=0 command_errors=0') { throw "Failed UI scenario $Scenario" }
}
Start-CadScenario Workbench 'C;0,0;5'
$initial = Get-FrameNode initial cadview
$props = Get-FrameNode properties cadview
$focus = Get-FrameNode focused cadview
$restored = Get-FrameNode restored cadview
if ($initial.w -le $props.w -or $focus.h -le $initial.h -or $props.w -ne $restored.w -or $props.h -ne $restored.h) { throw 'Focus/restore failed' }
if ((Get-FrameNode inspected AssistResult).text -notmatch '10 × 10') { throw 'Measurement failed' }
if ((Get-FrameNode preview AssistResult).text -notmatch '4 × Ø14') { throw 'Missing plate preview' }
Assert-Objects preview 1
Assert-Objects cancelled 1
Assert-Objects applied 6
Assert-Objects undone 1
Assert-Objects redone 6
Assert-Objects saved 6
$copies = @(Get-ChildItem -LiteralPath "$run/.zancad/recovery" -Filter 'autosave-*.zcad')
if ($copies.Count -ne 1 -or (Get-Content -LiteralPath $copies[0].FullName -Raw | ConvertFrom-Json).entities.Count -ne 6) { throw 'Failed manual recovery snapshot' }
Write-Output "PASS workbench, $($initial.w)x$($initial.h), focus $($focus.w)x$($focus.h), plan cancel/apply/undo/redo and recovery"
Start-CadScenario Review 'L;0,0;10,0;esc;L;10.2,0;20,0;esc'
if ((Get-FrameNode gap AssistResult).text -notmatch '0\.2' -or (Get-FrameNode inspected AssistResult).text -notmatch ' 0$') { throw 'Gap detection or recheck failed' }
Assert-Objects preview 2
Assert-Objects applied 3
Assert-Objects undone 2
Write-Output 'PASS gap locate, preview, bridge, recheck and undo'
# The retained tree keeps the previous bounds on display:none. Layout clears prefW.
function Assert-StalePlan {
    if ((Get-FrameNode stale PlanApply).prefW -ne 0 -or (Get-FrameNode stale AssistResult).text -notmatch '已修改') { throw 'Stale plan is still applicable' }
}
Start-CadScenario Rounded 'C;0,0;5'
Assert-StalePlan
Assert-Objects stale 1
Assert-Objects rejected 1
Assert-Objects revised 1
Assert-Objects applied 6
Assert-Objects undone 1
if ((Get-FrameNode first AssistResult).text -notmatch 'R12' -or (Get-FrameNode rejected AssistResult).text -notmatch '越界' -or (Get-FrameNode revised AssistResult).text -notmatch 'R8.*孔边净距 10.*孔间净距 60') { throw 'Failed boundary or clearance check' }
Write-Output 'PASS revised rounded plate, edge rejection, clearances, apply and undo'
Start-CadScenario ReviewEdit 'L;0,0;10,0;esc;L;10.2,0;20,0;esc;L;20.3,0;30,0;esc'
Assert-StalePlan
Assert-Objects checked 3
if ((Get-FrameNode last AssistResult).text -notmatch '2/2' -or (Get-FrameNode first AssistResult).text -notmatch '1/2' -or (Get-FrameNode checked AssistResult).text -notmatch ' 0$') { throw 'Issue navigation or tolerance change failed' }
Write-Output 'PASS issue navigation, bridge invalidation and reinspection'
# Use the measured canvas to select one of two overlapping circles. Deleting
# after Tab must remove the lower circle, leaving the later entity in the file.
$cx = [int]($initial.x + $initial.w / 2)
$cy = [int]($initial.y + $initial.h / 2)
$edge = [int]($cx + [Math]::Min($initial.w,$initial.h) / 2.3)
Start-CadScenario Overlap 'C;0,0;5;C;0,0;5' -InputScript @"
redraw full
click $cx $cy
wait 100
keydown 27 0
keyup 27 0
wait 150
move $edge $cy
wait 100
keydown 9 0
keyup 9 0
wait 100
click $edge $cy
wait 200
dump tree selected.json
keydown 46 0
keyup 46 0
wait 150
dump tree erased.json
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
Assert-Objects erased 1
$circle = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities[0]
if ($circle.id -ne 2) { throw 'Tab failed to cycle the overlapping hit' }
Write-Output 'PASS overlap cycle and confirmed object ID'
$selected = Get-FrameNode selected cadview
if ($selected.x -ne $initial.x -or $selected.y -ne $initial.y -or $selected.w -ne $initial.w -or $selected.h -ne $initial.h) { throw 'Selection moved the canvas' }
if ((Get-FrameNode selected CmdInput).w -lt 100 -or (Get-FrameNode selected CmdChip0).prefW -le 0) { throw 'Command input or selection tools missing' }
Write-Output "PASS selection keeps canvas at $($selected.w)x$($selected.h)"
$gy = [int]($selected.y + $selected.h / 2)
$tx = $cx + 100
$ty = $gy + 78
Start-CadScenario Grip 'C;0,0;5;C;0,0;2' -InputScript @"
redraw full
clickid UndoButton
wait 200
click $edge $cy
wait 200
move $cx $gy
wait 100
ev 2 $cx $gy 0 0 0
move $tx $ty
wait 200
keydown 27 0
keyup 27 0
ev 3 $tx $ty 0 0 0
wait 200
dump tree cancelled.json
clickid RedoButton
wait 200
dump tree redone.json
move $cx $gy
wait 100
ev 2 $cx $gy 0 0 0
move $tx $ty
wait 200
ev 3 $tx $ty 0 0 0
wait 250
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
Assert-Objects cancelled 1
Assert-Objects redone 2
$circles = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($circles.Count -ne 2 -or $circles[0].c[0] -le 0 -or $circles[0].c[1] -ge 0 -or $circles[1].c[0] -ne 0) { throw 'Grip release failed' }
Write-Output 'PASS grip drag, Esc, preserved redo, second drag and commit'
# Use a plate exported by the app. Exercise DXF reimport, changing the entire
# existing group and preserving the creation prompt across edit cancellation.
$plateFile = (Resolve-Path "$PSScriptRoot/fixtures/rounded-plate.dxf").Path
Start-CadScenario SelectionEdit 'selectall' -Drawing $plateFile
foreach ($frame in 'measured','rejected','preview','cancelled','revised','applied','undone','redone') { Assert-Objects $frame 5 }
if ((Get-FrameNode measured AssistResult).text -notmatch '选区改参.*R12' -or (Get-FrameNode rejected AssistResult).text -notmatch '越界') { throw 'Plate recognition or clearance check failed' }
if ((Get-FrameNode preview AssistResult).text -notmatch '14 → 18' -or (Get-FrameNode cancelled AssistPrompt).text -ne 'rect 10 20') { throw 'Resize preview or creation prompt restore failed' }
if ((Get-FrameNode revised AssistResult).text -notmatch '300 → 340' -or (Get-FrameNode revised PlanApply).text -ne '应用修改') { throw 'Resize change summary missing' }
$edited = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($edited.Count -ne 5 -or $edited[0].pts[0][0] -ne 15 -or $edited[0].pts[2][0] -ne 340 -or $edited[4].c[0] -ne 310 -or $edited[4].r -ne 8) { throw 'Resized plate did not survive redo and recovery' }
Write-Output 'PASS DXF selection, rejected change, cancel, preview, apply in place, undo, redo and recovery'
Start-CadScenario PlateLink 'selectall' -Drawing $plateFile
foreach ($frame in 'unlinked','linked','rejected','preview','applied') { Assert-Objects $frame 5 }
if ((Get-FrameNode unlinked PlateBinding).text -ne '建立联动' -or (Get-FrameNode linked PlateBinding).text -ne '解除联动') { throw 'Plate link action did not switch' }
if ((Get-FrameNode rejected AssistResult).text -notmatch '循环引用' -or (Get-FrameNode rejected PlanApply).prefW -gt 0) { throw 'Cyclic formula was not rejected' }
if ((Get-FrameNode preview AssistResult).text -notmatch '25 → 28' -or (Get-FrameNode preview PlateBinding).prefW -gt 0) { throw 'Missing derived margin or unexpected link action' }
$linkedFile = (Get-ChildItem -Path "$run/.zancad/recovery/auto*.zcad")[0].FullName
$linked = Get-Content -LiteralPath $linkedFile -Raw | ConvertFrom-Json
if ($linked.plateLinks.Count -ne 1 -or $linked.plateLinks[0].rules.h -ne 'w*0.6' -or $linked.plateLinks[0].rules.margin -ne 'diameter*2' -or $linked.entities[4].c[0] -ne 272) { throw 'Link not saved in recovery' }
Write-Output 'PASS explicit plate link, cycle refusal, dependencies, undo redo and recovery'
Start-CadScenario PlateReopen 'sellast' -Drawing $linkedFile
foreach ($frame in 'measured','preview','applied','unlinked','single','restored') { Assert-Objects $frame 5 }
if ((Get-FrameNode measured AssistResult).text -notmatch '联动安装板.*h=w\*0.6' -or (Get-FrameNode preview AssistResult).text -notmatch '180 → 240' -or (Get-FrameNode preview AssistResult).text -notmatch '28 → 36') { throw 'Member-only reopen or formula preview failed' }
$delta = Get-FrameNode preview AssistResult
if ($delta.text -notmatch '孔边净距 27.*孔间净距 150.*图层 0' -or ($delta.w -ge 1600 -and $delta.prefW -gt $delta.w)) { throw 'Plate change summary or clearance display failed' }
if ((Get-FrameNode single AssistResult).text -notmatch 'R9' -or (Get-FrameNode single PlateBinding).prefW -gt 0 -or (Get-FrameNode restored AssistResult).text -notmatch '联动安装板') { throw 'Unlink, single-member selection or undo failed' }
$resumed = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
if ($resumed.plateLinks.Count -ne 1 -or $resumed.entities[4].c[0] -ne 364 -or $resumed.entities[4].c[1] -ne 204 -or $resumed.entities[4].r -ne 9) { throw 'Reopened plate geometry or link lost' }
Write-Output 'PASS reopen, pick one hole, two driven dimensions, apply, unlink and undo'
# Nominal label locations for the linked 300 x 180 fixture at Zoom Extents.
# Both text centers are 14.4 + 1.875 units outside the bounding corner.
$dimensionFile = (Copy-Item -LiteralPath $linkedFile -Destination "$root/plate-with-dimensions.zcad" -PassThru).FullName
Start-CadScenario PlateDimensions 'sellast' -Drawing $dimensionFile
foreach ($frame in 'ready','proposed','cancelled','undo') { Assert-Objects $frame 5 }
foreach ($frame in 'annotated','redo','duplicate') { Assert-Objects $frame 8 }
if ((Get-FrameNode proposed AssistResult).text -notmatch '添加标注 × 3' -or (Get-FrameNode duplicate AssistResult).text -notmatch '无需重复添加') { throw 'Preview or deduplication failed' }
$annotated = Get-Content -LiteralPath $dimensionFile -Raw | ConvertFrom-Json
if ($annotated.entities.Count -ne 8 -or $annotated.entities[5].r1 -ne 1 -or $annotated.entities[6].r2 -ne 1 -or $annotated.entities[7].r1 -ne 2) { throw 'Saved dimension anchors missing' }
Write-Output 'PASS add three dimensions, cancel, apply, undo, redo, deduplication and save'
$scale = [math]::Min($initial.w/321.025,$initial.h/201.025)/1.15
$wx = [int]($cx + 10.5125*$scale)
$wy = [int]($cy + 95.7625*$scale)
$driveFile = (Copy-Item -LiteralPath $dimensionFile -Destination "$root/driven.zcad" -PassThru).FullName
Start-CadScenario DriveWidth '' -Drawing $driveFile -InputScript @"
redraw full
wait 4000
redraw full
dump tree initial.json
move $wx $wy
wait 120
click $wx $wy
# Consecutive driver events keep both clicks inside the desktop double-click interval.
click $wx $wy
wait 300
dump tree measured.json
type 400
char 13
wait 220
dump tree preview.json
clickid PlanApply
wait 200
dump tree applied.json
clickid UndoButton
wait 180
dump tree undone.json
clickid RedoButton
wait 200
dump tree redone.json
clickid AssistClose
wait 180
clickid SaveButton
wait 900
quit
"@
foreach ($frame in 'measured','preview','applied','undone','redone') { Assert-Objects $frame 8 }
if ((Get-FrameNode measured AssistResult).text -notmatch '宽度 300' -or (Get-FrameNode measured ModelPlan).prefW -gt 0 -or (Get-FrameNode preview AssistResult).text -notmatch '300 → 400.*180 → 240') { throw 'Double click or associative width preview failed' }
$updated = Get-Content -LiteralPath $driveFile -Raw | ConvertFrom-Json
if ($updated.entities[5].b[0] -ne 400 -or $updated.entities[6].b[1] -ne 240 -or $updated.entities[4].c[0] -ne 372 -or $updated.entities[4].c[1] -ne 212 -or $updated.plateLinks[0].rules.h -ne 'w*0.6') { throw 'Saved geometry and dimension mismatch' }
Write-Output 'PASS double click on width label, type, preview height, apply, undo, redo and normal save'
Start-CadScenario DriveDiameter 'sellast' -Drawing $driveFile -InputScript @"
redraw full
wait 4000
redraw full
clickid AssistButton
wait 180
clickid EditSelection
wait 200
dump tree selected.json
clickid AssistPrompt
type 60
char 13
wait 200
dump tree blocked.json
clickid AssistPrompt
keydown 65 1
keyup 65 1
type 18
char 13
wait 220
dump tree preview.json
clickid PlanApply
wait 180
clickid AssistClose
wait 180
clickid SaveButton
wait 900
quit
"@
if ((Get-FrameNode selected AssistResult).text -notmatch '直径 14' -or (Get-FrameNode blocked PlanApply).prefW -gt 0 -or (Get-FrameNode preview AssistResult).text -notmatch '14 → 18.*28 → 36') { throw 'Reopened diameter preview or geometry check failed' }
$updated = Get-Content -LiteralPath $driveFile -Raw | ConvertFrom-Json
if ($updated.entities[7].r -ne 9 -or $updated.entities[7].c[0] -ne 36 -or $updated.entities[4].c[0] -ne 364 -or $updated.entities[4].c[1] -ne 204) { throw 'Saved radial dimension or margin mismatch' }
Write-Output 'PASS reopened diameter, rejected overlap, updated all holes and associative label'
$gridFile = (Copy-Item -LiteralPath $linkedFile -Destination "$root/grid.zcad" -PassThru).FullName
Start-CadScenario PlateGrid 'sellast' -Drawing $gridFile
foreach ($frame in 'fields','live','invalid','preview','discarded','undo') { Assert-Objects $frame 5 }
foreach ($frame in 'applied','redo') { Assert-Objects $frame 16 }
if ((Get-FrameNode fields Param_h).text -ne 'w*0.6' -or (Get-FrameNode fields Param_margin).text -ne 'diameter*2') { throw 'Grid formula inputs missing' }
if ((Get-FrameNode live AssistResult).text -notmatch '6 × Ø14' -or (Get-FrameNode invalid PlanApply).prefW -gt 0 -or (Get-FrameNode invalid AssistResult).text -notmatch '2 到 16') { throw 'Stale grid preview after invalid count' }
if ((Get-FrameNode preview AssistResult).text -notmatch '15 × Ø14.*61 / 62.*孔间净距 47' -or (Get-FrameNode discarded PlanApply).prefW -gt 0) { throw 'Pitch, minimum web or discard failed' }
$grid = Get-Content -LiteralPath $gridFile -Raw | ConvertFrom-Json
if ($grid.entities.Count -ne 16 -or $grid.plateLinks[0].rows -ne 3 -or $grid.plateLinks[0].columns -ne 5 -or $grid.entities[10].c[0] -ne 150) { throw 'Saved array incorrect' }
Write-Output 'PASS live fields, invalid count, discard, pitch, 15 holes, undo redo and save'
$gridResize = (Copy-Item -LiteralPath $gridFile -Destination "$root/grid-resized.zcad" -PassThru).FullName
Start-CadScenario GridReopen 'sellast' -Drawing $gridResize
foreach ($frame in 'reopened','cycle','resized','applied') { Assert-Objects $frame 16 }
if ((Get-FrameNode reopened Param_rows).text -ne '3' -or (Get-FrameNode reopened Param_columns).text -ne '5' -or (Get-FrameNode cycle PlanApply).prefW -gt 0 -or (Get-FrameNode cycle AssistResult).text -notmatch '循环引用') { throw 'Grid fields or cycle protection incorrect' }
if ((Get-FrameNode resized AssistResult).text -notmatch '400 × 240.*15 × Ø18.*36.*82 / 84.*孔间净距 64') { throw 'Derived dimensions or pitch incorrect' }
$grid = Get-Content -LiteralPath $gridResize -Raw | ConvertFrom-Json
if ($grid.entities[10].c[0] -ne 200 -or $grid.entities[10].c[1] -ne 120 -or $grid.entities[10].r -ne 9 -or $grid.plateLinks[0].rules.h -ne 'w*0.6') { throw 'Resized array lost formula or center' }
Write-Output 'PASS reopen interior member, formula cycle, width and diameter changes and saved grid'
$gridCancel = (Copy-Item -LiteralPath $gridFile -Destination "$root/grid-labels.zcad" -PassThru).FullName
Start-CadScenario GridCancel 'sellast' -Drawing $gridCancel
foreach ($frame in 'initial','shrink','cancel') { Assert-Objects $frame 16 }
if ((Get-FrameNode shrink AssistResult).text -notmatch '将移除孔数 11' -or (Get-FrameNode cancel PlanApply).prefW -gt 0 -or (Get-FrameNode cancel PlateParameters).prefW -gt 0) { throw 'Grid shrink warning or Esc failed' }
Assert-Objects labels 19
$withLabels = Get-Content -LiteralPath $gridCancel -Raw | ConvertFrom-Json
if ($withLabels.entities.Count -ne 19 -or $withLabels.entities[18].r1 -ne 2 -or $withLabels.plateLinks[0].ids.Count -ne 16) { throw 'Annotation references lost after grid cancel' }
Write-Output 'PASS shrink warning, Esc from input, preserved selection and three grid annotations'
$slots = (Copy-Item -LiteralPath $gridFile -Destination "$root/slots.zcad" -PassThru).FullName
Start-CadScenario SlotPlate 'sellast' -Drawing $slots
foreach ($frame in 'circles','horizontal','vertical','unchanged','invalid','preview','applied','undo','redo') { Assert-Objects $frame 16 }
if ((Get-FrameNode circles ParamLabel_length).prefW -ne 0 -or (Get-FrameNode horizontal AssistResult).text -notmatch '横向长圆孔 28 × 14.*孔间净距 33' -or (Get-FrameNode vertical AssistResult).text -notmatch '竖向长圆孔 28 × 14.*孔间净距 34') { throw 'Slot type or pitch wrong' }
if ((Get-FrameNode unchanged PlanApply).prefW -gt 0 -or (Get-FrameNode invalid PlanApply).prefW -gt 0 -or (Get-FrameNode invalid AssistResult).text -notmatch '外框') { throw 'Stale conversion after invalid length' }
if ((Get-FrameNode preview AssistResult).text -notmatch '将移除孔数 15.*横向长圆孔 35 × 14.*孔边净距 10.5.*孔间净距 26') { throw 'Replacement warning or slot clearance wrong' }
$slotPlate = Get-Content -LiteralPath $slots -Raw | ConvertFrom-Json
if ($slotPlate.plateLinks[0].slotAxis -ne 1 -or $slotPlate.plateLinks[0].rules.length -ne 'diameter*2.5' -or $slotPlate.entities[1].id -ne 17 -or $slotPlate.entities[1].bulges[1] -ne 1) { throw 'Slot shape or rules lost' }
Write-Output 'PASS horizontal and vertical preview, unchanged and edge blocks, conversion, undo redo and save'
$slotLabels = (Copy-Item -LiteralPath $slots -Destination "$root/slots-labels.zcad" -PassThru).FullName
Start-CadScenario SlotReopen 'sellast' -Drawing $slotLabels
if ((Get-FrameNode reopened Param_length).text -ne 'diameter*2.5' -or (Get-FrameNode preview AssistResult).text -notmatch '400 × 240.*45 × 18.*孔间净距 37' -or (Get-FrameNode labels AssistResult).text -notmatch '槽宽 18') { throw 'Reopened slot rules or width annotation wrong' }
Assert-Objects applied 19
Write-Output 'PASS reopen slots, recalculate width, height, margin and length, add width annotation'
$driveSlots = (Copy-Item -LiteralPath $slotLabels -Destination "$root/slots-width.zcad" -PassThru).FullName
Start-CadScenario SlotWidth 'sellast' -Drawing $driveSlots
if ((Get-FrameNode label AssistResult).text -notmatch '槽宽 18' -or (Get-FrameNode preview AssistResult).text -notmatch '18 → 16.*45 → 40') { throw 'Width label preview failed' }
$drivenSlots = Get-Content -LiteralPath $driveSlots -Raw | ConvertFrom-Json
if ($drivenSlots.entities[18].r1 -ne 17 -or $drivenSlots.entities[1].id -ne 17 -or $drivenSlots.entities[1].pts[0][0] -ne 20 -or $drivenSlots.entities[1].pts[0][1] -ne 24) { throw 'Slot label or coordinates not updated' }
Write-Output 'PASS associative slot width drives all 15 slots without changing IDs'
Start-CadScenario PlateWeb 'sellast' -Drawing $slots
foreach ($frame in 'worst','pair','back','invalid','equal','advisory','local','reset') { Assert-Objects $frame 16 }
if ((Get-FrameNode worst AssistResult).text -notmatch '1/24.*孔边净距 10\.5 < 27.*还差 16\.5.*#17 / #1$' -or (Get-FrameNode pair AssistResult).text -notmatch '2/24.*孔间净距 26 < 27.*#17 / #21$' -or (Get-FrameNode back AssistResult).text -ne (Get-FrameNode worst AssistResult).text) { throw 'Clearance witnesses or navigation incorrect' }
if ((Get-FrameNode pair IssueBridge).prefW -gt 0 -or (Get-FrameNode pair PlanApply).prefW -gt 0 -or (Get-FrameNode invalid IssueNext).prefW -gt 0 -or (Get-FrameNode invalid AssistResult).text -notmatch '0\.000001' -or (Get-FrameNode equal AssistResult).text -notmatch ' 0 .*孔边净距 10\.5.*孔间净距 26') { throw 'Unsafe review action or stale threshold' }
if ((Get-FrameNode advisory AssistResult).text -notmatch '最小净距 10\.5 < 27' -or (Get-FrameNode advisory IssueNext).prefW -gt 0 -or (Get-FrameNode local AssistResult).text -notmatch '最小净距 12 < 27' -or (Get-FrameNode reset WebLimit).text) { throw 'Parameter or prompt preview limit incorrect' }
Write-Output 'PASS minimum web, edge and neighbour witnesses, clear stale results, local warnings and cancel'
$layoutFile = "$root/layout.zcad"
$layoutDoc = Get-Content -LiteralPath $linkedFile -Raw | ConvertFrom-Json
$blocker = @{t='line';id=6;layer='0';color=1;a=@(150,-9);b=@(150,-18)}
$layoutDoc.entities = @($blocker) + @($layoutDoc.entities)
$layoutDoc.nextId = 7
$layoutDoc | ConvertTo-Json -Depth 30 -Compress | Set-Content -LiteralPath $layoutFile
Start-CadScenario DimensionLayout 'sellast' -Drawing $layoutFile
Assert-Objects moved 6
Assert-Objects applied 9
Assert-Objects undo 6
Assert-Objects redo 9
$layoutDoc = Get-Content -LiteralPath $layoutFile -Raw | ConvertFrom-Json
$span = $layoutDoc.entities[6]
if ((Get-FrameNode moved AssistResult).text -notmatch '已避让 1' -or $span.r1 -ne 1 -or $span.r2 -ne 1 -or [Math]::Abs($span.loc[1]+20.65) -gt 0.00001) { throw 'Dimension obstacle or anchors incorrect' }
Write-Output 'PASS annotation obstacle, preview count, preserved anchors, apply undo redo and save'
# Drive the viewport directly after starting a command. Use the actual canvas
# coordinates and verify saved geometry as well as the transient status fields.
Start-CadScenario DynamicLine '' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type L
char 13
wait 160
move $cx $cy
wait 150
type 10,20
wait 200
dump tree start.json
keydown 13 0
keyup 13 0
wait 120
type 2*(10+5)<90
wait 180
dump tree polar.json
keydown 13 0
keyup 13 0
wait 120
type @40/2,-15
wait 180
dump tree delta.json
char 32
wait 160
type #50,35
wait 150
dump tree absolute.json
click $tx $ty
wait 180
dump tree lines.json
keydown 27 0
keyup 27 0
wait 120
clickid UndoButton
wait 180
dump tree undo.json
clickid RedoButton
wait 180
dump tree redo.json
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
foreach ($pair in @(@('start','10, 20'),@('polar','10, 50'),@('delta','30, 35'),@('absolute','50, 35'))) {
    if ((Get-FrameNode $pair[0] CoordLabel).text -ne $pair[1]) { throw "Dynamic coordinates differ in $($pair[0])" }
}
Assert-Objects lines 3
Assert-Objects undo 2
Assert-Objects redo 3
$lines = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($lines.Count -ne 3 -or $lines[0].a[0] -ne 10 -or $lines[0].a[1] -ne 20 -or [Math]::Abs($lines[0].b[0]-10) -gt 1e-8 -or $lines[0].b[1] -ne 50 -or $lines[1].b[0] -ne 30 -or $lines[1].b[1] -ne 35 -or $lines[2].b[0] -ne 50 -or $lines[2].b[1] -ne 35) { throw 'Dynamic line geometry mismatch' }
Write-Output 'PASS dynamic UCS readout, arithmetic, polar, relative and absolute, Enter Space click and undo redo'
Start-CadScenario DynamicRepair '' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type L
char 13
wait 150
move $cx $cy
wait 150
type 0,0
keydown 13 0
keyup 13 0
wait 180
type 10/0
keydown 13 0
keyup 13 0
wait 200
dump tree refused.json
click $tx $ty
wait 200
dump tree click.json
keydown 65 1
keyup 65 1
type 8*5
keydown 9 0
keyup 9 0
type 90
keydown 119 0
keyup 119 0
wait 180
dump tree corrected.json
keydown 13 0
keyup 13 0
wait 160
type 5+
keydown 27 0
keyup 27 0
wait 150
type @20,10
keydown 8 0
keyup 8 0
wait 150
dump tree edited.json
keydown 13 0
keyup 13 0
wait 150
dump tree committed.json
keydown 27 0
keyup 27 0
wait 120
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
foreach ($frame in 'refused','click') {
    Assert-Objects $frame 0
    if ((Get-FrameNode $frame CoordLabel).text -ne '输入无效') { throw 'Invalid expression not shown' }
}
Assert-Objects committed 2
if ((Get-FrameNode corrected CoordLabel).text -ne '0, 40' -or (Get-FrameNode edited CoordLabel).text -ne '20, 41') { throw 'Dynamic correction or mode change lost input' }
$fixed = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($fixed.Count -ne 2 -or $fixed[0].id -ne 1 -or $fixed[0].b[1] -ne 40 -or [Math]::Abs($fixed[1].b[0]-20) -gt 1e-8 -or $fixed[1].b[1] -ne 41) { throw 'Repair changed history or wrong coordinates' }
Write-Output 'PASS invalid click and Enter blocked, Ctrl+A, Tab, F8, Escape and Backspace keep drawing precise'
Start-CadScenario DynamicGrip 'C;0,0;5;C;0,0;2' -InputScript @"
redraw full
wait 4000
redraw full
clickid UndoButton
wait 200
click $edge $cy
wait 180
move $cx $cy
wait 150
ev 2 $cx $cy 0 0 0
move $tx $ty
wait 160
type 4/0
wait 160
dump tree invalid.json
ev 3 $tx $ty 0 0 0
wait 180
clickid RedoButton
wait 200
dump tree redone.json
move $cx $cy
wait 150
ev 2 $cx $cy 0 0 0
move $tx $ty
wait 150
type @2+1,-2
wait 160
dump tree preview.json
ev 3 $tx $ty 0 0 0
wait 200
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
Assert-Objects redone 2
if ((Get-FrameNode invalid CoordLabel).text -ne '输入无效' -or (Get-FrameNode preview CoordLabel).text -ne '3, -2') { throw 'Grip field feedback wrong' }
$grips = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($grips.Count -ne 2 -or $grips[0].c[0] -ne 3 -or $grips[0].c[1] -ne -2 -or $grips[1].c[0] -ne 0) { throw 'Invalid grip release damaged redo or final position wrong' }
Write-Output 'PASS invalid grip release preserves redo, relative grip arithmetic commits exact center'
$snapX = [int]($cx - $initial.h/230)
$snapY = [int]($cy + $initial.h/2.3)
Start-CadScenario ReverseSnap 'L;0,0;0,100;esc;L;0.5,0;0.5,100;esc;L;1,0;1,100;esc' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type L
char 13
wait 200
move $snapX $snapY
wait 180
dump tree nearest.json
keydown 9 2
keyup 9 2
wait 180
dump tree reverse.json
keydown 9 0
keyup 9 0
wait 180
dump tree forward.json
keydown 9 2
keyup 9 2
wait 150
move $cx $snapY
wait 180
dump tree jitter.json
click $cx $snapY
wait 180
type @3,4
keydown 13 0
keyup 13 0
wait 180
keydown 27 0
keyup 27 0
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
if ((Get-FrameNode nearest CoordLabel).text -ne '0, 0' -or (Get-FrameNode reverse CoordLabel).text -ne '1, 0' -or (Get-FrameNode forward CoordLabel).text -ne '0, 0' -or (Get-FrameNode jitter CoordLabel).text -ne '1, 0') { throw 'Reverse cycle or pointer stability incorrect' }
$snapped = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($snapped.Count -ne 4 -or $snapped[3].a[0] -ne 1 -or $snapped[3].b[0] -ne 4 -or $snapped[3].b[1] -ne 4) { throw 'Chosen snap did not survive click' }
Write-Output 'PASS Shift+Tab, Tab, pointer jitter and committed coordinates in a three-endpoint cluster'
$refLeft = [int]($cx - $initial.h/2.3)
$refRight = [int]($cx + $initial.h/2.3)
$refTop = [int]($cy - $initial.h/2.3)
$refBottom = [int]($cy + $initial.h/2.3)
$testX = $refLeft + 5
$testY = $refTop + 4
Start-CadScenario TrackCross 'L;-50,-50;50,50;esc' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type L
char 13
wait 180
move $refLeft $refBottom
wait 150
keydown 122 0
keyup 122 0
move $refRight $refTop
wait 120
keydown 122 0
keyup 122 0
move $testX $testY
wait 180
dump tree cross.json
keydown 122 2
keyup 122 2
wait 180
dump tree clear.json
keydown 122 0
keyup 122 0
wait 160
dump tree blank.json
move $refLeft $refBottom
wait 150
keydown 122 0
keyup 122 0
move $refRight $refTop
wait 150
keydown 122 0
keyup 122 0
move $testX $testY
wait 180
click $testX $testY
wait 160
type @10,-20
wait 180
dump tree next.json
keydown 13 0
keyup 13 0
wait 150
keydown 27 0
keyup 27 0
wait 160
dump tree lines.json
clickid UndoButton
wait 180
dump tree undo.json
clickid RedoButton
wait 180
dump tree redo.json
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
Assert-Objects cross 1
Assert-Objects lines 2
Assert-Objects undo 1
Assert-Objects redo 2
$released = (Get-FrameNode clear CoordLabel).text
if ((Get-FrameNode cross CoordLabel).text -ne '-50, 50' -or !$released -or $released -eq '-50, 50' -or (Get-FrameNode blank CoordLabel).text -ne $released -or (Get-FrameNode next CoordLabel).text -ne '-40, 30') { throw 'Reference projection, clear, or point scope failed' }
$tracked = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($tracked.Count -ne 2 -or ($tracked[1].a -join ',') -ne '-50,50' -or ($tracked[1].b -join ',') -ne '-40,30') { throw 'Reference intersection not committed exactly' }
Write-Output 'PASS two references, Shift+F11 release, projected click, one-point scope, undo and redo'
Start-CadScenario TrackOffset 'L;-50,-50;50,50;esc' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type L
char 13
wait 180
move $refRight $refTop
wait 150
keydown 122 0
keyup 122 0
type @-10/0,5
wait 160
dump tree invalid.json
keydown 13 0
keyup 13 0
keydown 27 0
keyup 27 0
type @-20/2,5
wait 180
dump tree start.json
keydown 13 0
keyup 13 0
wait 160
move $refLeft $refBottom
wait 150
keydown 122 0
keyup 122 0
keydown 118 0
keyup 118 0
type @20<90
wait 180
dump tree polar.json
char 32
wait 180
move $refRight $refTop
wait 150
keydown 122 0
keyup 122 0
keydown 27 0
keyup 27 0
type @5,10
wait 160
dump tree resume.json
keydown 13 0
keyup 13 0
wait 180
move $refLeft $refBottom
wait 150
keydown 122 0
keyup 122 0
type #15,25
wait 160
dump tree absolute.json
keydown 13 0
keyup 13 0
wait 150
keydown 27 0
keyup 27 0
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
foreach ($pair in @(@('invalid','输入无效'),@('start','40, 55'),@('polar','-50, -30'),@('resume','-45, -20'),@('absolute','15, 25'))) {
    if ((Get-FrameNode $pair[0] CoordLabel).text -ne $pair[1]) { throw "Reference offset differs in $($pair[0])" }
}
Assert-Objects start 1
$segments = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($segments.Count -ne 4 -or ($segments[1].a -join ',') -ne '40,55' -or ($segments[1].b -join ',') -ne '-50,-30' -or ($segments[2].a -join ',') -ne '-50,-30' -or ($segments[2].b -join ',') -ne '-45,-20' -or ($segments[3].b -join ',') -ne '15,25') { throw 'Temporary base altered line origin or leaked into next segment' }
Write-Output 'PASS reference offsets before first point and mid-line, invalid input, Esc, F7, polar and absolute'
$chainPath = (Copy-Item -LiteralPath $gridFile -Destination "$root/pitch-chain.zcad" -PassThru).FullName
$basePath = (Copy-Item -LiteralPath $slots -Destination "$root/pitch-baseline.zcad" -PassThru).FullName
foreach ($kind in 'Chain','Baseline') {
    $chain = $kind -eq 'Chain'
    $drawingPath = if ($chain) { $chainPath } else { $basePath }
    $action = "Pitch$kind"
    Start-CadScenario $action 'sellast' -Drawing $drawingPath -InputScript @"
redraw full
wait 4000
redraw full
clickid AssistButton
wait 200
clickid EditSelection
wait 200
dump tree ready.json
clickid $action
wait 240
dump tree proposed.json
clickid PlanCancel
wait 180
dump tree cancelled.json
clickid EditSelection
wait 180
clickid $action
wait 200
clickid PlanApply
wait 240
dump tree annotated.json
clickid UndoButton
wait 200
dump tree undo.json
clickid RedoButton
wait 200
dump tree redo.json
clickid EditSelection
wait 200
clickid $action
wait 240
dump tree duplicate.json
clickid AssistClose
wait 180
clickid SaveButton
wait 900
quit
"@
    foreach ($frame in 'ready','proposed','cancelled','undo') { Assert-Objects $frame 16 }
    foreach ($frame in 'annotated','redo','duplicate') { Assert-Objects $frame 22 }
    if ((Get-FrameNode proposed AssistResult).text -notmatch 'X × 4.*Y × 2' -or (Get-FrameNode duplicate AssistResult).text -notmatch '无需重复添加' -or (Get-FrameNode duplicate PlanApply).prefW -gt 0) { throw "Preview or duplicate error for $action" }
    $data = Get-Content -LiteralPath $drawingPath -Raw | ConvertFrom-Json
    $ids = $data.plateLinks[0].ids
    $param = if ($chain) { 0 } else { -2 }
    $end = @(5,6,7,2,8,3)
    for ($i=0; $i -lt 6; $i++) {
        $start = if ($chain -and $i -notin 0,4) { $end[$i-1] } else { 1 }
        $dim = $data.entities[16+$i]
        if ($dim.t -ne 'dimension' -or $dim.r1 -ne $ids[$start] -or $dim.r2 -ne $ids[$end[$i]] -or $dim.rp1 -ne $param -or $dim.rp2 -ne $param) { throw "Bad $action references for segment $i" }
    }
    Write-Output "PASS $action on linked grid, preview cancel apply undo redo deduplication and all center anchors"
}
Start-CadScenario ReviewCopies 'L;0,0;20,0;esc;L;20,0;0,0;esc;C;70,20;5;C;70,20;5;PL;100,100;140,135;120,150' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
char 13
wait 180
clickid AssistButton
wait 180
clickid InspectButton
wait 200
dump tree inspect.json
clickid IssueListToggle
wait 180
dump tree findings.json
clickid Finding0
wait 180
dump tree line.json
clickid IssueNext
wait 180
dump tree circle.json
clickid IssueNext
wait 180
dump tree open.json
clickid IssuePrev
wait 180
dump tree back.json
quit
"@
foreach ($pair in @(@('line','同层重复直线.*#1 / #2'),@('circle','同层重复圆.*#3 / #4'),@('open','复核开口多段线.*#5'),@('back','同层重复圆'))) {
    $frame = $pair[0]
    Assert-Objects $frame 5
    if ((Get-FrameNode $frame AssistResult).text -notmatch $pair[1] -or (Get-FrameNode $frame IssueBridge).prefW -gt 0 -or (Get-FrameNode $frame PlanApply).prefW -gt 0) { throw "Incorrect review or repair offered for $frame" }
}
if ((Get-FrameNode findings Finding2).text -notmatch '开口多段线.*#5') { throw 'Missing third finding' }
Write-Output 'PASS reversed duplicate lines, duplicate circles and open polyline with read-only issue navigation'
$tiltPath = (Copy-Item -LiteralPath $slots -Destination "$root/angled.zcad" -PassThru).FullName
Start-CadScenario AngledPlate 'sellast' -Drawing $tiltPath
foreach ($frame in 'proposed','loaded') {
    Assert-Objects $frame 16
    if ((Get-FrameNode $frame AssistResult).text -notmatch '斜槽 45° 35 × 14.*孔边净距 13.575379.*孔间净距 34.480846' -or (Get-FrameNode $frame PlanApply).prefW -le 0) { throw "Invalid oblique clearance $frame" }
}
if ((Get-FrameNode remembered AssistResult).text -notmatch '已记住模板' -or (Get-FrameNode invalid PlanApply).prefW -gt 0 -or (Get-FrameNode invalid AssistResult).text -notmatch '360' -or (Get-FrameNode reset Param_angle).text -ne '0' -or (Get-FrameNode reset PlanApply).prefW -gt 0) { throw 'Template lifecycle failed' }
$tilt = Get-Content -LiteralPath $tiltPath -Raw | ConvertFrom-Json
if ($tilt.plateLinks[0].slotAngle -ne 45 -or $tilt.entities.Count -ne 19 -or !$tilt.entities[18].aligned -or $tilt.entities[18].r1 -ne 17 -or $tilt.plateLinks[0].rules.length -ne 'diameter*2.5') { throw 'Angled plate annotation or identity failed' }
Write-Output 'PASS angular template, invalidation, restore, reload, undo, redo and aligned annotation'
$driveTilt = (Copy-Item -LiteralPath $tiltPath -Destination "$root/angled-width.zcad" -PassThru).FullName
Start-CadScenario AngledReopen 'sellast' -Drawing $driveTilt
if ((Get-FrameNode driver AssistResult).text -notmatch '槽宽 14' -or (Get-FrameNode preview AssistResult).text -notmatch '14 → 16.*35 → 40') { throw 'Angled driver preview failed' }
$wideTilt = Get-Content -LiteralPath $driveTilt -Raw | ConvertFrom-Json
if ($wideTilt.plateLinks[0].slotAngle -ne 45 -or $wideTilt.entities[18].r1 -ne 17 -or $wideTilt.entities.Count -ne 19) { throw 'Angled width association failed' }
Write-Output 'PASS reopened angled width dimension drives 15 slots and keeps angle'
Start-CadScenario WebList 'sellast' -Drawing $slots
if ((Get-FrameNode page1 IssuePage).text -ne '1/8' -or (Get-FrameNode page2 IssuePage).text -ne '2/8' -or (Get-FrameNode direct AssistResult).text -notmatch '^5/24' -or (Get-FrameNode previous AssistResult).text -notmatch '^4/24' -or (Get-FrameNode first AssistResult).text -notmatch '^1/24' -or (Get-FrameNode stale IssueListToggle).prefW -gt 0) { throw 'Issue paging, direct selection or stale list failed' }
Assert-Objects direct 16
Write-Output 'PASS clearance list, paging, direct zoom, previous and threshold invalidation'
$libraryHome = (New-Item -ItemType Directory -Path "$root/preset-user").FullName
$libraryFile = "$libraryHome/.zancad/plate-templates.json"
Start-CadScenario LibrarySave 'sellast' -Drawing $slots -ProfileDir $libraryHome
$catalog = Get-Content -LiteralPath $libraryFile -Raw | ConvertFrom-Json
if ($catalog.templates.Count -ne 2 -or $catalog.templates[0].name -ne 'Fixture-A' -or !$catalog.templates[0].favorite -or $catalog.templates[0].fields.angle -ne '45' -or $catalog.templates[0].previous.angle -ne '30' -or $catalog.templates[0].fields.length -ne 'diameter*2.5') { throw 'Saved library or history incorrect' }
if ((Get-FrameNode confirm LibraryNote).text -notmatch '再次点击更新' -or (Get-FrameNode browse LibraryName).text -ne 'Fixture-A') { throw 'Update confirmation or navigation missing' }
Assert-Objects cancelled 16
Write-Output 'PASS named local presets, replacement confirmation, one previous version and favorite ordering'
$libraryPlate = (Copy-Item -LiteralPath $gridFile -Destination "$root/library-plate.zcad" -PassThru).FullName
Start-CadScenario LibraryRestore 'sellast' -Drawing $libraryPlate -ProfileDir $libraryHome
$catalog = Get-Content -LiteralPath $libraryFile -Raw | ConvertFrom-Json
if ($catalog.templates.Count -ne 1 -or (Get-FrameNode opened LibraryName).text -ne 'Fixture-A' -or (Get-FrameNode filtered LibraryName).text -ne 'Fixture-B' -or (Get-FrameNode ask LibraryNote).text -notmatch '再次点击删除') { throw 'Reopen, search or confirmed delete failed' }
if ((Get-FrameNode prior Param_angle).text -ne '30' -or (Get-FrameNode newest Param_angle).text -ne '45' -or (Get-FrameNode prior AssistResult).text -notmatch '斜槽 30°' -or (Get-FrameNode newest AssistResult).text -notmatch '斜槽 45°') { throw 'Preview history differs from stored fields' }
$libraryData = Get-Content -LiteralPath $libraryPlate -Raw | ConvertFrom-Json
if ($libraryData.plateLinks[0].slotAngle -ne 45 -or $libraryData.plateLinks[0].rules.length -ne 'diameter*2.5' -or $libraryData.entities.Count -ne 16) { throw 'Template did not apply across drawings' }
Write-Output 'PASS fresh process, filter, remove, previous preview, load on round holes, apply undo and redo'
Start-CadScenario NudgePlate 'sellast' -Drawing $gridFile
if ((Get-FrameNode one Param_w).text -ne '301' -or (Get-FrameNode ten Param_w).text -ne '311' -or (Get-FrameNode fine Param_w).text -ne '310.9' -or (Get-FrameNode formula Param_h).text -ne 'w*0.6' -or (Get-FrameNode bound Param_rows).text -ne '2' -or (Get-FrameNode reset PlanApply).prefW -gt 0) { throw 'Arrow nudge failed' }
Write-Output 'PASS arrow increments, fine and coarse modifiers, formula protection and row boundary'
$denseFile = (Copy-Item -LiteralPath $gridFile -Destination "$root/dense-pitch.zcad" -PassThru).FullName
Start-CadScenario DensePitch 'sellast' -Drawing $denseFile
Assert-Objects proposed 64
Assert-Objects added 78
Assert-Objects undo 64
Assert-Objects redo 78
if ((Get-FrameNode proposed AssistResult).text -notmatch '已错层 7' -or (Get-FrameNode proposed AssistResult).text -match '复核重叠') { throw 'Short pitch layout did not alternate' }
$denseData = Get-Content -LiteralPath $denseFile -Raw | ConvertFrom-Json
if ($denseData.entities.Count -ne 78 -or [Math]::Abs($denseData.entities[65].loc[1] + 20) -gt 1e-9 -or [Math]::Abs($denseData.entities[73].loc[0] + 20) -gt 1e-9) { throw 'Staggered dimension placement did not persist' }
Write-Output 'PASS short chain layout alternates on both axes, undo, redo and saved positions'
Start-CadScenario ChainLine 'C;30,20;5' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type L
char 13
wait 220
move $cx $cy
wait 180
type 0,0
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 90 1
keyup 90 1
wait 165
dump tree origin.json
type @40,0
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 38 0
keyup 38 0
wait 165
move $tx $ty
wait 160
dump tree straight.json
keydown 37 0
keyup 37 0
wait 165
move $cx $cy
wait 160
dump tree left.json
keydown 39 0
keyup 39 0
wait 165
move $tx $ty
wait 160
dump tree right.json
keydown 27 0
keyup 27 0
wait 165
dump tree cancel.json
keydown 38 0
keyup 38 0
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 37 0
keyup 37 0
wait 165
keydown 13 0
keyup 13 0
wait 165
dump tree three.json
keydown 8 0
keyup 8 0
wait 165
dump tree two.json
keydown 89 1
keyup 89 1
wait 165
keydown 39 0
keyup 39 0
wait 165
move $cx $cy
wait 160
dump tree resumed.json
keydown 90 1
keyup 90 1
wait 165
dump tree dismiss.json
keydown 90 1
keyup 90 1
wait 165
keydown 90 3
keyup 90 3
wait 165
keydown 39 0
keyup 39 0
wait 165
type 25
wait 165
move $tx $ty
wait 160
dump tree custom.json
keydown 13 0
keyup 13 0
wait 165
type @0,5
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 27 0
keyup 27 0
wait 165
dump tree finish.json
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
foreach ($pair in @(@('straight','80, 0'),@('left','40, 40'),@('right','40, -40'),@('resumed','120, 40'),@('custom','105, 40'))) {
    if ((Get-FrameNode $pair[0] CoordLabel).text -ne $pair[1]) { throw "Wrong repeat preview $($pair[0])" }
}
Assert-Objects origin 1
Assert-Objects cancel 2
Assert-Objects three 4
Assert-Objects two 3
Assert-Objects dismiss 4
Assert-Objects finish 6
$pathLines = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($pathLines.Count -ne 6 -or $pathLines[0].t -ne 'circle' -or $pathLines[5].b[0] -ne 105 -or $pathLines[5].b[1] -ne 45) { throw 'Chain line restart failed' }
Write-Output 'PASS 3 preview directions, Esc, origin boundary, backspace, redo, override length and precise resume'
Start-CadScenario ChainPlate '' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type PL
char 13
wait 220
move $cx $cy
wait 180
type 0,0
wait 165
keydown 13 0
keyup 13 0
wait 165
type @120,0
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 37 0
keyup 37 0
wait 165
type 40
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 37 0
keyup 37 0
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 39 0
keyup 39 0
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 37 0
keyup 37 0
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 37 0
keyup 37 0
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 39 0
keyup 39 0
wait 165
move $cx $cy
wait 160
dump tree before.json
keydown 27 0
keyup 27 0
wait 165
keydown 8 0
keyup 8 0
wait 165
keydown 89 1
keyup 89 1
wait 165
keydown 39 0
keyup 39 0
wait 165
move $tx $ty
wait 160
dump tree restored.json
keydown 13 0
keyup 13 0
wait 165
dump tree draft.json
clickid CmdInput
type C
char 13
wait 250
dump tree done.json
clickid UndoButton
wait 250
dump tree undo.json
clickid RedoButton
wait 250
dump tree redo.json
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
foreach ($frame in 'before','restored') {
    if ((Get-FrameNode $frame CoordLabel).text -ne '0, 40') { throw "Wrong draft preview $frame" }
}
Assert-Objects draft 0
Assert-Objects done 1
Assert-Objects undo 0
Assert-Objects redo 1
$outline = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities[0]
if (!$outline.closed -or $outline.pts.Count -ne 8) { throw 'Draft chain not closed' }
Write-Output 'PASS repeated turns, draft undo redo, close and whole polyline undo redo'
Start-CadScenario ChainArc 'C;30,20;5' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type PL
char 13
wait 220
move $cx $cy
wait 180
type 0,0
wait 165
keydown 13 0
keyup 13 0
wait 165
type @10,0
wait 165
keydown 13 0
keyup 13 0
wait 165
clickid CmdInput
type A
char 13
wait 250
type @10,10
wait 165
keydown 13 0
keyup 13 0
wait 165
clickid CmdInput
type L
char 13
wait 250
keydown 90 1
keyup 90 1
wait 165
keydown 89 1
keyup 89 1
wait 165
type @0,10
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 13 0
keyup 13 0
wait 165
dump tree done.json
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
Assert-Objects done 2
$arcChain = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($arcChain[0].t -ne 'circle' -or $arcChain[1].pts.Count -ne 4 -or [Math]::Abs($arcChain[1].bulges[1]) -lt 0.1) { throw 'Draft arc not restored' }
Write-Output 'PASS mixed straight and arc draft preserves previous drawing and arc bulge'
Start-CadScenario BatchProperties 'selectall' -Drawing $gridFile
foreach ($frame in 'initial','bylayer','reset','cancelled') {
    if ((Get-FrameNode $frame PlanApply).prefW -gt 0) { throw "Unexpected batch apply in $frame" }
}
if ((Get-FrameNode original PlanApply).prefW -gt 0 -or (Get-FrameNode original AssistResult).text -notmatch '原样' -or (Get-FrameNode restored PlanApply).prefW -le 0 -or (Get-FrameNode restored AssistResult).text -ne (Get-FrameNode styled AssistResult).text) { throw 'Style comparison changed the draft' }
Write-Output 'PASS original style comparison prevents apply and restores draft'
if ((Get-FrameNode styled AssistResult).text -notmatch '16/16.*图层 0.*颜色 16.*线型 16.*线宽 16') { throw 'Batch property counts' }

if ((Get-FrameNode undoStyle BatchColor).text -notmatch '随层' -or (Get-FrameNode redoStyle BatchColor).text -notmatch '青色' -or (Get-FrameNode redoStyle BatchWeight).text -notmatch '0.25 mm') { throw 'Batch property undo/redo values' }
foreach ($frame in 'styled','applied','undo','redo') { Assert-Objects $frame 16 }
$batchDoc = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
if ($batchDoc.entities.Count -ne 16 -or $batchDoc.plateLinks[0].ids.Count -ne 16) { throw 'Lost batch links' }
foreach ($item in $batchDoc.entities) {
    if ($item.color -ne -12526362 -or $item.lt -ne 'Center' -or $item.lw -ne 25) { throw 'Batch property mismatch' }
}
Write-Output 'PASS batch preview, by-layer reset, cancel, linked plate style and history'
$layerFile = "$root/batch-layers.zcad"
$layerFixture = Get-Content -LiteralPath $gridFile -Raw | ConvertFrom-Json
$layerFixture.layers += @([pscustomobject]@{name='Details';color=-1;visible=$true;locked=$false;plottable=$true;lt='Continuous';lw=25})
$layerFixture.entities[0].color = -1
$layerFixture | ConvertTo-Json -Depth 64 -Compress | Set-Content -LiteralPath $layerFile -Encoding utf8
$layerDriver = Get-Content -LiteralPath "$PSScriptRoot/BatchLayer.uis" -Raw
Start-CadScenario BatchPartial 'sellast' -Drawing $layerFile -InputScript ($layerDriver.Split('clickid PlanApply')[0]+"quit`n")
if ((Get-FrameNode color PlanApply).prefW -gt 0 -or (Get-FrameNode color AssistResult).text -notmatch '整块关联板') { throw 'Split plate layer accepted' }
Start-CadScenario BatchLayer 'selectall' -Drawing $layerFile
if ((Get-FrameNode layer BatchColor).text -notmatch '多种值' -or (Get-FrameNode color AssistResult).text -notmatch '图层 16.*颜色 16.*线型 0.*线宽 0') { throw 'Mixed properties or manual choices' }
$layerDoc = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
if ($layerDoc.currentLayer -ne '0' -or $layerDoc.plateLinks[0].ids.Count -ne 16 -or @($layerDoc.entities | Where-Object { $_.layer -eq 'Details' }).Count -ne 16) { throw 'Intact layer migration failed' }
Write-Output 'PASS dropdown keyboard input, mixed styles, partial layer protection and intact plate migration'
Start-CadScenario LocalSteps ''
if ((Get-FrameNode invalid AssistResult).text -notmatch '步骤 2' -or (Get-FrameNode invalid PlanApply).prefW -gt 0) { throw 'Incomplete local step accepted' }
if ((Get-FrameNode full AssistResult).text -notmatch '4/4' -or (Get-FrameNode single AssistResult).text -notmatch '1/4') { throw 'Local step count' }
if ((Get-FrameNode empty PlanApply).prefW -gt 0 -or (Get-FrameNode empty PlanCancel).prefW -le 0) { throw 'Empty step mask' }
if ((Get-FrameNode chosen StepInfo).text -notmatch '4/4.*已排除' -or (Get-FrameNode chosen AssistResult).text -notmatch '3/4') { throw 'Local step exclusion' }
if ((Get-FrameNode escaped PlanCancel).prefW -gt 0 -or (Get-FrameNode escaped PlanApply).prefW -gt 0) { throw 'Esc did not clear the empty step group' }
Assert-Objects chosen 0
Assert-Objects applied 3
Assert-Objects undo 0
Assert-Objects redo 3
$created = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($created.Count -ne 3 -or $created[1].c[0] -ne 20 -or $created[2].c[0] -ne 100) { throw 'Local step geometry' }
Write-Output 'PASS local step rejection, only, none, restore, exclusion and single undo'
Start-CadScenario StylePreview 'selectall' -Drawing $gridFile
foreach ($frame in 'heavy','thin') {
    if ((Get-FrameNode $frame PlanApply).prefW -le 0 -or (Get-FrameNode $frame BatchWeight).text -ne '2.11 mm') { throw 'LWT lost style draft' }
}
if ((Get-FrameNode canceled PlanApply).prefW -gt 0) { throw 'Canceled style preview remains active' }
& python "$PSScriptRoot/CheckStylePixels.py" $run
if ($LASTEXITCODE -ne 0) { throw 'Style pixel comparison failed' }
Write-Output 'PASS CPU style preview, correct corner arcs, center pattern, original, restore and LWT'
Start-CadScenario PreviewRisk ''
Assert-Objects first 0
if ((Get-FrameNode first RiskInfo).text -notmatch '1/2.*净距不足.*步骤 3.*步骤 2.*0\.25 < 0\.5' -or (Get-FrameNode focus StepInfo).text -notmatch '3/4') { throw 'Gap and navigation' }
if ((Get-FrameNode edge RiskInfo).text -notmatch '2/2.*穿过轮廓' -or (Get-FrameNode edge StepInfo).text -notmatch '4/4') { throw 'Edge navigation' }
if ((Get-FrameNode filtered RiskInfo).text -notmatch '1/1.*净距不足' -or (Get-FrameNode invalid PlanApply).prefW -gt 0) { throw 'Risk refresh or invalid threshold' }
if ((Get-FrameNode allowed RiskInfo).text -notmatch '未发现风险' -or (Get-FrameNode allowed PlanApply).prefW -le 0) { throw 'Boundary equality' }
Assert-Objects applied 3
Assert-Objects undo 0
Assert-Objects redo 3
Write-Output 'PASS preview clearance, locate and exclude, threshold equality, undo and redo'
Start-CadScenario PreviewExisting 'C;20,25;5'
Assert-Objects duplicate 1
Assert-Objects canceled 1
if ((Get-FrameNode duplicate RiskInfo).text -notmatch '图形重复.*#1' -or (Get-FrameNode canceled PlanApply).prefW -gt 0) { throw 'Existing duplicate or Esc' }
Write-Output 'PASS same-layer duplicate identified by entity ID and canceled'
Start-CadScenario ContourReview '' -Drawing (Resolve-Path "$PSScriptRoot/fixtures/contour-review.zcad").Path
foreach ($frame in 'findings','bow','curved','second','retrace','touch','wrap','cleared') { Assert-Objects $frame 3 }
foreach ($pair in @(@('bow','1/5.*自交.*#1.*1 / 3.*45, 30'),@('curved','2/5.*自交.*#2.*1 / 2.*140, 30'),@('second','3/5.*自交.*#2.*1 / 3.*113\.529'),@('retrace','4/5.*折返.*#3.*1 / 2.*250, 0'),@('touch','5/5.*#3.*1 / 3.*230, 0'),@('wrap','1/5.*#1'))) {
    if ((Get-FrameNode $pair[0] AssistResult).text -notmatch $pair[1] -or (Get-FrameNode $pair[0] PlanApply).prefW -gt 0) { throw "Wrong contour result $($pair[0])" }
}
if ((Get-FrameNode findings IssueListToggle).text -ne '问题清单' -or (Get-FrameNode findings Finding1).text -notmatch '1 / 2' -or (Get-FrameNode cleared IssueNext).prefW -gt 0) { throw 'Review list or Esc failed' }
Write-Output 'PASS self-crossing, arc witness, retraced line, read-only navigation and Esc'
if ((Get-FrameNode touch IssuePage).text -ne '2/2' -or (Get-FrameNode wrap IssuePage).text -ne '1/2') { throw 'Page after wrap' }
Write-Output 'PASS multiple witnesses on a contour, second page and wrap to first contact'
Start-CadScenario ChainAim 'C;30,20;5' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type L
char 13
wait 220
move $cx $cy
wait 180
type 0,0
wait 165
keydown 13 0
keyup 13 0
wait 165
type @40,0
wait 165
keydown 13 0
keyup 13 0
wait 165
keydown 40 0
keyup 40 0
move $tx $ty
wait 220
dump tree aim.json
move $edge $cy
wait 220
dump tree turn.json
keydown 27 0
keyup 27 0
wait 200
dump tree cancel.json
keydown 40 0
keyup 40 0
move $tx $ty
wait 190
keydown 13 0
keyup 13 0
wait 200
dump tree accepted.json
keydown 8 0
keyup 8 0
wait 185
dump tree undo.json
keydown 40 0
keyup 40 0
keydown 9 0
keyup 9 0
type 90
wait 230
dump tree exact.json
keydown 13 0
keyup 13 0
wait 165
keydown 27 0
keyup 27 0
wait 200
dump tree finish.json
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
Assert-Objects aim 2
Assert-Objects cancel 2
Assert-Objects accepted 3
Assert-Objects undo 2
Assert-Objects finish 3
$firstAim = (Get-FrameNode aim CoordLabel).text
$secondAim = (Get-FrameNode turn CoordLabel).text
if ($firstAim -eq $secondAim -or (Get-FrameNode exact CoordLabel).text -ne '40, 40') { throw 'Live direction or Tab override failed' }
foreach ($coord in $firstAim,$secondAim) {
    $x,$y = $coord.Split(',')
    if ([math]::Abs([math]::Sqrt([math]::Pow(([double]$x-40),2)+[math]::Pow([double]$y,2))-40) -gt 0.01) { throw "Aim drifted at $coord" }
}
Write-Output 'PASS equal length follows pointer, Esc, commit, Backspace and Tab angle override'
$offX = $cx + 5
$offY = $cy - 3
Start-CadScenario ContourSnap 'PL;0,0;90,60;0,60;90,0;c;osnap int' -InputScript @"
redraw full
wait 4200
redraw full
clickid CmdInput
type L
char 13
wait 250
move $offX $offY
wait 300
dump tree snapped.json
click $offX $offY
wait 210
type @3,4
keydown 13 0
keyup 13 0
wait 210
keydown 27 0
keyup 27 0
clickid CmdInput
type autosavenow
char 13
wait 950
quit
"@
if ((Get-FrameNode snapped CoordLabel).text -ne '45, 30') { throw 'Intersection-only snap unavailable' }
$path = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($path.Count -ne 2 -or $path[1].a[0] -ne 45 -or $path[1].a[1] -ne 30 -or $path[1].b[0] -ne 48 -or $path[1].b[1] -ne 34) { throw 'Self intersection click disagrees with preview' }
Write-Output 'PASS intersection-only snap on one polyline agrees with committed line'
Start-CadScenario ChainGuard 'C;0,0;60' -InputScript @"
redraw full
wait 4200
redraw full
clickid CmdInput
type PL
char 13
wait 250
move $tx $ty
wait 160
type -40,-30
keydown 13 0
keyup 13 0
wait 190
type #40,30
keydown 13 0
keyup 13 0
wait 190
type #-40,30
keydown 13 0
keyup 13 0
wait 190
type @80,-60
wait 280
redraw full
dump tree crossing.json
dump pixels crossing.raw
keydown 117 0
keyup 117 0
wait 280
redraw full
dump tree stopped.json
dump pixels stopped.raw
move $edge $cy
wait 250
dump tree locked.json
keydown 27 0
keyup 27 0
wait 230
dump tree restore.json
keydown 117 0
keyup 117 0
wait 180
keydown 13 0
keyup 13 0
wait 180
dump tree draft.json
keydown 8 0
keyup 8 0
wait 170
keydown 89 1
keyup 89 1
wait 210
keydown 13 0
keyup 13 0
wait 260
dump tree finish.json
clickid UndoButton
wait 220
dump tree undo.json
clickid RedoButton
wait 220
dump tree redo.json
clickid CmdInput
type autosavenow
char 13
wait 900
quit
"@
foreach ($frame in 'crossing','stopped','locked','restore','draft','undo') { Assert-Objects $frame 1 }
Assert-Objects finish 2
Assert-Objects redo 2
foreach ($frame in 'stopped','locked') { if ((Get-FrameNode $frame CoordLabel).text -ne '0, 0') { throw "F6 lock $frame" } }
foreach ($frame in 'crossing','restore') { if ((Get-FrameNode $frame CoordLabel).text -ne '40, -30') { throw "F6 restore $frame" } }
$guarded = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($guarded.Count -ne 2 -or $guarded[1].closed -or ($guarded[1].pts | ConvertTo-Json -Depth 8 -Compress) -ne '[[-40,-30],[40,30],[-40,30],[0,0]]') { throw 'Wrong F6 cut or history' }
Write-Output 'PASS F6 contact, pointer lock, original delta restored, draft and whole-path history'
Start-CadScenario ContactPairs '' -Drawing (Resolve-Path "$PSScriptRoot/fixtures/contacts.zcad").Path
if ((Get-FrameNode summary AssistResult).text -notmatch '闭合轮廓 10.*接触对数 4') { throw 'Unexpected boundary contacts' }
foreach ($frame in 'contact','next','last','wrap','protected') {
    Assert-Objects $frame 12
    foreach ($control in 'IssueBridge','IssueRemove','PlanApply','ConfirmRemoval') {
        if ((Get-FrameNode $frame $control).prefW -gt 0) { throw "Unexpected $control in $frame" }
    }
}
if ((Get-FrameNode contact AssistResult).text -notmatch '1/4.*轮廓接触' -or (Get-FrameNode next AssistResult).text -notmatch '2/4' -or (Get-FrameNode last AssistResult).text -notmatch '4/4' -or (Get-FrameNode wrap AssistResult).text -ne (Get-FrameNode contact AssistResult).text) { throw 'Contact pagination' }
if ((Get-FrameNode protected AssistResult).text -notmatch '#11 / #12.*属性不一致') { throw 'Missing style protection reason' }
Write-Output 'PASS same-layer boundary contacts, paging, wrap and protected copy'
Start-CadScenario RepairCopies 'L;0,0;20,0;esc;L;20,0;0,0;esc;C;70,20;5;C;70,20;5'
foreach ($frame in 'offered','preview','cancel','undo') { Assert-Objects $frame 4 }
foreach ($frame in 'applied','redo','circle') { Assert-Objects $frame 3 }
Assert-Objects done 2
if ((Get-FrameNode offered ConfirmRemoval).prefW -gt 0 -or (Get-FrameNode cancel ConfirmRemoval).prefW -gt 0) { throw 'Unexpected confirmation' }
foreach ($frame in 'preview','circle') {
    if ((Get-FrameNode $frame ConfirmRemoval).prefW -le 0 -or (Get-FrameNode $frame PlanApply).prefW -gt 0) { throw 'Removal requires dedicated confirmation' }
}
if ((Get-FrameNode preview AssistResult).text -notmatch '保留 #1.*移除副本 #2' -or (Get-FrameNode circle AssistResult).text -notmatch '保留 #3.*移除副本 #4') { throw 'Wrong removal IDs' }
$repaired = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
if (($repaired.entities.id -join ',') -ne '1,3' -or $repaired.nextId -ne 5) { throw 'Wrong identity after repair' }
Write-Output 'PASS copy preview, Escape, explicit removal, undo redo and saved identity'
Start-CadScenario CheckedCopies '' -Drawing (Resolve-Path "$PSScriptRoot/fixtures/checked-copies.zcad").Path
foreach ($frame in 'first','unchecked','three','protected','skipped','four','preview','page','focus','back','reduced','smaller','cancel','ready','undo') { Assert-Objects $frame 12 }
foreach ($frame in 'applied','redo','review','remaining','unmarked') { Assert-Objects $frame 8 }
if ((Get-FrameNode first Finding0).text -notmatch '✓' -or (Get-FrameNode unchecked CopyPreview).prefW -gt 0 -or (Get-FrameNode unchecked Finding0).text -match '✓') { throw 'Toggle state not preserved' }
if ((Get-FrameNode protected CopyCheck).prefW -gt 0 -or (Get-FrameNode protected AssistResult).text -notmatch '属性不一致' -or (Get-FrameNode protected CopyPreview).text -notmatch '3') { throw 'Protected copy accessible or check state lost' }
if ((Get-FrameNode skipped CopyCheck).text -notmatch '#9' -or (Get-FrameNode four CopyPreview).text -notmatch '4') { throw 'Wrong checked subset' }
foreach ($frame in 'preview','ready') {
    if ((Get-FrameNode $frame AssistResult).text -notmatch '12 → 8.*待移除副本 4' -or (Get-FrameNode $frame ConfirmRemoval).text -notmatch '4' -or (Get-FrameNode $frame PlanApply).prefW -gt 0) { throw 'Batch total or confirmation' }
    if ((Get-FrameNode $frame Finding0).text -notmatch '#1 .*#2' -or (Get-FrameNode $frame Finding1).text -notmatch '#1 .*#3' -or (Get-FrameNode $frame Finding2).text -notmatch '#4 .*#5') { throw 'Wrong pair list' }
}
if ((Get-FrameNode page Finding0).text -notmatch '#10 .*#11' -or (Get-FrameNode back CopyCheck).text -notmatch '取消勾选 #11' -or (Get-FrameNode smaller AssistResult).text -notmatch '12 → 9') { throw 'Second page or edit checks' }
if ((Get-FrameNode cancel ConfirmRemoval).prefW -gt 0 -or (Get-FrameNode cancel CopyPreview).prefW -gt 0) { throw 'Escape left a pending removal' }
if ((Get-FrameNode remaining AssistResult).text -notmatch '#6 / #7' -or (Get-FrameNode unmarked AssistResult).text -notmatch '#8 / #9') { throw 'Unchecked or protected pair disappeared' }
$checkedFile = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
if (($checkedFile.entities.id -join ',') -ne '1,4,6,7,8,9,10,12' -or $checkedFile.nextId -ne 13) { throw 'Unexpected batch identity' }
Write-Output 'PASS checked copies, paging, exclusion, edit preview, Esc, atomic history and saved identity'
Start-CadScenario RoundSpacing '' -Drawing (Resolve-Path "$PSScriptRoot/fixtures/hole-spacing.zcad").Path
foreach ($frame in 'summary','list','overlap','edge','touch','short','rim','wrap','edit','invalid','equal','worst','cancel','again','back') {
    Assert-Objects $frame 9
    foreach ($control in 'IssueRemove','PlanApply','IssueBridge','ConfirmRemoval','CopyCheck') {
        if ((Get-FrameNode $frame $control).prefW -gt 0) { throw "Unexpected write action $control in $frame" }
    }
}
if ((Get-FrameNode summary AssistResult).text -notmatch '接触或冲突 3.*净距不足 2' -or (Get-FrameNode summary RoundStats).text -notmatch '孔间净距 -2.*孔边净距 -1') { throw 'Wrong signed hole summary' }
foreach ($pair in @(@('overlap','1/5.*圆孔相交.*#3 / #4.*-2 < 1.*还差 3'),@('edge','圆孔越界.*#2 / #1.*-1 < 1'),@('touch','圆孔相切.*#5 / #6.*0 < 1'),@('short','孔间净距.*#7 / #8.*0\.5 < 1.*还差 0\.5'),@('rim','孔边净距.*#9 / #1.*0\.75 < 1'),@('wrap','1/5.*圆孔相交'))) {
    if ((Get-FrameNode $pair[0] AssistResult).text -notmatch $pair[1]) { throw "Incorrect signed clearance $($pair[0])" }
}
if ((Get-FrameNode short IssuePage).text -ne '2/2' -or (Get-FrameNode list Finding0).text -notmatch '-2') { throw 'Wrong ordering or signed list value' }
if ((Get-FrameNode edit IssueNext).prefW -gt 0 -or (Get-FrameNode edit RoundStats).text -or (Get-FrameNode invalid AssistResult).text -notmatch '0.000001') { throw 'Stale result or invalid threshold accepted' }
if ((Get-FrameNode equal AssistResult).text -notmatch '接触或冲突 3.*净距不足 0' -or (Get-FrameNode worst AssistResult).text -notmatch '1/3.*还差 2.5') { throw 'Equality must pass' }
if ((Get-FrameNode cancel RoundRow).prefH -gt 0 -or (Get-FrameNode back RoundRow).prefH -gt 0 -or (Get-FrameNode again RoundLimit).text -ne '0.5') { throw 'Esc, session value or back action failed' }
Write-Output 'PASS signed hole and outline clearances, sorted findings, equality, invalidation and read-only navigation'
Start-CadScenario HoleMove '' -Drawing (Resolve-Path "$PSScriptRoot/fixtures/hole-spacing.zcad").Path
if ((Get-FrameNode first MoveFirst).text -notmatch '#3' -or (Get-FrameNode first MoveSecond).text -notmatch '#4') { throw 'Wrong move targets' }
foreach ($pair in @(@('left','#3.*ΔX -3'),@('right','#4.*ΔX 3'),@('inward','#2.*ΔX 2'))) {
    if ((Get-FrameNode $pair[0] AssistResult).text -notmatch $pair[1] -or (Get-FrameNode $pair[0] MoveConfirm).prefW -le 0 -or (Get-FrameNode $pair[0] PlanApply).prefW -gt 0) { throw "Incorrect move preview $($pair[0])" }
}
foreach ($frame in 'back','changed','cancel','applied','undo','redo') {
    # A collapsed parent retains its children's last measured sizes.
    if (((Get-FrameNode $frame RoundRow).prefH -gt 0 -and (Get-FrameNode $frame MoveConfirm).prefW -gt 0) -or (Get-FrameNode $frame MoveBack).prefW -gt 0) { throw "Stale move controls on $frame" }
}
if ((Get-FrameNode changed IssueNext).prefW -gt 0 -or (Get-FrameNode cancel RoundRow).prefH -gt 0 -or (Get-FrameNode restored AssistResult).text -notmatch '1/5.*#3 / #4') { throw 'Edit or Escape changed original' }
if ((Get-FrameNode edge MoveSecond).prefW -gt 0 -or (Get-FrameNode edge AssistResult).text -notmatch '1/4.*#2 / #1') { throw 'Outline must stay fixed' }
foreach ($pair in @(@('applied',2),@('moved',1),@('undo',2),@('redo',1))) {
    if ((Get-FrameNode $pair[0] AssistResult).text -notmatch "接触或冲突 $($pair[1]).*净距不足 2") { throw "Incorrect recheck $($pair[0])" }
}
$moved = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
if ($moved.entities.Count -ne 9 -or $moved.nextId -ne 10 -or $moved.entities[1].c[0] -ne 6 -or $moved.entities[2].c[0] -ne 30 -or $moved.entities[3].c[0] -ne 43) { throw 'Wrong saved centers' }
Write-Output 'PASS preview either hole, threshold invalidation, Escape, confirm, edge correction, undo, redo and saved centers'
Start-CadScenario HoleChoices '' -Drawing (Resolve-Path "$PSScriptRoot/fixtures/hole-options.zcad").Path
if ((Get-FrameNode blocked MoveSearch).text -notmatch '#3' -or (Get-FrameNode blocked MoveConfirm).prefW -gt 0 -or (Get-FrameNode blocked AssistResult).text -notmatch '受限于 #2') { throw 'Straight move must be blocked before option search' }
foreach ($f in 'best','alternate','chosen','returned') {
    if ((Get-FrameNode $f MoveConfirm).prefW -le 0 -or (Get-FrameNode $f MoveNext).prefW -le 0 -or (Get-FrameNode $f RoundStats).text -notmatch '全层问题 5 → 3') { throw "Bad option controls or comparison on $f" }
}
if ((Get-FrameNode best RoundStats).text -notmatch '方案 1/.*候选中最短' -or (Get-FrameNode alternate RoundStats).text -notmatch '方案 2/' -or (Get-FrameNode best AssistResult).text -eq (Get-FrameNode alternate AssistResult).text) { throw 'Rank or alternative is wrong' }
if ((Get-FrameNode best AssistResult).text -ne (Get-FrameNode returned AssistResult).text -or (Get-FrameNode alternate AssistResult).text -ne (Get-FrameNode chosen AssistResult).text) { throw 'Proposal changed when revisited' }
foreach ($f in 'back','edit','confirmed','undo','redo') {
    if ((Get-FrameNode $f MoveConfirm).prefW -gt 0 -or (Get-FrameNode $f MoveNext).prefW -gt 0 -or (Get-FrameNode $f MoveSearch).prefW -gt 0) { throw "Stale alternatives on $f" }
}
foreach ($f in 'start','undo') { if ((Get-FrameNode $f AssistResult).text -notmatch '接触或冲突 2.*净距不足 3') { throw 'Original counts incorrect' } }
foreach ($f in 'confirmed','redo') { if ((Get-FrameNode $f AssistResult).text -notmatch '接触或冲突 1.*净距不足 2') { throw 'Rechecked counts differ from preview' } }
$choice = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
$cx3 = $choice.entities[2].c
if ($choice.entities.Count -ne 9 -or $choice.nextId -ne 10 -or [Math]::Abs($cx3[0]-(18.5+437.25/43)) -gt 0.000001 -or $cx3[1] -ge 40) { throw 'Did not commit the second intersection' }
Write-Output 'PASS compare local alternatives, full-layer impact, previous, invalidation, second choice, undo and redo'
Start-CadScenario HoleBatch '' -Drawing (Resolve-Path "$PSScriptRoot/fixtures/hole-options.zcad").Path
if ((Get-FrameNode selected Finding0).text -notmatch '✓' -or (Get-FrameNode selected MoveGroup).text -notmatch '\(1\)') { throw 'Missing selected finding' }
foreach ($f in 'removed','edited','cleared','confirmed','undo','redo') {
    if ((Get-FrameNode $f MoveGroup).prefW -gt 0 -or (Get-FrameNode $f MoveConfirm).prefW -gt 0) { throw "Stale group on $f" }
}
if ((Get-FrameNode second MoveConfirm).prefW -gt 0 -or (Get-FrameNode second MoveAdd).prefW -le 0) { throw 'Cannot confirm just one queued move' }
foreach ($f in 'preview','final') {
    if ((Get-FrameNode $f RoundStats).text -notmatch '全层问题 5 → 2.*7.509385' -or (Get-FrameNode $f AssistResult).text -notmatch '#3, #5' -or (Get-FrameNode $f MoveConfirm).text -ne '确认整组') { throw "Bad group preview $f" }
}
if ((Get-FrameNode undo AssistResult).text -notmatch '接触或冲突 2.*净距不足 3') { throw 'Undo did not restore all findings' }
foreach ($f in 'confirmed','redo') { if ((Get-FrameNode $f AssistResult).text -notmatch '接触或冲突 0.*净距不足 2') { throw "Incorrect batch result on $f" } }
$groupDrawing = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
if ($groupDrawing.entities.Count -ne 9 -or $groupDrawing.nextId -ne 10 -or $groupDrawing.entities[2].c[1] -ge 40 -or $groupDrawing.entities[4].c[0] -ne 64) { throw 'Group geometry not preserved' }
Write-Output 'PASS selected hole moves, mixed choices, clear and remove, projected savings, atomic undo and redo'
Start-CadScenario HoleAdvice '' -Drawing (Resolve-Path "$PSScriptRoot/fixtures/hole-options.zcad").Path
if ((Get-FrameNode start MoveSuggest).prefW -le 0 -or (Get-FrameNode start MoveConfirm).prefW -gt 0) { throw 'Drawing health did not open inspection' }
foreach ($f in 'few','restored','again') {
    if ((Get-FrameNode $f RoundStats).text -notmatch '全层问题 5 → 0.*8.259385' -or (Get-FrameNode $f AssistResult).text -notmatch '少动孔.*已选移动 4' -or (Get-FrameNode $f MoveConfirm).prefW -le 0) { throw "Unexpected fewest preview on $f" }
}
if ((Get-FrameNode original MoveConfirm).prefW -gt 0 -or (Get-FrameNode original MoveAdopt).prefW -gt 0 -or (Get-FrameNode original MoveCompare).text -ne '显示方案') { throw 'Cannot commit while inspecting original geometry' }
foreach ($f in 'short','chosen') {
    if ((Get-FrameNode $f RoundStats).text -notmatch '5 → 0.*5.25' -or (Get-FrameNode $f AssistResult).text -notmatch '短距离.*已选移动 5') { throw "Unexpected low travel preview on $f" }
}
if ((Get-FrameNode single RoundStats).text -notmatch '5 → 4.*0.25' -or (Get-FrameNode single AssistResult).text -notmatch '#9') { throw 'Shortest single move should repair the edge' }
if ((Get-FrameNode adopt MoveGroup).text -notmatch '\(4\)' -or (Get-FrameNode reduced MoveGroup).text -notmatch '\(3\)' -or (Get-FrameNode clear MoveSuggest).prefW -le 0) { throw 'Suggestion cannot be edited safely' }
foreach ($f in 'confirmed','redo') { if ((Get-FrameNode $f AssistResult).text -notmatch '接触或冲突 0.*净距不足 0') { throw 'Suggested clearance not achieved' } }
if ((Get-FrameNode undo AssistResult).text -notmatch '接触或冲突 2.*净距不足 3') { throw 'Recommendation undo did not restore layer' }
Write-Output 'PASS drawing health, suggested groups, strategies, comparison, editing, confirmation and atomic undo'
$panX = [int]($cx - $initial.h/230)
$panY = [int]($cy + $initial.h/2.3)
$outX = $panX - 96
$outY = $panY - 139
Start-CadScenario PanSnap 'L;0,0;0,100;esc;L;0.5,0;0.5,100;esc;L;1,0;1,100;esc' -InputScript @"
redraw full
wait 4000
redraw full
clickid CmdInput
type L
char 13
wait 340
move $panX $panY
wait 250
dump tree before.json
ev 2 $panX $panY 2 0 0
move $outX $outY
wait 220
dump tree moving.json
ev 3 $outX $outY 2 0 0
wait 240
dump tree released.json
keydown 9 2
keyup 9 2
wait 240
dump tree cycled.json
redraw full
dump pixels cycled.raw
quit
"@
if ((Get-FrameNode before CoordLabel).text -ne '0, 0' -or (Get-FrameNode moving CoordLabel).text -eq '0, 0' -or (Get-FrameNode released CoordLabel).text -ne '0, 0' -or (Get-FrameNode cycled CoordLabel).text -ne '1, 0') { throw 'Middle button release did not restore endpoint snapping' }
Write-Output 'PASS middle button pan release reacquires endpoint and Shift+Tab without a mouse move'
Start-CadScenario QuickSpacing 'C;0,0;5;C;10.25,0;5;selectall'
foreach ($frame in 'suggested','checked','closed') { Assert-Objects $frame 2 }
foreach ($frame in 'suggested','closed') {
    if ((Get-FrameNode $frame CmdChip0).text -ne '圆孔净距' -or (Get-FrameNode $frame CmdInput).w -lt 100) { throw 'Contextual shortcut or command entry missing' }
}
if ((Get-FrameNode checked RoundStats).text -notmatch '孔间净距 0.25' -or (Get-FrameNode checked AssistResult).text -notmatch '选择集' -or (Get-FrameNode checked CmdChip0).text -eq '圆孔净距') { throw 'Spacing shortcut did not open a local selection check' }
Write-Output 'PASS selected circles get local spacing shortcut, preview, close and restore'
Start-CadScenario InputFocus ''
foreach ($frame in 'error','fixed') { Assert-Objects $frame 0 }
Assert-Objects relative 1
if ((Get-FrameNode error CoordLabel).text -ne '输入无效' -or (Get-FrameNode fixed CoordLabel).text -ne '0, 40' -or (Get-FrameNode relative CoordLabel).text -ne '12, 36') { throw 'Dynamic input recovery or full-width coordinates wrong' }
$chain = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
if ($chain.Count -ne 2 -or $chain[0].b[1] -ne 40 -or [Math]::Abs($chain[1].b[0]-12) -gt 1e-8 -or $chain[1].b[1] -ne 36) { throw 'Incorrect saved input chain' }
Write-Output 'PASS invalid length refocused from angle, full-width arithmetic and signed relative continuation'
Start-CadScenario SelectionView 'C;0,0;10;C;1000,0;10;sellast' -InputScript @"
redraw full
wait 4000
move $cx $cy
wait 240
dump tree whole.json
dump pixels whole.raw
clickid CmdChip0
wait 300
move $cx $cy
wait 240
dump tree detail.json
dump pixels detail.raw
clickid CmdInput
type zp
char 13
wait 300
move $cx $cy
wait 240
dump tree previous.json
clickid CmdInput
type zs
char 13
wait 300
move $cx $cy
wait 240
dump tree again.json
quit
"@
foreach ($frame in 'whole','detail','previous','again') {
    Assert-Objects $frame 2
    if ((Get-FrameNode $frame CmdChip0).text -ne '定位选区') { throw "Selection lost in $frame" }
}
if ((Get-FrameNode whole CoordLabel).text -ne (Get-FrameNode previous CoordLabel).text -or (Get-FrameNode whole CoordLabel).text -eq (Get-FrameNode detail CoordLabel).text -or (Get-FrameNode detail CoordLabel).text -ne (Get-FrameNode again CoordLabel).text -or (Get-FrameNode detail CoordLabel).text -notmatch '^1000[,.]') { throw 'Selection or previous camera mismatch' }
Write-Output 'PASS selection zoom via button and ZS, previous via ZP, selection retained'
$scale = [math]::Min($initial.w/321.025,$initial.h/201.025)/1.15
$wx = [int]($cx + 10.5125*$scale)
$wy = [int]($cy + 95.7625*$scale)
Start-CadScenario SingleDimension '' -Drawing "$root/plate-with-dimensions.zcad" -InputScript @"
redraw full
wait 4000
move $wx $wy
wait 120
click $wx $wy
wait 300
dump tree picked.json
dump pixels picked.raw
clickid CmdChip0
wait 300
dump tree measured.json
dump pixels measured.raw
type 400
char 13
wait 350
dump tree preview.json
dump pixels preview.raw
clickid AssistClose
wait 250
dump tree closed.json
quit
"@
foreach ($frame in 'picked','measured','preview','closed') { Assert-Objects $frame 8 }
if ((Get-FrameNode picked CmdChip0).text -ne '编辑标注' -or (Get-FrameNode measured AssistResult).text -notmatch '宽度 300' -or (Get-FrameNode measured ModelPlan).prefW -gt 0 -or (Get-FrameNode preview AssistResult).text -notmatch '300 → 400.*180 → 240' -or (Get-FrameNode closed AssistPanel).prefW -gt 0) { throw 'Single-click dimension editing failed' }
Write-Output 'PASS dimension shortcut opens local width editor, previews linked height and closes'
if ($Model) {
    $mock = Start-Process -FilePath python -WindowStyle Hidden -PassThru -ArgumentList @("`"$PSScriptRoot/ModelStub.py`"","`"$root`"") -RedirectStandardError "$root/stub.log"
    try {
        for ($i = 0; $i -lt 50 -and !(Test-Path "$root/port.txt"); $i++) { Start-Sleep -Milliseconds 100 }
        $port = [int](Get-Content -LiteralPath "$root/port.txt" -Raw)
        Start-CadScenario Model 'C;0,0;5' "http://127.0.0.1:$port/v1"
        Assert-Objects consent 1
        Assert-Objects model 1
        Assert-Objects applied 2
        if ((Get-FrameNode model AssistResult).text -notmatch 'R7') { throw 'Loopback circle failed' }
        Start-CadScenario ModelEdit 'C;0,0;5' "http://127.0.0.1:$port/v1"
        Assert-StalePlan
        Assert-Objects stale 1
        Assert-Objects preview 1
        Assert-Objects applied 6
        if ((Get-FrameNode preview AssistResult).text -notmatch 'R12') { throw 'Loopback rounded plate failed' }
        Write-Output 'PASS ignored late model reply after prompt change and accepted new rounded plate'
        Start-CadScenario ModelResize 'selectall' "http://127.0.0.1:$port/v1" -Drawing $plateFile
        Assert-Objects consent 5
        Assert-Objects preview 5
        Assert-Objects applied 5
        $resized = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
        if ((Get-FrameNode preview AssistResult).text -notmatch '14 → 18' -or $resized.Count -ne 5 -or $resized[4].r -ne 9 -or $resized[4].c[0] -ne 275 ) { throw 'Loopback resize failed' }
        Write-Output 'PASS loopback model, consent, resize without sending drawing dimensions and apply in place'
        Start-CadScenario ModelLinked 'sellast' "http://127.0.0.1:$port/v1" -Drawing $linkedFile -InputScript (Get-Content -LiteralPath "$PSScriptRoot/ModelResize.uis" -Raw)
        $driven = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
        if ((Get-FrameNode preview AssistResult).text -notmatch '28 → 36' -or $driven.entities[4].c[0] -ne 264 -or $driven.plateLinks[0].rules.margin -ne 'diameter*2' ) { throw 'Linked model resize failed' }
        Write-Output 'PASS one picked hole, loopback numeric proposal, local formula and no saved formula in request'
        Start-CadScenario ModelGrid 'sellast' "http://127.0.0.1:$port/v1" -Drawing $gridFile -InputScript (Get-Content -LiteralPath "$PSScriptRoot/ModelResize.uis" -Raw)
        $array = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
        if ($array.entities.Count -ne 16 -or $array.entities[10].r -ne 9 -or $array.plateLinks[0].columns -ne 5) { throw 'Grid model resize failed' }
        Write-Output 'PASS loopback numeric proposal preserves grid and updates all bores locally'
        $slotRequest = (Get-Content -LiteralPath "$PSScriptRoot/ModelResize.uis" -Raw).Replace('change hole diameter to 18','change slot width to 18')
        $slotRequest = $slotRequest.Replace('clickid AssistPrompt',"clickid WebLimit`ntype 19.75`nclickid AssistPrompt")
        Start-CadScenario ModelSlot 'sellast' "http://127.0.0.1:$port/v1" -Drawing $slots -InputScript $slotRequest
        $modeled = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
        if ((Get-FrameNode preview AssistResult).text -notmatch '最小净距 12 < 19\.75') { throw 'Missing local minimum web warning on model preview' }
        if ($modeled.entities.Count -ne 16 -or $modeled.plateLinks[0].slotAxis -ne 1 -or $modeled.plateLinks[0].rules.length -ne 'diameter*2.5') { throw 'Model slot resize failed' }
        Write-Output 'PASS local model slot width request preserves array, orientation and local formula'
        $tilt.entities = $tilt.entities[0..15]
        $tilt | ConvertTo-Json -Depth 64 -Compress | Set-Content -LiteralPath "$root/tilt-input.zcad" -Encoding utf8
        Start-CadScenario ModelAngled 'sellast' "http://127.0.0.1:$port/v1" -Drawing "$root/tilt-input.zcad" -InputScript $slotRequest
        $oblique = Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json
        if ((Get-FrameNode preview AssistResult).text -notmatch '最小净距 17\.454058 < 19\.75' -or $oblique.plateLinks[0].slotAngle -ne 45 -or $oblique.plateLinks[0].rules.length -ne 'diameter*2.5') { throw 'Oblique model resize failed' }
        Write-Output 'PASS model proposal retains private slot angle and checks rotated web locally'
        Start-CadScenario ModelSteps '' "http://127.0.0.1:$port/v1"
        Assert-Objects consent 0
        Assert-Objects full 0
        Assert-Objects chosen 0
        Assert-Objects applied 2
        Assert-Objects undo 0
        Assert-Objects redo 2
        $subset = (Get-Content -Path "$run/.zancad/recovery/auto*.zcad" -Raw | ConvertFrom-Json).entities
        if ($subset.Count -ne 2 -or $subset[1].c[0] -ne 100) { throw 'Model step inclusion failed' }
        Write-Output 'PASS loopback three-step creation excludes the middle step and undoes together'
        Start-CadScenario ModelExplain '' "http://127.0.0.1:$port/v1" -Drawing (Resolve-Path "$PSScriptRoot/fixtures/hole-options.zcad").Path
        if ((Get-FrameNode reply AssistResult).text -notmatch 'AI 解读.*circle' -or (Get-FrameNode reply PlanApply).prefW -gt 0 -or (Get-FrameNode reply RoundStats).text -notmatch '5 → 0') { throw 'AI explanation must remain display only' }
        if ((Get-FrameNode late AssistResult).text -match 'AI 解读|circle' -or (Get-FrameNode late MoveConfirm).prefW -gt 0 -or !$mock.WaitForExit(3000) -or $mock.ExitCode -ne 0) { throw 'Late model response changed the current state' }
        Assert-Objects reply 9
        Assert-Objects late 9
        Write-Output 'PASS counts-only consent, untrusted AI plan displayed as text, late explanation ignored'
    } finally { if (!$mock.HasExited) { $mock.Kill() } }
}
