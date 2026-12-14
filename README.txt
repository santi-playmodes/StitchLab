STITCH LAB — generative embroidery for the Janome Memory Craft 550E
Processing 4, Java mode. No libraries to install.

OPEN
Open StitchLab.pde in Processing and press Run. All tabs must stay in this
folder. Exports go to exports/. To start from something, press OPEN and pick
one of the projects in examples/ (each has a .png preview next to it).

TRY IT IN TWO MINUTES
  1. Open EXAMPLES and turn to the last page. Pick 30 Guided hatching.
  2. Open 3 STITCHES > ALL IN ONE, scroll down and drag one dot on the
     guide curve. Release it to rebuild. Try Cmd+Z, then Cmd+Shift+Z.
  3. Click one square in the preview. Check the target next to Search.
     Right-click a fill tile and choose Compare with current fill. Compare
     the stitch count, jumps, trims, time and dense area before applying.
  4. Click the target button to reach Styles. Save a named style, or copy
     and paste between shapes. A mixed selection copies only shared values.
     Thread colours, transforms, appliqué and sequence are separate.
  5. Use Full report for the full thread list. When there are dense cells,
     click Zoom to densest point. Return to view restores the previous zoom.

RIGHT-CLICK SHORTCUTS
  A right drag pans the canvas. A secondary click opens the actions for
  the item under the pointer. Esc dismisses the menu. Try these locations.
  - A shape or object for its stitches, style, order and zoom.
  - Empty space for fabric, background, measuring, fitting the view and
    the current selection. Fit view leaves the size of the embroidery alone.
  - A numeric setting for exact entry in the displayed units. Commas and
    decimal points both work. Values snap to the setting's normal step.
  - A tile to compare or favourite it. The star filter shows favourites.
  - A layer to select its shapes, hide in the preview, or exclude from sewing.
  - A gradient to swap its sewing order, fade to fabric or reset.
  - A colour block in ORDER to play only that block or inspect its sources.
    The simulator bar also lets you jump to a command number.
  - The project buttons for recovery and portable project copies.
  - A tapestry panel to zoom to the corresponding hooping.
  - Shift+F10 opens the panel menu under the pointer or the selection menu.

FILES AND RECOVERY
  SAVE writes a .stitchlab project. Ordinary projects reference their artwork.
  Use Collect project with artwork to create a fresh folder with a separate
  project copy and its SVG or image. A missing source prompts you to locate it.
  After edits settle, recovery/latest.stitchlab holds one rolling snapshot.
  Recover last autosave opens it as an untitled copy. Save important versions
  separately. styles.json and favourites.json are local to this installation.

STITCH STUDIES
  Fan uses the row angle and Fan sweep. Offset its focus with Centre x/y.
  Repeat uses a grid aligned to the hoop. Set width, row offset, mirror and
  line spacing in HATCH. For a custom motif, right-click one SVG shape,
  choose Capture as repeat motif, select a target, choose Repeat, then choose
  Captured outline. A project stores one captured unit. Recapturing replaces
  it for every use. The fallback is a diamond. Use simple paths.
  Guide uses five heights in millimetres. Edit them in HATCH or ALL IN ONE.
  Tatami and satin fills can use the same curve via FILL > Row shape.
  Tatami pattern shifts needle positions within the stagger cycle.
  RUN > Line style also includes herringbone, feather and double running.
  DESIGN > Generator > Turning satin shows two rails with paired points on
  the DESIGN page. Drag one endpoint at a time. Avoid crossed rails and
  check tight curves in Density view. This is a standalone ribbon generator.
  Lettering fills system font outlines. Check small features and allow for
  font differences across computers. Use a short line of text.
  Swatch sheet varies row angle and spacing across nine squares. Start with
  tatami or an open hatch. Methods that ignore angle or spacing may repeat
  the same appearance. Record results in NOTES. Sew a test before production.

WHAT IT DOES
A design comes from a generator (a pattern maker, the Composition generator,
an SVG drawing or a picture). The stitch engine turns it into needle points,
the planner into a machine sequence, and the preview and the JEF file are both
made from that same sequence: the preview shows what the needle will do.

  StitchLab.pde    setup, input, self-test, example projects
  Project.pde      .stitchlab projects, Open, undo / redo, thread inventory
  Workspace.pde    gallery, recovery, style library and project copies
  Techniques.pde   repeat units, guide curves, swatches, lettering, satin rails
  ReviewTests.pde  tests for the workspace and added stitches
  Help.pde         the info tips (plain-language help for every setting)
  Generators.pde   Sampler, Ribbons, Blend field, Rings
  Generators2.pde  Hatch study, Tartan, Automata sampler, Curves, Lace, Image
  Composition.pde  the Composition generator (layers of generated shapes)
  Svg.pde          SVG import, layers, gradients, selection of shapes
  Model.pde        Design, threads, hoops, style objects, running stitch
  ObjectSatin.pde  satin: underlay, padding, short stitches, carving, E-stitch, puff
  ObjectFill.pde   tatami, contour, cross stitch, two-thread blends
  ObjectHatch.pde  hatched fills: parallel, cross, concentric, spiral, flow,
                   scribble, meander, space-filling curve; shaded hatching
  Routing.pde      hidden travel inside a fill (travel graph)
  Planner.pde      sewing order, ties, jumps, trims, stitch clean-up, checks
  Preview.pde      the preview and the side panel
  Export.pde       JEF writer, JEF read-back check, SVG
  Params.pde       every setting, declared once
  Geometry.pde     resampling, offsets, point-in-shape, mitred satin rails

THE PANEL
Header: EXAMPLES, NEW, OPEN (an SVG, a picture or a .stitchlab project), SAVE, SAVE AS,
UNDO, REDO, and the language (CA / EN).
Seven numbered steps, in the order a design is made (pages of a step below):
  1 DESIGN          DESIGN (generators), SVG, NOTES
  2 THREADS         thread weight, and the real thread of every colour
  3 STITCHES        ALL IN ONE, FILL, SATIN, RUN, HATCH, VOLUME, GENERAL (SVG options)
  4 GRADIENTS       GRADIENTS (the list), BLEND (the technique)
  5 SIZE & PLACE    hoop, scale, rotate, move, mirror, FIT TO HOOP
  6 SEW             MACHINE, ORDER, VIEW
  7 TAPESTRY        large pieces in multiple hoopings
Each page shows the settings a beginner needs; MORE OPTIONS unfolds the rest
(a folded setting that holds a value of its own still shows). HATCH is greyed
while the fill type is not a hatch. Only settings that apply to what is
chosen are shown. Long pages scroll with the wheel.
SEARCH: the box under the steps (or Cmd+F) finds a setting in any step by its
name or tip, in either language: type "gruix" or "weight" for thread weight.
The search box needs the mouse or Cmd+F, so letters typed elsewhere stay
shortcuts.
Selected shapes: the banner on every page has DELETE, DESELECT and RESET;
with nothing selected it offers to bring back deleted shapes.

Rest the mouse on any setting or tab for an info tip in plain language: what
it does, its range and default, and what it applies to. Double-click a setting
to reset it (to the level above: shape to layer, layer to composition, or to
its default). Drag a slider and release to rebuild; click a toggle or a
choice. Right-click a choice and select Previous option to go backwards.

Keys (Cmd on a Mac, Ctrl elsewhere):
  Cmd+S  save project      Cmd+Shift+S  save as      Cmd+O / O  open
  Cmd+Z  undo              Cmd+Shift+Z  redo         Cmd+N  new project
  Cmd+A  select all shapes Esc          deselect     Cmd+E / E  export JEF
  Tab / Shift+Tab   next / previous tab
  Up / Down         choose a setting    Left / Right  change it (Shift: x10)
  R new seed   F fit   Space play   1 2 3 views   N needle points   J jumps

