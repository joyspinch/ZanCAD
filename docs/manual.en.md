# ZanCAD User Manual

Version: 1.0.0-beta.1

ZanCAD is a 2D CAD application for macOS, Windows and Linux, with a user interface in nine languages. This manual covers installation, basic use, the commands, files, plotting, and how ZanCAD protects your work.

## 1. Installation

| Platform | Package | How to install |
|---|---|---|
| macOS (Apple silicon) | `ZanCAD-<version>-macos-arm64.dmg` | Open the dmg and drag ZanCAD to Applications. Beta builds are signed ad hoc only: the first time, Control-click ZanCAD in Finder and choose Open. |
| Windows (x64) | `ZanCAD-<version>-win-x64.zip` | Extract it anywhere and run `ZanCAD.exe`. Keep `zan_gui.dll`, `zan_image.dll` and the `assets` folder next to the exe. |
| Linux (x86-64, X11) | `ZanCAD-<version>-linux-x64.tar.gz` | Extract it and run `./install.sh`. This installs to `~/.local/share/zancad` and adds a menu entry and a `zancad` command. You can also run `./ZanCAD` from the extracted folder without installing. |

## 2. The window

- **Toolbar:** New, Open, Recent files, Save, the file path field, Export SVG/DXF, Undo/Redo, Zoom extents, About (?), and Language.
- **Tool palette (left):** Draw, Modify, Annotate, and Blocks & hatch tools.
- **Canvas:** the mouse wheel zooms at the cursor; drag with the middle button to pan.
- **Side panel (right):** layers, colours, linetype, lineweight, plot settings, and the properties of the selection.
- **Command line (bottom):** type a command or coordinates and press Enter. While drawing with DYN on, the canvas accepts numeric point input directly.
- **Status bar:** cursor coordinates; GRID, SNAP, ORTHO, OSNAP, POLAR and LWT toggles; the file name and current layer.

## 3. Basics

### 3.1 Entering points

| Form | Meaning | Example |
|---|---|---|
| `x,y` | Absolute coordinates | `100,50` |
| `@dx,dy` | Relative to the last point | `@20,0` |
| `@dist<angle` | Relative polar (degrees, counter-clockwise) | `@50<30` |
| A single number | Distance along the cursor direction | `25` |

Press Enter to finish a command that takes several points (for example a polyline), or Esc to cancel it.

#### Continue a line or polyline

### Check the next segment

While drawing a continuous `L` or `PL` path in 2D model space, an orange segment and ring flag contact with an earlier segment, a retraced interval or a segment shorter than three screen pixels. This zoom-dependent warning does not block drawing.

With DYN enabled, press **F6** to preview a straight segment ending at the first contact along its direction. The green endpoint stays fixed while the pointer moves. Press Enter, Space or click to confirm. Esc or F6 restores the original entry. Backspace steps back after confirmation. Earlier geometry stays intact, so inspection may still flag an endpoint on an earlier segment.

Start `PL` and enter `-40,-30`, `#40,30` and `#-40,30` on the canvas, confirming each. Type `@80,-60` and press F6 before confirming. Compare `(40, -30)` with `(0, 0)`. See `examples/guarded-path.zcad` for the resulting path.

![Original and shortened segment](chain-guard.png)

F6 is available for a straight preview meeting an earlier straight or circular segment. A moving arc, an overlap or a contact at the proposed endpoint is advisory only. Color markers remain available with DYN off. This check covers the active path only. Direct command-line entries and the Close command bypass the preview.

With DYN on and the canvas focused, draw a straight segment using `L` or `PL`. Press ↑ to repeat its length and heading, ← to turn left 90° or → to turn right 90°. Press ↓ to keep the last length and aim with the pointer. A snap sets the heading only. For a 40-unit step aimed at a center 60 units away, the endpoint remains 40 units away. Move off the last endpoint before confirming. Press Esc to release the length and snap directly to the center. Type a replacement length or press Tab to edit the angle. Confirm with Enter, Space or a click. Esc drops the preview. Repetition supports lengths from 0.000001 through 10¹². It pauses during manual entry, grip drags, arc mode, after an arc and while a tracking reference is pinned.

After picking the start point, use Backspace to step back a segment or Ctrl+Z and Ctrl+Y to undo and redo. During dynamic entry, Backspace edits the field and either history shortcut clears the pending input first. Undo stops at the start point. Drawing a different segment drops the redo branch. LINE records each segment independently. PLINE keeps straight and arc segments in a draft until you finish or close it. Exit the command for document history.

Try `examples/chain-plate.zcad`. To draw the profile, start `PL` and enter `0,0` then `@120,0`. Press ← and type `40`. Follow with ←, →, ←, ←, →. Confirm each step with Enter. Run `C` in the command line to close the eight-vertex outline.

On initial acquisition, the nearest object snap wins. At equal distances, endpoints precede centers, intersections and midpoints, in that order. Tab and Shift+Tab still cycle candidates before input starts.

#### Dynamic input on the canvas

Toggle DYN with F12. Start `L` or `PL`, move the pointer into the canvas and type `10,20` for the first point. The status bar shows the proposed point in the current UCS. At subsequent points the two fields default to distance and angle. Use `2*(10+5)<90` for a length of 30 at 90 degrees, `@40/2,-15` for relative offsets or `#50,35` for absolute UCS coordinates. A blank field follows the pointer. The command line keeps its existing coordinate syntax.

Use arithmetic with `+ - * / ( )` and no spaces. Each field accepts up to 48 characters and a result of magnitude at most 10¹². Tab changes fields. Ctrl+A followed by typing replaces a field. Backspace removes a character and Delete clears a field. F3, F7, F8, F9 and F10 keep the values. Switching DYN off clears them.

Press Enter, Space or click to accept the point. Correct highlighted values before committing. Esc clears the entry, then any temporary references, then the command. Empty steps are skipped. During a 2D grip drag, Esc or releasing the mouse with an invalid expression cancels the drag.

**Input recovery.** Enter `10/0`, switch to the angle field and enter `90`. Press Enter to return to the invalid length. Use Ctrl+A and type `２０×２` to keep the angle and set the length to 40. From the world origin, accept this point and enter `＠１２，−４` for a final point of `(12,36)`. Full-width digits, operators and `× ÷ −` work on the canvas. Truncating the display of a long expression preserves its full value.

