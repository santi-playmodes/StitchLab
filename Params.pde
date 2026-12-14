// ---- Parameter registry ------------------------------------------------------
// Every tunable value is declared once here. The side panel, presets (JSON) and
// the export sidecar are all generated from this registry, so adding a parameter
// is a single line in defineParams().

final int T_SLIDER = 0, T_TOGGLE = 1, T_CHOICE = 2;

void defineParams() {
  // --- artwork (generators read these however they like)
  P.choice("DESIGN", "gen.type", "Generator", 0, "Sampler", "Ribbons", "Blend field", "Rings", "SVG file", "Hatch study", "Tartan", "Automata sampler", "Curves", "Lace", "Image", "Composition", "Swatch sheet","Lettering","Turning satin", "Calibration sample");
  // calibration sample: what you measured on the sewn sample (0 = not measured)
  P.slider("DESIGN", "cal.best", "Best-covered density square (1-5, 0 = not chosen)", 0, 0, 5, 1);
  P.slider("DESIGN", "cal.sqw", "Big square measured width (mm, 0 = not measured)", 0, 0, 50, 0.1f);
  P.slider("DESIGN", "cal.sqh", "Big square measured height (mm, 0 = not measured)", 0, 0, 50, 0.1f);
  P.slider("DESIGN", "cal.sat3", "3 mm satin column measured width (mm, 0 = not measured)", 0, 0, 8, 0.1f);
  P.choice("DESIGN","letter.font","Font family",0,"Sans serif","Serif","Monospaced");
  P.toggle("DESIGN","letter.bold","Bold letters",true);
  P.slider("DESIGN","letter.bow","Baseline curve (mm)",0,-30,30,.5f);
  P.slider("DESIGN", "gen.seed", "Seed", 7, 0, 999, 1);
  P.slider("DESIGN", "gen.count", "Count", 7, 1, 24, 1);
  P.slider("DESIGN", "gen.scale", "Size (mm)", 110, 30, 340, 1);
  P.slider("DESIGN", "gen.width", "Column width (mm)", 5, 1, 11, 0.1f);
  P.slider("DESIGN", "gen.wild", "Variation", 0.5f, 0, 1, 0.01f);
  P.choice("DESIGN", "comp.recipe", "Recipe", 0, "Pattern landscape", "Collage", "Medallion");
  P.choice("DESIGN", "comp.palette", "Colours", 0, "Woodblock", "Faded textile", "Night garden", "Ink and gold");
  P.slider("DESIGN", "comp.ratio", "Height / width", 1, 0.5f, 2, 0.05f);
  P.choice("DESIGN", "tartan.sett", "Tartan sett", 0, "Red classic", "Green and navy", "Gingham", "Bright madras");
  P.slider("DESIGN", "tartan.scale", "Stripe unit (mm)", 1.2f, 0.4f, 4, 0.1f);
  P.slider("DESIGN", "tartan.spacing", "Thread line spacing (mm)", 0.7f, 0.3f, 2, 0.05f);
  P.choice("DESIGN", "ca.kind", "Automaton", 0, "Elementary rule", "XOR pattern", "Game of Life");
  P.slider("DESIGN", "ca.rule", "Rule number", 90, 0, 255, 1);
  P.slider("DESIGN", "ca.cell", "Cell size (mm)", 3, 1.5f, 6, 0.1f);
  P.choice("DESIGN", "curve.kind", "Curve", 0, "Hilbert", "Koch snowflake", "Dragon", "Gosper", "Sierpinski arrowhead", "Plant");
  P.slider("DESIGN", "curve.depth", "Depth", 4, 1, 7, 1);
  P.choice("DESIGN", "curve.as", "Sewn as", 0, "Running stitch", "Triple stitch", "Satin");
  P.slider("DESIGN", "lace.cells", "Lace cells", 40, 8, 150, 1);
  P.choice("DESIGN", "lace.net", "Lace net", 0, "Voronoi", "Hexagons");
  P.choice("DESIGN", "img.mode", "Image as", 0, "Engraving lines", "Flow lines", "Colour regions", "String art", "Scatter strokes", "Satin bars (one thread)", "Satin bars (CMYK, four threads)");
  P.slider("DESIGN", "img.bar", "Satin bar pitch (mm)", 2.2f, 1, 6, 0.1f);
  P.slider("DESIGN", "img.barangle", "Satin bar angle (deg)", 0, -90, 90, 1);
  P.slider("DESIGN", "img.contrast", "Contrast", 1, 0.4f, 3, 0.05f);
  P.toggle("DESIGN", "img.invert", "Light thread on dark fabric", false);
  P.slider("DESIGN", "img.colours", "Threads (colour regions)", 4, 2, 8, 1);
  P.slider("DESIGN", "img.cell", "Region detail (mm)", 1.5f, 0.8f, 5, 0.1f);
  P.slider("DESIGN", "img.pins", "Pins (string art)", 180, 60, 300, 1);
  P.slider("DESIGN", "img.chords", "Lines (string art)", 800, 100, 4000, 50);
  P.slider("DESIGN", "img.fade", "Line strength (string art)", 0.35f, 0.05f, 1, 0.05f);
  P.choice("DESIGN", "gen.palette", "Palette", 0, "Teal / rust / bone", "Indigo / gold / ivory", "Plum / rose / grey", "Ink / bone / red");

  // --- moving, scaling and rotating: the whole design, a layer, or shapes
  P.slider("TRANSFORM", "xf.scale", "Scale (%)", 100, 10, 400, 0.1f);
  P.slider("TRANSFORM", "xf.sx", "Stretch width (%)", 100, 10, 400, 1);
  P.slider("TRANSFORM", "xf.sy", "Stretch height (%)", 100, 10, 400, 1);
  P.slider("TRANSFORM", "xf.rot", "Rotate (deg)", 0, -180, 180, 1);
  P.slider("TRANSFORM", "xf.mx", "Move right (mm)", 0, -200, 200, 0.5f);
  P.slider("TRANSFORM", "xf.my", "Move down (mm)", 0, -200, 200, 0.5f);
  P.choice("TRANSFORM", "xf.mirror", "Mirror", 0, "No", "Left-right", "Top-bottom");
  // Copies of a shape (or of a layer's shapes): in a circle round the hoop centre, or in a grid
  P.choice("TRANSFORM", "rep.mode", "Copies", 0, "No copies", "In a circle (round the hoop centre)", "In a grid");
  P.slider("TRANSFORM", "rep.count", "Copies in the circle", 6, 2, 36, 1);
  P.slider("TRANSFORM", "rep.cols", "Grid columns", 3, 1, 12, 1);
  P.slider("TRANSFORM", "rep.rows", "Grid rows", 3, 1, 12, 1);
  P.slider("TRANSFORM", "rep.dx", "Grid step across (mm)", 40, 2, 200, 0.5f);
  P.slider("TRANSFORM", "rep.dy", "Grid step down (mm)", 40, 2, 200, 0.5f);

  // --- large tapestry in parts (5 SIZE & PLACE > TAPESTRY): see Tapestry.pde
  P.toggle("TAPESTRY", "tap.on", "Large tapestry in parts", false);
  P.choice("TAPESTRY", "tap.size", "Size of the drawing", 0, "Fit it to the tapestry size", "Keep the size it has");
  P.slider("TAPESTRY", "tap.w", "Tapestry width (mm)", 1000, 100, 5000, 10);
  P.slider("TAPESTRY", "tap.h", "Tapestry height (mm)", 1000, 100, 5000, 10);
  P.choice("TAPESTRY", "tap.mode", "How the parts are joined", 0, "One cloth, re-hooped (registration crosses)", "Separate panels, sewn together afterwards");
  P.choice("TAPESTRY", "tap.seam", "Seam between parts", 0, "Toothed (hides the join)", "Straight");
  P.slider("TAPESTRY", "tap.teeth", "Tooth depth (mm)", 3, 0.5f, 8, 0.5f);
  P.slider("TAPESTRY", "tap.seamover", "Stitches overlap at the seam (mm)", 1.2f, 0, 4, 0.1f);
  P.choice("TAPESTRY", "tap.turn", "Hoop direction", 0, "Automatic (fewer parts)", "Upright", "Turned 90 degrees");
  P.choice("TAPESTRY", "tap.order", "Order of the parts", 0, "From the centre outwards", "Row by row (zig-zag)");
  P.slider("TAPESTRY", "tap.shrink", "Compensate shrinking (%)", 0, 0, 3, 0.1f);
  P.slider("TAPESTRY", "tap.dx", "Move the seams across (mm)", 0, -150, 150, 1);
  P.slider("TAPESTRY", "tap.dy", "Move the seams down (mm)", 0, -150, 150, 1);

  // --- SVG file (whole file; the file itself is opened from the SVG tab)
  P.choice("SVG", "svg.size", "Size", 0, "Real size (x scale)", "Fit to hoop");
  P.slider("SVG", "svg.scale", "Scale (%)", 100, 10, 400, 1);
  P.choice("SVG", "svg.dpi", "Units per inch (no real size in file)", 0, "Auto (72 for Illustrator)", "96 (Inkscape, CSS)", "72 (Illustrator)");

  // --- how each SVG layer is turned into stitches (per layer, like the tabs after it)
  P.choice("LAYER", "thread.weight", "Thread weight", 2, "12 wt (heavy)", "30 wt", "40 wt (standard)", "60 wt (fine)");
  P.toggle("LAYER", "svg.fills", "Sew filled shapes", true);
  P.toggle("LAYER", "svg.strokes", "Sew strokes", true);
  // shapes with a fill but no stroke: sew their edge as a line too (in the fill's colour)
  P.toggle("LAYER", "svg.outline", "Outline shapes that have no line", false);
  P.slider("LAYER", "svg.outlinew", "Width of those outlines (mm)", 0.5f, 0.1f, 8, 0.1f);
  P.choice("LAYER", "svg.strokeas", "Strokes as", 0, "Auto (by width)", "Running stitch", "Satin column", "Ripple (echoed lines)");
  P.slider("LAYER", "svg.join", "Join running strokes closer than (mm)", 0, 0, 5, 0.1f);
  P.slider("LAYER", "svg.satinmin", "Auto: satin from width (mm)", 1.5f, 0.5f, 8, 0.1f);
  P.slider("LAYER", "svg.strokew", "Satin width (0 = from SVG)", 0, 0, 12, 0.1f);
  P.choice("LAYER", "svg.order", "Sewing order", 0, "Keep stacking (overlaps)", "Group by colour");
  P.toggle("LAYER", "svg.knockout", "Cut away fill hidden under shapes above", true);
  P.slider("LAYER", "svg.kooverlap", "Keep under the shape above (mm)", 0, 0, 3, 0.1f);
  P.toggle("LAYER", "svg.knocklines", "Hide lines under shapes above", false);
  // sewing order of a shape (or layer): automatic, before everything, after everything; and a stop before it
  P.choice("LAYER", "seq.order", "Sewing order", 0, "Automatic", "Sew it first", "Sew it last");
  P.toggle("LAYER", "seq.stop", "Stop the machine before it", false);
  // appliqué: a fabric patch instead of a fill: placement line, stop, tack-down, stop, satin cover
  P.toggle("LAYER", "app.on", "Appliqué (a fabric patch instead of stitches)", false);
  P.slider("LAYER", "app.width", "Appliqué cover satin width (mm)", 3.5f, 1.5f, 8, 0.1f);
  // (the LAYER tab also shows FILL > Row angle here, as "Stitch angle")
  P.slider("LAYER", "svg.density", "Density (% of FILL / SATIN spacing)", 100, 25, 200, 5);
  P.toggle("LAYER", "svg.gradangle", "Gradient fills use this angle too", false);

  // --- running stitch
  P.slider("RUN", "run.len", "Stitch length (mm)", 2.5f, 1, 5, 0.1f);
  P.choice("RUN", "run.bean", "Passes", 0, "Single", "Triple (bean)", "Quintuple", "Auto (from the line's width)");
  // decorative line styles (hand-embroidery looks), built on the running stitch
  P.choice("RUN", "run.style", "Line style", 0, "Plain", "Backstitch", "Stem stitch (rope)", "Chain stitch", "French knots", "Hairy line", "Herringbone", "Feather stitch", "Double running",
    "Dashed", "Zigzag", "Blanket (buttonhole)", "Cross-stitch line", "Fly stitch", "Scallops", "Wave", "Diamonds");
  P.slider("RUN", "run.decosize", "Style width (mm)", 2.5f, 0.8f, 8, 0.1f);
  P.slider("RUN", "run.knotgap", "Space between knots (mm)", 5, 2, 20, 0.5f);

  // --- satin columns (stitches always lie across the column)
  P.slider("SATIN", "satin.spacing", "Spacing (mm)", 0.38f, 0.25f, 1.5f, 0.01f);
  P.slider("SATIN", "satin.pull", "Pull comp. per side (mm)", 0.2f, 0, 0.8f, 0.05f);
  P.slider("SATIN", "satin.maxlen", "Split stitches over (mm)", 7, 3, 12, 0.5f);
  P.toggle("SATIN", "satin.short", "Short stitches on curves", true);
  P.slider("SATIN", "satin.shortdist", "Shorten if closer than (mm)", 0.25f, 0.1f, 0.6f, 0.01f);
  P.slider("SATIN", "satin.shortinset", "Short-stitch inset (% width)", 15, 5, 50, 1);
  P.toggle("SATIN", "satin.ucenter", "Underlay: centre walk", true);
  P.toggle("SATIN", "satin.uedge", "Underlay: edge walk", true);
  P.toggle("SATIN", "satin.uzig", "Underlay: zigzag", false);
  P.slider("SATIN", "satin.randw", "Random width (+/- %)", 0, 0, 50, 1);
  P.choice("SATIN", "satin.randside", "Random width on", 0, "Both sides (each its own)", "Side A only", "Side B only", "Both sides, mirrored");
  P.slider("SATIN", "satin.rands", "Random spacing (%)", 0, 0, 100, 1);
  P.slider("SATIN", "satin.randsplit", "Random split position (%)", 0, 0, 100, 1);
  P.choice("SATIN", "satin.style", "Satin style", 0, "Normal", "E-stitch (blanket)", "Carved: diagonal", "Carved: chevron", "Carved: waves");
  P.slider("SATIN", "satin.carve", "Pattern spacing (mm)", 3, 1, 10, 0.1f);
  P.toggle("SATIN", "satin.puff", "3D puff (over foam)", false);
  P.slider("SATIN", "satin.puffspacing", "Puff spacing (mm)", 0.18f, 0.12f, 0.3f, 0.01f);
  P.slider("SATIN", "satin.uinset", "Underlay inset (mm)", 0.5f, 0.2f, 1.5f, 0.05f);
  P.slider("SATIN", "satin.uzigspacing", "Zigzag underlay spacing", 2, 1, 4, 0.1f);

  // --- raised satin: narrow padding layers stacked under the top layer
  P.slider("VOLUME", "pad.layers", "Padding layers", 2, 0, 5, 1);
  P.slider("VOLUME", "pad.spacing", "Padding spacing (mm)", 0.8f, 0.4f, 2, 0.05f);
  P.slider("VOLUME", "pad.min", "Narrowest layer (x width)", 0.35f, 0.15f, 0.9f, 0.05f);
  P.slider("VOLUME", "pad.max", "Widest layer (x width)", 0.8f, 0.3f, 0.95f, 0.05f);
  P.slider("VOLUME", "pad.cords", "Lengthwise cords", 0, 0, 6, 1);

  // --- area fills
  P.choice("FILL", "fill.mode", "Fill type", 0, "Tatami rows", "Contour rings", "Cross stitch",
    "Hatch: parallel", "Hatch: cross-hatch", "Hatch: concentric", "Hatch: spiral", "Hatch: flow field", "Hatch: scribble",
    "Meander (stipple)", "Space-filling curve", "Scatter strokes: continuous", "Scatter strokes: separate", "Satin (shiny columns)", "Motifs (small shapes scattered)", "Floral vine (stems, leaves, flowers)", "Fur (hairy, random lengths)", "Long & short shading (like thread painting)", "Radial fan", "Repeating tile", "Guided hatch",
    "Pebbles (packed circles)", "Sashiko (hitomezashi stairs)", "Scales (clamshell, seigaiha)", "Truchet (joined arcs)");
  // pattern fills 21-24 (Patterns.pde)
  P.slider("FILL", "pat.size", "Pattern size (mm)", 6, 2, 30, 0.5f);
  P.slider("FILL", "pat.rings", "Rings in each scale", 3, 0, 6, 1);
  P.choice("FILL","fill.texture","Tatami pattern",0,"Standard","Chevron","Basket weave","Broken twill");
  for(int i=0;i<5;i++) P.slider("FILL","guide."+i,"Guide height "+(i+1)+" (mm)",i==1?-4:i==3?4:0,-24,24,0.25f);
  P.slider("FILL", "cross.size", "Cross size (mm)", 2.5f, 1.5f, 5, 0.1f);
  P.slider("FILL", "cross.passes", "Cross passes", 1, 1, 3, 1);
  P.slider("FILL", "fill.spacing", "Row spacing (mm)", 0.4f, 0.25f, 2, 0.01f);
  P.slider("FILL", "fill.len", "Stitch length (mm)", 3, 1.5f, 6, 0.1f);
  P.slider("FILL", "fill.angle", "Row angle (deg)", 30, -90, 90, 1);
  P.slider("FILL", "fill.stagger", "Stagger cycle (rows)", 4, 2, 8, 1);
  P.slider("FILL", "fill.pull", "Pull comp. per end (mm)", 0.3f, 0, 1, 0.05f);
  P.slider("FILL", "fill.jagged", "Jagged edge range (mm)", 0, 0, 6, 0.1f);
  P.slider("FILL", "fill.randoffset", "Random stitch offset (%)", 0, 0, 100, 1);
  P.toggle("FILL", "fill.under", "Underlay (cross rows)", true);
  P.slider("FILL", "fill.underspacing", "Underlay spacing (mm)", 2.5f, 1, 5, 0.1f);
  P.slider("FILL", "fill.underinset", "Underlay inset (mm)", 0.7f, 0.2f, 2, 0.05f);
  P.toggle("FILL", "fill.edgewalk", "Underlay edge walk", true);
  P.toggle("FILL", "fill.travel", "Travel inside the shape", true);
  P.slider("FILL", "fill.echo", "Echo outlines (trapunto)", 0, 0, 6, 1);
  P.slider("FILL", "fill.echogap", "Echo outline gap (mm)", 1.5f, 0.5f, 5, 0.1f);
  // curved rows (tatami and satin fills): the rows follow an arc or a wave
  P.choice("FILL", "fill.bend", "Row shape", 0, "Straight", "Arc", "Wave", "Guide curve");
  P.slider("FILL", "fill.bendamt", "Row curve depth (mm)", 10, -40, 40, 0.5f);
  P.slider("FILL", "fill.bendwl", "Wave length (mm)", 60, 10, 200, 1);
  // motif fill: small shapes scattered inside the shape
  P.choice("FILL", "motif.shape", "Motif", 0, "Circle", "Star", "Flower", "Leaf", "Heart", "Triangle", "Spiral", "Mixed");
  P.slider("FILL", "motif.min", "Smallest motif (mm)", 4, 1, 40, 0.5f);
  P.slider("FILL", "motif.max", "Largest motif (mm)", 9, 1, 60, 0.5f);
  P.slider("FILL", "motif.gap", "Space between motifs (mm)", 1.5f, 0, 20, 0.5f);
  P.slider("FILL", "motif.rot", "Random turn (+/- deg)", 180, 0, 180, 1);
  // stitch direction of each filled shape: the angle below, or the shape's own length
  P.choice("FILL", "fill.anglemode", "Stitch direction", 0, "Stitch angle (the same for all)", "Along each shape", "Across each shape");
  // long & short shading: shades of the thread in bands that interlock along the shape
  P.slider("FILL", "ls.tones", "Shades of the thread", 3, 2, 4, 1);
  P.slider("FILL", "ls.contrast", "Difference between shades (%)", 18, 4, 45, 1);
  P.choice("FILL", "ls.light", "Lightest shade at", 0, "The pointed end", "The wide end", "The top", "The bottom");
  P.slider("FILL", "ls.len", "Stitch length (mm)", 4, 2, 8, 0.1f);
  P.slider("FILL", "ls.longshort", "Long and short (% of a stitch)", 60, 0, 100, 1);
  P.slider("FILL", "ls.rand", "Random penetration (mm)", 3, 0, 12, 0.1f);
  P.slider("FILL", "ls.shaperand", "Shades differ from shape to shape (%)", 50, 0, 100, 1);
  // fur fill: rows of hairs of random length, leaning the way of the stitch angle
  P.slider("FILL", "fur.len", "Hair length (mm)", 4, 1.5f, 10, 0.1f);
  P.slider("FILL", "fur.rand", "Hair length randomness (%)", 60, 0, 100, 1);
  P.slider("FILL", "fur.step", "Space between hairs (mm)", 0.45f, 0.15f, 2, 0.05f);
  P.slider("FILL", "fur.spread", "Hair angle randomness (+/- deg)", 15, 0, 60, 1);
  P.slider("FILL", "fur.overlap", "Rows overlap (%)", 55, 0, 85, 1);
  P.choice("FILL", "fur.style", "Fur style", 0, "Flowing hairs", "Rows (ragged edge)");
  P.slider("FILL", "fur.spill", "Hairs past the outline (mm)", 1.5f, 0, 8, 0.1f);
  P.slider("FILL", "fur.curl", "Flow of the hair (+/- deg)", 25, 0, 90, 1);
  P.toggle("FILL", "fur.base", "Base under the fur (no cloth showing)", true);
  P.slider("FILL", "fur.basegap", "Base row spacing (mm)", 0.9f, 0.4f, 3, 0.05f);
  // floral vine fill
  P.slider("FILL", "floral.leaf", "Leaf length (mm)", 7, 2, 30, 0.5f);
  P.slider("FILL", "floral.gap", "Leaf spacing along the stem (mm)", 7, 2, 30, 0.5f);
  P.slider("FILL", "floral.flowers", "Flowers (% of branches)", 30, 0, 100, 1);
  P.slider("FILL", "floral.wave", "Stem wave (mm)", 6, 0, 30, 0.5f);

  // --- hatched fills (FILL > Fill type: Hatch / Meander / Space-filling curve)
  P.slider("HATCH","fan.sweep","Fan sweep (deg)",360,15,360,1);
  P.slider("HATCH","fan.core","Open centre (mm)",1.5f,0.5f,20,0.25f);
  P.choice("HATCH","tile.unit","Repeat unit",0,"Diamond","Steps","Knot","Captured outline");
  P.slider("HATCH","tile.pitch","Repeat width (mm)",9,4,50,0.25f);
  P.slider("HATCH","tile.shift","Alternate row offset (%)",50,0,100,1);
  P.toggle("HATCH","tile.mirror","Mirror alternate tiles",false);
  P.slider("HATCH", "hatch.spacing", "Line spacing (mm)", 1.5f, 0.4f, 6, 0.1f);
  P.slider("HATCH", "hatch.len", "Stitch length (mm)", 2.5f, 1, 6, 0.1f);
  P.slider("HATCH", "hatch.passes", "Thread passes (1 / 3 / 5)", 1, 1, 3, 1);
  P.slider("HATCH", "hatch.cross", "Cross angle (deg; shading: A to B)", 90, 0, 90, 1);
  P.slider("HATCH", "hatch.layers", "Cross-hatch line sets", 2, 2, 3, 1);
  P.choice("HATCH", "hatch.wave", "Line shape", 0, "Straight", "Sine", "Zigzag", "Square", "Scallops", "Loops");
  P.slider("HATCH", "hatch.amp", "Wave height (mm)", 1, 0, 5, 0.1f);
  P.slider("HATCH", "hatch.wl", "Wave length (mm)", 4, 1, 15, 0.1f);
  P.slider("HATCH", "hatch.jitter", "Jitter", 0, 0, 1, 0.05f);
  P.slider("HATCH", "hatch.noise", "Flow feature size (mm)", 25, 5, 100, 1);
  P.slider("HATCH", "hatch.turb", "Flow / scribble turbulence", 0.6f, 0, 2, 0.05f);
  P.slider("HATCH", "hatch.cx", "Centre x (%)", 0, -90, 90, 1);
  P.slider("HATCH", "hatch.cy", "Centre y (%)", 0, -90, 90, 1);
  P.slider("HATCH", "hatch.connect", "Sew to the next line within (mm)", 3, 0, 10, 0.1f);
  P.slider("HATCH", "hatch.inset", "Keep away from the edge (mm)", 0.3f, 0, 3, 0.05f);
  P.slider("HATCH", "hatch.minlen", "Drop lines shorter than (mm)", 2, 0, 10, 0.5f);
  P.slider("HATCH", "hatch.edgetravel", "Travel along the edge up to (mm; 0 = jump)", 25, 0, 80, 1);
  // scattered strokes (FILL > Fill type: Scatter strokes)
  P.slider("HATCH", "scatter.minlen", "Stroke length in dark parts (mm)", 0.6f, 0.5f, 6, 0.1f);
  P.slider("HATCH", "scatter.maxlen", "Stroke length in light parts (mm)", 7, 1, 12, 0.1f);
  P.slider("HATCH", "scatter.lenrand", "Length randomness (+/- %)", 35, 0, 100, 1);
  P.slider("HATCH", "scatter.anglerand", "Angle randomness (+/- deg)", 180, 0, 180, 1);
  P.slider("HATCH", "scatter.density", "Strokes per cm2 (lightest)", 30, 2, 150, 1);
  P.slider("HATCH", "scatter.follow", "Density follows light (%)", 85, 0, 100, 1);
  P.slider("HATCH", "scatter.gamma", "Tone curve", 1, 0.3f, 3, 0.05f);
  P.toggle("HATCH", "scatter.invert", "Long strokes in dark parts", false);
  P.slider("HATCH", "scatter.spill", "Strokes may cross the edge by (mm)", 0, 0, 5, 0.1f);

  // --- two-thread gradients
  P.choice("BLEND", "blend.mode", "Gradient runs", 0, "Along the rows (feather)", "Across the rows (line mix)", "Overlay (B thins out over full A)", "2D dither (cells)", "Density layers (A and B fade separately)");
  P.choice("BLEND", "blend.dir", "Stitch direction", 0, "Auto (suits the technique)", "Parallel to the gradient", "Perpendicular to the gradient", "Fixed angle");
  P.choice("BLEND", "blend.kernel", "2D dither kernel", 0, "Floyd-Steinberg", "Atkinson", "Jarvis-Judice-Ninke", "Stucki", "Bayer 4x4 (ordered)");
  P.slider("BLEND", "blend.cell", "2D cell length (mm)", 3, 1.5f, 8, 0.1f);
  P.slider("BLEND", "blend.cellrows", "2D cell height (rows)", 2, 1, 6, 1);
  P.choice("BLEND", "blend.pattern", "Mixing pattern", 0, "Even", "Random", "Ordered", "Stripes", "Wave");
  P.slider("BLEND", "blend.period", "Pattern period (rows)", 8, 2, 40, 1);
  P.choice("BLEND", "blend.profile", "Transition profile", 0, "S-curve", "Linear", "Exponential", "Concave", "Convex");
  P.toggle("BLEND", "blend.fabric", "Fade to bare fabric (no thread B)", false);
  P.slider("BLEND", "blend.open", "Most open rows (mm)", 2, 1, 6, 0.1f);
  P.choice("BLEND", "blend.field", "Gradient shape", 0, "Linear", "Radial", "Noise");
  P.slider("BLEND", "blend.width", "Transition width (x size)", 0.6f, 0.05f, 1.5f, 0.01f);
  P.slider("BLEND", "blend.rowangle", "Angle offset (fixed angle: the angle)", 0, -90, 90, 1);
  P.slider("BLEND", "blend.astart", "Thread A density at start (%)", 100, 0, 100, 5);
  P.slider("BLEND", "blend.aend", "Thread A density at end (%)", 0, 0, 100, 5);
  P.slider("BLEND", "blend.bstart", "Thread B density at start (%)", 0, 0, 100, 5);
  P.slider("BLEND", "blend.bend", "Thread B density at end (%)", 100, 0, 100, 5);
  P.slider("BLEND", "blend.minrun", "Shortest colour run (mm)", 2.5f, 1, 8, 0.1f);
  P.slider("BLEND", "blend.overlap", "Overlap at the seam (mm)", 0.4f, 0, 1.5f, 0.05f);
  P.slider("BLEND", "blend.conn", "Longest seam connector (mm)", 2.5f, 1, 8, 0.1f);

  // --- machine / sequencing
  // the four hoops of the MC550E; RE36b (its full 200 x 360 field) is the default
  P.choice("MACHINE", "m.hoop", "Hoop", 2, "SQ20b  200 x 200", "RE20b  140 x 200", "RE36b  200 x 360", "SQ14b  140 x 140");
  // Fabric type: starting values for density, pull compensation and underlay, and the backing to use
  P.choice("MACHINE", "fabric.type", "Fabric type", 0, "Not set (settings as they are)", "Woven cotton", "Linen", "Denim / canvas", "Silk / thin fabric", "Felt", "Stretch knit (T-shirt)", "Fleece / towel");
  // fewer stitches, same drawing: wider rows and longer stitches (0 = as set)
  P.slider("MACHINE", "m.simplify", "Simplify: fewer stitches (%)", 0, 0, 100, 5);
  P.toggle("MACHINE", "m.endcentre", "Finish at the centre of the hoop", false);
  P.slider("TAPESTRY", "m.overlap", "Overlap between hoopings (mm)", 20, 8, 50, 1);
  P.choice("MACHINE", "m.geoengine", "Geometry engine", 1, "Java (exact, slower)", "Clipper2 (faster)");
  P.choice("MACHINE", "m.jefhoop", "JEF hoop field for RE36b", 0, "65535 (as Janome's software)", "4 (200 x 200)");
  P.slider("MACHINE", "m.maxstitch", "Longest stitch (mm)", 9, 3, 12, 0.5f);
  P.slider("MACHINE", "m.minstitch", "Shortest stitch (mm)", 0.4f, 0.1f, 1, 0.05f);
  P.slider("MACHINE", "m.connect", "Sew across gaps up to (mm)", 1.2f, 0, 4, 0.1f);
  P.slider("MACHINE", "m.trim", "Trim jumps longer than (mm)", 3, 1, 20, 0.5f);
  P.toggle("MACHINE", "m.fewtrims", "Fewer thread cuts (travel hidden under later stitches)", false);
  P.toggle("MACHINE", "m.lock", "Tie-in / tie-off stitches", true);
  P.slider("MACHINE", "m.locklen", "Tie stitch length (mm)", 0.6f, 0.4f, 1.2f, 0.05f);
  P.toggle("MACHINE", "m.trimcmd", "Write trim records (test first)", false);
  P.toggle("MACHINE", "m.group", "Group by spool within a layer", true);
  P.toggle("MACHINE", "m.optimize", "Shorten travel between objects", true);
  P.slider("MACHINE", "m.spm", "Machine speed (stitches/min)", 600, 400, 860, 10);
  P.slider("MACHINE", "m.trimsec", "Time per thread cut (s)", 7, 0, 20, 0.5f);
  P.slider("MACHINE", "m.colorsec", "Your time per thread change (s)", 60, 0, 300, 5);
  P.slider("MACHINE", "m.hot", "Density warning (needle/mm2)", 8, 3, 20, 1);

  // --- preview only
  P.choice("VIEW", "view.mode", "View", 1, "Thread", "Technical", "Density");
  P.toggle("VIEW", "view.needles", "Needle points", false);
  P.toggle("VIEW", "view.startend", "Start and end marks", true);
  P.toggle("VIEW", "view.badges", "Stitch type on the shapes", false);
  P.toggle("VIEW", "view.hoverpreview", "Try a stitch type by resting the mouse on it", false);
  P.toggle("VIEW", "view.travel", "Jumps", false);
  P.slider("VIEW", "view.thread", "Thread width of 40 wt (mm)", 0.38f, 0.2f, 0.6f, 0.01f);
  P.slider("VIEW", "view.relief", "Relief shading", 0.6f, 0, 1, 0.01f);
  P.slider("VIEW", "view.light", "Light direction (deg)", 35, 0, 360, 1);
  P.toggle("VIEW", "view.texture", "Fabric weave", true);
  P.choice("VIEW", "view.wheel", "Scroll / two fingers on the preview", 0, "Move the view (Cmd: zoom)", "Zoom (Cmd: move the view)");
  P.choice("VIEW", "view.fabric", "Fabric", 0, "Linen", "Black", "White", "Navy", "Your colour");
  // the fabric colour as 0xRRGGBB (whole numbers up to 2^24 are exact in a float); used when Fabric = Your colour
  P.slider("VIEW", "view.fabricrgb", "Fabric colour", 0xE9E4D6, 0, 0xFFFFFF, 1);
  P.slider("VIEW", "view.speed", "Playback (stitches/frame)", 40, 1, 400, 1);
}