On the preview (any design):
  click a shape: select it   Cmd or Shift + click: add / remove   drag: select
  every shape the box touches   right-drag: pan
  right-click (without dragging): a menu for the shape under the mouse — its
  thread(s) for this shape only, the tabs that change it (FILL, HATCH,
  GRADIENTS, RUN / SATIN, TRANSFORM, VOLUME), select its layer, reset it
  two fingers on a trackpad (or the wheel): move the view, any direction
  Cmd + two fingers (or Cmd + wheel), + / - keys, or the + - FIT buttons: zoom
  (VIEW > "Scroll / two fingers" swaps moving and zooming)
Selected shapes get an orange wash and outline, and a badge at the top left
counts them. Hovering a shape outlines it (and, for SVG and Composition
shapes, shows its name and layer).
In a pattern maker's design (Sampler, Rings, Hatch study...) each column, fill
or line is an object you can select and give its own settings, like an SVG
shape. Objects are numbered in the order the pattern maker makes them, so
changing its seed or count can move those settings onto other objects.

HOOPS AND FILES
MACHINE > Hoop: the four hoops of the MC550E: RE36b 200 x 360 (its full
embroidery area, the default), SQ20b 200 x 200, RE20b 140 x 200, SQ14b 140 x 140.
Use the USB transfer instructions for your machine and firmware.
Every export writes both a .jef and a .dst.
  .jef  Janome's format with thread colours. Published hoop codes stop at
        200 x 200 (codes 0-4). For RE36b the .jef writes 65535 (0xFFFF): that
        is what Janome's own software wrote in a design made for the 550E's
        360 mm hoop (Sew4Home's free "Peace & Posies_14" JPX, whose header
        was read for this; the 300 mm version says 29, so Janome uses codes
        beyond 4). Untested on the machine: if it refuses the file, set
        MACHINE > "JEF hoop field for RE36b" to 4, or sew the .dst.
  .dst  Tajima format, which the 550E reads. It has no hoop code (the machine
        goes by the design's size) and no colours (it stops at each colour
        change; follow the thread order in the _report.txt). Use it for RE36b.
The DST encoding was checked against PEmbroider's DST writer: every needle
position of a test walk through all step sizes matches, in order.

LEVELS: COMPOSITION, LAYER, SHAPE
Every stitch setting (LAYER, FILL, HATCH, SATIN, VOLUME, RUN, BLEND tabs) can
be set for the whole composition, for one layer, or for selected shapes:
  nothing selected and "Whole composition" in the banner: shared settings
  a layer chosen in the banner (< >) or in the SVG tab: that layer
  shapes selected in the preview: those shapes (all of them at once)
A value set at a level shows in orange there; anything not set falls back to
the level above (shape -> layer -> composition). "mixed" means the selected
shapes have different values. Gradients have their own level too (GRADIENTS).

PROJECTS AND UNDO
A project (.stitchlab) stores every setting at every level, the SVG or picture
it uses (by path, also relative to the project, so a moved folder still
opens), thread choices and gradient choices. Keep the SVG or picture next to
the project. Unsaved changes show in the window title. Undo / redo remembers
the last 100 changes.

EXAMPLE PROJECTS (examples/)
  01 hatch sampler             09 flow lines from a picture
  02 raised satin rings        10 string art
  03 density gradient blob     11 tartan
  04 hatched gradient blob     12 rule 30 automaton sampler
  05 woodblock landscape       13 plant curve
  06 pattern collage           14 lace doily
  07 ink and gold medallion    15 SVG feature tour (layer, shape, gradient settings)
  08 engraving from a picture  16 3D puff satin ribbons
Make them again with: Processing cli ... --run makeexamples

COMPOSITION: THE GENERATION STAGE
DESIGN > Generator > Composition draws real shapes in layers, as if they came
from an SVG, so everything above works on them: click shapes, give layers or
shapes their own settings, change the threads, edit the gradients.
Recipes (DESIGN > Recipe), inspired by pattern collage in textile and
woodblock traditions and artists such as Emily Xie:
  Pattern landscape   sky, sun, hills, clouds and waves, each band in a
                      different pattern (shaded hatching, wavy lines, flow,
                      density layers, concentric rings, running scrolls)
  Collage             overlapping organic forms, each with its own pattern,
                      some with gradients and satin outlines, and dots
  Medallion           concentric patterned rings with raised satin petals
Colours, size, height/width, count and variation shape the recipe; a new seed
keeps each layer's settings (layers keep their names). EXPORT SHAPES SVG saves
the geometry as an Inkscape SVG with layers, to keep working on it there and
open it again here. New recipes are added in Composition.pde.

OTHER GENERATORS
  Hatch study       one shape per hatch type, and a shaded two-thread hatch
  Tartan            a sett laid across and down in running-stitch lines
  Automata sampler  elementary rules (try 30, 90, 110), XOR patterns or the
                    Game of Life, sewn in cross stitch
  Curves            Hilbert, Koch snowflake, dragon, Gosper, Sierpinski
                    arrowhead, a branching plant; running, triple or satin
  Lace              a Voronoi or honeycomb net of triple-stitched lines in a
                    satin ring. For free-standing lace sew on water-soluble
                    stabiliser; test first, a light net may not hold
  Image             from a picture (OPEN a .png, .jpg or .gif; a test picture
                    is used without one): engraving lines, flow lines that
                    follow the picture's contours, colour regions (a few
                    threads, rows following the picture's direction), string
                    art, or scatter strokes. Transparent parts of a PNG are not
                    sewn: a cut-out or logo is stitched only inside its outline.

THREADS YOU OWN
threads.csv in the sketch folder lists threads as "name,#rrggbb" (it starts as
the Janome chart). Replace it with the spools you own; in the thread picker,
"SHOWING MY THREADS" offers them, and reports use their names.

DELETING SHAPES
Backspace (or Delete) deletes the selected shapes, or a pattern maker's
selected objects: they are no longer sewn or selectable. Cmd+Z brings them
back, and so does right-click > "Bring back deleted shapes". Projects keep
the deletions; the SVG file itself is never changed.

MOVING, SCALING AND ROTATING ON THE PREVIEW
Selected shapes always get an orange box with handles: drag a selected
shape to move it, a corner to scale, the round handle to rotate. Several
shapes scale and turn as one group, about the box's centre. On step 5 SIZE &
PLACE the box also appears for the layer chosen in the banner or for the
whole design. Drag inside the box to move, a corner to scale, the round
handle above it to rotate (Shift: 15 degree steps). The size in mm shows
under the box. The handles set the same values as the sliders. FIT TO HOOP
scales and centres it to fill the hoop's sewing field (1 mm from the edges);
CENTRE IN HOOP only centres it.

