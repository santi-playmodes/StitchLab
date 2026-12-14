// ---- Design model ------------------------------------------------------------
// A Design is what a generator produces: shapes with stitch intent, in mm,
// centred on the hoop. Nothing here knows about needles or file formats.

final int K_UNDERLAY = 0, K_PAD = 1, K_TOP = 2, K_TRAVEL = 3, K_LOCK = 4;
final String[] KIND_NAMES = {"underlay", "padding", "top", "travel", "tie"};

interface Profile { float at(float t); }                 // value along a path, t in 0..1
interface ScalarField { float at(float x, float y); }    // value over the hoop

class Hoop {
  String name;
  float w, h;       // sewing field, mm
  int jefCode;      // hoop id stored in the JEF header
  Hoop(String name, float w, float h, int jefCode) { this.name = name; this.w = w; this.h = h; this.jefCode = jefCode; }
}

class EmbThread {
  int rgb;
  String name;
  EmbThread(int rgb, String name) { this.rgb = rgb; this.name = name; }
}

class Design {
  Hoop hoop;
  ArrayList<EmbThread> threads = new ArrayList<EmbThread>();
  ArrayList<EmbObject> objects = new ArrayList<EmbObject>();
  Design(Hoop hoop) { this.hoop = hoop; }

  int thread(int rgb, String name) {
    threads.add(new EmbThread(rgb, name));
    return threads.size() - 1;
  }
  // Objects in a lower layer are always sewn before objects in a higher one.
  // Inside one layer the planner may reorder objects to save thread changes,
  // so put anything that must overlap in a known order on different layers.
  EmbObject add(EmbObject o, int layer) {
    // 3D puff satins are sewn after everything else, after a stop (a colour
    // change to the same colour) so the foam can be laid on the fabric.
    if (o instanceof SatinObject && ((SatinObject) o).st.puff) {
      layer += 900000;
      if (!foamTwin.containsKey(o.thread)) {
        EmbThread t = threads.get(o.thread);
        threads.add(new EmbThread(t.rgb, t.name + " (lay foam)"));
        foamTwin.put(o.thread, threads.size() - 1);
      }
      o.thread = foamTwin.get(o.thread);
    }
    o.layer = layer;
    objects.add(o);
    return o;
  }
  HashMap<Integer, Integer> foamTwin = new HashMap<Integer, Integer>();
}

// One continuous needle path in a single thread.
class StitchBlock {
  int thread, kind, layer, obj;
  boolean join;     // sew straight on from the previous block, whatever the gap
  boolean reversible; // may be sewn from either end (the planner picks the nearer)
  float weight = 0.38f; // thread thickness, mm
  ArrayList<PVector> pts;
  StitchBlock(int thread, int kind, ArrayList<PVector> pts) { this.thread = thread; this.kind = kind; this.pts = pts; }
}

abstract class EmbObject {
  int thread, layer;
  boolean stopBefore;                   // a machine stop before it (LAYER > Stop the machine before it)
  Object src;                           // the SVG shape it comes from (sewing-order page)
  String step = "";                     // what it is for (appliqué: placement, tack-down, cover)
  boolean off;                          // deleted in the app: kept for numbering, not sewn
  float weight() { return 0.38f; }      // thread thickness in mm (40 wt)
  // Digitise: return the needle paths in sewing order.
  abstract ArrayList<StitchBlock> stitch();
}

// ---- Style objects: a snapshot of the panel values. Generators create one,
// then override any field per object (e.g. more padding on one ribbon).

class RunStyle {
  float weight = threadMm();
  float len = min(max(P.f("run.len"), 4), P.f("run.len") * simplifySpacing(0.4f));
  int passes = P.i("run.bean") == 3 ? 1 : 1 + 2 * P.i("run.bean");      // 1, 3 or 5 (Auto: set by the SVG line's width)
  int deco = 0;      // 0 plain, 1 backstitch, 2 stem, 3 chain, 4 French knots, 5 hairy: set only on drawn lines (decoStyle()), never on functional ones
  RunStyle decoStyle() { deco = P.i("run.style"); return this; }
  float decoSize = P.f("run.decosize"), knotGap = P.f("run.knotgap");
  long seed = P.i("gen.seed") * 3571L + (runCounter++);
}
int runCounter = 0;

