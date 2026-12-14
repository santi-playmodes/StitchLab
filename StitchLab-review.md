# Stitch Lab review · 14 December 2026

## Implementation update

The original review below records the starting point. For the updated controls and a two-minute tour, see [README.txt](README.txt). Start with examples 28–33. The project keeps the previous stitch and generator IDs.

- The new controls cover contextual menus, exact entry, editing scope, a visual examples gallery, tile filters and favourites, saved styles, side-by-side fill comparison, single-colour playback and navigation to the highest density cell.
- Project changes include recovery, portable copies, source relinking, protected examples and unsaved-change decisions. Export now checks the encoded JEF moves and hoop bounds before writing. The multi-hoop example test checks individual parts.
- The new techniques include guided rows, radial hatching, repeated motifs, tatami offsets, three decorative runs, a five-crossbar satin generator, system-font lettering and swatches.
- Remaining work includes automatic satin extraction from arbitrary outlines, digitized embroidery alphabets, freehand guide paths, manual entry and exit handles, dependency-aware drag reordering, and physical calibration. The menu table below is a design proposal. Some proposed commands, including per-panel export and layer locks, remain future work.

## Original assessment

**First priority — make exploration reversible.** A user should be able to open a sample, try a stitch on one petal, compare the cost and undo it without wondering whether they changed the whole drawing or the original example.

Based on the Processing source, README, example inventory and saved interface screenshots. This is a static review. The behaviors below are traced through code. The proposed tests still need to run in the UI and on fabric.

## 1. Fix these before expanding the menus

| Priority | Finding | Change and acceptance test |
|---|---|---|
| 1 | A right-click can run a primary action. StitchLab.pde 340–358 sends panel hits to Preview.pde 1019–1035 and floating controls to Quick.pde 62–66. Both run callbacks without filtering the button. Even a slider press sets a value immediately. | Dispatch secondary clicks before normal actions, including popups, simulator and floating tools. Right-clicking New, Export, Delete, a toggle or slider must leave the project, history and files unchanged. Exclude secondary clicks from double-click reset. |
| 1 | New and Open Project reset state and clear history (Project.pde 68–114). Examples use an eight-second timer shared across the list. In the first eight seconds even the initial warning can be skipped. Opening an example sets its original path as the Save target. | Use one Save / Discard / Cancel decision before replacing dirty work. Resume only after a successful save. Open samples as untitled copies. Test canceling Save As, choosing a different sample, and opening malformed JSON. Validate before resetting the current project. |
| 1 | Planner.pde 326–327 translates the hoop warning. Export.pde 11 looks for the English prefix “Design leaves”. In Catalan the message starts “El disseny surt” (lang/ca_extra.tsv 121). The later read-back check reports the problem after files exist. The self-test also matches English text. | Store an outsideHoop flag or issue code. Localize only its display. Test the same slightly oversized design in CA and EN. Neither single-hoop export should write files. Preserve intentional splitting and validate each part separately. Use the same issue code in tests. |
| 2 | The export action says JEF while also writing DST, SVG, PNG, worksheet, settings and report. The app's 200,000-move check occurs during read-back (Export.pde 6–39, 84). | Label it Export… with the hoop and expected files in a summary. Check encoded move count before writing. Retain independent read-back. Offer Reveal in Finder and retain the keyboard shortcut. |
| 2 | Project files reference original artwork. A moved or changed SVG can invalidate work. Generated object overrides depend on object order (README 82–84). | Add Collect project with artwork, Relink missing source, and recovery snapshots. Before reseeding or changing counts with overrides, preview affected objects and offer a copy. Use stable generator identities where possible. |

## 2. Make right-click predictable

**One rule for the whole app.** Right-click inspects the target and offers actions. Only choosing a command changes the design. Keep right-drag to pan and middle-drag to pan. Delay panning until the drag threshold is crossed, then suppress the menu even if the pointer returns to its starting point. Support Mac secondary click and Control-click. Keep Cmd-click additive selection. Provide the same menu through a visible … button and Shift+F10 for keyboard users.

**Example — right-click one of eight selected petals**

> **8 shapes · Petals · mixed fills**  
> Change fill…　　Change thread…  
> Set stitch direction on canvas  
> Copy style　　Paste style…  
> Select similar ›　　Sewing order ›  
> Isolate in preview　　Zoom to selection  
> More ›  
> ─────────────  
> Delete 8 shapes

“More” retains transform, gradients, puff, layer selection, reset, restore and deselect as applicable. Show only valid actions. For mixed selections label partial actions explicitly, e.g. “Change fill on 6 of 8”. Keep nesting to one level, with long choosers in the inspector. Use swatches with thread names and codes. Keep shortcut hints. Place Delete apart from routine actions.

