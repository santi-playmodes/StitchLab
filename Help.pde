// ---- Info tips --------------------------------------------------------------
// Plain-language help for every tab and setting, shown when the mouse rests on
// it. Written for someone new to machine embroidery.

HashMap<String, String> HELP = new HashMap<String, String>();

String helpFor(String id) {
  if (HELP.isEmpty()) fillHelp();
  String h = lang.equals("ca") && helpCa().containsKey(id) ? helpCa().get(id) : HELP.get(id);
  return h == null ? "" : h;
}

void h(String id, String text) { HELP.put(id, text); }

void fillHelp() {
  h("letter.font", "Choose the outline font used to create the letters. The fill settings control the stitches.");
  h("letter.bold", "Make the letter strokes wider.");
  h("letter.bow", "Bend the line of text. Use a negative value to bend it the other way.");
  h("fill.texture", "Shift needle positions between rows to change the texture of tatami. Stagger cycle controls the repeat.");
  h("fan.sweep", "Set the size of the fan. 360 degrees covers a full circle. Row angle turns it.");
  h("fan.core", "Leave a clear radius around the focus to avoid crowding. Extra rays begin farther out.");
  h("tile.unit", "Right-click a single SVG shape and capture its outline. Choose Captured outline here to repeat it. A diamond is used until one is captured.");
  h("tile.pitch", "Width of a repeating unit. Line spacing adds a gap between rows.");
  h("tile.shift", "Move every second row sideways by a fraction of the repeat width.");
  h("tile.mirror", "Flip every other repeat left to right.");
  h("guide.0", "Offset at 0% of the row. The five heights define the guide curve.");
  h("guide.1", "Offset at 25% of the row. The five heights define the guide curve.");
  h("guide.2", "Offset at 50% of the row. The five heights define the guide curve.");
  h("guide.3", "Offset at 75% of the row. The five heights define the guide curve.");
  h("guide.4", "Offset at 100% of the row. The five heights define the guide curve.");
  // tabs
  h("tab:DESIGN", "Where the design comes from: one of the built-in pattern makers, an SVG drawing, or an image.");
  h("tab:SVG", "Open an SVG drawing, see its layers and colours, and choose a real thread for each colour.");
  h("tab:GRADIENTS", "Every colour gradient in the SVG, and how each is turned into two (or more) threads.");
  h("tab:LAYER", "How an SVG layer (or a selected shape) becomes stitches: fills, strokes, angle, density.");
  h("tab:FILL", "How areas are covered: solid rows (tatami), rings, cross stitch, or open line patterns (hatching).");
  h("tab:HATCH", "Settings for the open line fills: line spacing, line shape, flow, spiral and so on.");
  h("tab:SATIN", "Satin is the smooth, shiny zigzag used for lines and narrow shapes. Its density, style, support stitches.");
  h("tab:VOLUME", "Raised satin: extra layers of stitching hidden under the top so the column stands up from the fabric.");
  h("tab:RUN", "Running stitch: a simple dotted line of single stitches, used for thin lines.");
  h("tab:BLEND", "Mixing two threads to make a colour gradient.");
  h("tab:MACHINE", "Settings about the machine and the stitch file: hoop, stitch limits, thread cuts and knots.");
  h("tab:VIEW", "How the preview looks. Changes nothing in the stitch file.");

  // design
  h("gen.type", "Which pattern maker makes the design. 'SVG file' sews a drawing you open; 'Image' works from a picture.");
  h("gen.seed", "The random number behind the design. Same seed, same design; change it for a new variation (key R).");
  h("gen.count", "How many elements the pattern maker draws.");
  h("gen.scale", "Overall size of the design, in millimetres.");
  h("gen.width", "Width of the satin columns the pattern maker draws.");
  h("gen.wild", "How irregular the design is: 0 is calm, 1 is wild.");
  h("gen.palette", "The set of thread colours the pattern maker uses.");

  h("tartan.sett", "The stripe sequence of the tartan, repeated and mirrored.");
  h("tartan.scale", "Width of one stripe unit. Bigger means wider stripes.");
  h("tartan.spacing", "Distance between the stitched thread lines inside a stripe. Smaller is denser and more solid.");
  h("ca.kind", "Rule-based patterns: an elementary automaton (each row grows from the row above), an XOR pattern, or the Game of Life.");
  h("ca.rule", "The rule number (0-255) of the elementary automaton; 30, 90 and 110 are famous. For XOR, it changes the pattern size.");
  h("ca.cell", "Size of each cross-stitch cell.");
  h("curve.kind", "Mathematical curves drawn by a turtle: space-filling, snowflake, dragon, Gosper, triangle and a branching plant.");
  h("curve.depth", "How many times the drawing rule is repeated. Higher is more detailed (and many more stitches).");
  h("curve.as", "Sew the curve as a single line, a bold triple line, or a narrow satin.");
  h("lace.cells", "How many openings the lace net has.");
  h("lace.net", "Random cells (Voronoi) or a honeycomb. Sew on water-soluble stabiliser and wash it away for free-standing lace.");
  h("img.mode", "Engraving: lines that thicken where the picture is dark. Flow: lines that follow the picture's shapes. Colour regions: a few threads, like a photo stitch. String art: one thread between pins on a circle. Scatter strokes: random short strokes, longer where the picture is light.");
  h("img.contrast", "Higher brings out the dark parts more strongly.");
  h("img.invert", "Sew the light parts instead of the dark ones: for light thread on dark fabric.");
  h("img.colours", "How many thread colours the picture is reduced to.");
  h("img.cell", "Size of the smallest detail kept. Smaller follows the picture better but makes more, smaller areas.");
  h("img.pins", "Number of pins around the circle the thread runs between.");
  h("img.chords", "How many straight lines are stretched. More lines, darker and more detailed (and much more thread).");
  h("img.fade", "How much each line 'uses up' the dark it crosses. Lower lets lines pile up in dark areas.");

  h("comp.recipe", "What the composition draws: a layered landscape of patterned bands, a collage of patterned forms, or a round medallion of patterned rings.");
  h("comp.palette", "The family of thread colours the composition uses.");
  h("comp.ratio", "Height of the composition compared with its width.");
  h("exportShapes", "Save the generated shapes (not the stitches) as an SVG with layers, to keep drawing on them in Inkscape. Open it again here with OPEN.");

  // svg
  h("svg.size", "Real size uses the drawing's own millimetres. Fit to hoop scales it to fill the hoop.");
  h("svg.scale", "Make the drawing bigger or smaller (100 % = real size).");
  h("svg.dpi", "Only for files that do not say their real size. Illustrator files use 72, Inkscape 96. Auto guesses.");

  // layer
  h("thread.weight", "How thick the thread is. Higher numbers are finer: 40 wt is standard embroidery thread, 60 wt is fine (small details, lettering), 30 and 12 wt are thicker and bolder (12 wt reads like a drawn line, good for hatching and scattered strokes). Fill and satin spacing follow it, the preview draws it at its thickness, and the report suggests a needle.");
  h("svg.fills", "Sew the filled areas of the drawing.");
  h("svg.strokes", "Sew the outlines (strokes) of the drawing.");
  h("svg.strokeas", "Thin outlines look best as running stitch, wide ones as satin. Ripple echoes the line several times side by side.");
  h("svg.join", "Drawings made of many short lines need a thread cut between each. Lines whose ends are this close are sewn as one, with no cut.");
  h("svg.satinmin", "In Auto, outlines at least this wide become satin; thinner ones become running stitch. For fine satin lines lower this, or set Strokes as: Satin column. About 0.8 mm is the finest satin that still looks like satin; below that use a triple running stitch.");
  h("svg.strokew", "Force every satin outline to this width. 0 keeps the width drawn in the SVG. Pull compensation adds a little to each side (less on very fine lines).");
  h("svg.order", "Keep stacking: shapes on top in the drawing are sewn on top. Group by colour: fewer thread changes, but overlaps may come out in the wrong order.");
  h("svg.density", "How close the stitch rows are, compared with normal. More than 100 % is denser and heavier; less is lighter and shows the fabric.");
  h("svg.gradangle", "Also sew gradient fills at the stitch angle above, instead of along their gradient.");

  // run
  h("run.len", "Length of each stitch in a running line. Shorter follows curves better; longer is smoother on straight lines.");
  h("run.bean", "Sew each stitch once, three or five times (back and forth) for a bolder line.");

  // satin
  h("satin.spacing", "Distance between satin stitches. Smaller is denser, shinier and covers better; too small can pucker the fabric.");
  h("satin.pull", "Thread pulls the fabric in, so satin comes out narrower than drawn. This widens each side to make up for it.");
  h("satin.maxlen", "Very long satin stitches can snag. Stitches longer than this get extra needle points in the middle.");
  h("satin.short", "On tight curves the inner edge gets crowded; every other stitch is shortened there.");
  h("satin.shortdist", "How crowded the inner edge must be before stitches are shortened.");
  h("satin.shortinset", "How much shorter the shortened stitches are.");
  h("satin.ucenter", "Underlay: a hidden line along the middle, sewn first, that holds the fabric still under the satin.");
  h("satin.uedge", "Underlay: hidden lines along both edges, for crisp, even satin edges.");
  h("satin.uzig", "Underlay: a hidden open zigzag, for wide satin that needs more support.");
  h("satin.randw", "Make each satin stitch a little wider or narrower at random, for a hand-made or furry edge.");
  h("satin.rands", "Make the gaps between satin stitches a little uneven, for a looser, hand-made look.");
  h("satin.randsplit", "Where long stitches are split, place the split at random so no groove shows.");
  h("satin.style", "Normal satin; E-stitch (a blanket-stitch edge); or carved satin, where split points draw diagonal, chevron or wave patterns into the shine. The carved styles also work on satin fills (Fill type: Satin); E-stitch is for satin lines only.");
  h("satin.carve", "For carved satin: how far apart the carved lines are. For E-stitch: the distance between spikes.");
  h("satin.puff", "3D puff: satin sewn over a sheet of craft foam for a raised look. The machine stops before these so you can lay the foam; tear away the extra foam after.");
  h("satin.puffspacing", "Puff satin must be very dense to cut through and cover the foam. 0.16 to 0.2 mm is typical.");
  h("satin.uinset", "How far the underlay stays inside the satin's edges, so it never peeks out.");
  h("satin.uzigspacing", "Distance between the stitches of the zigzag underlay.");

  // volume
  h("pad.layers", "Extra satin layers sewn under the top one. More layers raise the column higher. Start with 1 or 2.");
  h("pad.spacing", "Density of the padding layers. They are open (wider apart) because the top layer covers them.");
  h("pad.min", "Width of the lowest padding layer, as a fraction of the column. Narrow at the bottom gives a rounded top.");
  h("pad.max", "Width of the highest padding layer, as a fraction of the column.");
  h("pad.cords", "Running lines along the column under the padding: a firm core, like a cord under the satin.");

  // fill
  h("fill.mode", "Tatami: dense parallel rows (solid colour). Rings: follow the outline. Cross stitch: grid of X's. Hatch, meander, curve: open line patterns where the fabric shows through. Scatter strokes: short strokes at random angles whose length follows the light, like a pen-plotter drawing. Satin: smooth shiny rows from edge to edge, best for narrow shapes (up to about 1 cm wide); its settings are on the SATIN page.");
  h("cross.size", "Size of each cross-stitch square.");
  h("cross.passes", "Sew each cross once or several times, for thicker crosses.");
  h("fill.spacing", "Distance between fill rows. 0.4 mm covers solidly; larger lets the fabric show.");
  h("fill.len", "Length of each stitch in a row. About 3 mm is usual for fills.");
  h("fill.angle", "Direction of the rows. Different angles catch light differently, which makes neighbouring areas look different.");
  h("fill.stagger", "Stitch ends move a little from row to row so they do not line up into visible lines.");
  h("fill.pull", "Fills shrink a little across the rows. This lengthens each row end to make up for it.");
  h("fill.jagged", "Rows stop at random distances from the edge, for a soft, fuzzy edge (fur, feathers).");
  h("fill.randoffset", "Scatter the stitch ends inside the rows, removing the regular texture.");
  h("fill.under", "Underlay: a hidden open layer across the rows, sewn first, that stops the fabric from moving.");
  h("fill.underspacing", "Distance between underlay rows.");
  h("fill.underinset", "How far the underlay stays inside the edge.");
  h("fill.edgewalk", "Underlay: a hidden line round the edge, for clean outlines.");
  h("fill.travel", "Move between parts of a shape with hidden stitches under the fill, instead of cutting the thread.");
  h("fill.echo", "Running lines around the shape, like quilting, that make it puff up slightly (trapunto).");
  h("fill.echogap", "Distance between the echo lines.");

  // scattered strokes
  h("scatter.minlen", "How long the strokes are where the picture or gradient is darkest.");
  h("scatter.maxlen", "How long the strokes are where it is lightest. Up to about 9 mm is safe; very long stitches can snag.");
  h("scatter.lenrand", "Make each stroke a bit longer or shorter at random, so they do not look all alike.");
  h("scatter.anglerand", "How much each stroke's direction varies around FILL > Row angle. 180 means any direction at all.");
  h("scatter.density", "How many strokes per square centimetre where it is lightest.");
  h("scatter.follow", "How much fewer strokes go into dark parts. 0: the same number everywhere (only the length changes).");
  h("scatter.gamma", "Bends the light-to-dark scale: above 1 keeps more of the image dark and short, below 1 more of it light and long.");
  h("scatter.invert", "Long strokes in the dark parts instead of the light ones (for dark thread on light fabric).");
  h("scatter.spill", "Let strokes cross the edge of the shape a little, for a looser, hand-drawn border.");
  h("svg.knockout", "Do not sew the parts of a fill that are hidden under shapes on top of it, as on screen. Saves thread and keeps open fills (hatching, strokes) from showing through each other.");

  // hatch
  h("hatch.spacing", "Distance between hatch lines. Small: dark and dense. Large: light, airy line work.");
  h("hatch.len", "Length of each stitch along the lines.");
  h("hatch.passes", "Sew each line once, three or five times, for bolder lines.");
  h("hatch.cross", "Angle between the line sets of a cross-hatch. In a shaded gradient, the angle between thread A's and thread B's lines (0 = side by side).");
  h("hatch.layers", "Two or three sets of crossing lines.");
  h("hatch.wave", "Straight lines, or waves, zigzags, square waves, scallops or loops.");
  h("hatch.amp", "How tall the waves are.");
  h("hatch.wl", "Distance from one wave to the next.");
  h("hatch.jitter", "Make the lines a little irregular, as if drawn by hand.");
  h("hatch.noise", "Flow field: size of the swirls. Small makes busy, curly lines; large makes broad, slow curves.");
  h("hatch.turb", "How strongly the flow lines bend, or how wildly the scribble wanders.");
  h("hatch.cx", "Move the spiral or fan centre left or right inside the shape.");
  h("hatch.cy", "Move the spiral or fan centre up or down inside the shape.");
  h("hatch.connect", "When the next line starts this close, the machine sews straight to it instead of cutting the thread.");
  h("hatch.inset", "Keep the lines this far inside the edge.");
  h("hatch.minlen", "Leave out tiny bits of line that would each need their own knot and cut.");

  // blend
  h("blend.mode", "How the two threads mix. Feather: long and short stitches into each other. Line mix: whole rows alternate. Overlay: the second thread on top of the first. Dither: patches. Density layers: each thread fades on its own.");
  h("blend.dir", "Direction of the stitches compared with the gradient: along it, across it, or at a fixed angle.");
  h("blend.kernel", "The recipe for the dither pattern, from image processing. Each gives a different texture of patches.");
  h("blend.cell", "Length of each dither patch.");
  h("blend.cellrows", "Height of each dither patch, in rows.");
  h("blend.pattern", "How the change from one thread to the other is spread: even, random, ordered, in stripes or in waves.");
  h("blend.period", "Size of the stripes or waves of the pattern.");
  h("blend.profile", "Where the change happens fastest: evenly (linear), mostly in the middle (S-curve), or more at one end.");
  h("blend.fabric", "Instead of a second thread, fade into the bare fabric.");
  h("blend.open", "When fading to fabric: the widest gap between rows at the faded end.");
  h("blend.field", "For pattern makers: the shape of the gradient (straight, round, or cloudy noise).");
  h("blend.width", "For pattern makers: how wide the zone where the threads mix is.");
  h("blend.rowangle", "Turn the stitches further by this angle (or, with 'Fixed angle', the angle itself).");
  h("blend.astart", "How much of thread A is sewn where the gradient starts (100 % = full coverage).");
  h("blend.aend", "How much of thread A is sewn where the gradient ends.");
  h("blend.bstart", "How much of thread B is sewn where the gradient starts.");
  h("blend.bend", "How much of thread B is sewn where the gradient ends.");
  h("blend.minrun", "Very short bits of one colour need a jump each; shorter ones are merged into the other colour.");
  h("blend.overlap", "The two threads overlap slightly where they meet, so no fabric shows in between.");
  h("blend.conn", "Longest step allowed between rows at a colour seam before the thread is cut.");

  // machine
  h("m.jefhoop", "What the .jef file says about the hoop when you use the 200 x 360 frame. 65535 copies a design Janome made for this hoop. If the machine refuses the file, try 4, or sew the .dst instead.");
  h("m.hoop", "The hoop (frame) you will use; the four MC550E hoops. The design must fit inside it. For RE36b (200 x 360) and SQ14b, sew the .dst file exported next to the .jef.");
  h("m.maxstitch", "No stitch is longer than this; longer ones are split. Long stitches snag.");
  h("m.minstitch", "Stitches shorter than this are dropped: tiny stitches can break the thread.");
  h("m.connect", "Gaps up to this are simply sewn across. Longer gaps become jumps.");
  h("m.trim", "Jumps longer than this are marked to be cut, so no loose thread is left across the design.");
  h("m.lock", "Tiny back-and-forth stitches at the start and end of each piece so the thread cannot pull out.");
  h("m.locklen", "Length of those knot stitches.");
  h("m.trimcmd", "Write thread-cut commands into the file. Leave off until a test shows your machine cuts on them.");
  h("m.group", "Sew everything in one colour together, so you change thread less often.");
  h("m.optimize", "Choose the order of shapes so the needle travels less between them.");
  h("m.spm", "How fast your machine sews, in stitches per minute. The 550E goes from 400 to 860; slower is safer for dense or metallic work. Used for the time estimate.");
  h("m.trimsec", "Seconds the machine needs to stop, cut the thread and start again. Used for the time estimate.");
  h("m.colorsec", "How long you take to change the thread, in seconds. Used for the time estimate.");
  h("m.hot", "Warn where more than this many needle holes fall in one square millimetre. Too many can cut or pucker the fabric.");

  // view
  h("view.mode", "Thread: looks like the embroidery. Technical: colours show the role of each stitch. Density: where the needle hits most.");
  h("view.needles", "Show every needle hole as a dot.");
  h("view.travel", "Show jumps (where the needle moves without sewing) as thin red lines.");
  h("view.thread", "How thick the thread is drawn.");
  h("view.relief", "How strongly raised areas are shaded in the preview.");
  h("view.fabric", "Colour of the fabric in the preview: a preset, or Your colour (set it with Fabric colour, also on 2 THREADS).");
  h("view.speed", "Speed of the sewing animation (Space).");
  h("view.light", "Direction the light comes from in the preview.");
  h("view.texture", "Draw a fabric weave under the stitches.");

  // the SVG tab's own controls
  h("inventory", "Switch between the Janome thread chart and your own list of threads (threads.csv in the sketch folder).");
  h("ui:layers", "Layers of the drawing. Tick to sew, click a name to give that layer its own settings.");
  h("ui:colours", "Colours of the drawing. Click one to choose the real thread sewn for it.");
  h("fithoop", "Scales and centres what the TRANSFORM tab changes (the selected shapes, the layer, or the whole design) so it fills the hoop's sewing field, 1 mm from its edges.");
  h("centrehoop", "Moves what the TRANSFORM tab changes to the middle of the hoop, without changing its size.");
  h("fur.len", "How long the hairs are. They lean the way of the stitch angle.");
  h("fur.rand", "How much shorter a hair may be, at random. 0: all the same length (a ragged satin); 100: from almost nothing to full length.");
  h("fur.step", "Space between hairs along a row. Less: thicker fur, more stitches.");
  h("fur.spread", "How much each hair leans away from the others, at random. More: messier, wilder fur.");
  h("fur.overlap", "How far each row of hairs reaches into the next. More: denser fur with no gaps; less: rows you can see.");
  h("run.style", "Hand-embroidery looks for lines: backstitch (a firm doubled line), stem stitch (a twisted rope), chain stitch (small loops), French knots, a hairy line, herringbone, feather stitch, double running, dashed (short satin dashes joined by a fine stitch, since the thread cannot break), open zigzag, blanket (buttonhole), a line of cross stitches, fly stitch, scallops, a wave or a chain of diamonds. \"Style width\" sets their size.");
  h("run.decosize", "How wide the rope, chain, knots or hairs are.");
  h("run.knotgap", "Distance from one French knot to the next.");
  h("m.simplify", "Fewer stitches and a shorter sewing time, with the same drawing: rows further apart and longer stitches. 0 keeps every setting as it is. The report says how many stitches and minutes you save. Check the result: at high values fills get more open.");
  h("tab:EASY", "Everything needed to prepare an embroidery on one page: the stitch type of fills and lines, their main settings, the thread, the order and the whole design. Each part links to its full page.");
  h("easygo", "Go to the page where you prepare the stitches of the whole drawing, or of the shapes you select, in one place.");
  h("tab:TAPESTRY", "A piece larger than the hoop, of any size, sewn in parts: one cloth re-hooped with registration crosses, or separate panels.");
  h("tap.on", "Cut the design into hoop-sized parts, to make a piece larger than the hoop. The preview shows the parts, the seams and the order.");
  h("tap.size", "Fit: the drawing is scaled to fit inside the tapestry width and height. Keep: it keeps the size it has (SVG size and the handles).");
  h("tap.w", "The finished width of the piece.");
  h("tap.h", "The finished height of the piece.");
  h("tap.mode", "One cloth: the same cloth is hooped again for every part; crosses sewn on the seams line the parts up. Separate panels: each part on its own cloth, joined with a sewing machine afterwards.");
  h("tap.seam", "Toothed: the join between two parts is a zig-zag, which the eye does not follow as it would a straight line. Straight: a plain line.");
  h("tap.teeth", "How deep the teeth of the seam go into each part.");
  h("tap.seamover", "The stitches of each part reach this much past the seam into the next, so no cloth shows between them.");
  h("tap.order", "From the centre outwards: the cloth stays flatter, and every part touches one already sewn. Row by row: simpler to follow.");
  h("tap.shrink", "Dense embroidery pulls the cloth in a little, and over many parts the error adds up. This makes the whole design this much larger to make up for it. Measure it on a test.");
  h("tap.dx", "Moves all the seams sideways, so they do not fall on a face or a detail.");
  h("tap.dy", "Moves all the seams up or down, so they do not fall on a face or a detail.");
  h("tapexport", "Writes every part (.jef and .dst), a worksheet per part with its crosses at 1:1, a map of all the parts and a text with the steps, and checks every file.");
  h("tap.turn", "Upright: parts as tall as the hoop. Turned 90 degrees: parts as wide as the hoop is tall, for wide pieces; the cloth is hooped turned a quarter turn. Automatic takes whichever gives fewer parts.");
  h("svg.outline", "Filled shapes that have no line (stroke) in the SVG get their edge sewn as a line, in the fill's colour. With Sew filled shapes off, only the outlines of the whole drawing are sewn.");
  h("svg.outlinew", "How wide those outlines are. Under the Auto satin width they are sewn as running stitch; at it or above, as satin (or as set in Strokes as).");
  h("step:6", "Step 7 (only if you need it): a piece larger than the hoop, of any size, sewn in parts.");
  h("tapon", "Turns the tapestry on or off. Turning it on keeps your design as it is; then set its size.");
  h("fur.base", "First an open fill in the same thread, its rows running the way the hairs lie, so no cloth shows between the hairs.");
  h("fur.basegap", "Space between the rows of that base. Less: the cloth is better covered, more stitches.");
  h("fill.anglemode", "The way the stitches lie in each filled shape. Stitch angle: all the same. Along each shape: each one follows its own length, like petals around a flower or leaves on a stem. Across: at right angles to it.");
  h("ls.tones", "How many shades of the thread the shape is shaded with, from light to dark (the middle one is the thread itself). On an SVG gradient its two colours are used instead.");
  h("ls.contrast", "How much lighter and darker the shades are. Small: subtle, like the photo of the flowers; large: strong.");
  h("ls.light", "Where the lightest shade goes: the pointed end (the tip of a petal), the wide end, the top or the bottom of each shape.");
  h("ls.len", "Length of each stitch. Longer: smoother and shinier; shorter: follows curves better.");
  h("ls.longshort", "How far the end of one row's stitches is from the next row's, where two shades meet. 0: a straight line between shades; more: they interlock deeper.");
  h("ls.rand", "How deep, at random, each row of one shade reaches into the next, in mm. More: the meeting line between shades breaks up and is no longer seen.");
  h("ls.shaperand", "Each shape moves its shade edges a little, so shapes of the same size side by side (the petals of a flower) do not line them up into a ring.");
  h("tab:NOTES", "Notes of the project: a description, how it was made, what to try. The example projects explain themselves here.");
  h("file:EXAMPLES ▾", "Open one of the example projects: each one shows something StitchLab can do, and explains itself in 1 DESIGN > NOTES.");
  h("cal.best", "Which of the five density squares (1 to 5 bars under it) covers the cloth best without being stiff. 0: not chosen.");
  h("cal.sqw", "The big square is drawn 40 mm wide; measure it on the sewn sample, along the stitches (left to right). 0: not measured.");
  h("cal.sqh", "The big square is drawn 40 mm high; measure it on the sewn sample (top to bottom). 0: not measured.");
  h("cal.sat3", "The middle satin column is drawn 3 mm wide; measure it on the sewn sample. 0: not measured.");
  h("calapply", "Puts the suggested values in the settings (density, pull compensation, tapestry shrinking) and clears the measurements. Undo takes it back.");
  h("m.fewtrims", "Instead of cutting the thread to go to the next piece of the same colour, the needle travels in running stitch along a route that later stitches will cover (never under a lighter thread). Fewer cuts and knots, less time. The visible drawing does not change; the report says how many cuts were avoided.");
  h("fur.style", "Flowing hairs: roots at random, each hair with its own length and lean, the direction turning slowly across the shape, like real fur. Rows: rows of hairs with a ragged edge (the older, tidier look).");
  h("fur.spill", "How far the tips of the hairs may reach past the outline of the shape. 0: the fur stays inside. More: a looser, wilder edge.");
  h("fur.curl", "How much the direction of the hair turns across the shape, like fur that swirls. 0: all hairs lean the same way (plus their own randomness).");
  h("pat.size", "The scale of the pattern: the largest pebble's diameter, the sashiko grid, the scale's radius, the Truchet tile.");
  h("pat.rings", "How many rings are nested inside each scale (seigaiha waves). 0: plain clamshells.");
  h("step:0", "Step 1: where the design comes from: a pattern maker, a composition, your SVG drawing or a picture.");
  h("step:1", "Step 2: the threads: how thick they are, and which real thread sews each colour.");
  h("step:2", "Step 3: the kind of stitches: fill, satin, running stitch, hatching, raised volume.");
  h("step:3", "Step 4: colour gradients: how two threads (or one thread and the fabric) blend.");
  h("step:4", "Step 5: size, angle and position, and which hoop. You can also drag the handles on the preview.");
  h("step:5", "Step 6: the machine settings and the preview. Then press EXPORT JEF and copy the file to a USB stick.");
  h("tab:THREADS", "Thread thickness and the real thread for each colour of the drawing.");
  h("search", "Type a word (for example: thread, thick, angle, size) to find a setting in any step. Esc clears it.");
  h("moreopts", "Shows (or hides) the settings an expert may want. Nothing is lost: a hidden setting keeps its value.");
  h("xf.scale", "Makes it bigger or smaller, keeping its shape. 100 % = as it is. You can also drag a corner of the orange box on the preview.");
  h("xf.sx", "Stretches it wider or narrower only (100 % = as it is).");
  h("xf.sy", "Stretches it taller or shorter only (100 % = as it is).");
  h("xf.rot", "Turns it, in degrees. You can also drag the round handle above the orange box.");
  h("xf.mx", "Moves it to the right (negative: to the left), in mm. You can also drag it on the preview.");
  h("xf.my", "Moves it down (negative: up), in mm. You can also drag it on the preview.");
  h("xf.mirror", "Flips it like in a mirror: left-right or top-bottom.");
  h("view.fabricrgb", "The colour of your fabric, so the preview (and the PNG) look like the real piece. Click to pick a common fabric or any colour. It does not change the stitches.");
  h("view.wheel", "What scrolling does on the preview (two fingers on a trackpad, or the mouse wheel): move the view around, with Cmd held to zoom, or the other way round.");
  h("fabric.type", "Tell it what you embroider on: it adjusts density, pull compensation and underlay to suit (stretchy and fluffy fabrics need more), and the report says which backing to use. Your own changes still apply on top.");
  h("m.endcentre", "After the last stitch the hoop moves back to the middle, ready to take off or to sew the next piece.");
  h("rep.mode", "Repeats the selected shapes (or a layer, or everything): in a circle turned round the hoop centre, like a mandala, or in a grid. The copies are sewn, not just shown.");
  h("rep.count", "How many times the shape appears round the circle (the original counts as one).");
  h("rep.cols", "How many copies across.");
  h("rep.rows", "How many copies down.");
  h("rep.dx", "Distance between copies, across, in mm.");
  h("rep.dy", "Distance between copies, down, in mm.");
  h("satin.randside", "Where the random width acts: both edges, one edge only (the other stays straight), or both edges by the same amount so the column swells and narrows.");
  h("hatch.edgetravel", "When the next line of an open fill is far away, the needle travels along the shape's edge instead of jumping (no loose threads to cut). Longer than this, it jumps.");
  h("view.startend", "Shows where the machine starts (green) and finishes (red).");
  h("measure", "Measure on the preview: drag between two points to see the distance in mm and the angle. M or Esc stops.");
  h("autohoop", "Chooses the smallest of the MC550E's hoops that holds the whole design, centred.");
  h("seq.order", "When the selected shapes are sewn: as the program decides (saving thread changes), before everything else, or after everything else (for a top layer).");
  h("seq.stop", "The machine stops before sewing these shapes, so you can lay appliqué fabric, foam, or change something. Press start to go on.");
  h("tab:ORDER", "The order the machine sews the colours in. Select shapes to sew them first or last, or to stop before them.");
  h("fill.bend", "Straight rows, or rows that bend in an arc or a wave across the shape (like Wilcom's Florentine effect): the light catches the thread in flowing lines.");
  h("fill.bendamt", "How far the rows bend, in mm (negative bends the other way).");
  h("fill.bendwl", "The length of one wave, in mm.");
  h("motif.shape", "Which small shape is scattered inside: circle, star, flower, leaf, heart, triangle, spiral, or a mix.");
  h("motif.min", "Size of the smallest motifs (across), in mm.");
  h("motif.max", "Size of the largest motifs (across), in mm. The big ones are placed first, the small ones fill the gaps.");
  h("motif.gap", "Free space kept between motifs, in mm.");
  h("motif.rot", "How much each motif is turned at random (0 = all upright).");
  h("worksheet", "Writes a sheet at real size: the hoop field with a 1 cm grid, the design, where it starts and ends, and the threads in order. Print at 100 % to place the design on the fabric.");
  h("img.bar", "Distance between the rows of satin bars, in mm. Each bar is as wide as the picture is dark there: smaller numbers show more detail but sew more stitches.");
  h("img.barangle", "Direction of the satin bars, in degrees. In CMYK each colour turns further by its own angle, as in printing.");
  h("app.on", "Instead of stitches, this shape becomes a patch of fabric: the machine sews its outline, stops so you lay the fabric, sews it down, stops so you trim it, then covers the edge with satin.");
  h("app.width", "Width of the satin border that covers the edge of the patch.");
  h("floral.leaf", "How long each leaf is, in mm.");
  h("floral.gap", "Distance between leaves along the stem, in mm.");
  h("floral.flowers", "How many branches end in a flower instead of a leaf.");
  h("floral.wave", "How much the stems wave, in mm.");
  h("m.overlap", "How much neighbouring hoopings overlap, in mm. The registration crosses are sewn in this strip.");
  h("split", "Cuts a design that is larger than the hoop into several hoopings that overlap, each with registration crosses, and writes one .jef and .dst per part plus the steps.");
  h("printbg", "Writes the artwork as a picture at real size (300 ppi, plus an SVG in mm) with the hoop centre marked: print it on printable fabric, hoop it centred on the cross and embroider on top.");
  h("view.badges", "Draws a small picture of each shape's stitch type on the preview, so you see at a glance how everything will be sewn.");
  h("ui:styles", "A style changes several settings at once (stitch type, spacing, row shape...) for the selected shapes, the layer or the whole design. Adjust it afterwards if you like.");
  h("view.hoverpreview", "When on, resting the mouse on a stitch-type picture shows it on the selected shapes for a moment (it recalculates the design, so it can be slow on large drawings). Off by default.");
  h("svg.kooverlap", "With the cut-away on: how far the shape below still runs under the shape above, in mm, so no fabric shows between them when the stitches pull. 0 = cut exactly at the edge.");
  h("svg.knocklines", "Hidden-line removal: the parts of a line that pass under a filled shape drawn above it are not sewn, as in the drawing.");
  h("m.geoengine", "Which library shrinks outlines and cuts away hidden parts. Java: as always. Clipper2: many times faster on drawings with hundreds of shapes, but outlines can differ by tiny amounts, so a few stitches may move. Projects keep the choice.");
  h("eye", "Shows or hides this layer on the preview only: hidden, it is still sewn and exported (the box on the left decides whether it is sewn).");
  h("showall", "Shows again everything hidden from the view (Shift+H). Hiding never changes what is sewn.");
  h("ui:lang", "Language of the controls and info tips: Catalan or English. Kept for next time.");
  h("fabric", "Nothing is sewn for this colour: the bare fabric shows. In a gradient, the other colour's thread thins out into the cloth, so one thread makes the whole fade. See-through gradient stops (opacity under 50 %) are fabric automatically.");
  h("keepcolour", "Sew this colour with the nearest thread to the SVG's own colour (no thread chosen).");
  h("threadscope", "All shapes: every shape with this colour changes. Only the selected: just the shapes you picked change; the others keep their thread. Right-click a shape for this and its other options.");
}