FABRIC, HOOP AND FINISHING (ideas from Artistic Digitizer, Wilcom, PE-DESIGN;
see RECERCA_altres_programes.md)
  Fabric type (2 THREADS, or 6 SEW > MACHINE): cotton, linen, denim, silk,
    felt, stretch knit, fleece. Sets the starting density, pull compensation
    and underlay (stretchy and pile fabrics always get one); the report names
    the backing to use. Your own settings still apply on top.
  Finish at the centre (MACHINE): a last jump back to the hoop's middle.
  Start and end marks (VIEW): green where the machine starts, red where it ends.
  Stitches outside the hoop are drawn red. The size, stitch count and hoop
    show at the bottom right of the preview.
  5 SIZE & PLACE: PICK THE SMALLEST HOOP THAT FITS, and MEASURE (or the M
    key): drag on the preview for a distance in mm and an angle.
  Copies (5 SIZE & PLACE, per shape, layer or all): in a circle round the
    hoop centre (mandalas) or in a grid; the copies are sewn.
  Satin: random width on both sides, one side only, or mirrored (SATIN >
    MORE OPTIONS). Fill type "Satin" fills a shape with satin rows.
  Running lines: Passes = Auto picks 1, 3 or 5 passes from the SVG line width.
  Open fills (hatches): when the next line is far, the needle travels along
    the edge instead of jumping (HATCH > Travel along the edge up to).

STITCH TYPE TILES
3 STITCHES > FILL starts with a picture of every fill type (tatami, contour,
cross stitch, hatches, meander, curve, strokes, satin, motifs) and, for
drawings, of how lines are sewn (auto, running, satin, ripple). Select shapes,
click a picture: those shapes get it; then adjust its settings below. With
nothing selected the picture applies to the layer chosen in the banner, or
to the whole design.

SEWING ORDER, STOPS, SIMULATOR, WORKSHEET (priority 2 of the research)
  6 SEW > ORDER lists the colour blocks in sewing order (thread, stitches,
    objects). Click one to select its shapes; ▶ plays the preview from there.
    For the selected shapes: Sewing order (automatic, sew it first, sew it
    last) and Stop the machine before it (to lay appliqué fabric or foam).
  Simulator bar under the preview: start, previous colour, play / pause,
    next colour, end, and three speeds. Keys: Space, Home, End, "," and ".".
  Row shape (FILL, tatami and satin fills): straight, arc or wave, with depth
    and wave length: rows that flow across the shape.
  Fill type "Motifs": small circles, stars, flowers, leaves, hearts,
    triangles, spirals (or a mix) scattered inside the shape, sizes from
    smallest to largest, a gap between them, a random turn. With a gradient,
    each motif takes the thread of the gradient at its centre.
  Worksheet: every export also writes NAME_worksheet.svg, the hoop field at
    real size with a 1 cm grid, the design, start and end, and the threads in
    order (6 SEW > MACHINE > WORKSHEET TO PRINT writes it alone). Print at 100 %.
  Density profiles for layered gradients (concave, convex...) were already in
    BLEND > Transition profile.

PRIORITY 3 OF THE RESEARCH
  Photo in satin bars (1 DESIGN > Image, Image as): rows of satin bars as wide
    as the picture is dark ("one thread"), or four layers in cyan, magenta,
    yellow and black thread at screen angles ("CMYK"). Bar pitch and angle.
    CMYK sews many stitches: try a larger pitch first.
  Appliqué (3 STITCHES > GENERAL, per shape): the shape becomes a fabric
    patch: placement line, stop (lay the fabric), tack-down, stop (trim it),
    satin cover over the raw edge (its width). 6 SEW > ORDER names each step.
  Fill type "Floral" (vine): wavy stems across the shape with leaves on
    alternating sides and flowers on some branches (leaf length, spacing,
    % flowers, stem wave). With a gradient the flowers take the second thread.
  Hoopings: a design larger than the hoop shows its parts dashed on the
    preview; 5 SIZE & PLACE > SPLIT INTO HOOPINGS AND EXPORT writes one .jef
    and .dst per part (NAME_hooping1.jef ...) and NAME_hooping_steps.txt. Each
    part starts with registration crosses in a light basting thread, sewn in
    the overlap (its width is a setting): re-hoop so the new crosses fall on
    the ones already sewn. Not yet tried on the machine.
  Print & stitch (6 SEW > MACHINE): the artwork as a PNG at 300 ppi and an
    SVG sized in mm, with the hoop centre marked. Print it on printable fabric
    at 100 %, hoop it centred on the cross, and embroider on top.

QUICK TOOLS (pictures instead of words)
  Lists with pictures: Fill type, Lines sewn as, Row shape, Gradient runs,
    Stitch direction, Satin style, Line shape, Motif, Fabric type, Copies and
    Sewing order show a small drawing of each option, in the list and next to
    the chosen value.
  Quick styles (3 STITCHES > FILL): satin, dense tatami, flowing rows, pencil
    sketch, engraving, woodcut, stipple, plotter, confetti, garden, quilted,
    cross stitch: each sets several settings at once, then adjust freely.
  Floating bar over the selection: stitch type (pictures), thread of its
    first colour, styles, copy a style (pipette: then click the shape to copy
    from), delete.
  Hover preview: rest the mouse on a stitch-type picture (panel or bar) and
    the selected shapes show it; move away and they go back; click to keep.
    Slow types (flow, scatter) and slow designs are not previewed.
  Angle dial next to angle settings: drag round it; the stitch rows are drawn
    on the selection (or the design) while you touch the fill angle.
  VIEW > Stitch type on the shapes: a small picture of each shape's stitch
    type on the preview.

OVERLAPPING SHAPES (3 STITCHES > GENERAL)
  Cut away fill hidden under shapes above (on by default): a fill is not sewn
    where a filled shape drawn later covers it.
  Keep under the shape above (mm, 0 by default): the shape below still runs
    that far under the one above, so no fabric shows when the stitches pull.
  Hide lines under shapes above: hidden-line removal for strokes.
  Select ▾ in the banner (or right-click): all, only filled shapes, only
    lines without fill, shapes with a gradient, invert the selection.

SPEED
  Calculations run in the background: the window keeps answering while a
  design is built ("Calculating..." at the top of the preview); the previous
  design stays on screen until the new one is ready.
  6 SEW > MACHINE > Geometry engine: Clipper2 (default) or Java (exact,
    slower) (code/Clipper2-java-2.0.1.jar, BSL-1.0). Clipper2 is many times faster on
    drawings with hundreds of shapes (a 821-shape drawing: 2 minutes -> 1.3 s)
    but outlines differ by tiny amounts, so stitches can move a little (the
    examples: stitch counts within 0.7 %). The self-test reports the comparison.
  The cut-away compares each shape only with the shapes above that touch it,
  and point-in-shape tests use an index: same results, much faster on drawings
  with hundreds of shapes. Every build uses the same randomness, so a project
  always gives the same file. When idle the window refreshes a few times a
  second (it wakes on any mouse or key event). A self-test builds every example
  with and without the speed-ups and checks the stitches are identical.

WHAT THE PREVIEW SHOWS
Hiding only changes the view: hidden shapes are still sewn and exported.
  H hides the selected shapes (or objects), I shows only the selection,
  Shift+H shows everything again (also in the right-click menu). Each layer
  in the SVG tab has an eye to hide it from the view (its box on the left
  still decides whether it is sewn). While something is hidden, the stitch
  pages say how many, with SHOW EVERYTHING. Hidden shapes cannot be selected.

INTERFACE SIZE
The window can be resized by its corner: the whole interface grows or
shrinks with it. 6 SEW > VIEW > Interface size (or Cmd + and Cmd -) sets the
window to 100 % ... 200 % of its normal size, as far as the screen allows,
and is kept for next time (prefs.json).

LANGUAGE
The CA / EN button next to the title switches the controls, info tips and
report between Catalan (the default) and English; the choice is kept in
prefs.json. Translations are plain text in lang/ (ca_ui.tsv, ca_help.tsv,
ca_extra.tsv: "English<TAB>Català"); edit them to change any wording.

