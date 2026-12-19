# ZanCAD

A multilingual 2D & 3D CAD application written in [Zan](../zan-lang), using `Zan.Gui` and `Zan.Gui.Cad` GPU-accelerated rendering.

## Features

- **[Three-view reconstruction](docs/ThreeView.md)** builds a mesh from three transparent PNGs in the 3D Modeling tab. Use `THREEVIEW` to start and `IMAGECOLORS` to compare projected color with the shaded surface.
- **Workspace & UI:**
  - 6-tab Ribbon (`Home`, `Annotate`, `Blocks & Layers`, `Plot`, `View`, `3D Modeling`), dockable workbench panels (`Outline`, `Properties`, `Layers`, `Plot`, `Commands`, `Command`), multi-document tabs (MDI) with per-tab 2D/3D view state, built-in `FilePicker`, and theme-aware dark/light (`obsidian` / `porcelain`) skins including adaptive 2D/3D viewport backgrounds.
  - Multi-selection Properties Inspector (`*VARIES*` detection for mixed properties, full parametric 3D feature editing), live grip editing, cursor dynamic input (`DYN` / F12), and right-click context menu.
- **2D Drawing & Precision Aids:**
  - [Selection zoom and dimension preview](docs/view-navigation.png). Use `ZS` to fit the selection and `ZP` to go back. Each drawing keeps up to 32 recent 2D views during the session. Select a dimension and click **Edit dimension** to preview a linked change locally.
  - [Canvas input and selection shortcuts](docs/input-focus.png). Correct a length without losing its angle, use full-width arithmetic, cycle dense snaps and inspect selected circles directly from the command bar.
  - Entities: Line, Polyline (bulge arcs, variable widths, Donut), Native MLine (`MLINE`, mitered corners, DXF round-trip), Rectangle, Circle, Arc, Ellipse, Spline (Catmull-Rom + full NURBS `SPLINEDIT`: fit-to-CV conversion, Boehm knot insertion, degree elevation, rational CV weights, reverse), Xline/Ray, Point (`PDMODE`/`PDSIZE`), Text, Rich MText (alignment, background mask, formatting), Leader/MLeader, GD&T Tolerance, Table, Wipeout, Raster Image underlay (with polygon clip), Associative Hatch (boundary-linked auto-rebuild + single-step Undo), and Annotative Scaling (`CANNOSCALE`/`ANNO`).
  - 12 object snap modes (`OSNAP`), polar tracking, ortho, grid snap, UCS, `QSELECT`, `SELECTSIMILAR`, `FIND`, `DRAWORDER`, `REVCLOUD`.
- **2D Editing, Constraints & Blocks:**
  - Move, Copy, Rotate, Scale, Mirror, Stretch, Erase, Trim, Extend, Offset (with self-intersection loop trimming), Fillet/Chamfer (lines & polylines), Break, Join, Lengthen, Pedit, Explode (including SHX text to polylines), Rectangular/Polar Array, 2D contour booleans (`UNION`/`SUBTRACT`/`INTERSECT`), `OVERKILL`, and micro-gap healing.
  - 2D Parametric Constraints (`Constraints.zan`): 11 geometric + 6 dimensional constraints, expression parameters (`ParamVar`), DOF/rank reporting, and non-destructive conflict diagnosis (`ConflictIds`).
  - Blocks & XREFs: nested blocks, `BEDIT`/`BSAVE`/`BCLOSE`, dynamic blocks (`linear`, `flip`, `lookup`, visibility states), `XCLIP` (normal & inverted polygons), `XREF` (Attach/Overlay, Reload, Unload, Bind, Detach) with `XrefName|Layer` namespace isolation.
  - Layers: independent `Visible` (Off) and `Frozen` (`LAYFRZ`/`LAYTHW`) states, Lock, Plot/No-plot, ACI/truecolor, linetypes, lineweights, named Layer States (`.las`), and layer search filter.