int satinCounter = 0;

class SatinStyle {
  float weight = threadMm();
  float spacing = max(0.15f, P.f("satin.spacing") / densityFactor() * weightFactor() * fabricSpacing()) * simplifySpacing(0.35f);
  float pull = P.f("satin.pull") + fabricPull();
  float maxLen = P.f("satin.maxlen");
  boolean shortStitches = P.b("satin.short");
  float shortDist = P.f("satin.shortdist");
  float shortInset = P.f("satin.shortinset") / 100;
  boolean underCenter = P.b("satin.ucenter") || fabricNeedsUnderlay(), underEdge = P.b("satin.uedge") || fabricNeedsUnderlay(), underZigzag = P.b("satin.uzig");
  float underInset = P.f("satin.uinset");
  float underZigzagSpacing = P.f("satin.uzigspacing");
  float underLen = 2.2f;
  int randSide = P.i("satin.randside");
  float randWidth = P.f("satin.randw") / 100, randSpacing = P.f("satin.rands") / 100, randSplit = P.f("satin.randsplit") / 100;
  long seed = P.i("gen.seed") * 1000L + (satinCounter++);   // every column gets its own randomness
  int padLayers = P.i("pad.layers");
  float padSpacing = max(0.2f, P.f("pad.spacing") / densityFactor() * weightFactor()) * simplifySpacing(0.5f);
  float padMin = P.f("pad.min"), padMax = P.f("pad.max");
  int padCords = P.i("pad.cords");
  int style = P.i("satin.style");          // 0 normal, 1 E-stitch, 2-4 carved
  float carve = P.f("satin.carve");
  boolean puff = P.b("satin.puff");
  // 3D puff: dense, no underlay or padding (they would flatten the foam), capped ends
  {
    if (puff) {
      spacing = min(spacing, P.f("satin.puffspacing"));
      underCenter = underEdge = underZigzag = false;
      padLayers = 0; padCords = 0;
    }
  }
}

// Row (and so stitch) direction of a blend. gradAngle is the direction in which
// the gradient runs, when it has one (a radial gradient has none).
float blendAngle(float gradAngle, boolean hasDirection) {
  int dir = P.i("blend.dir"), mode = P.i("blend.mode");
  float off = radians(P.f("blend.rowangle"));
  if (dir == 3) return off;                                    // fixed angle
  if (!hasDirection) return radians(P.f("fill.angle")) + off;
  // Auto: the line mix and overlay need rows across the gradient; so does a
  // density fade to bare fabric (whole rows thin out, so no row ends on the
  // open cloth). Feather, dither and density layers run along it.
  boolean perpendicular = dir == 2 || (dir == 0 && (mode == 1 || mode == 2 || (mode == 4 && P.b("blend.fabric"))));
  return gradAngle + (perpendicular ? HALF_PI : 0) + off;
}

// LAYER > Thread weight. Embroidery thread is sold by weight: a higher number is
// a finer thread. All default spacings are for 40 wt; a finer thread needs rows
// closer together, a heavier one further apart, in proportion to its thickness.
final float[] WEIGHT_MM = {0.55f, 0.45f, 0.38f, 0.28f};
final String[] WEIGHT_NAME = {"12 wt", "30 wt", "40 wt", "60 wt"};
final String[] NEEDLE = {"90/14 (topstitch)", "80/12", "75/11", "65/9"};
float threadMm() { return WEIGHT_MM[constrain(P.i("thread.weight"), 0, 3)]; }