int[][] PALETTES = {
  {0xff236e78, 0xffcc633e, 0xffe9e2d0},
  {0xff283a8d, 0xffe6aa36, 0xfff3ecd8},
  {0xff47244e, 0xffd69da7, 0xff9a9aa0},
  {0xff20252a, 0xffece6d7, 0xffc8322b}
};

class Param {
  String id, label, group;
  int type;
  float v, def, lo, hi, step;
  String[] opts;
}

class Params {
  LinkedHashMap<String, Param> map = new LinkedHashMap<String, Param>();
  ArrayList<String> groups = new ArrayList<String>();

  Param add(String g, String id, String label, int type, float def, float lo, float hi, float step) {
    Param p = new Param();
    p.group = g; p.id = id; p.label = label; p.type = type;
    p.v = p.def = def; p.lo = lo; p.hi = hi; p.step = step;
    map.put(id, p);
    if (!groups.contains(g)) groups.add(g);
    return p;
  }
  void slider(String g, String id, String label, float def, float lo, float hi, float step) {
    add(g, id, label, T_SLIDER, def, lo, hi, step);
  }
  void toggle(String g, String id, String label, boolean def) {
    add(g, id, label, T_TOGGLE, def ? 1 : 0, 0, 1, 1);
  }
  void choice(String g, String id, String label, int def, String... opts) {
    add(g, id, label, T_CHOICE, def, 0, opts.length - 1, 1).opts = opts;
  }