**Dense snaps.** Tab and Shift+Tab cycle in opposite directions. A chosen point stays selected if it briefly becomes the only candidate. Leaving its range or the canvas releases it. Releasing the middle mouse button refreshes snapping immediately.

**Navigate a selection.** In 2D model space, select objects and enter `ZS` or `ZOOM S`. You can also click **Zoom selection** when space permits. The view fits visible selected objects with finite bounds, excluding construction lines and rays. A single point is centered at the current scale. Use `ZP` or `ZOOM P` to step back without clearing your selection.

Each drawing keeps up to 32 views for the session, independently of drawing undo. A middle-button drag counts as one step. Wheel events less than 350 ms apart form a single step. Zoom window (`ZW`) and zoom extents (`ZE`) also add views. Exit paper space, block editing, plot preview or temporary assistant navigation before using `ZS` and `ZP`.

**Edit a dimension.** With the assistant closed, select one dimension and click **Edit dimension**. A linked dimension opens a local preview. Other dimensions open the standard editor. For a plate with `h=w*0.6`, change the width from 300 to 400 and press Enter. Review the new height of 240 and the hole positions before applying. Cancel to keep the drawing as it was. [Illustrated example in Chinese](view-navigation.png).

**Large drawings.** In software rendering, a zoomed-in 2D world-coordinate view can reuse nearby geometry for drawings of at least 4,096 lines, circles, arcs or zero-width polylines. Moving beyond the cached region refreshes it. Text, blocks, hatches, wide polylines and style previews retain full-scene rendering. Saving and exporting still use the entire drawing.

**Selection shortcut.** In 2D model space select circles on one layer, optionally with one closed polyline. For a single circle include the outline. With the assistant closed and enough room on the command bar, click **Hole spacing** to check the selection locally. The check validates the outline and leaves the drawing unchanged. [Illustrated example in Chinese](input-focus.png).

To reproduce `examples/dynamic-plate.zcad`, start `PL` in a blank world-coordinate drawing. Enter each item separately on the canvas, then use `C` in the command line to close the outline.

```text
0,0
3*60<0
@50<90
@-30,30
@-45,0
@0,-18
@-30,0
@0,18
@-45,0
#0,50
```

Run `C` three times for circles. Use `25,25` and `16/2<0`, then `180-25,25` and `4*2<0`, then `180/2,30` and `16<0`. The example contains a closed polyline and three ordinary circles.

#### F11 temporary references and alignment

Start `L` or `PL` in 2D model space. Hover over an object snap such as an endpoint, midpoint or center and press **F11** to mark it without placing a point. Enable object snaps with F3 if needed. Use Tab or Shift+Tab to choose among nearby candidates before pressing F11.

- **Align in empty space.** Approach a horizontal or vertical UCS guide from either of the two references. Click when the dashed teal guides meet. A guide engages within 8 screen pixels and releases beyond 11. Object snaps and active polar rays take precedence. Ortho only permits alignment along the free axis.
- **Offset from a feature.** The ring marks the latest reference. With DYN on, type `@-10,25`, `@20<90` or a distance on the canvas to measure from the ring. `#15,25` remains absolute in the current UCS. A line still starts at the last accepted point. Mouse alignment also works with DYN off.
- **Change or clear.** Press F11 on a marked snap to remove it. A third reference replaces the oldest. Clear any typed entry with Esc first. Esc or Shift+F11 then clears the references. Accepting one point consumes them. They create no objects, export geometry or undo records.

**Exercise.** Open `examples/dynamic-plate.zcad` in world coordinates with object snaps and DYN on, Ortho and Polar off. Start `L`. Press F11 on the left shoulder `(0,50)` and the upper right corner of the notch `(105,80)`. Click below the notch at the projected intersection `(105,50)`. Press F11 on the right hole center `(155,25)`, type `@-10,25` and press Enter. Type `@0,-10`, press Enter and finish with Esc. The two segments pass through `(105,50)`, `(145,50)` and `(145,40)`. Compare the result with `examples/tracked-plate.zcad`.

### 3.2 Selecting

- Click an object to select it. Shift-click adds to the selection.
- Drag left to right for a **window**: only objects entirely inside are selected.
- Drag right to left for a **crossing** box: anything it touches is selected.
- `ALL` selects everything.

### 3.3 Undo

`U` or Ctrl+Z undoes, and `REDO`, Ctrl+Y or Ctrl+Shift+Z redoes, up to 200 steps. Layer changes, including switching the current layer, can be undone too.

## 4. Commands

Short forms are in parentheses. Commands are not case-sensitive.

### Draw

| Command | Description |
|---|---|
| `LINE` (`L`) | Lines, one after another; `C` closes the shape |
| `PLINE` (`PL`) | Polyline, with arc segments |
| `RECT` (`REC`) | Rectangle from two corners |
| `CIRCLE` (`C`) | Circle from centre and radius |
| `ARC` (`A`) | Arc through three points |
| `TEXT` (`T`, `DT`) | Text, multi-line and rotated. `TH <height>` sets the text height |

### Modify

| Command | Description |
|---|---|
| `MOVE` (`M`) / `COPY` (`CO`) | Move or copy (copy places repeatedly) |
| `ROTATE` (`RO`) / `SCALE` (`SC`) | Rotate; scale by factor or by reference |
| `MIRROR` (`MI`) | Mirror |
| `ERASE` (`E`) | Erase |
| `TRIM` (`TR`) / `EXTEND` (`EX`) | Trim or extend. An object with no cutting edge is deleted when picked |
| `OFFSET` (`O`) | Offset lines, circles, arcs and polylines |
| `FILLET` (`F`) / `CHAMFER` (`CHA`) | Fillet or chamfer two lines. Enter chamfer distances as `6` or `6 4` |
| `BREAK` (`BR`) | Break an object |
| `EXPLODE` (`X`) | Explode polylines, dimensions and blocks |
| `ARRAY` (`AR`) | Rectangular array |

### Annotate

| Command | Description |
|---|---|
| `DIMLINEAR` (`DLI`) | Linear dimension; horizontal or vertical is picked automatically |
| `DIMALIGNED` (`DAL`, `DIM`) | Aligned dimension |
| `DIMRADIUS` (`DRA`) / `DIMDIAMETER` (`DDI`) | Radius or diameter dimension |
| `DIMANGULAR` (`DAN`) | Angular dimension |
| `DIMSTYLE` (`DS`) | Dimension style: `txt` (text height), `asz` (arrow size), `exo`, `exe`, `dec` (decimal places), and `scale N` (overall scale, DIMSCALE) |