- **3D Modeling, Assembly & GPU Viewport:**
  - Hardware-accelerated OpenGL 3.3 / GLES 3.0 3D viewport (`CadView3D`) with floating origin, 4× MSAA, 4 visual styles, up to 6 real-time GPU section planes + hatched section caps, Gumball Gizmo, ViewCube, BVH-accelerated double-precision ray picking, and automatic overflow mesh batching (lifts the 512 GPU mesh handle cap).
  - Solids & Features: Box, Cylinder, Sphere, Cone, Torus, Parametric Sketch-Backed Extrude & Revolve (`REGEN3D` from 2D sketches, watertight end caps for partial angles), Non-Destructive Rollback Bar (`ROLLBACK3D <n|all>`), Sweep, Loft, CSG Booleans, Shell, Fillet/Chamfer 3D, PressPull, Draft, Rib, Hole/Boss on Face UCS, Slice, Linear/Polar 3D Array, Mirror 3D, and interactive 3D parameter modals.
  - Assemblies & Drawings: 6-DOF rigid-body mates (rotation + translation: `parallel`, `perpendicular`, `angle`, `face_coincident`, `coaxial`, plus `FIX3D` grounded lock), interference detection, clearance measurement, exploded view, 3D BOM, `VIEWBASE`, `FLATSHOT` (with smooth-surface silhouette extraction and binary-search occlusion refinement), `VIEWSECTION`, `VIEWDETAIL`.
- **Files, Exchange & Plotting:**
  - `.zcad` (streaming JSON with structural save verification), DXF R12 & R2010 ASCII export (including Paper Space `67=1` entities and standard `ACAD_FILTER`/`SPATIAL_FILTER` XCLIP objects), DXF R12–R2018 ASCII import (with GBK support), SVG export, DWG open via user-installed ODA File Converter.
  - 3D Exchange: STL (ASCII & Binary), OBJ, glTF/GLB export, STEP AP214 import/export (including analytic `CIRCLE`/`ELLIPSE`/`B_SPLINE_CURVE` edge sampling and `CYLINDRICAL_SURFACE`/`CONICAL_SURFACE` reconstruction).
  - Vector PDF plotting with interactive Paper Space (`PSPACE`/`MSPACE` live sheet editing with scaled/rotated Model Space viewport previews), rotated & polygonal/circular clipped viewports (`VPTWIST`/`VPCLIP` + DXF group `51`), `VPFREEZE`, CTB plot styles (including binary `.ctb`), SHX/BigFont + TrueType font subsetting (`ZANCAD+` GID-preserving `glyf`/`loca` subsetter), multi-sheet `PLOT ALL`, embedded programmable macro engine (`CadScript`: `EVAL`/`MACRO`/`RUNMACRO` + `zancad-cli --macro`), and headless batch CLI (`zancad-cli`).
- **Reliability & Distribution:**
  - Incremental undo/redo with snapshot budget cap, multi-tab autosave (`AutosaveSlots`) and crash recovery protecting all dirty MDI tabs, signed auto-update framework (`Zan.AppUpdate`), MIT License, and 9 UI languages.

## Build and Run

Use a current Zan SDK with `Zan.Json`, `Zan.Gui.Markup`, `Zan.Gui.Testing` and `Zan.Gui.Workplace` alongside `Zan.Gui` and `Zan.Gui.Cad`. Run commands from the project root. Set `ZANC` for `tools/build_all.sh` or put `zanc` on `PATH`. A sibling source checkout provides `../zan-lang/build/zanc` (`zanc.exe` on Windows).

Before the first core test run or `tools/build_all.sh`, create two disposable signing keys for the update tests. Run the following once in Bash with OpenSSL installed. On Windows, Git Bash includes OpenSSL. Keep these test fixtures local and separate from release signing keys.

```bash
mkdir -p tests/keys
for name in test-vendor test-other; do
  file="tests/keys/$name.pem"
  if [ ! -e "$file" ]; then
    openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$file" || exit 1
  fi
done
```

```bash
mkdir -p build
# Run the core suite at the same optimization level as the application
zanc src/core tests/CoreTests.zan --auto-stdlib -Os -o build/core_tests && ./build/core_tests

# Headless batch CLI
zanc cli/BatchCli.zan src/core --auto-stdlib -Os -o build/zancad-cli

# GUI application
zanc src --auto-stdlib -Os \
  --embed src/ZanCAD.html=ZanCAD.html \
  --embed assets/icons/cad.json=icons/cad.json \
  --embed ../zan-lang/packages/Zan.Gui/skins=skins \
  -o build/ZanCAD
```