CHANGING THE THREAD OF ONE SHAPE
A thread choice normally goes to every shape with that SVG colour. With
shapes selected, the thread picker also offers "ONLY THE n SELECTED SHAPES":
then just those shapes change and the others keep their thread (right-click
a shape > "Thread for ..." does this in one step). The colour list shows
"+n own" when some shapes have their own thread. Projects keep these choices;
right-click > Reset clears them.

FADING ONE THREAD INTO THE FABRIC
In the thread picker, "FABRIC (DON'T SEW)" makes a colour the bare cloth: a
solid shape of that colour is not sewn, and a gradient towards it becomes one
thread thinning out into the fabric (no second thread). Gradient stops that
are see-through in the file (stop-opacity under 50 %, "transparent", rgba
with alpha 0) are fabric already. Note: setting a colour to the same thread
as the gradient's other end (for example black on a white-to-black gradient)
sews the shape solid in that one thread; use FABRIC for a fade.

EMBROIDERING AN SVG
Press O (or SVG tab > OPEN SVG) and pick a file from Inkscape or Illustrator.
The DESIGN generator switches to "SVG file". RELOAD re-reads the file after
you edit it, keeping your layer settings and thread choices.

  Filled shapes    become fills (tatami, contour or cross stitch, per layer).
  Gradient fills   become two-thread blends, placed where the gradient
                   really starts and ends (linear and radial, either unit
                   system, with gradientTransform). By default thread A is the
                   first stop and thread B the last; the GRADIENTS tab changes
                   that per gradient (see below).
  Strokes          become running stitch, or a satin column of the stroke's
                   width when it is at least "Auto: satin from width" (LAYER
                   tab; or force one or the other, or force a satin width).
                   Corners are mitred: the two edges of the column meet on
                   the corner's bisector, so the stitches turn the corner and
                   the outline stays sharp. Outer corners sharper than about
                   60 degrees are bevelled (the stitches fan round them).

Size: SVG tab > Size. "Real size" uses the file's millimetres (times Scale).
A new file starts at real size; one larger than the hoop is fitted when opened,
and the status line says so. The drawing is always centred on the hoop, on all
its layers (hiding a layer does not move the others).
When the file gives its width in mm, cm, in or pt, that is its real size.
When it gives px or nothing, "Units per inch" decides: 96 for Inkscape and the
CSS standard, 72 for Illustrator (whose units are points). Auto picks 72 for
files whose header names Adobe Illustrator and says so in the status line.
Check the size in the report line before sewing.

Layers: Inkscape layers, or, without them, the top-level groups (Illustrator
writes its layers as top-level groups named by their id). They are listed in
the SVG tab, sewn bottom first, and can be switched off with their checkbox.

Per-layer settings: click a layer's name in the SVG tab, or use < > in the
banner at the top of the LAYER, RUN, SATIN, VOLUME, FILL and BLEND tabs. While
a layer is chosen, those tabs change only that layer: its own values show in
orange, everything else follows the shared settings ("All layers"). RESET
LAYER drops its own values. MACHINE, VIEW and SVG settings are always shared.

Threads: the SVG tab lists every colour in the file. Click one to choose its
thread from the 78 colours of the Janome chart (the ones a JEF file refers
to), to put it on the same thread as another colour (one spool for both), or
to keep the SVG colour.

GRADIENTS tab: every gradient fill in the file, with a bar of its real
stops. It works on the current selection, like the other tabs: the gradients
of the selected shapes (all of them at once; values that differ show "mixed"),
else all gradients of the chosen layer, else the one picked in its list.
Clicking a gradient in the list selects its shapes (Cmd+click adds). Below:
  Colours sewn   First and last stop: one blend from the first to the last
                 colour (stops in between are not sewn).
                 Every stop (bands): the shape is cut where the gradient
                 passes each stop, and each band blends its two neighbouring
                 stops (red-white-blue: red to white, then white to blue).
                 Two chosen stops: pick the two with the < > buttons.
  Threads        the colours sewn; click one to choose its thread (this is
                 the same colour table as the SVG tab).
  Sewn first     start or end colour (in the overlay technique, the second
                 one lies on top).
  and the gradient's own blend settings (orange when they differ from its
  layer's): technique, stitch direction, mixing pattern, profile, fade to
  fabric, angle and, for density layers, the four densities. RESET GRADIENT
  goes back to the layer's settings.

Stitch direction (BLEND tab, and per gradient):
  Auto            what suits the technique: parallel to the gradient for the
                  feather, 2D dither and density layers; perpendicular for
                  the line mix, the overlay and a density fade to bare fabric.
  Parallel        rows, and so stitches, run in the gradient's direction.
  Perpendicular   rows run across the gradient.
  Fixed angle     rows at "Angle offset" degrees, whatever the gradient.
  "Angle offset" turns the rows further in the first three cases.
  Any technique runs in any direction, but some combinations do little: the
  feather cuts rows along their length, so with perpendicular rows it changes
  whole rows; the line mix with parallel rows gives long stripes. A radial
  gradient has no direction: its rows follow FILL > Row angle.

Density layers (BLEND > Gradient runs): each thread fades on its own. Set
thread A's and thread B's density at the start and at the end of the gradient
(0-100 %, along the transition profile). Density is made by leaving rows out:
at 30 % three rows in ten are sewn. With parallel rows each colour's rows stop
and start along their length; with perpendicular rows whole rows drop out and
the gaps widen (an accordion fill). B's rows lie between A's and take the
opposite thresholds, so with densities that add up to 100 % (the default,
A 100 to 0, B 0 to 100) every place gets exactly one of the two. Other values
leave the fabric showing (under 100 %) or stack both threads (over 100 %:
check the Density view). Example: A 100 to 100, B 0 to 100 sews A everywhere
and lays B over it, thickening towards the end. With fade to fabric only A is
sewn. B's travel may cross A's rows where B is sparse (as in Ink/Stitch's
layered blends), so a short B stitch can show over A there.

Stitch angle (LAYER tab): "Stitch angle of fills" sets the direction of the
rows of every solid fill in the layer (it is the same setting as FILL > Row
angle, shown here for convenience; with a layer chosen in the banner it
changes that layer only). "Gradient fills use this angle too" makes the
layer's gradient fills follow it as well, instead of their gradient's
direction; a gradient given a stitch direction of its own in the GRADIENTS
tab keeps it. Satin strokes always stitch across the stroke.

Thread weight (LAYER tab, per layer or shape like the rest): 12, 30, 40 or
60 wt. Thread is sold by weight: the higher the number, the finer the thread.
The default spacings are for 40 wt (about 0.38 mm thick); fill, satin and
padding spacing scale with the thread's thickness (60 wt closer, 30 and 12 wt
further apart), the preview draws each thread at its thickness, and the report
suggests a needle (75/11 for 40 wt, 65/9 for 60, 80/12 for 30, 90/14 topstitch
for 12). Hatch line spacing and scattered strokes are left as you set them.

Density (LAYER tab): a percentage of the normal spacing. 100 % sews FILL >
Row spacing and SATIN > Spacing as they are set; 150 % puts rows and satin
stitches 1.5 times closer, 50 % twice as far apart (padding follows; underlay
keeps its own spacing). With a layer chosen in the banner it changes that
layer only, gradient fills and satin strokes included. Spacing never goes
below 0.15 mm; check the Density view when going above 100 %.

Strokes as Ripple (LAYER tab): the stroke echoed side by side across its
width (HATCH > Line spacing apart), sewn back and forth as one line.
Join running strokes (LAYER tab): drawings made of many short lines (plotter
art) need a cut between each line. Lines whose ends are this close are joined
into one; the planner also sews each line from whichever end is nearer. On
PLOTS/CMYK1.svg that took the jumps from 3,547 to 965, and to 694 with
joining at 1.5 mm.