### Blocks and hatching

| Command | Description |
|---|---|
| `BLOCK <name>` (`B`) | Define a block from the selection |
| `INSERT <name> [scale] [angle]` (`I`) | Insert a block |
| `BLOCKS` | List the blocks |
| `HATCH [pattern] [scale] [angle]` (`H`) | Hatch the selected closed polylines or circles. Patterns: `SOLID`, `ANSI31`, `ANSI37`, `NET`, `LINE`. Inner loops become holes |

### Layers and styles

| Command | Description |
|---|---|
| `LAYER <name>` (`LA`) | Make a layer current, creating it if needed (set colour, visibility and lock in the side panel) |
| `LT <linetype>` / `LW <lineweight>` | Current linetype or lineweight; also applied to the selection |
| `LTS <scale>` | Global linetype scale |
| `LWT` | Show or hide lineweights |

### Drafting aids and view

| Command | Description |
|---|---|
| `OSNAP end,mid,cen,qua,int,per,tan,nea,ins` (`OS`) | Choose object snap modes |
| `POLAR <angle>` | Polar tracking increment |
| `GRID` / `SNAP` / `ORTHO` | Grid, grid snap, ortho |
| `ZOOM` (`Z`) | Zoom; `ZE` zooms to the extents |
| `PAN` (`P`) | Pan |

### Files and application

| Command | Description |
|---|---|
| `NEW` / `OPEN <path>` / `SAVE <path>` | New, open, save. Without a path, the path field in the toolbar is used |
| `SVG [path]` / `DXF [path]` | Export SVG or DXF |
| `RECENT [n]` | List recent files, or open the n-th |
| `AUTOSAVE <minutes>` | Autosave interval, 0–120 (0 turns it off; default 2) |
| `LANG <code>` | Interface language: `en`, `zh`, `zh-TW`, `ja`, `ko`, `de`, `fr`, `es`, `ru` |
| `ABOUT` / `VERSION` | Version, settings folder and crash report location |
| `HELP` | Command help |

## 5. Files