| Right-click target | Offer first | Important detail |
|---|---|---|
| Filled shape | Fill gallery, direction handle, thread, style, isolate, sew order | Keep the current selection when clicked inside it. On a different shape, clearly identify the new target. For overlapping shapes offer Pick underneath with hover highlights. |
| Stroke | Running, satin, ripple, reverse direction, edit width | ContextMenu.pde currently routes “RUN / SATIN” to SATIN even on running lines. Resolve Auto from the actual stroke. |
| Generated objects | Compatible stitch and style actions, edit generator, lock variation | objectMenu currently decides from the first object. Compute capabilities across the selection. |
| Empty fabric or outside hoop | Fit view, actual design bounds, measure, hoop, fabric or background, show all | Today a retained selection takes over this menu. Keep the selection and add a separate Selection submenu. Distinguish Fit view from Resize to hoop. |
| Slider, choice, toggle or gradient override | Type exact value, reset to inherited value, show source, pin, help | Show “Layer · Petals · 0.45 mm” before reset. For mixed values list the range. Support decimal commas and periods. Keep arrows and double-click reset. |
| Stitch tile or quick style | Try on selection, compare, save variant, show settings changed | Keep hover previews temporary. Offer explicit preview for slow designs. Compare stitch count, jumps, estimated time and density before applying. |
| Layer | Select members, isolate, lock, include/exclude from sewing, reset overrides | Keep eye and sewing state distinct. Show “Hidden · still sews” in both the menu and export summary. |
| Colour or thread | Select matching, add to selection, replace here, replace everywhere, locate in order | Extend the existing colour menu. State how many shapes each replacement affects. Distinguish source paint from assigned thread. |
| Gradient or stop | Edit thread, reverse, fade to fabric, select all uses, detach this use | Show a count before modifying a shared gradient. |
| Sewing block or timeline | Play from here, play only this block, select sources, inspect jumps, set stop | A source can span several blocks. Distinguish a stop on the source from a stop on a specific machine event. Preserve appliqué dependencies. |
| Warning or density hotspot | Zoom to issue, select contributing shapes, explain, preview remedy | Also make a normal click open the issue. Leave precise changes under user control. |
| Tapestry part | Isolate, show overlap and registration, preview stitch order, export this part | Show part coordinates, orientation and adjacent parts. |
| Toolbar or panel button | Help, shortcut, pin where useful | With no meaningful commands, do nothing. Never use the primary action as fallback. |

**Implementation notes.** Reuse the existing Hit and overlay structures. Give each target an optional menu builder. Share command IDs, availability checks, translated labels and callbacks across menu, shortcuts and inspector. Capture the target IDs when the menu opens and invalidate stale menus on rebuild. Keep one undo entry per committed edit. Use gui.goTo for menu navigation so active search is cleared. ContextMenu.pde currently changes group directly. Replace fixed 250 px menus with measured widths, edge clamping and scroll support. Test long Catalan labels at the largest UI scale. Preserve the existing colour menu in Preview.pde 1197 and the canvas menu tests in StitchLab.pde.

## 3. Shorten the path from artwork to stitching

The current 12 generators, 18 fill choices, 6 line styles and 232 parameter declarations share a narrow panel. Keep all seven sections and project IDs. Give the user a shorter route through them.

1. **Start with a visual choice.** Open artwork, Continue recent, Generate a pattern, Browse examples. Reuse the 27 PNG and project pairs and bilingual notes. Let experienced users skip this screen. The current example list fills most of the window with names alone.
2. **Keep the editing target visible.** Pin a strip above scrolling settings showing Design › Layer › 8 shapes and a separate “Applies to whole design” marker on shared controls. Keep the existing orange override colour and add a source label. Selecting a shape should update the existing All in One inspector without stealing focus from a deliberately opened advanced page.
3. **Organize the chooser by appearance.** Offer Solid, Open lines, Texture, Shading and Decorative filters plus All, Favorites and Recent. Use real stitched crops of the same small shape at the same scale. Keep fill methods separate from recipes that change several settings. Label satin fill and satin outline distinctly.
4. **Make search explain unavailable settings.** Preview.pde 1160–1187 skips irrelevant controls. Searching for “wave height” while using tatami should explain which hatches support it and offer a preview. Include choice names and commands. Do not silently switch methods. Derive HATCH tab status and menu availability from the same rules as the settings. Long & short currently leaves HATCH looking active while its hatch controls are filtered out.
5. **Replace the shrinking report with a summary and expandable details.** Keep size, stitches, time, trims and issues visible. Group lists of threads and technical checks under Details. In the saved flower screenshot, a warning about 1 mm² is easy to miss and gives no location. Click it to zoom to that cell in Density view and offer Return to previous view.
6. **Make special workflows optional.** Keep Gradients and Tapestry directly reachable. Suggest them when gradients exist or the design exceeds the hoop. Place hoop and fabric beside the imported artwork early. Keep view tools near the canvas. Replace the always-visible New Seed button with a context action when changing seed has no effect.