On Windows, add `--subsystem windows --icon assets/icon.ico` to the GUI command. `python tools/make_icon.py` regenerates the SVG, the 1024 px PNG and the multi-size ICO from shared geometry with the Python standard library.

`tools/build_all.sh` runs the core suite before building. `tools/package.sh` packages the selected targets (`mac`, `win`, `win-arm64`, `linux`, `linux-arm64`). The tests create a unique directory under `build/` and print its path on failure. Optional external DXF fixtures remain under `build/corpus_real_dxf/`.

### Windows PowerShell

```powershell
$zanc = '../zan-lang/build/zanc.exe'
New-Item -ItemType Directory -Force -Path build | Out-Null
& $zanc src/core tests/CoreTests.zan --auto-stdlib -Os -o build/core_tests.exe
if ($LASTEXITCODE -ne 0) { throw 'Core test build failed' }
./build/core_tests.exe
if ($LASTEXITCODE -ne 0) { throw 'Core tests failed' }
& $zanc src/core tests/Bench.zan --auto-stdlib -Os -o build/bench.exe
if ($LASTEXITCODE -ne 0) { throw 'Benchmark build failed' }
$env:BENCH_N = '100000'
./build/bench.exe
```

The benchmark uses a fixed seed and checks draw order, index count and JSON/DXF round trips. `BENCH_N` selects the entity count. `BENCH_SAVE` optionally writes a drawing to the specified file and replaces an existing file there. Compare repeated runs on the same machine and SDK.

On Windows with PowerShell 7.4 or later, run `./tests/GuiSmoke.ps1 ./build/win-x64/ZanCAD.exe` after building the GUI. It uses an isolated profile and the CPU renderer, draws a circle, clicks Undo, Redo, the 3D toggle twice and New, then checks the viewport, object count, mode and active tab in each control tree. The driver log and snapshots stay under `build/gui-smoke-*/`.

## Known Limitations

- **Native DWG:** Opening DWG requires the external free ODA File Converter; saving DWG and attaching `.dwg` XREFs directly are not supported.
- **3D Kernel:** 3D modeling uses triangle meshes + BSP CSG rather than an analytic B-Rep/NURBS solid kernel, and 2D projections (`VIEWBASE`/`FLATSHOT`/`VIEWSECTION`) are non-associative snapshots.
- **Extensibility:** Built-in `CadScript` supports programmable geometry macros (`EVAL`/`MACRO`/`RUNMACRO`/`--macro`), while external binary plugin SDKs (AutoLISP/ObjectARX/.NET) and native `REGION` entities are not yet implemented.
- **Distribution:** macOS packages are ad-hoc signed (not notarized); Windows binaries are unsigned; OS double-click file associations and native OS file/print dialogs are pending.

### Workbench regression checks

With DYN enabled, start `L` and move the pointer over the canvas. Enter `10,20`, `2*(10+5)<90`, `@40/2,-15` and `#50,35` one at a time. The final point is (50, 35). Tab switches input fields. Before typing, Tab and Shift+Tab cycle nearby snap points. See `examples/dynamic-plate.zcad` and the manuals for a full polyline exercise.

Open `examples/contour-review.zcad` in the desktop app and choose **Design assistant → Inspect**. Select a finding to highlight the two segments of a crossing, arc contact or retraced line. The check is local and read-only. Inspection lists up to 32 contacts per polyline. [中文示意图](docs/contour-review.png)

In a continuous `L` or `PL` path, orange highlights flag crossings, retraces and short segments before placement. With DYN enabled, press **F6** to preview a straight segment ending at the first contact. Confirm with Enter or press Esc to restore the original input. [查看提示与预览](docs/chain-guard.png)