Sewing order (LAYER tab): "Keep stacking" sews a shape after anything it
overlaps that came before it in the drawing, as you see it on screen, and
groups the rest by thread. "Group by colour" ignores overlaps and gives the
fewest thread changes.

P saves preset.json with the SVG file, its layer settings and thread choices;
L restores them. Every export writes the same in its _settings.json.

Read and used: path (every command, arcs included), rect (rounded), circle,
ellipse, line, polyline, polygon, g, use / symbol, transforms, fill, stroke,
stroke-width, fill-rule, display / visibility, style attributes and CSS classes
from <style>, linear and radial gradients (href chains, units, transform),
real-world units (mm, cm, in, pt, px), the 148 CSS colour names, #rgb,
#rrggbb and rgb().
Ignored, and counted in the status line where it matters: text (convert it to
paths first: Inkscape Path > Object to Path), images, patterns, clip paths,
masks, filters, opacity, dashes, line caps, a radial gradient's focal point
and spreadMethod. Gradient strokes are sewn black, a gradient that starts and
ends in the same colour is sewn in that one colour, and a colour value that
is not understood is sewn black; each is counted in the status line. A shape filled but with no area (an open straight line) is
not sewn; neither is a fill under 1 mm2 or a stroke under 0.6 mm long.

Line art made of many separate strokes (plotter drawings) sews, but every
stroke is its own run with a tie-in, tie-off and a jump: 2002 jumps for the
2160 lines of PLOTS/MINERAL1.svg. Joining strokes into longer paths in the
drawing, or raising MACHINE > "Sew across gaps up to", reduces that.

STITCH TECHNIQUES IN THIS VERSION

Running stitch
  Even stitch length, sharp corners keep a needle point. Single, triple (bean)
  or quintuple passes.