// ---- Fabric type (MACHINE > Fabric type, also on 2 THREADS) ------------------------
// Starting points from digitizing practice (Wilcom's and Janome's fabric presets):
// stretchy and deep-pile fabrics need more pull compensation and always an
// underlay; thin fabrics want lighter (wider-spaced) stitching.
//                         none  cotton linen denim silk  felt  knit  fleece
final float[] FAB_SPACING = {1,   1,     1,    0.95f, 1.12f, 1.05f, 1.1f, 0.95f};
final float[] FAB_PULL    = {0,   0,     0.05f, 0,    0.05f, -0.05f, 0.15f, 0.15f};
final boolean[] FAB_UNDER = {false, false, false, false, false, false, true, true};
final String[] FAB_BACKING = {"", "medium tear-away", "medium tear-away (cut-away for dense designs)", "tear-away",
  "soft cut-away (no-show mesh)", "light tear-away, or none", "cut-away", "cut-away, with water-soluble topping on the pile"};
int fabricType() { return constrain(P.i("fabric.type"), 0, FAB_SPACING.length - 1); }
float fabricSpacing() { return FAB_SPACING[fabricType()]; }
float fabricPull() { return FAB_PULL[fabricType()]; }
boolean fabricNeedsUnderlay() { return FAB_UNDER[fabricType()]; }
float weightFactor() { return threadMm() / 0.38f; }
int weightIndex(float mm) { int best = 2; for (int i = 0; i < 4; i++) if (abs(WEIGHT_MM[i] - mm) < abs(WEIGHT_MM[best] - mm)) best = i; return best; }

// LAYER > Density: 100 % sews FILL > Row spacing and SATIN > Spacing as set;
// 150 % puts rows and satin stitches 1.5 times closer, 50 % twice as far apart.
// (Underlay keeps its own spacing.)
// MACHINE > Simplify: 0 keeps every setting as it is; 100 % sews rows up to 60 %
// further apart and stitches up to 50 % longer (satin a little less, so it stays closed).
float simplifyAmt() { return constrain(P.f("m.simplify") / 100, 0, 1); }
float simplifySpacing(float k) { return 1 + k * simplifyAmt(); }
float densityFactor() { return max(0.1f, P.f("svg.density") / 100); }