## 4. What to add to the stitch engine

The most useful additions give artists control over direction and repetition. Start with one shared guide editor and one repeat system.

| Rank | Addition | First useful version | Test design |
|---|---|---|---|
| 1 | Guided curved fill | Draw or import a guide path, preview rows, set spacing and reverse. Reuse for tatami, line hatching and long & short. Existing arc, wave, flow field and per-shape axis modes remain available. | Guide one petal around its bend. Check tight inside curves, holes and row crossings. |
| 2 | Repeating motif hatch and decorative borders | Repeat an SVG unit on a grid or along a path with pitch, row offset, rotation and mirror. Include brick, basket weave, herringbone and geometric blackwork samples. Add a visible connector preview. | Repeat across adjacent shapes with a shared origin. Check clipped edges, tiny remnants, travel and seams. |
| 3 | True radial or fan hatch | Drag a focal point inside or outside the shape, set sweep and outer spacing. Thin or terminate rays toward the focus. Radial colour gradients and spirals already serve other purposes. | Try a flower centre, fan and ring. Inspect centre density and travel across the hole. |
| 4 | Editable turning satin | Start with two rails and user-placed crossbars to control stitch direction. Allow a simple filled ribbon to be converted with guidance. Keep the source editable. | Compare a tapered S and a branching letter. Request a split at ambiguous branches. |
| 5 | Scripted running patterns | Add repeatable sequences for double running, sashiko-inspired dashes, herringbone, feather and decorative seams. Make connecting threads visible in simulation. | Check the backtracking path on an open line and the repeat join on a closed loop. |
| 6 | Patterned tatami | Add a small editable repeat grid for needle offsets, with diamond, twill and woven samples. | Compare against the same colour, angle and spacing with the current stagger cycle. |

For a general-purpose embroidery audience, also prioritize editable lettering with digitized alphabets, alignment and baselines. For a generative studio, put reusable style libraries, persistent entry/exit handles, constrained block reordering and a swatch-sheet generator ahead of lettering. Keep any imported machine stitches distinct from editable source geometry.

An example of a practical intermediate step for satin is [Ink/Stitch’s guided fill-to-satin conversion](https://inkstitch.org/docs/satin-tools/), which uses crossbars and supports splitting complex shapes.

## 5. Release and verification plan

**First pass.** Fix input dispatch, unsaved work and language-independent export checks. Correct README references to six steps, missing DST and backward right-click cycling. Reconcile the conflicting USB folder instructions against the actual machine before publishing guidance.

**Second pass.** Ship the shared menu system, persistent scope, exact numeric entry, example gallery and clickable warnings. Keep current keyboard access, All in One, advanced pages, bilingual help, per-level overrides and existing project files. Compare saved examples against baseline plans using stitch coordinates, colour changes, stops and trims. Ignore timestamp differences.

**Third pass.** Build guided fills and repeat patterns behind new IDs. Append new modes so old numeric choices retain their meaning. Give every new technique a bilingual sample, a compact inspector and a sew-out swatch.

**Usability test.** Ask a newcomer and a regular user to work without hints. Record time, wrong-scope edits, backtracking and whether they can explain what will sew. Repeat with the revised UI.

- Open example 18, change only one petal, copy its style to two others, then revert only their spacing.
- Right-click a running outline in example 20 while search is active. Reach the correct controls, isolate the outline and verify whether the hidden shapes will sew.
- In example 27, locate the appliqué pauses and simulate from tack-down. Confirm the order survives unrelated colour edits.
- Try an oversized single-hoop export in both languages and then choose a deliberate multi-part workflow. Verify the files and registration plan per part.
- Save an edited example, reopen it with its artwork folder moved, and confirm the bundled original remains unchanged.

**Physical validation.** Sew a labeled comparison sheet on the intended machine. Include a straight and curved reference, a narrow satin bend, a dense centre, an open hatch with a hole, and two adjoining colour regions. Record fabric, stabilizer, thread, settings and measured result. Photograph both sides. Use the results to tune presets and flag which combinations have actually been tested.