Satin column
  Defined by a centre line and a width profile, or by two rails. Stitches
  zigzag between the rails, so they always lie across the path. Spacing is
  measured on the outside of a bend.
  - Short stitches: on the inside of tight curves, a stitch that would land
    closer than 0.25 mm to the last full one on that edge is pulled in by 15 %
    of the width (Ink/Stitch's rule and defaults; both adjustable).
  - Split stitches: stitches longer than the limit get extra needle points,
    staggered so they do not form a groove.
  - Pull compensation: each side is widened by a fixed amount.
  - Underlay: centre walk, edge walk, zigzag (each optional).
  - Random satin: random width (each stitch reaches a little wider or
    narrower, for fur or a hand-made edge), random spacing along the column,
    and random split positions. All zero by default; they follow the seed.

Satin styles (SATIN > Satin style)
  Normal; E-stitch (a blanket-stitch edge with spikes every "Pattern
  spacing"); carved satin, where every stitch gets one extra needle point
  placed by a pattern, so diagonal, chevron or wave grooves appear in the shine.

3D puff (SATIN > 3D puff)
  Satin over craft foam: very dense (Puff spacing, 0.16-0.2 mm), no underlay
  or padding, each open end capped by a short satin across it, and sewn after
  everything else. A colour change to the same thread ("(lay foam)" in the
  report) makes the machine stop: lay the foam over the area, continue, then
  tear the extra foam away. Use satin 3 mm wide or more.

Volume (raised satin)
  Padding layers are open satins sewn under the top layer, narrowest first,
  each one wider than the last. The stack is thickest along the centre, which
  rounds the column. Optional lengthwise cords add a firm core. The Sampler
  sews five columns with 0 to 4 padding layers so you can compare heights.
  Start low: every layer adds needle points and stiffness. Watch the Density
  view and the warning line.

Tatami fill
  Rows at any angle, staggered stitch ends, pull compensation at row ends,
  cross-row underlay and edge-walk underlay on an inset copy of the shape.
  Holes are supported (extra rings).
  Routing: when the fill has to move to another part of the shape (round a
  hole, into the next arm of a U or a comb) it does not jump. It sews a running
  stitch through a travel graph inside the shape, before the rows that will
  cover it. Travel crosses the rows or runs diagonally, never along them, and
  never over rows already sewn except round the edge of the shape. The idea is
  Ink/Stitch's; the difference is that rows are first grouped into
  back-and-forth chains and the graph links the chains, where Ink/Stitch walks
  one graph of all rows. If no hidden route exists (a neck narrower than
  about 1 mm), it falls back to a jump. "Travel inside the shape" turns this off.
  When the only way on is back past rows already sewn, the travel follows the
  outline exactly, so it sits on the edge among the row ends, not across the
  surface. On the self-test's three awkward shapes that is 50 to 240 mm of
  edge stitching in total, with under 1.5 mm landing on top of finished rows;
  a satin border hides the edge stitching completely.
  Not routed: contour fills (a concave shape still jumps between its ring
  groups) and, in a blend, pieces of the second thread that can only be
  reached across finished stitches.

  - Jagged edge: each row stops a random distance short of the outline (up
    to the range you set), for soft edges and shapes that melt into each other.
  - Random stitch offset: randomises where stitch ends fall in each row, which
    removes the regular lines they otherwise form.

Hatched fills (FILL > Fill type, settings in HATCH)
  Open line work where the fabric shows between the lines:
  - Hatch: parallel, with straight, sine, zigzag, square, scalloped or looped
    lines; cross-hatch with two or three line sets; concentric rings; a spiral
    from a centre you place; a flow field (evenly spaced lines following a
    noise field); a scribble (one wandering line).
  - Meander: one closed line that winds through the whole shape without ever
    crossing itself (a random tree, traced round). Space-filling curve: a
    Hilbert curve.
  Lines link to the next line with a straight stitch when it is close and
  inside the shape, else the thread is cut. Thread passes 3 or 5 make bolder
  lines. On a gradient (an SVG gradient or a blend) the hatch becomes shaded:
  thread A's and thread B's lines cross at "Cross angle", each kept where its
  density (BLEND > density at start / end) is high enough. That is how an
  engraving-style gradient is made; with Fade to fabric only one thread.
  Echo outlines (FILL): running lines round any fill, like quilting.

Scattered strokes (FILL > Fill type: Scatter strokes; settings in HATCH)
  Like a pen-plotter study: every stitch is a short stroke at a random angle,
  and its length follows the brightness under it (light: long, dark: short;
  or the reverse). Brightness comes from a gradient's two colours, from a
  picture (DESIGN > Image as > Scatter strokes) or from a solid fill's colour.
  Controls: stroke length in dark and in light parts, length randomness, angle
  randomness (around FILL > Row angle; 180 = any direction), strokes per cm2,
  how much the density follows the light, tone curve, invert, edge spill.
  - separate: every stroke on its own, as on paper. The machine jumps between
    strokes; jumps longer than MACHINE > "Trim jumps longer than" are cut, and
    shorter ones leave a loose thread to snip by hand. Slow, but the look of
    the drawing. examples/17_scatter_strokes_gradient is the plotter study.
  - continuous: one thread runs through the same stroke positions, every
    stitch a stroke at its own angle: no jumps, a connected, scribbled look.
  Knots (tie stitches) are only sewn where the thread is cut, so short jumps
  between strokes do not leave blobs.

Knock-out (LAYER > "Cut away fill hidden under shapes above", on by default)
  The part of a fill covered by shapes drawn on top of it is not sewn, as on
  screen: in the plotter study the square has a round hole under the circle.

Contour fill
  Concentric rings offset from the outline.

Cross stitch
  A grid of X's at the fill angle, whole cells only, so the edge is stepped.
  Each run of cells is one zigzag out and the opposite zigzag back, which
  completes every X without a wasted stitch; an arm of the shape is finished
  before moving to the next. No underlay. "Cross passes" thickens the thread.
  Which leg of the X lies on top alternates from cell to cell, unlike hand
  work, and runs that are not stacked on each other are joined by a jump.

Gradients (BLEND tab)
  A blend fill shares one shape between thread A and thread B. "Gradient runs"
  chooses the technique:
  - Along the rows (feather): rows run in the gradient direction and each pair
    of rows changes thread at a different place. The seam becomes interlocking
    fingers, like hand long-and-short stitch. Finest step: one pair of rows.
  - Across the rows (line mix): rows lie across the gradient and whole rows go
    to one thread or the other, as in Janome550E_Gradients, but chained: a
    chain steps over up to 4 mm of the other thread's rows with a stitch along
    the edge instead of jumping after every line. This is what commercial
    software calls an accordion or colour blend (two layers whose densities
    add up to one fill), kept on one shared row lattice. Finest step: one row.
  - Overlay: the digitizers' layered blend. A covers the whole shape at full
    density; B is laid over it in whole rows that thin out, same angle, at
    most 1/1.3 of a normal fill (0.45 mm over 0.35 mm), stopping where its
    rows would be more than "Most open rows" apart. B's rows sit between A's
    rows and its needle points between A's. Soft, but the thickest.
  - 2D dither: the shape is cut into cells ("2D cell length" by "2D cell
    height") and each cell goes to one thread, decided by an image-dithering
    kernel: Floyd-Steinberg, Atkinson, Jarvis-Judice-Ninke, Stucki or an
    ordered Bayer 4x4. The mix varies in both directions at once.
    To avoid a jump per cell it is sewn B, A, B: first the B cells where A
    dominates (linked by travel that A will cover), then all of A, then the
    rest of B. One extra thread change. It is the slowest to rebuild (about
    2 s for a 95 mm shape) and uses the most travel thread; on the Blend
    field design it sews with 14 jumps and 8 trims.
    Its travel is the least hidden of all the techniques: to get out of a
    finished patch the needle may run along rows of its own thread (assumed to
    sink between them; not yet confirmed on fabric) or, as a last resort,
    across them, which will show as a short stitch of the same colour. On the
    self-test's three awkward shapes that was 121 mm along and 297 mm across
    rows, out of 1.5 m of travel.

  "Mixing pattern" (first two techniques) sets how the change is spread from
  row to row: Even (golden-ratio sequence along the rows, error diffusion
  across them), Random, Ordered, Stripes, Wave. "Pattern period" sets the
  rhythm of the last two.

  "Transition profile" shapes the change along the gradient: S-curve, Linear,
  Exponential, Concave, Convex (the accordion profiles of commercial software).

  "Fade to bare fabric": thread B is not sewn at all, so A thins out and the
  cloth shows through: an accordion fill in one thread. Underlay is left out
  and there is no travel through the open part; "Most open rows" is the widest
  gap between rows at the open end. Best with the line mix (2 jumps on the
  Blend field design) or the feather (6). With the 2D dither every isolated
  cell needs its own jump, 186 on that design, so avoid that combination.

  The generators turn the rows to suit the technique; "Extra row rotation"
  adds to that. The gradient can be linear, radial or a noise field.
  In the line-mix and overlay techniques the edge stitches that link rows show
  at the outline, so they look best with a satin border over the edge.
  In the first three techniques thread B is sewn after A and travels only
  through its own rows still to be sewn; a piece of B it cannot reach that way
  costs a jump and two ties.

  Looked at and left out: gradients printed on the thread while sewing (needs
  a thread-colouring unit), and guide-line "fanned" running stitch, which the
  fade to fabric already gives.

SEQUENCING (MACHINE tab)
  Layers are sewn bottom to top. Inside a layer, stitching is grouped by spool
  to save thread changes, and objects can be reordered to shorten travel. Each
  separate run gets a tie-in and tie-off. Gaps up to "Sew across gaps" are sewn
  directly; longer ones become jumps; jumps over the trim length are marked as
  trims. Stitches are snapped to 0.1 mm, very short ones are dropped, long ones
  are split.

TIME
The report estimates how long the design takes on the machine, with the parts:
sewing (each stitch at MACHINE > "Machine speed", long stitches slower), jumps
(the hoop moving), thread cuts (MACHINE > "Time per thread cut") and thread
changes (MACHINE > "Your time per thread change", plus time to lay foam for
3D puff). It is a guide: compare with the time your 550E shows for a design
and adjust the speed setting until they agree.

CHECKS
  The report lists stitch counts by role, size, longest stitch, thread length
  per spool and a rough sewing time. Export is refused if the design leaves the
  hoop. The Density view shows needle points per square millimetre; red cells
  are above the warning level.

JEF EXPORT: WHAT IS AND IS NOT VERIFIED
  Verified here: every export is read back and compared needle point by needle
  point with the plan (run the self-test below). The header layout, hoop code 4
  (SQ20b), palette slots, jump, colour-change and end records follow the file
  from Janome550E_Gradients, which was checked there against pyembroidery.
  Not verified:
  - Nothing from this tool has been sewn on the machine yet.
  - RE20b uses hoop code 2 from the published 140 x 200 table entry; untested.
  - "Write trim records" is OFF by default. When ON, a trim is written as
    three zero-length jump records, as pyembroidery (and so Ink/Stitch) does.
    Whether the 550E cuts on it is untested. With it off, the machine's own
    jump-thread-trimming setting decides.
  - Placement of designs that are not centred. The header stores the design
    size as symmetric about the hoop centre so that it keeps its position;
    the reference file was a centred design. Trace the outline before sewing.
  - The panel was checked by rendering it; sliders, pan and zoom have not
    been driven by hand yet.
  - Palette slots are the nearest Janome chart colour, only a hint. Follow the
    thread order in the _report.txt file.

FIRST STITCH-OUT
  Sew the Sampler on the fabric and stabiliser you plan to use, with padding
  layers at 2. Check the hoop shown on the machine, trace the outline, then
  compare: column edges (pull compensation), fill coverage (row spacing), the
  five padded columns, and whether jumps get trimmed. Adjust, save a preset.

NOT DONE YET
  - Satin columns from an arbitrary filled shape (finding the centre line).
  - Self-folding 3D textiles (heat-shrink thread hinges, as in OriStitch):
    left out, it needs special thread and a different design process.
  - Real mouse use has not been tested by a person; the self-test drives the
    panel with simulated clicks. Nothing has been sewn on the machine yet.
  - Flow lines in Image mode follow the picture's contours; true photo
    thread painting (many layered colours) is not attempted.
  - PES and other formats beyond JEF and DST.

ADDING ARTWORK
  Extend Generator in Generators.pde, add it to the list in setup() and to the
  "gen.type" choice in Params.pde. Inside build():
      int a = d.thread(0xff236e78, "teal");
      SatinStyle s = new SatinStyle();     // panel values; override any field
      s.padLayers = 3;
      d.add(new SatinObject(path, t -> 2 + 4 * sin(PI * t), false, a, s), 1);
  The last argument is the layer.

SELF-TEST (terminal)
  /Applications/Processing.app/Contents/MacOS/Processing cli \
      --sketch="<this folder>" --output=/tmp/stitchlab_build --force --run selftest
  Exports the built-in generators and reads each JEF back, then rebuilds every
  generator with each setting at its minimum and maximum (about 680 cases),
  checking for errors, invalid coordinates, hoop limits, stitch length and a
  matching JEF, then repeats every BLEND setting inside each gradient
  technique, with and without the fade to fabric. Also checks blend thread order, the E-key export, and that a
  U shape, a ring with a hole and a comb are filled without a jump inside
  (picture: exports/selftest_routing.png).
  SVG import: examples/svg_features.svg (one of each supported feature),
  plus ~/Desktop/test_embroidery.svg and three files from ../PLOTS and
  ../glyph_moro when they exist: each is loaded, exported and its JEF read
  back. The feature file is also checked for real size and centring, gradient
  colours, gradient geometry (field 0 at the start, 0.5 in the middle and 1
  at the end of linear, diagonal, rotated and radial gradients, and of the
  gradient in test_embroidery.svg), thread merging, a per-layer setting
  changing only its layer, hiding a layer not moving the others, a new file
  starting at real size, preset save / load, every per-layer setting at its
  extremes on every layer, and the panel driven by simulated clicks (layer
  selection, per-layer edits, reset, thread picker, layer checkbox).
  Any setting can be given after --run as id=value, e.g.  blend.mode=1
  (ids are listed in Params.pde). Open an SVG at start:  svg=/path/file.svg

ALL IN ONE PAGE (3 STITCHES > ALL IN ONE)
  To prepare an SVG without jumping between tabs. The page holds, for the whole
  drawing, a layer, or the shapes you select: the stitch type tiles of fills and
  lines, the main settings of the chosen type (they change with it), the line
  settings, thread weight, sewing order and stop, and the hoop, fabric and
  simplification. They are the same settings as on their own pages (a change
  here is a change there); each part ends with a link to its full page. The SVG
  page has a button "NEXT: PREPARE THE STITCHES" that goes there. Step 3 opens
  on this page. Resting the mouse on a step button lists its pages.

MACHINE CHECK (after every export)
  The .jef and .dst are read back from the disk and checked: every needle point
  as planned in both files, at most 200,000 stitches and moves (the MC550E's
  limit per design), every point inside the hoop's sewing field, the longest
  stitch, stitches shorter than 0.3 mm, the hoop code and the number of threads.
  The result shows over the preview (a click closes it) and is written to the
  _report.txt. Checked independently of this program too: a separate reader
  written from the format notes decoded the .jef and .dst of four SVG exports;
  header counts and extents matched, and both files had identical needle points.
  Still only a test sew-out on the machine can confirm it.
  For single-hoop files, the hoop bounds and encoded JEF move count are also
  checked before writing. Each tapestry part has its own check.

FINE SATIN LINES
  In Auto, lines thinner than "Auto: satin from width" (1.5 mm) are sewn as
  running stitch: lower it, or choose Strokes as: Satin column. Pull
  compensation is held to a quarter of the width per side on columns under
  1 mm wide (on average), so a 0.6 mm line sews about 0.9 mm wide instead of
  1.0 mm or more. About 0.8 mm is the finest satin that still looks like satin;
  for finer lines use triple running stitch (RUN > Passes).

FUR FILL (FILL > Fill type: Fur)
  Rows of hairs across the stitch angle; each hair has a random length and
  lean; rows overlap. Settings: hair length, length randomness, space between
  hairs (0.45 mm; it follows the density setting), angle randomness, row
  overlap. A base (on by default) is sewn first: an open fill in the same
  thread, rows running the way the hairs lie, so no cloth shows between hairs.

LINE STYLES (RUN > Line style)
  Backstitch, stem stitch (rope), chain stitch, French knots and hairy line,
  built on the running stitch of lines. "Style width" sets the size; knots also
  have a spacing.

SIMPLIFY (6 SEW > MACHINE > Simplify)
  0 % (the default) changes nothing. Above it: fill and hatch rows up to 60 %
  further apart, satin up to 35 %, fill and running stitches up to 50 % / 40 %
  longer (fill stitches no longer than 7 mm, running no longer than 4 mm unless
  set longer). The shapes are not touched. The report shows stitches and time
  saved against the last build at 0 %.

VIEW SETTINGS ARE NOT PART OF A PROJECT
  Opening a project or undoing keeps the current view (view mode, jumps,
  needle points...). The fabric colour stays with the project.

LARGE TAPESTRY IN PARTS (step 7 TAPESTRY)
  For a piece of any size larger than the hoop. Turn on "Large tapestry in
  parts", give the finished width and height (the SVG is fitted inside it, or
  keeps its own size), and the design is built whole at that size, then its
  stitches are cut into hoop-sized parts.
  - Parts and seams: a grid as big as the hoop allows (MACHINE > Hoop). In "one
    cloth" mode neighbouring hoopings overlap by MACHINE > Overlap between
    hoopings and the seam runs down the middle of that strip. A toothed seam (a
    zig-zag) hides the join better than a straight one. The stitches of each
    side reach "Stitches overlap at the seam" past it, so no cloth shows.
    The seams can be moved sideways and down so they miss a face or a detail.
  - Stitches are cut, not shapes: every stitch of a part is a stitch of the
    whole design (the self-test checks this), so the rows of a fill keep the
    same lattice and angle across a seam. Gaps of up to 4 mm along a seam are
    sewn across instead of trimmed. Objects that fit in one hooping are never
    cut: they go whole to the part that holds their centre.
  - One cloth: two registration crosses on every seam. The earlier part sews
    them last (basting thread); the later part sews the same crosses first,
    then a stop (thread change) to check they fall on the old ones. Its worksheet
    shows them at 1:1 inside the hoop's grid, to hoop by. Move the design with the
    machine's position keys until the needle falls on the first cross's centre.
    The 550E's manual lists a fine position / angle adjustment; not yet tried.
  - Separate panels: each part on its own cloth, which starts by sewing the
    panel's seam line in basting thread, as the line to join the panels along.
  - Order: from the centre outwards (each part touches one already sewn), or
    row by row in a zig-zag. Shrink compensation (%) scales the whole design up.
  - Hoop direction: upright, turned 90 degrees (parts as wide as the hoop is
    tall, for wide pieces), or automatic (whichever gives fewer parts). A turned
    part's stitches are turned a quarter turn clockwise in its file: hoop the
    cloth with the top of the design towards the right of the hoop. The
    worksheets show each part as it sits in the hoop.
  - Export (the page's button, or EXPORT JEF while it is on): per part a .jef,
    .dst, worksheet and machine check, named _01_B4 ... (order, then row letter
    and column number); a map of all parts (_map.svg, in mm) and the steps.
  - Not tested on cloth yet: sew the first two parts as a test.

  The step 7 TAPESTRY page holds everything for it, in order: a switch (turning
  it on keeps the design as it is), 1 size, 2 hoop and its direction, 3 how the
  parts are joined (one cloth / separate panels, as two cards), 4 seams, 5 order
  and shrinking, 6 the result (parts, size, time) with the export button and how
  to sew it. The overlap between hoopings moved here from the MACHINE page.

OUTLINES ONLY (3 STITCHES > GENERAL, or ALL IN ONE)
  To sew only the outlines of a drawing or composition: turn off "Sew filled
  shapes". Shapes that have a fill but no line in the SVG get no outline from
  that alone: turn on "Outline shapes that have no line", and their edge is
  sewn as a line in the fill's colour, "Width of those outlines" wide (running
  stitch under the Auto satin width, satin from it; Strokes as and Line style
  apply too). "Hide lines under shapes above" still hides outlines covered by
  shapes drawn on top, even when the fills are not sewn. Both work on the
  whole design, a layer or selected shapes.

STITCH DIRECTION PER SHAPE (FILL > Stitch direction)
  "Stitch angle" sews every shape at the same angle. "Along each shape" turns
  the stitches of every filled shape along its own length (the main axis of its
  outline), like petals around a flower or leaves on a stem; "Across each
  shape" at right angles to it. Measured on each shape's own outline, so shapes
  drawn on top of it do not change it. SVG drawings and compositions only.

LONG & SHORT SHADING (FILL > Fill type: Long & short)
  Thread painting: rows of stitches along the shape, in bands of shades of the
  thread (2 to 4, the middle one the thread itself, lighter and darker by
  "Difference between shades"). Where two shades meet, the boundary moves half
  a stitch from row to row (long, short, long...) plus a little randomness, so
  they interlock instead of meeting on a line. "Lightest shade at": the pointed
  end (petal tips), the wide end, the top or the bottom of each shape. On an
  SVG gradient the gradient's two colours are the shades instead. The shades
  are new threads in the report (named "light 18%", "dark 18%"); a shade used
  by several shapes is one thread.

EXAMPLE PROJECTS (examples/, the EXAMPLES list in the top bar, or OPEN)
  The gallery opens examples as untitled copies. Use the wheel or arrow keys
  to browse pages. Click a thumbnail to open it. Esc closes the gallery.
  If a project has edits, choose Save, Discard changes or Cancel.
  01-17 pattern makers, pictures and the SVG feature tour (as before).
  18_flowers_long_and_short     petals in long & short, leaves along their length,
                                cross-hatched centres, stems in stem stitch
  19_flowers_fur_and_chain      fur petals, cross-stitch centres, two-shade leaves,
                                stems in chain stitch
  20_flowers_outlines_only      no fills: outlines of shapes without a line, in
                                backstitch, lines under shapes above hidden
  21_flowers_tapestry_one_cloth the flowers at 45 x 45 cm, one cloth, toothed seams
  22_flowers_tapestry_panels_turned  42 x 42 cm in panels, hoop turned 90 degrees
  23_hand_embroidery_line_styles  backstitch, stem, chain, French knots, hairy line
  24_fine_satin_lines           satin lines 0.8 mm wide
  25_simplified_to_save_time    Simplify at 50 %
  26_motif_and_floral_fills     floral vine and motif fills
  27_applique                   fabric patches instead of fills
  28_radial_fans                a partly open fan and variable spacing
  29_tile_study                 staggered rows of repeated knots
  30_guided_lines               rows shaped by a five-point curve
  31_turning_satin              a satin ribbon with five editable crossbars
  32_curved_letters             letters following a curved baseline
  33_tatami_card                nine samples of patterned tatami
  flowers.svg is the drawing of 18-22. "--run makeexamples" writes the ones
  missing (add "all" to write them all again).

PROJECT NOTES (1 DESIGN > NOTES)
  Free text saved with the project: a description, how it was made, what to
  try. Click the box to type (Enter: new line, Cmd+V: paste, Esc or a click
  outside: done). A project with notes opens on this page. The example projects
  have their notes in Catalan and English (examples/example_notes.json, shown in
  the language of the interface); edited, they become ordinary notes.

LONG & SHORT: BREAKING THE RINGS
  "Random penetration (mm)": each row of a shade reaches a random depth into the
  next one, so the line where they meet breaks up. "Shades differ from shape to
  shape (%)": each shape moves its shade edges a little, so shapes of the same
  size side by side (the petals of a flower) do not line them up into a ring.

Use the CLI argument reviewtest for the focused UI, stitch and export checks.

CALIBRATION SAMPLE (1 DESIGN > Generator: Calibration sample; example 34)
  A test of about 115 x 125 mm (fits every hoop) sewn with the settings as they
  are, on the cloth and thread of the real piece:
  - top: five tatami squares at 80, 90, 100, 110 and 120 % of the density,
    numbered by 1 to 5 small bars under each;
  - middle: satin columns 1, 2, 3, 4 and 6 mm wide, 40 mm long;
  - bottom left: a 40 x 40 mm square, rows across, with two 40 mm rulers;
  - bottom right: a square with a satin border, to see gaps between them.
  Measure it and type on the DESIGN page: the square that covers best, the big
  square's width (along the stitches) and height, and the 3 mm column's width.
  It suggests row spacing (current / 0.8..1.2), fill pull compensation (+ half
  the width lost), satin pull compensation (+ half the width lost) and the
  tapestry shrink (% lost in height, up to 3 %). APPLY THESE SETTINGS sets them
  as one undo step and clears the measurements.

VERSION CONTROL (git)
  The folder is a git repository. exports/, recovery/ and prefs.json are left
  out (.gitignore). "git log" lists the versions; "git diff" shows what changed
  since the last one.

FEWER THREAD CUTS (6 SEW > MACHINE, or ALL IN ONE > Whole design)
  Off by default (files stay exactly as they were). When on, instead of cutting
  the thread to reach the next piece of the same colour, the needle travels in
  running stitch along a route that stitches still to come will cover: a 0.5 mm
  grid counts, per thread, the stitches still to be sewn through each cell; a
  route may only use cells crossed later by a thread no lighter than the one
  travelling (a dark travel under a light fill could show). A* search, at most
  three times the straight distance, then straightened. The pieces themselves
  are sewn exactly as before. The report says how many cuts were avoided.
  Measured: flowers (example 18) 199 -> 124 cuts, 44 -> 35 min; woodblock
  landscape (05) 98 -> 57 cuts, 48 -> 43 min. Pieces separated by bare cloth
  keep their cuts (nothing can hide the thread there). The self-test checks
  that every travel stitch lies under a later stitch.

FUR: FLOWING HAIRS (FILL > Fur > Fur style)
  "Flowing hairs" (now the default): hair roots at random inside the shape (as
  many as the rows style would have), each hair of its own length and lean, the
  direction turning slowly across the shape ("Flow of the hair", +/- degrees),
  tips allowed past the outline ("Hairs past the outline", mm; roots stay
  inside). The thread goes root, tip, next root..., the roots taken in strips
  across the hair direction. "Rows (ragged edge)" is the earlier, tidier look.

PATTERN FILLS (FILL > Fill type 21-24, example 35)
  From quilting, Japanese embroidery and generative art; sewn like a hatch
  (HATCH > passes: triple for a hand-sewn look; stitch length, capped at 1.2 mm
  on the curved ones so circles stay round). "Pattern size" sets the scale.
  - Pebbles: circles of three sizes packed into the shape, each sewn once round
    and on to the side facing the next, then a short step across: chains.
  - Sashiko (hitomezashi): every grid row and column is a dashed line starting
    on cell 0 or 1 at random; the dashes meet into "stair" outlines, traced as
    continuous lines.
  - Scales (clamshell / seigaiha): rows of half circles shifted by a radius,
    with "Rings in each scale" nested inside, sewn there and back.
  - Truchet: tiles with two quarter circles joining the middles of neighbouring
    sides, turned at random; they join into closed curves.
  Grids follow the stitch angle; every shape has its own random seed, so the
  same project always gives the same file.

MORE LINE STYLES (RUN > Line style, example 36)
  Added to backstitch, stem, chain, French knots, hairy, herringbone, feather and
  double running: dashed (short satin dashes joined by a single fine stitch: the
  thread cannot break, so the dash is bold and the gap is fine), open zigzag,
  blanket (buttonhole), a line of cross stitches (one diagonal going, the other
  coming back, so every cross is complete), fly stitch, scallops, wave and a
  chain of diamonds (upper zigzag going, lower one coming back). "Style width"
  sets their size; "Stitch length" the dash, zigzag and wave pitch. lines.svg
  (16 lines) is the drawing of example 36.