// Generators can suggest a different starting fill for each object.
// An explicit selection wins, including Tatami (0), even when it equals the
// panel default. Resolve before satin initialisation and hatch dispatch.
int sharedFillGenerator = -1;
boolean hasRecipeFills(int g) {
  return g==0 || g==3 || g==5 || g==7 || (g==IMAGE_GEN && (P.i("img.mode")==0 || P.i("img.mode")==1 || P.i("img.mode")==4));
}
class FillStyle {
  int recipeMode=-1;
  int mode = P.i("fill.mode");               // 0 tatami, 1 contour, 2 cross stitch
  float crossSize = P.f("cross.size");
  int crossPasses = P.i("cross.passes");
  int ditherKernel = P.i("blend.kernel"), ditherRows = P.i("blend.cellrows");
  float ditherCell = P.f("blend.cell");
  float weight = threadMm();
  float spacing = max(0.15f, P.f("fill.spacing") / densityFactor() * weightFactor() * fabricSpacing()) * simplifySpacing(0.6f);
  float len = min(max(P.f("fill.len"), 7), P.f("fill.len") * simplifySpacing(0.5f));
  float angle = radians(P.f("fill.angle"));
  int stagger = P.i("fill.stagger");
  float pull = P.f("fill.pull") + fabricPull();
  boolean underlay = P.b("fill.under") || fabricNeedsUnderlay(), edgeWalk = P.b("fill.edgewalk");
  float underSpacing = P.f("fill.underspacing") * simplifySpacing(0.6f);
  float underInset = P.f("fill.underinset");
  float underLen = 3.5f;
  boolean travelInside = P.b("fill.travel");
  int echo = P.i("fill.echo");
  float echoGap = P.f("fill.echogap");
  HatchStyle hatch = new HatchStyle();
  int blendMode = P.i("blend.mode");         // 0 along rows, 1 across rows, 2 overlay, 3 2D dither, 4 density layers
  float aStart = P.f("blend.astart") / 100, aEnd = P.f("blend.aend") / 100, bStart = P.f("blend.bstart") / 100, bEnd = P.f("blend.bend") / 100;
  int blendPattern = P.i("blend.pattern"), blendPeriod = P.i("blend.period");
  int blendProfile = P.i("blend.profile");
  boolean fadeToFabric = P.b("blend.fabric");
  float openSpacing = P.f("blend.open");
  float jagged = P.f("fill.jagged"), randOffset = P.f("fill.randoffset") / 100;
  float blendMinRun = P.f("blend.minrun");
  float blendOverlap = P.f("blend.overlap");
  float blendConn = P.f("blend.conn");
  // Fill type "Satin": the shape filled with satin rows, each one stitch from
  // edge to edge (split evenly only when longer than SATIN > Split stitches over),
  // sewn back and forth. It is laid like tatami rows (mode 0), with the density,
  // pull compensation and underlay of the SATIN page.
  boolean satin;
  int satinStyle = P.i("satin.style");     // satin fills: carved patterns (2..4)
  float carve = P.f("satin.carve");
  float[] guide=guideValues();
  int texture=P.i("fill.texture");
  int bend = P.i("fill.bend");
  float bendAmt = P.f("fill.bendamt"), bendWl = P.f("fill.bendwl");
  FillStyle() { this(-1); }
  FillStyle(int recipe) {
    recipeMode=recipe;
    // The panel's value first, as before generators had recipes: a Satin fill type set on
    // the panel still gives the generator's fills satin's spacing and pull (projects sew
    // as they did). Then the generator's recipe (or the object's own fill type), and a
    // satin chosen that way.
    if (mode == 13) satinFill();
    if(recipe>=0 && sharedFillGenerator!=P.i("gen.type")) {
      Design d=building();
      HashMap<String,Float> own=d==null?null:objOver.get(d.objects.size());
      if(own==null || !own.containsKey("fill.mode")) mode=recipe;
    }
    hatch.mode=mode;
    if (mode == 13) satinFill();
  }
  void satinFill() {
    {
      mode = 0; satin = true;
      spacing = max(0.15f, P.f("satin.spacing") / densityFactor() * weightFactor() * fabricSpacing()) * simplifySpacing(0.35f);
      len = P.f("satin.maxlen");
      pull = P.f("satin.pull") + fabricPull();
      stagger = 1; jagged = 0; randOffset = 0;
      underlay = P.b("satin.uzig") || P.b("satin.uedge");
      edgeWalk = P.b("satin.uedge");
      underSpacing = P.f("satin.uzigspacing");
    }
  }
}

// ---- Running stitch ----------------------------------------------------------
class RunObject extends EmbObject {
  float weight() { return st.weight; }
  ArrayList<PVector> path;
  RunStyle st;
  RunObject(ArrayList<PVector> path, int thread, RunStyle st) { this.path = path; this.thread = thread; this.st = st; }

  ArrayList<StitchBlock> stitch() {
    ArrayList<PVector> one = runStitch(path, st.len), pts = new ArrayList<PVector>();

    if (st.deco > 0 && one.size() >= 2) pts = decoLine(path, st);
    else if (st.passes <= 1) pts = one;
    else {
      // Bean stitch: every stitch is sewn forward, back, forward (3) or 5 times.
      pts.add(one.get(0));
      for (int i = 1; i < one.size(); i++)
        for (int k = 0; k < st.passes; k++) pts.add(k % 2 == 0 ? one.get(i) : one.get(i - 1));
    }
    ArrayList<StitchBlock> out = new ArrayList<StitchBlock>();
    StitchBlock b = new StitchBlock(thread, K_TOP, pts);
    b.reversible = true;
    out.add(b);
    return out;
  }
}