- **`.zcad`:** ZanCAD's own format (JSON text). It keeps layers, blocks, the dimension style and sheets.
- **DXF import:** ASCII DXF from R12 to R2018, including GBK-encoded Chinese files. Unsupported objects are skipped and listed on the command line after opening.
- **DXF export:** R12, readable by virtually any CAD program. DXF R12 has no lineweights, so they are lost on export.
- **Opening DWG:** install the free ODA File Converter first ([download](https://www.opendesign.com/guestfiles/oda_file_converter); it is installed separately and not included with ZanCAD). Then open DWG files like DXF files; ZanCAD converts them to DXF in the background and imports the result. If the converter is in a non-standard folder, point to it with `DWG CONVERTER <path>`; `DWG` shows the current status. DWG files can be opened but not saved; save as `.zcad` or DXF.
- **SVG export:** for web pages and documents.

**Safe saving:** ZanCAD writes to a temporary file, reads it back to check it, and only then replaces the original, so a failed save never damages your drawing. If the target file exists and is not the drawing's own file, ZanCAD asks before replacing it.

## 6. Plotting and PDF

Use the Plot section of the side panel or these commands:

| Command | Description |
|---|---|
| `PS` / `PAGESETUP` | Page setup (no arguments shows the current settings): `PS paper A3` (A4–A0, Letter, Legal, Tabloid), `PS orient landscape\|portrait`, `PS scale fit\|1:50`, `PS style color\|mono\|gray`, `PS area extents\|window`, `PS title <title>`, `PS by <author>`, `PS tb on\|off` (title block) |
| `PREVIEW` | Show the paper, border and title block on the canvas |
| `PDF [path]` / `PLOT` | Export the current sheet as a vector PDF |
| `PLOT ALL` | Export every sheet into one multi-page PDF |
| `PRINT` | Send to the system's default printer |
| `LAYOUT new\|<name>\|list\|delete` | Manage sheets; each sheet has its own plot settings and area |

Chinese, Japanese, Korean and Cyrillic text in PDFs uses the standard Adobe fonts that PDF viewers provide, rather than embedded font files. Acrobat, Chrome and macOS Preview display them correctly.

## 7. Protecting your work

- **Unsaved changes:** New, Open, or closing the window with unsaved changes asks whether to Save, Don't save, or Cancel.
- **Autosave:** every 2 minutes ZanCAD saves a recovery copy of the drawing (change this with `AUTOSAVE`). It never overwrites your own file.
- **Crash recovery:** if ZanCAD did not close normally, it offers to recover at the next start. Recover opens the autosaved copy, Discard deletes it, and Later asks again next time. A recovered drawing is marked as modified, so check it before saving.
- **Where files are kept:**

| What | Where |
|---|---|
| Settings (language, recent files) | `~/.zancad/settings.json` (Windows: `%USERPROFILE%\.zancad`) |
| Autosave and recovery files | `~/.zancad/recovery/` |
| Crash reports | macOS: `~/Library/Caches/Zan/logs`; Linux: `~/.cache/zan/logs`; Windows: `%LOCALAPPDATA%\Zan\logs` |

When reporting a problem, please attach the crash report and the drawing involved.

## 8. License

ZanCAD is free and open-source software licensed under the MIT License (`LICENSE`).

## 9. Updates

ZanCAD checks for a new version at most once a day; no drawings or personal data are sent. When one is available it asks first, and only downloads after you click Update. Installing needs a restart, and ZanCAD asks you to save unsaved drawings first. You can also click Check for updates in the About window.

| Command | Description |
|---|---|
| `UPDATE` | Check for updates now |
| `UPDATE CHANNEL STABLE` / `UPDATE CHANNEL BETA` | Choose the stable or beta channel |
| `UPDATE OFF` / `UPDATE ON` | Turn automatic checks off or on (for offline computers or ones that must stay on a fixed version) |
| `UPDATE INSTALL` | Install an update that has already been downloaded |

When ZanCAD runs directly from the dmg, or is installed in a folder you can't write to, it only tells you where to download the new version.

## 10. FAQ

**macOS says the developer cannot be verified.** Beta builds are not notarized by Apple. Control-click ZanCAD in Finder, choose Open, and confirm once.

**Why is there no file dialog?** In this version you give file paths in the toolbar's path field or with `OPEN`/`SAVE <path>`; `~/` means your home folder. Recent files can be opened from the toolbar drop-down.

**Some objects are missing after opening a DXF.** The command line lists the object types that were skipped. Paper-space objects and a few complex object types are not supported yet.

**How do I change the language?** Use the language drop-down at the top right, or `LANG <code>`. The change takes effect immediately and is remembered.

## Drawing workspace and design assistant

New profiles start with a large viewport and a persistent command input. History and Properties toggle the corresponding panels. Focus or Ctrl+0 temporarily hides the ribbon and auxiliary panels. Toggle it again to restore the previous layout. Existing saved layouts are retained.

Selection tools, options and suggestions share the command row so the viewport stays still during selection. Narrow windows show fewer shortcuts. In Select, hover overlapping objects and use Tab or Shift+Tab to cycle before clicking. While drawing, Tab and Shift+Tab cycle nearby snaps in either direction. Small pointer movements retain the chosen snap. During numeric input, Tab switches fields. A `250+` box preview limits highlights, while selection on release uses the entire box. A 2D grip drag previews a copy. Esc drops that copy without touching undo or redo.

In idle 2D model space, open Design assistant and choose Inspect. Inspection uses the selection, or visible 2D entities when nothing is selected. Infinite lines and 3D solids are excluded. Inspect reports extents, circle counts, degenerate lines, invalid radii, repeated vertices, nearly closed polylines and possible endpoint gaps. The default gap limit is 0.5 drawing units. Endpoint pairing is a heuristic. Review junctions and partial selections carefully. Locate next zooms to a finding. Locate previous cycles backwards when there are multiple results. Editing the gap limit clears the report and bridge preview. Press Enter to inspect again. Preview bridge offers one additional line between two eligible objects on the same editable current layer. Apply and inspect again. Use Ctrl+Z to undo.

Local preview accepts `circle radius [x y]`, `rect width height [x y]` and `plate width height diameter margin [x y]`. The optional world origin defaults to (0,0), the center of a circle or the lower left corner of a rectangle. `plate 300 180 14 25` creates a closed rectangular outline and four equal holes. Margin is measured to each hole center. Dimensions are in drawing units. New plates start with independent entities. You can link them later in Edit selection. Preview requires WCS and a visible, unlocked current layer. Apply commits the group as one undo step. Esc or Cancel discards the preview.

For four true quarter arcs use `roundrect width height corner [x y]` or `roundplate width height diameter margin corner [x y]`. The corner radius must leave at least 0.000001 of straight edge on each side. Length inputs range from 0.00001 to 1,000,000. Hole center offsets reference the bounding rectangle. The preview shows the minimum hole-to-outline distance including arcs and minimum separation between hole walls. `roundplate 300 180 14 25 12` gives clearances of 18 and 116. Contact and overlap are rejected. Check process-specific allowances separately. Editing the request discards any pending plan and ignores any late model reply. Press Enter to preview local parameters again.

Open `examples/contour-review.zcad` with no selection and choose **Inspect**. Pick a row in the findings list. The view highlights both segments and rings the contact point or the midpoint of a retraced interval. Press Esc to leave the review.

| Object | Segments | Marker | Geometry |
|---|---|---|---|
| #1 | 1 / 3 | 45, 30 | Crossing diagonals |
| #2 | 1 / 2 | 140, 30 | A semicircle meets the next line again beyond their shared endpoint |
| #3 | 1 / 2 | 250, 0 | A line goes back over 40 units of the preceding segment |

![Located contour findings](contour-review.png)

The local check reports up to 32 contacts per polyline and indicates truncation in the summary. The illustration shows three of the five findings. Use the next page to inspect the remaining entries, including the return to the interior of segment 1 on object #3. Segment numbers start at 1. It covers line and circular arc crossings, touches and retraced straight intervals. Shared endpoints alone, coincident arc overlaps and crossings between separate polylines are outside this check. Edit manually and inspect again. With F3 and Intersection enabled, you can snap to individual contacts within one polyline and use Tab to cycle coincident candidates. Use Endpoint at ordinary corners and the closing seam. The midpoint marker on a retraced interval is for review only.

Inspect also flags same-layer lines with identical endpoints in either direction and circles with identical centers and radii. Color and line style may differ. Duplicate checks are independent of the gap tolerance. An open polyline with at least three vertices and endpoints farther apart than the gap limit receives an advisory. Intentional openings and boundaries closed by other objects can appear here. Navigate by object ID to check them locally. Wider openings are advisory only.

#### Hole spacing and outline margins

Open `examples/hole-spacing.zcad` in 2D model space. Finish the active command and choose **Design assistant → Hole spacing**. The session minimum starts at 1 drawing unit. Enter a value from 0.000001 to 2000000 and press Enter or **Recheck**. This value is independent of gap inspection and linked plate settings.

1. Eight holes and one outline yield three contacts or conflicts and two positive gaps below the minimum. **Locate next** starts at the smallest margin. Use **Findings** to jump directly to a pair.
2. For #3 and #4 the center distance is 10 and the two radii sum to 12, giving a margin of −2. At a minimum of 1 the centers need a separation of 13 if both radii stay fixed. The shortfall is 3. Hole #2 extends beyond the outline by 1. Holes #5 and #6 touch.
3. Page two lists a gap of 0.5 between #7 and #8 and an edge margin of 0.75 at #9. Change the minimum to 0.5 to clear stale results. Press Enter. Both positive gaps now pass. Esc or **Back to assistant** exits.

![Signed hole margins in the Chinese interface](hole-spacing.png)

The check treats visible circles as holes on the active layer. A selection restricts inspection to selected visible geometry on one layer. Include at most one simple closed polyline as an outline, with straight or circular segments. Select at least two circles to check spacing alone, or include an outline with a single circle. Other geometry is skipped. Blocks are not expanded. Select a smaller scope when other closed polylines are present.

Hole clearance is center distance minus both radii. Edge clearance is signed distance to the closest point of the outline minus the hole radius. A center outside the outline has negative distance. A dash means no measurement is available. Touching or overlapping features are counted separately from insufficient positive gaps. Equality passes within a tolerance of 1e−9 drawing units. A shortfall measures the difference from the requested minimum and does not prescribe a movement direction.

This read-only local check supports up to 1000 circles and 512 outline vertices. Totals include all measured violations. The list shows up to 128 results in ascending order of clearance. Verify that the selected objects represent the intended holes and outline.

#### Preview and confirm a single hole move

1. In the original sample, set the minimum to 1 and choose **Locate next**. Preview moving #3 left by 3 units. The yellow circle shows the proposed position. A line connects the original and new centers.
2. Choose **Back to finding** and preview moving #4 instead. Verify ΔX = 3 and ΔY = 0. Choose **Confirm move** to shift its center from (40, 40) to (43, 40). Four findings remain.
3. Locate the next finding and preview moving #2 right by 2 units. Confirm to leave three findings. Ctrl+Z undoes just this last change. Recheck to see four findings again.

![Hole move previews in the Chinese interface](hole-move.png)

Esc exits the preview. Changing the minimum invalidates it. The operation preserves the ID, radius and style. The first preview tries the line of centers or the nearest boundary direction. Use **Find positions** if this move is blocked, the centers coincide or the center lies on the outline. Check that concentric circles really represent separate holes before moving them.

#### Compare nearby positions

1. Open `examples/hole-options.zcad`, choose **Design assistant → Hole spacing**, set the minimum to 1 and locate the first finding. Preview moving #3. The straight move would conflict with #2 and cannot be confirmed.
2. Choose **Find positions #3**. The yellow circle shows the proposed position. Use **Next option** and **Previous option** to compare the two sides and the travel distances. The predicted number of findings on the whole layer drops from 5 to 3. This count includes unselected visible holes. After confirmation, the list returns to the original selection scope.
3. Choose the second option and verify the manufacturing requirements before pressing **Confirm move**. The new center clears both #2 and #4. Ctrl+Z undoes the move. **Back to finding** or editing the minimum discards the preview.

![Two nearby hole positions in the Chinese interface](hole-options.png)

The search radius is the larger of the hole diameter and four times the shortfall. Projections, intersections of up to 12 nearby clearance boundaries and directions every 15° supply candidates. After checking the real geometry, the assistant shows up to four directions separated by about 30° or more. **Shortest found** compares the available candidates. A shorter feasible displacement may exist. If the search returns no options, try a different hole or adjust manually.

Both preview and confirmation check the moving hole against visible circles and at most one closed outline on the entire active layer, including unselected objects. Multiple outlines and scopes over the inspection limits block moves. Other layers, blocks, individual lines and slots are outside this check. Verify manufacturing requirements and other geometry before confirming.

Moves require WCS and an editable active layer. Each destination coordinate must be within ±1 billion drawing units. Linked plate holes, holes referenced by dimensions or associative hatches, and drawings with constraints or dynamic fields are protected. Models cannot trigger this operation.

#### Move several holes together

1. Reopen `examples/hole-options.zcad`. For the first finding choose the second nearby position for #3, then **Add to group**. Open **Findings** to see a check mark beside each chosen finding.
2. Locate the next finding, preview moving #5 and add it to the group. Choose **Preview group (2)**. Verify the IDs, yellow circles and center lines. Moving #3 resolves two findings. Moving #5 one unit left resolves another. Total travel is approximately 7.509385 drawing units. The full layer count drops from 5 to 2.
3. **Back to finding** keeps the group. Locate a checked finding and choose **Remove move**, or preview another option and select **Replace move**. **Clear group**, editing the minimum, rechecking, changing the selection and leaving the check all discard choices.
4. In the group preview choose **Confirm group**. The drawing and every destination are checked again before any write. Ctrl+Z undoes the entire group. Ctrl+Y redoes it.

![Two-hole preview in the Chinese interface](hole-batch.png)

Choose up to 16 holes, one move per hole and per finding. Every destination must clear the original drawing independently and must also clear all other destinations. A conflict identifies both holes and leaves the previous group intact. Moves that rely on another hole vacating its position are excluded. Verify other layers and assembly requirements before machining.

#### Drawing health and suggested moves

Open `examples/hole-options.zcad` in 2D model space. **Design assistant → Drawing health** summarizes duplicates, gaps, other geometry issues, contacts between closed contours and hole spacing. Choose a check to inspect its findings. Checks use the selection when present. Otherwise general inspection and contact checks cover visible 2D geometry, while hole spacing uses the active layer. Categories can overlap. An unavailable spacing check displays the reason.

Choose **Hole spacing**, set minimum web to 1 and select **Suggest moves**. Yellow circles show proposed positions over the original drawing. The lower left shows the current strategy and the switch button names the next one.

| Strategy | Holes moved | Total travel | Remaining layer findings |
| --- | ---: | ---: | ---: |
| Fewer holes | 4 | 8.259385 | 0 |
| Less travel | 5 | 5.25 | 0 |
| Shortest single move | 1 | 0.25 | 4 |

The first two strategies prioritize resolving more layer findings. Ties favor fewer moved holes or shorter travel respectively. The third selects one short move. **Show original** keeps the camera fixed and hides confirmation until **Show moves** restores the overlay. **Back to finding** discards the suggestion. **Edit group** transfers it to the checklist. Clear any manual choices to enable suggestions again. Only **Confirm group** writes the drawing. Ctrl+Z undoes the group in one step.

![Comparing the three strategies in Chinese](hole-advice.png)

The search starts with up to 16 worst findings. It considers either hole in a pair, moving only the hole for outline issues. A blocked direct move can supply up to two nearby alternatives per side. Each step retains up to 32 combinations. Nested and concentric circles are excluded. This bounded search cannot guarantee a global optimum. Benefits are verified on the full active layer including unselected visible circles, counting each pair once. Check machining and assembly requirements separately.

**Review moves** works offline. With a model configured, the dialog also lists the destination, model and proposed counts. Only choosing **AI explanation** sends the before, after and moved counts with a fixed instruction and UI language. Drawing files, coordinates, IDs and annotations stay local. Replies appear as text only. Ranking and confirmation stay local and work offline.


#### Contact pairs and duplicate removal

Open `examples/contacts.zcad` and choose **Design assistant → Check contacts**. The ten closed contours yield four pairs. Use the findings list to locate both objects and one contact per pair. Circles #2 and #3 touch at (32, 30). Circle #4 crosses the right edge of #1. Check design intent before making changes.

This local check compares visible circles and closed polylines on the same layer, including bulged arcs, common vertices and shared edges. Both objects must be selected if a selection exists. Blocks are skipped. Nested loops with clearance are allowed. Inspect handles identical circles separately. The numerical witness tolerance is 1e-8 drawing units, independent of the gap limit. The scan reports up to 128 pairs and stops after 500,000 candidate comparisons. Narrow the selection if the summary indicates partial results.

Choose **Inspect**, locate #9 and #10, then select **Preview removal**. Verify the IDs. The two lines have opposite directions and the same geometry. Esc cancels. **Confirm removal** removes #10 in one undoable operation. Use Ctrl+Z to undo and Ctrl+Y to redo. Inspect again for another pair. Circles #11 and #12 differ in color and are protected.

Removal requires WCS, the active editable layer, exact line or circle geometry and matching color, linetype, lineweight and annotative settings. The first object in the report stays. A dimension, hatch or plate referencing the second object blocks removal. Drawings with constraints or dynamic fields remain review-only for this operation. Confirmation rechecks the document, selection, objects and references. Model responses cannot request removal.

![Contact and removal preview in the Chinese interface](contact-review.png)

#### Remove checked copies together

Open `examples/checked-copies.zcad` and choose **Design assistant → Inspect**. The drawing contains 12 objects and six duplicate findings. With multiple duplicate findings, locate an eligible pair to see **Check copy**. All items start unchecked.

1. Check #2, #3 and #5. The findings list opens automatically. Each check appears next to its finding. The first two copies share survivor #1.
2. On page two, #7 is protected by its different color. Leave #9 unchecked and check #11. **Preview checked (4)** shows the total drawing count change from 12 to 8, including objects outside the selection.
3. Check the keep and remove IDs in the paged preview. Click a pair to zoom in and click it again to fit the group. Confirmation always applies to the entire checked group. Use **Edit checks** to revise the set before previewing again. Esc cancels the whole operation.
4. **Confirm removal (4)** removes only #2, #3, #5 and #11. Inspect again to see the two remaining pairs. Ctrl+Z restores the group and Ctrl+Y reapplies it.

The same protection rules apply to single and grouped removals. Checks leave the drawing selection intact. If any binding or reference fails validation, the entire operation stops before editing the drawing. This operation runs locally.

![Checked copies in the Chinese interface](checked-copies.png)

Open `examples/review-copies.zcad` and inspect all five objects. Look for three findings, a reversed line pair, a coincident circle pair and an open polyline.

### Review several shapes together

In Design assistant enter `rect 120 80; circle 6 20 40; circle 6 100 40; circle 6 60 40` and press Enter. The four steps describe a closed rectangle and three circles. Use ‹ to wrap from the first step to the last. Choose **Exclude step** to remove the middle circle from the preview. Check for 3/4 included steps and compare `examples/steps-plate.zcad`. **Only this step** isolates a shape and **Include all** restores the group. Apply requires at least one included step. Esc cancels and restores the view. Ctrl+Z after Apply removes the group together.

Separate 2–8 independent creations with semicolons. The input limit is 1024 characters. Each shape follows the single-shape origin and dimension rules. Correct invalid steps before reviewing the group. The same controls handle model proposals for independent shapes. No constraints or links are inferred between steps. Edit selection remains a separate operation.

### Review geometry before creating objects

Try `rect 120 80; circle 6 20 40; circle 6 32.25 40; circle 6 118 40` in an empty drawing. **Minimum clearance** defaults to 0.5 drawing units. **Locate** fits the pair with a gap of 0.25. **Next risk** selects the circle crossing the right edge. Exclude step 4 and set the limit to 0.25. Equality passes. Compare `examples/clearance-preview.zcad`. The session limit accepts 0–1000. Zero still checks duplicates, contact and overlap.

Local and AI creation previews compare included steps with each other and supported objects on the current layer. The check treats circles and standard slots as holes, and standard axis-aligned rectangular outlines in assistant vertex order as frames, including equal rounded corners. Existing objects appear by ID. Review warnings before committing intentional overlaps. A plus sign means the scan stopped early. Separate objects have no inferred ownership. Check other layers, lines, arbitrary polylines, block contents and manufacturing requirements separately.

### Batch properties

Select objects in 2D model space and choose **Design assistant → Batch properties**. Each of layer, color, linetype and lineweight starts at Keep, with the current value or Mixed values. Try `selectall` in `examples/grid-plate.zcad`. **Center lines** sets cyan, Center and 0.25 mm. **ByLayer** restores layer inheritance for those three fields. Both retain your destination layer choice. **Reset** clears all four choices.

Changed objects use the proposed style and the current LWT setting. **Show original** temporarily hides Apply and restores the previous appearance. **Show preview** brings back the staged result. The summary counts each affected object once and gives a separate count per field. Apply is available only for actual changes. Compare `examples/batch-plate.zcad` after applying. Enable LWT to see lineweights. Use visible, thawed, unlocked layers. Select every plate member to move a linked plate. The current drawing layer stays unchanged. Switch to the destination layer before resizing the plate. Preview again after changing the selection or drawing. Esc cancels and Ctrl+Z undoes the whole batch.

Toggle LWT while reviewing a batch to compare stroke widths without losing your choices.

### Edit selection

Open `examples/rounded-plate.dxf`, run `selectall`, open Design assistant and click Edit selection. Enter `w 340 diameter 16 margin 30 corner 15` and press Enter. Review the dimension changes and overlay, then choose Apply changes. Ctrl+Z undoes the full edit. Cancel exits edit mode and restores the previous creation prompt. Changes preserve entity IDs, order, layers and styling. Each new edit measures the current geometry again.

Use `r` or `diameter` for a single circle. Use `w` and `h` for a rectangle and `corner` for an existing rounded rectangle. A four-hole plate also accepts `diameter` and `margin`. Specify only the absolute dimensions you need. The circle center or lower left bounding corner stays fixed. The outline must be an axis-aligned closed zero-width polyline with square corners or four equal quarter arcs. The four holes must have equal diameters and symmetric offsets to their adjacent edges. Use WCS and the current editable layer. Edit constrained objects through their constraints.

For an unlinked plate, select the outline and all four holes together for clearance checks. A single circle or outline is edited independently. Changes to the drawing or selection invalidate a pending edit.

### Save plate dimensions and formulas

1. Select the outline and four holes. Choose Design assistant → Edit selection → Link plate. The link takes effect immediately and has its own undo step. Canceling a later preview leaves the link intact.
2. Enter `h=w*0.6 margin=diameter*2`, press Enter and choose Apply changes. You can save a formula even when its result equals the current dimension.
3. Save as **ZCAD** and reopen, or open `examples/linked-plate.zcad`. Pick one hole or the outline and choose Edit selection. Check the Linked plate label and formulas. Enter `w 400 diameter 18`. The preview should show a 400 × 240 plate with diameter 18 and center margin 36. Apply updates the plate and preserves your pick. Ctrl+Z restores dimensions and formulas together.

Reference `w`, `h`, `diameter`, `margin` and an existing `corner` on the same plate. Use `+ - * /` and parentheses. Keep expressions free of spaces and separate assignments with spaces. Dependencies resolve in any order. Cycles, unknown names, division by zero and invalid geometry block the preview. Enter an explicit value locally, such as `h 240`, to replace one formula with a fixed dimension. AI can propose numeric changes to independent dimensions. Stored formulas are applied locally. Review the entered text before confirming any model request.

Formulas run during assistant edits. Ordinary edits can break symmetry or conflict with a saved formula. Undo the edit or pick a member and choose Edit selection → Unlink plate. Unlinking immediately removes all formulas and keeps the current geometry. Deleting a member also drops its link. Both actions support undo. **DXF carries geometry only. Keep the ZCAD original.**

### Edit an array of holes

1. Open `examples/linked-plate.zcad`, pick one hole or the outline and choose **Design assistant → Edit selection → Parameters and grid**. To start with an ordinary four-hole plate, first select the outline and four holes and choose Link plate.
2. Set Rows to `3` and Columns to `5`. The live preview shows 15 holes in a 300 × 180 plate. With diameter 14 and center margin 28, the X and Y pitches are 61 and 62. Minimum clearance between holes is 47. Rows run along Y and columns along X. Each axis supports 2 to 16 equally spaced positions.
3. Enter values or formulas using `w`, `h`, `diameter`, `margin` and, for a rounded plate, `corner`. Replacing a formula with a number fixes that dimension. Press Enter to fit the preview, then choose Apply changes. Back to text, Cancel and Esc discard the pending panel changes.
4. Save as ZCAD or open `examples/grid-plate.zcad`. Pick any hole and change width to `400` and diameter to `18`. With the original formulas, height becomes 240 and margin becomes 36. Pitch changes to 82 and 84, leaving 64 between holes. One undo restores the previous state.

Changing the counts keeps the four corner holes and holes at matching fractions of both spans. New holes inherit the lower left hole style. Check the removal count before applying. A dimension or hatch referencing a hole to be removed blocks the edit. Counts are local panel inputs. Text edits, dimension edits and numeric AI proposals keep the existing counts. Save in this version of ZCAD to retain the array. Older versions and DXF may preserve only geometry. Verify manufacturing allowances separately.

### Slots and hole types

Open `examples/slot-plate.zcad`, select any hole and choose **Design assistant → Edit selection → Parameters and grid**. The sample has 3 rows and 5 columns of horizontal slots, 35 long by 14 wide. Overall length includes both semicircles. The straight segments are 21 units long.

- **Dimensions**. The `length` field accepts a number or formula. `diameter` controls slot width. With the sample rule `diameter*2.5`, changing plate width to 400 and slot width to 18 gives length 45 and margin 36. A local edit such as `length 40 diameter 16` replaces the length formula with a number.
- **Hole type**. Click the type button to cycle through round holes, horizontal slots and vertical slots. Converting circles starts with `diameter*2`. Switching between circles and slots replaces holes with new IDs, keeping the outline and matching hole styles. References from dimensions or hatch boundaries block replacement. Returning to circles removes the length rule. First revise other rules that depend on `length`.
- **Preview**. Green shows additions, yellow shows moved or resized objects and red shows removals. Counts appear at the top left. Check edge and hole clearances. Esc cancels. Apply changes creates a single undo step.
- **Dimensions on the drawing**. Add dimensions creates overall width, height and the lower left slot width. Double-click its width label to resize all slots. Use the panel to edit overall slot length. AI may propose explicit numeric edits. The local panel controls existing hole types, orientations, counts and formulas.

Use Local preview to create geometry. Optional trailing coordinates default to `0 0`.

| Input | Result |
|---|---|
| `slot 36 12 100 50` | Horizontal slot, overall length 36 and width 12, centered at (100, 50) |
| `vslot 36 12` | Vertical slot centered at the origin |
| `slotplate 300 180 14 28 35` | Square-corner plate with four horizontal slots. Supply width, height, slot width, center margin and overall slot length, then optional lower left X and Y |
| `vslotplate 300 180 14 28 35` | Four vertical slots |

Select the outline and all four slots and choose Edit selection → Link plate before expanding the array. For rounded corners, start from `grid-plate.zcad` and convert the holes. Use equal slots with a common angle. A slot is a closed polyline with two lines and two semicircles. DXF carries geometry. Recognition relies on the generated vertex order and winding. Keep the ZCAD original to preserve links.

### Angled slots, templates and findings

Try `aslot 36 12 -30 100 50` for a single slot centered at (100, 50). Use `aslotplate 300 180 14 28 35 45` for four slots at 45°. Both commands take an optional final X and Y pair. Plate coordinates refer to the lower left corner.

Open `examples/angled-plate.zcad` and pick a slot. Under **Edit selection → Parameters and grid**, enter an angle from −360 to 360 degrees, counterclockwise from world X. Angles repeat every 180°. Local text edits accept `angle 30`. Rotation preserves IDs and pitch references. New slot widths use aligned dimensions. For a fixed width from an older drawing, remove the fixed label and run Add dimensions before rotating. Check label placement after editing. Model resize proposals keep the local angle and formulas.

**Remember template** stores the current fields and rules in one session slot. Use **Load template** on a linked plate of the same corner type to preview the values at its own origin. The minimum clearance stays local to the target. Review before applying. **Restore values** reloads the current drawing's fields. Closing the application clears the template.

In a numeric parameter field, ↑ and ↓ change the value by 1. Hold Shift for 10 or Ctrl for 0.1. Row and column counts always step by 1 within 2–16. Formula fields keep their expressions. With `h = w*0.6`, raising width from 300 to 301 gives a preview height of 180.6.

**Template library** saves up to 64 named presets across sessions in `.zancad/plate-templates.json` under the user directory. Names take 1–96 UTF-8 bytes. Save the current parameters and formulas without applying them to the drawing. Filter by part of the name, browse with ‹ and › and mark favorites to list them first. On a plate of the same corner type, use **Load preset** or **Prior version**. Check clearances and references at the target origin before applying. The target clearance threshold stays in effect.

Click **Update preset** or **Remove preset** again to confirm. Each preset retains one previous distinct set of fields. Loading it changes the preview only. Removing a preset deletes both versions. Drawing undo does not affect the library. Unreadable or unsupported files are left in place. Use one editor at a time and reopen the library if an external change is detected.

After an inspection or clearance check, open **Findings** to browse up to three results per page. Click a result to zoom in. Hover to see details. Changing the limit clears previous findings.

### Check material between holes and edges

Open `examples/slot-plate.zcad`, pick a slot and choose **Design assistant → Edit selection**. Enter `27` in **Minimum web** and press Enter. The view zooms to the smallest clearance. The highlighted segment connects the measured boundaries. Read the distance, required minimum, shortfall and entity IDs. Use Locate next and Locate previous to step through the results. Hover over the result for both minima.

Six slots have an edge clearance of 10.5, another six have 21 and twelve horizontal pairs have a clearance of 26. Change the minimum to `10.5` and run Check web again. Equality passes. Changing the input clears the previous results. Esc restores the view and exits the edit.

The check covers the nearest edge of each hole on one linked plate, including rounded corners and slot ends. It tests horizontal and vertical neighbours for round holes and axial slots. For angled slots it tests every pair, including diagonals and non-adjacent cells. Other geometry is excluded. Inspection leaves the drawing unchanged. A minimum is optional and accepts 0.000001 to 2000000 drawing units. Parameter, local and AI resize previews warn about smaller clearances. Contact, overlap and out-of-bounds geometry still block the change. The minimum stays local to the edit session and is omitted from the drawing and model request.

### Dimension a row and column of holes

Open `examples/grid-plate.zcad` in WCS. Select a member, then choose Design assistant → Edit selection. **Pitch chain** measures adjacent centers on the bottom row and left column. The 3 × 5 example gives four distances of 61 and two of 62. **Pitch baseline** measures from the lower left center. The horizontal results are 61, 122, 183 and 244. The vertical results are 62 and 124. Compare `examples/pitch-chain.zcad` and `examples/pitch-baseline.zcad` for round holes and slots respectively.

Short spans in a new pitch chain can use two to four rows, based on estimated text and arrow widths. In `examples/dense-pitch.zcad`, all eight X and six Y spans measure 8. Seven dimensions move out by one row. Existing dimensions keep their layout. Check very short spans for overlaps before plotting.

Check the preview, then apply or cancel. Undo removes the entire batch. Both layouts share the first span of each axis, so adding baselines after a chain creates only four more dimensions in this example. The program checks existing center references, tries to move rows clear of obstacles and flags remaining crowding. Inspect the placement before applying.

Use a linked grid with round holes or parallel slots, a linear factor of 1, positive text height and nominal values. Edit plate parameters to update hole locations and measurements. Resolve dimensions referencing holes before removing them or changing hole type. Save in ZCAD to retain associations.

### Try automatic dimension placement

Open `examples/annotation-obstacle.zcad`, select a circle and choose **Design assistant → Edit selection → Add dimensions**. A short line occupies the default width label position. The preview reports one repositioned dimension. Its line moves 6.25 units outwards while the measured width stays at 300. After applying, press Ctrl+Z once to remove all three dimensions while keeping the plate and short line.

### Resize from dimension labels

Open `examples/dimensioned-plate.zcad`. Double-click **300** below the outline, type `400` and press Enter. Review the projected width, the height change from 180 to 240 and both clearances. Choose Apply changes. Ctrl+Z restores geometry and annotations together. Cancel discards a pending preview.

- **Add dimensions** by selecting a linked plate member and choosing Design assistant → Edit selection → Add dimensions. The initial positions are below and left of the plate and at the lower left hole. Conflicts with visible geometry trigger larger offsets, opposite sides or alternative diameter leader directions. Check overlaps flags unresolved placements. Review extension lines and actual font spacing before applying. Existing associated measurements stay in place. Use a 1:1 measurement factor, positive text height and nominal values.
- **Edit a value** by double-clicking its text or selecting one dimension and choosing Edit selection. Type a single positive number in drawing units. This mode uses local preview only. Changing the diameter from 14 to 18 in the sample moves the four hole centers to a margin of 36. To change a formula-driven measurement, edit its input dimension or select the plate to change the formula.
- **Edit appearance** by double-clicking the dimension line or using the context menu. This opens the existing editor for text overrides, precision and tolerances. Unassociated, overridden, scaled, limit and constraint-driven dimensions retain the original editor.

Supported measurements include the full width and height of an axis-aligned rectangle with square or equal rounded corners and the radius or diameter of a circle. Both linear anchors must span the same outline. Use WCS and the editable current layer. For independent shapes only the referenced object changes. Save as ZCAD to preserve references.

### Optional AI preview

AI preview is optional. Configure `ZANCAD_AI_URL` (an OpenAI-compatible base URL with version prefix, for example `http://127.0.0.1:11434/v1`), `ZANCAD_AI_MODEL` and optionally `ZANCAD_AI_KEY` in the launching environment. Use a trusted HTTPS service or local endpoint. After confirmation the client sends a fixed instruction and your prompt. It excludes drawing content, file paths, selection and command history. Creation supports circles, rectangles, rounded rectangles, axial slots and four-hole plates with square or rounded corners. In Edit selection the model may suggest only a resize with explicit target dimensions. Existing dimensions are read and merged locally. The client validates dimensions and requires a separate Apply. Cancel ignores late replies. A request may still finish on the server.

`AUTOSAVENOW` queues recovery copies of dirty tabs in the GUI. Capture runs in slices with background file writing and verification. Block contents and top-level entities are captured in batches. Edits during writing queue a fresh copy. Continuous edits may delay capture. The header, block metadata and individual large entities may still cost UI time. Save normally with Ctrl+S. Recovery files are transient and are removed on normal exit.