To draw a stepped profile, enable DYN and draw a straight segment with `L` or `PL`. Press ↑ for an equal step ahead, ↓ to aim an equal step with the pointer, ← for a 90° left turn or → for a 90° right turn. Type to replace the proposed length and confirm with Enter. With no active input, Backspace steps back one segment. Try `examples/chain-plate.zcad`.

During 2D drawing, press F11 over up to two object snaps. Click the intersection of their UCS guides, or type `@-10,25` on the canvas with DYN enabled to offset from the most recent reference. This works even before the first point. Shift+F11 clears the references after any typed entry is cleared. Each accepted point consumes the references. The [Chinese](docs/manual.zh.md) and [English](docs/manual.en.md) manuals include a two-segment exercise on the same plate. Open `examples/tracked-plate.zcad` to check the result.

Preview several shapes in Design assistant with `rect 120 80; circle 6 20 40; circle 6 100 40; circle 6 60 40`. Go to step 4 and choose **Exclude step**. Apply the remaining three together and compare `examples/steps-plate.zcad`. Local and optional model previews support 2–8 independent creations. Use **Minimum clearance** and **Locate** to review duplicates, overlap and close spacing on the current layer for circles, standard slots and standard rectangular outlines. Check other geometries manually. Try `examples/clearance-preview.zcad`.

For coordinated style changes, select objects and use **Design assistant → Batch properties**. Choose which fields to keep, compare the proposed appearance with **Show original** and **Show preview**, then apply once. Try **Center lines** on all of `examples/grid-plate.zcad` and compare `examples/batch-plate.zcad`. Linked plates move between layers as complete groups. Both workflows support single-step undo.

Try `roundplate 300 180 14 25 12` in Design assistant → Local preview. Inspect the four rounded corners, hole dimensions and clearances before applying the group. Editing the prompt invalidates the old preview. Press Enter to preview again.

To edit existing geometry, open `examples/rounded-plate.dxf` from the release, run `selectall`, choose Design assistant → Edit selection and enter `diameter 16 margin 30`. Review the new clearances and apply. The same operation is available offline and via the optional model adapter. Only the requested changes are interpreted by the model. The existing geometry stays local.

For persistent four-hole plates choose **Edit selection → Link plate** with the outline and four holes selected. Enter `h=w*0.6 margin=diameter*2` and apply the local preview. Save as ZCAD to retain the link. Try `examples/linked-plate.zcad`, pick one hole, choose Edit selection and preview `w 400 diameter 18`. Height becomes 240 and center margin becomes 36. Linking and unlinking each have an undo step. Formulas run in assistant edits only. DXF exports the geometry.

Open `examples/dimensioned-plate.zcad`, double-click **300** below the outline and type `400`. Press Enter to preview the new width and the formula-driven height of 240. Apply changes updates the geometry and associated dimensions together. To annotate a linked plate, select a member and choose **Design assistant → Edit selection → Add dimensions**. Use the dimension line or context menu to change formatting.

Open `examples/grid-plate.zcad`, pick any hole and choose **Design assistant → Edit selection → Parameters and grid**. The panel previews changes to dimensions, formulas and equal hole spacing across 2–16 rows and 2–16 columns. Try width `400` and diameter `18`. The 3 × 5 example updates to 400 × 240 with X/Y pitch 82/84. Enter fits the view. Apply changes commits one undo step. Save as ZCAD to retain the grid.

Open `examples/angled-plate.zcad` to edit a 3 × 5 grid of 45° slots. Try `aslot 36 12 30` in Local preview or edit a selected slot with `angle -45`. Parameters and grid can remember a template for the current session. After inspection, open Findings to jump directly to a problem. Oblique clearance checks include diagonals and non-adjacent pairs.

Use **Template library** in Parameters and grid to save up to 64 named presets locally across sessions. Filter by name, pin favorites and preview the current or prior version before applying. In a numeric field, press ↑ or ↓ for a step of 1, Shift for 10 or Ctrl for 0.1. Counts step by 1 and formulas stay intact. Open `examples/dense-pitch.zcad` to inspect alternating rows of short pitch dimensions.