  Param get(String id) {
    Param p = map.get(id);
    if (p == null) throw new RuntimeException("Unknown parameter: " + id);
    return p;
  }
  // While an SVG layer is being built, ctx holds that layer's own values; every
  // read below sees them first. Nothing else needs to know about layers.
  // one per thread: the background build has its own, the interface sees none
  ThreadLocal<HashMap<String, Float>> ctxTL = new ThreadLocal<HashMap<String, Float>>();
  HashMap<String, Float> ctx() { return ctxTL.get(); }
  void setCtx(HashMap<String, Float> m) { ctxTL.set(m); }
  float f(String id) {
    Param p = get(id);
    HashMap<String, Float> ctx = ctxTL.get();
    if (ctx != null) { Float o = ctx.get(id); if (o != null) return o; }
    // a pattern maker's object being made: its own settings (see StitchLab.pde)
    else if (building() != null && !objOver.isEmpty()) {
      HashMap<String, Float> m = objOver.get(building().objects.size());
      if (m != null) { Float o = m.get(id); if (o != null) return o; }
    }
    return p.v;
  }
  int i(String id) { return round(f(id)); }
  boolean b(String id) { return f(id) > 0.5f; }
  float snap(Param p, float v) { return constrain(round(v / p.step) * p.step, p.lo, p.hi); }
  void set(String id, float v) {
    Param p = get(id);
    if (Float.isNaN(v)) return;
    p.v = snap(p, v);
  }

  ArrayList<Param> inGroup(String g) {
    ArrayList<Param> out = new ArrayList<Param>();
    for (Param p : map.values()) if (p.group.equals(g)) out.add(p);
    return out;
  }

  String fmt(Param p) { return fmtV(p, p.v); }
  String fmtV(Param p, float v) {
    if (p.type == T_TOGGLE) return v > 0.5f ? "on" : "off";
    if (p.type == T_CHOICE) return p.opts[constrain(round(v), 0, p.opts.length - 1)];
    if (p.step >= 1) return str(round(v));
    return nf(v, 1, p.step >= 0.1f ? 1 : 2);
  }

  JSONObject toJSON() {
    JSONObject j = new JSONObject();
    for (Param p : map.values()) j.setFloat(p.id, p.v);
    return j;
  }
  void fromJSON(JSONObject j) {
    // how the preview looks (VIEW page) belongs to the person, not to the project:
    // opening a file or undoing keeps the current view (the fabric colour stays with the project)
    for (Param p : map.values()) if (j.hasKey(p.id) && (!p.group.equals("VIEW") || p.id.startsWith("view.fabric"))) set(p.id, j.getFloat(p.id));
  }
}