Try `slot 36 12` or `vslot 36 12` in Local preview. For a linked array, open `examples/slot-plate.zcad` and choose **Edit selection → Parameters and grid**. Slot length includes the two semicircular ends. Click the hole type button to cycle between round holes and horizontal or vertical slots. Check the green additions, yellow changes and red removals before applying. Changing type replaces the affected holes. References from dimensions or hatches block removal.

In `examples/slot-plate.zcad`, pick one slot, choose **Edit selection**, enter `27` in **Minimum web** and press Enter. Step through 24 shortfalls, then try `10.5` for a passing result. The current limit also flags resize previews locally. **Add dimensions** tries alternative positions around visible linework and warns about remaining overlaps. Try it on `examples/annotation-obstacle.zcad` after picking a hole.

For linked grids, select one feature and choose **Design assistant → Edit selection → Pitch chain** or **Pitch baseline**. Compare `examples/pitch-chain.zcad` and `examples/pitch-baseline.zcad`. Local inspection also locates duplicate lines and circles on the same layer and highlights open polylines for review.

Open `examples/contacts.zcad` and use **Design assistant → Check contacts** to locate four pairs of touching or crossing closed boundaries. Choose **Inspect → Locate next → Preview removal** to compare the IDs of overlapping lines #9 and #10. Esc cancels. **Confirm removal** removes one copy, with Ctrl+Z available. The differently colored circles remain protected. [Illustrated guide](docs/contact-review.png).

For a group, open `examples/checked-copies.zcad`, inspect, locate each eligible pair and choose **Check copy**. Check #2, #3, #5 and #11. **Preview checked (4)** shows all four pairs and the object count change from 12 to 8. **Edit checks** returns to the list. Confirm once to remove the group in one undo step. [Group preview](docs/checked-copies.png).

Open `examples/hole-spacing.zcad` and choose **Design assistant → Hole spacing**. Check circles on the active layer or select circles on one layer with an optional closed polyline outline. At a minimum of 1, the sample has three conflicts and two insufficient positive gaps. Change the minimum to 0.5 and press Enter. The two positive gaps pass. [Hole spacing guide](docs/hole-spacing.png).

At a minimum of 1, locate the first finding, preview moving #3 or #4 and confirm one move. The local assistant checks the proposed hole against circles and the optional outline on the active layer, including unselected geometry. Ctrl+Z undoes one confirmed move. [Hole move guide](docs/hole-move.png).

To compare nearby positions after a blocked move, open `examples/hole-options.zcad`, use a minimum of 1, locate the first issue and preview moving #3. Choose **Find positions #3** and compare the travel distances and projected layer counts before confirming. [Hole options guide](docs/hole-options.png).

For a group edit, add the second position for #3 to the group. Locate the next finding and add the direct move for #5. **Preview group** shows two moves and the layer count dropping from 5 to 2. **Confirm group** records one undo step. [Group move guide](docs/hole-batch.png).

Choose **Drawing health → Hole spacing → Suggest moves** to compare local corrections. On `examples/hole-options.zcad` at minimum 1, both group strategies clear all five findings. **Fewer holes** moves four circles. **Less travel** moves five over a shorter distance. Toggle **Show original** to inspect the unchanged drawing, then edit the proposed group or explicitly confirm it. [Suggestion guide](docs/hole-advice.png).

The GUI also requires `Zan.Ai` from the adjacent SDK. No model service is required for normal operation. See the [Chinese manual](docs/manual.zh.md) or [English manual](docs/manual.en.md) for Focus, local review, preview and optional model configuration. Run `./tests/Workbench.ps1 ./build/win-x64/ZanCAD.exe` with PowerShell 7.4 or later. Add `-Model` to test the consent dialog and structured preview using a Python loopback fixture with a delayed reply and a revised design. It does not send a request to an external provider. Tests use fresh profiles and CPU rendering.

Run `python tests/Viewport.py ./build/win-x64/ZanCAD.exe` on Windows to exercise the CPU viewport cache on 60,000 objects, then on the same drawing with a text label. Pass `--baseline <previous-executable>` with a pre-cache build for a pixel comparison of zoom, pan, empty space and fit. Keep the display size, language resources and DPI fixed for both runs. Outputs stay under `build/viewport-*`.
