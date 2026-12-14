/*
 * STITCH LAB — generative embroidery for the Janome Memory Craft 550E
 * Processing 4 (Java mode). No libraries required.
 *
 * PIPELINE (each stage lives in its own tab)
 *
 *   Generators   build a Design: a list of EmbObjects (Run / Satin / Fill)
 *        |       in millimetres, centred on the hoop. No stitches yet.
 *   Objects      each EmbObject digitises itself into StitchBlocks
 *        |       (underlay, padding, top stitching, travel).
 *   Planner      orders blocks, groups them by spool, adds tie-in / tie-off,
 *        |       jumps and trims, then cleans stitch lengths -> StitchPlan.
 *   Validator    density map, thread-stack (relief) map, limits -> Report.
 *        |
 *   Preview      thread / technical / density views of the StitchPlan.
 *   Export       JEF (machine), SVG, PNG, JSON settings and a TXT report.
 *
 * To add artwork, write a new Generator (tab Generators).
 * To add a stitch technique, write a new EmbObject (tab Objects*).
 * Everything downstream works unchanged.
 */
import java.util.*;
import java.io.*;
import java.nio.*;
import java.awt.geom.*;
import java.awt.BasicStroke;

final int CANVAS = 900, PANEL_W = 560;

Params P;
Design design;
StitchPlan plan;
Report report;
Preview preview;
Gui gui;
Generator[] generators;
Hoop[] hoops;
String status = "";
boolean needRebuild = false;
String shot = null;
int[] shotMouse = null, pickAt = null;
int shotZoom = 1;

// The interface is laid out for W0 x H0; it is drawn scaled by ui to fill the
// window (which can be resized, or set with VIEW > Interface size), and mouse
// positions are scaled back, so all the layout code works in the base units.
final int W0 = CANVAS + PANEL_W, H0 = CANVAS;
float ui = 1;
void settings() {
  float startUi = 1;
  try {
    File f = new File(sketchPath("prefs.json"));
    if (f.isFile()) startUi = constrain(loadJSONObject(f.getAbsolutePath()).getFloat("ui", 1), 0.6f, 2.5f);
  } catch (Exception e) { }
  if (args != null) for (String a : args) if (a.startsWith("ui=")) startUi = float(a.substring(3));     // screenshots at a size
  ui = startUi;
  size(round(W0 * ui), round(H0 * ui));
  pixelDensity(displayDensity());
}

void setup() {
  surface.setTitle("Stitch Lab | Janome MC550E");
  surface.setResizable(true);
  textFont(createFont("SansSerif", 12));
  hoops = new Hoop[] {
    new Hoop("SQ20b  200 x 200", 200, 200, 4),
    new Hoop("RE20b  140 x 200", 140, 200, 2),
    // RE36b: no JEF hoop code is documented for it; the JEF says 200 x 200 (code 4),
    // the DST written alongside has no hoop code (see README)
    new Hoop("RE36b  200 x 360", 200, 360, 4),
    // SQ14b: no JEF code for 140 x 140 is documented; the JEF says 140 x 200 (code 2)
    new Hoop("SQ14b  140 x 140", 140, 140, 2)
  };
  generators = new Generator[] {
    new SamplerGen(), new RibbonsGen(), new BlendFieldGen(), new RingsGen(), new SvgGen(), new HatchStudyGen(),
    new TartanGen(), new AutomataGen(), new CurvesGen(), new LaceGen(), new ImageGen(), new CompositionGen(),new CardGen(),new LetterGen(),new RailGen(), new CalibrationGen()
  };
  P = new Params();
  IMAGE_GEN = 10;
  loadInventory();
  loadPrefs();                       // language of the controls
  defineParams();
  P.groups.add(P.groups.indexOf("SVG") + 1, "GRADIENTS");    // a tab of its own, not a parameter group
  P.groups.add(P.groups.indexOf("SVG") + 1, "THREADS");      // 2 THREADS: thickness and colours (a page, not a group)
  P.groups.add(P.groups.indexOf("FILL"), "EASY");              // 3 STITCHES > ALL IN ONE (a page)
  P.groups.add("ORDER");
  P.groups.add(P.groups.indexOf("SVG") + 1, "NOTES");          // 1 DESIGN > NOTES: the project's notes (a page)                                       // 6 SEW > ORDER: the sewing order (a page)
  preview = new Preview();
  gui = new Gui();
  // Command-line overrides, e.g.  --run blend.mode=1 gen.seed=42
  if (args != null) for (String a : args) if (a.indexOf('=') > 0 && P.map.containsKey(a.substring(0, a.indexOf('='))))
    P.set(a.substring(0, a.indexOf('=')), float(a.substring(a.indexOf('=') + 1)));
  // An SVG to open at start:  --run svg=/path/to/file.svg
  String startSvg = null;
  if (args != null) for (String a : args) if (a.startsWith("svg=")) startSvg = a.substring(4);
  if (args != null) for (String a : args) if (a.equals("makeexamples")) { makeExamples(); exit(); return; }
  if (args != null) for (String a : args) if (a.equals("makethumbs")) { makeThumbs(); exit(); return; }
  if(args!=null) for(String a:args) if(a.equals("reviewtest")) { reviewTest(); exit(); return; }
  if (args != null) for (String a : args) if (a.equals("selftest")) {
    lang = "en";                      // the tests read English labels (not saved)
    gui.showAll = true;               // and click settings that beginners see folded
    runSelfTest();
    exit();
    return;
  }
  if (args != null) for (String a : args) if (a.startsWith("shot")) {   // save one frame of the interface, then quit
    shot = a;
    if (a.length() > 4 && Character.isDigit(a.charAt(4))) P.set("gen.type", a.charAt(4) - '0');
    if (a.length() > 5 && Character.isDigit(a.charAt(5))) gui.group = a.charAt(5) - '0';
    if (a.length() > 6 && Character.isDigit(a.charAt(6))) P.set("view.mode", a.charAt(6) - '0');
    if (a.length() > 7 && Character.isDigit(a.charAt(7))) shotZoom = a.charAt(7) - '0';
  }
  rebuild();
  if (startSvg != null) loadSvg(startSvg);
  if (shot != null && args != null) for (String a : args) {
    if (a.startsWith("layer=")) gui.layerSel = int(a.substring(6));
    if (a.startsWith("palette=") && svgDoc != null) gui.paletteFor = svgDoc.colours.get(int(a.substring(8)));
    if (a.startsWith("map=") && svgDoc != null) svgDoc.threadOf.put(svgDoc.colours.get(int(a.substring(4))), 0xff000000 | JANOME[33]);
    if (a.equals("selall")) selectAllShapes();
    if (a.startsWith("pick=")) { String[] xy = a.substring(5).split(","); pickAt = new int[] {int(xy[0]), int(xy[1])}; }
    if (a.startsWith("menu=")) { String[] xy = a.substring(5).split(","); menuAt = new int[] {int(xy[0]), int(xy[1])}; }
    if (a.startsWith("lang=")) lang = a.substring(5);
    if (a.startsWith("tab=")) gui.group = P.groups.indexOf(a.substring(4));
    if (a.equals("cliptest")) {
      ArrayList<ArrayList<PVector>> sq = oneRing(rectPath(-50, -50, 50, 50)), ci = new ArrayList<ArrayList<PVector>>();
      ArrayList<PVector> c = new ArrayList<PVector>(); for (int i = 0; i < 64; i++) c.add(new PVector(20 * cos(TWO_PI * i / 64), 20 * sin(TWO_PI * i / 64))); ci.add(c);
      ArrayList<ArrayList<ArrayList<PVector>>> parts = new ArrayList<ArrayList<ArrayList<PVector>>>(); parts.add(ci);
      ArrayList<ArrayList<PVector>> u = clipUnion(parts), dd = clipDifference(sq, u), off = clipOffset(sq, -5);
      println("[cliptest] union rings " + u.size() + " area " + areaOf(u) + "; square minus circle rings " + dd.size() + " area " + areaOf(dd) + " (want " + (10000 - PI * 400) + "); square shrunk 5: " + areaOf(off) + " (want 8100); java shrunk: " + areaOf(offsetRings(sq, -5)));
      svgDoc = null; selftesting = true; loadSvg(sketchPath("examples/scatter_gradient.svg"));
      for (int e = 0; e < 2; e++) {
        P.set("m.geoengine", e); rebuild();
        String t = "";
        for (EmbObject o : design.objects) if (o instanceof FillObject) t += nf(areaOf(((FillObject) o).rings), 1, 0) + "(" + ((FillObject) o).rings.size() + " rings)  ";
        println("[cliptest] engine " + e + ": fills " + t + " stitches " + report.stitches);
      }
      P.set("m.geoengine", 0);
      ArrayList<ArrayList<PVector>> jr = ringsOfArea(new Area(new java.awt.geom.Rectangle2D.Float(-50, -50, 100, 100))), cr = clipOffset(sq, 0);
      println("[cliptest] java ring signed area " + signedArea(jr.get(0)) + " first " + jr.get(0).get(0) + "; clipper " + signedArea(cr.get(0)) + " first " + cr.get(0).get(0) + "; hole java " + (dd.size() > 1 ? "" : "") );
      Area ja = new Area(new java.awt.geom.Rectangle2D.Float(-50, -50, 100, 100)); ja.subtract(new Area(new java.awt.geom.Ellipse2D.Float(-20, -20, 40, 40)));
      for (ArrayList<PVector> r : ringsOfArea(ja)) println("   java ring " + signedArea(r) + " starts " + r.get(0));
      for (ArrayList<PVector> r : dd) println("   clip ring " + signedArea(r) + " starts " + r.get(0));
      exit();
    }
    if (a.equals("timing")) { println("[timing] objects " + design.objects.size() + "  stitches " + report.stitches + "  generator " + nf(timeGen, 1, 0) + " ms, planner " + nf(timePlan, 1, 0) + " ms (stitching objects " + nf(timeStitch, 1, 0) + " ms), checks " + nf(timeCheck, 1, 0) + " ms"); for (String k : timeByKind.keySet()) println("   " + k + ": " + nf(timeByKind.get(k), 1, 0) + " ms"); exit(); }
    if (a.startsWith("drop=")) gui.pendingDrop = a.substring(5);
    if (a.equals("fabricpick")) gui.openPicker(false);
    if (a.equals("bgpick")) gui.openPicker(true);
    if (a.equals("examplelist")) gui.openExamples();      // screenshots: the examples list open
    if (a.equals("tapexport")) tapExportAtStart = true;      // write the tapestry's parts (checks by hand)      // screenshots: open this setting's list
    if (a.startsWith("hover=")) { String[] xy = a.substring(6).split(","); shotMouse = new int[] {int(xy[0]), int(xy[1])}; }
  }
  if (shot != null && svgDoc != null) rebuild();
  if (pickAt != null) { preview.fit(); if (svgActive()) selectShapeAt(pickAt[0], pickAt[1], false); else selectObjectAt(pickAt[0], pickAt[1], false); }
  preview.fit();
  if (shotZoom > 1) preview.zoom(shotZoom, CANVAS / 2, CANVAS * 0.42f);
  if (tapExportAtStart) tapestryExport();
  if (args != null) for (String a : args) if (a.startsWith("project=")) openProject(a.substring(8));   // open a project at start (screenshots)
  if (args != null) for (String a : args) if (a.equals("trimstats")) {      // cuts and time with and without Fewer thread cuts
    for (int v = 0; v < 2; v++) { P.set("m.fewtrims", v); rebuild(); println("[trimstats] fewtrims " + v + ": " + report.stitches + " stitches, " + report.trims + " trims, " + report.jumps + " jumps, " + minutes(report.seconds) + ", hidden travels " + plan.travelsHidden); }
    exit(); return;
  }
}
boolean tapExportAtStart = false;

// Run the whole pipeline for the current parameters. If a setting makes the
// build fail, the previous design stays on screen and the error is shown.
void rebuild() {
  needRebuild = false;
  // a background build still running: let it finish first (builds share counters)
  if (buildBusy()) { try { worker.join(); } catch (InterruptedException e) { } finished = null; buildAgain = false; }
  try {
    build();
  } catch (Exception e) {
    e.printStackTrace();
    status = L("Could not build with these settings: ") + e;
    if (plan == null) throw new RuntimeException(e);
  }
}

void build() { applyBuild(computeBuild()); }

// One build's results, made off the interface thread and put in place on it.
class BuildResult {
  Design d; StitchPlan pl; Report r; ArrayList<java.awt.Shape> shapes; int ms;
}

BuildResult computeBuild() {
  int t0 = millis();
  Hoop hoop = hoops[P.i("m.hoop")];
  Design d = new Design(hoop);
  satinCounter = 0; hatchCounter = 0; runCounter = 0;     // every build gets the same randomness: the same project always gives the same file
  randomSeed(P.i("gen.seed"));
  noiseSeed(P.i("gen.seed"));
  if (P.i("gen.type") == SVG_GEN) svgDoc = fileDoc;
  if (P.i("gen.type") != lastGen) { objSel.clear(); objOver.clear(); objRemoved.clear(); objViewHidden.clear(); lastGen = P.i("gen.type"); }
  buildingTL.set(d);
  long tg0 = System.nanoTime();
  try { generators[P.i("gen.type")].build(d); } finally { buildingTL.set(null); }
  timeGen = (System.nanoTime() - tg0) / 1e6f;
  // TRANSFORM for pattern makers: each object about its own centre, then the whole design
  if (P.i("gen.type") != SVG_GEN && P.i("gen.type") != COMP_GEN) {
    AffineTransform whole = xfFrom(null, 0, 0);
    for (int i = 0; i < d.objects.size(); i++) {
      EmbObject o = d.objects.get(i);
      java.awt.Shape sh = objectShape(o);
      AffineTransform t = new AffineTransform(whole);
      HashMap<String, Float> m = objOver.get(i);
      if (m != null && sh != null) { Rectangle2D b = sh.getBounds2D(); t.concatenate(xfFrom(m, b.getCenterX(), b.getCenterY())); }
      transformObject(o, t);
    }
  }
  for (int i : objRemoved) if (i < d.objects.size()) d.objects.get(i).off = true;
  ArrayList<java.awt.Shape> shapes = new ArrayList<java.awt.Shape>();
  for (EmbObject o : d.objects) shapes.add(o.off ? null : objectShape(o));
  long tp0 = System.nanoTime();
  timeStitch = 0; timeByKind.clear();
  StitchPlan pl = new Planner().plan(d);
  long tv0 = System.nanoTime();
  timePlan = (tv0 - tp0) / 1e6f;
  Report r = new Validator().check(pl, hoop);
  timeCheck = (System.nanoTime() - tv0) / 1e6f;
  BuildResult b = new BuildResult();
  b.d = d; b.pl = pl; b.r = r; b.shapes = shapes; b.ms = millis() - t0;
  return b;
}

void applyBuild(BuildResult b) {
  stopPlaybackAt=-1;
  design = b.d; plan = b.pl; report = b.r; objShapes = b.shapes;
  preview.invalidate();
  preview.playhead = plan.cmds.size();
  preview.playing = false;
  lastBuildMs = b.ms;
  simplifyCompare();
  if (tapOn()) { String tl = tapestryLine(); if (tl != null) report.lines.add(tl); }
  status = L("Rebuilt in ") + lastBuildMs + L(" ms");
  if (!selftesting && !previewing) pushState();
}

// MACHINE > Simplify: the design as it was at 0 % is remembered, and the report
// says how many stitches and minutes the simplification saves against it.
String simplifyBaseKey = null;
int simplifyBaseStitches;
float simplifyBaseSeconds;
void simplifyCompare() {
  JSONObject j = sessionJSON();
  if (j.hasKey("m.simplify")) j.remove("m.simplify");
  String key = j.toString();
  float simp = P.f("m.simplify");
  if (simp <= 0) { simplifyBaseKey = key; simplifyBaseStitches = report.stitches; simplifyBaseSeconds = report.seconds; return; }
  if (key.equals(simplifyBaseKey) && simplifyBaseStitches > 0) {
    int less = simplifyBaseStitches - report.stitches;
    report.lines.add(L("simplified ") + round(simp) + " %: " + nfc(less) + L(" stitches fewer (") + round(100.0f * less / simplifyBaseStitches) + " %), "
      + minutes(simplifyBaseSeconds) + " -> " + minutes(report.seconds));
  } else report.lines.add(L("simplified ") + round(simp) + " %" + L(" (set it to 0 once to compare)"));
}

// ---- Building in the background ---------------------------------------------------------
// Changes made in the interface start the build on another thread, so the window
// keeps answering (the previous design stays on screen, "Calculating..." shows).
// A change made meanwhile starts one more build when this one ends. Tests and
// code that needs the result at once use rebuild(), which builds right away.
Thread worker;
volatile BuildResult finished;
volatile String workerError;
boolean buildAgain = false;
ArrayList<Runnable> afterBuild = new ArrayList<Runnable>();
int workerStart;

void requestRebuild() { requestRebuild(null); }
void requestRebuild(Runnable then) {
  needRebuild = false;
  if (selftesting || restoring || shot != null) { rebuild(); if (then != null) then.run(); return; }
  if (then != null) afterBuild.add(then);
  if (worker != null && worker.isAlive()) { buildAgain = true; return; }
  startWorker();
}
void startWorker() {
  buildAgain = false;
  workerStart = millis();
  worker = new Thread(() -> {
    try { finished = computeBuild(); }
    catch (Throwable e) { e.printStackTrace(); workerError = e.toString(); }
  }, "StitchLab build");
  worker.setDaemon(true);
  worker.start();
}
// called at the start of every frame: a finished build goes on screen
void collectBuild() {
  if (workerError != null) { status = L("Could not build with these settings: ") + workerError; workerError = null; }
  BuildResult b = finished;
  if (b == null) return;
  finished = null;
  if (buildAgain) { startWorker(); return; }      // already out of date: build again, show it then
  applyBuild(b);
  ArrayList<Runnable> run = new ArrayList<Runnable>(afterBuild);
  afterBuild.clear();
  for (Runnable r : run) r.run();
}
boolean buildBusy() { return worker != null && worker.isAlive(); }
boolean selftesting = false;

// the preview's background (right-click on it; kept in prefs.json)
int bgColour = 0xff1a1e22;
void draw() {
  background(bgColour);
  collectBuild();
  // the interface follows the window's size
  ui = max(0.3f, min(width / (float) W0, height / (float) H0));
  // the preview image has exactly the screen's pixels, so drawing it each frame is a plain copy
  if (abs(ui - preview.pgScale) > 0.01f) preview.resizePg(ui);
  uiOffX = max(0, round((width - W0 * ui) / 2));   // centred when the window is wider than the layout (whole pixels)
  translate(uiOffX, 0);
  scale(ui);
  recoveryTick();
  if (pendingSvg != null) { String f = pendingSvg; pendingSvg = null; replaceWork(()->loadSvg(f)); }
  if (pendingOpen != null) { String f = pendingOpen; pendingOpen = null; replaceWork(() -> openPath(f)); }
  if (pendingSave != null) { String f = pendingSave; pendingSave = null; writeProject(f); }
  if (plan == null) return;
  preview.draw();
  drawMarks();
  drawBadges();
  drawAngleHint();
  drawSimBar();
  drawHandles();
  railControls(false);
  if (!handlesOn()) cursor(ARROW);
  if (pickingStyle) cursor(CROSS);
  drawSelectionBar();
  gui.draw();
  updateHoverPreview();
  restIfIdle();
  if (menuAt != null && frameCount > 3) { openMenuAt(menuAt[0], menuAt[1]); menuAt = null; }   // screenshots: menu=x,y
  drawMenu();
  drawMachineCheck();
  drawLangMenu();
  drawGallery();
  if (shotMouse != null) { mouseX = shotMouse[0]; mouseY = shotMouse[1]; }
  if (shot != null && preview.drawn >= plan.cmds.size() && (shotMouse == null || frameCount > 90)) {
    save(sketchPath("exports/interface_" + shot + ".png"));
    exit();
  }
}

int pressX, pressY;
boolean panMoved;
int[] menuAt;
boolean selecting = false, panning = false, cmdDown = false, shiftDown = false;

void mousePressed() {
  pressX = mouseX; pressY = mouseY; panMoved=false;
  if (galleryFiles!=null) { galleryPress(); return; }
  if (mouseButton!=LEFT) {
    if(menuOpen()) { menu.clear(); return; }
    notesDone();                                                        // any click ends typing in the notes
    if(machineCheckOpen) { machineCheckOpen = false; return; }          // and closes the check after an export
    if(gui.dropOpts!=null || gui.fabricOpen || langOpen || gui.paletteFor!=NO_PAINT) return;
    if(mouseButton==RIGHT && simulationMenu()) return;
    if(mouseX>=CANVAS) { if(mouseButton==RIGHT) { endPreview(); panelMenu(); } return; }
    if(mouseButton==RIGHT) for(float[] b:ovRects) if(mouseX>=b[0] && mouseX<b[0]+b[2] && mouseY>=b[1] && mouseY<b[1]+b[3]) { endPreview(); scopeMenu(); return; }
    selecting=false; panning=true; return;
  }
  if (machineCheckOpen) { machineCheckOpen = false; return; }   // a click closes the check after an export
  if (notesFocus && mouseX < CANVAS) notesDone();
  if (langPressed()) return;
  if (menuOpen()) { menuPressed(); return; }
  if (gui.dropOpts != null || gui.fabricOpen) { gui.pressed(); return; }       // an open list or picker takes the click       // an open drop-down list takes the click
  if (styleSourcePressed()) return;
  if (overlayPressed()) return;
  if (mouseX >= CANVAS) { gui.pressed(); return; }
  if (simBarPressed()) return;
  int zb = preview.zoomButton(mouseX, mouseY);
  if (zb >= 0) { if (zb == 2) preview.fit(); else preview.zoom(zb == 0 ? 1.3f : 1 / 1.3f, CANVAS / 2, CANVAS / 2); return; }
  // measuring: a drag draws the ruler
  if (measuring && mouseButton == LEFT) { PVector q = toHoop(mouseX, mouseY); measure = new float[] {q.x, q.y, q.x, q.y}; selecting = panning = false; return; }
  // TRANSFORM tab: the box's handles (move, scale, rotate)
  if(railControls(true)) return;
  if (handlesPressed()) { selecting = panning = false; return; }
  // on the preview: right (or middle) drag pans; left click / drag selects
  panning = mouseButton != LEFT;
  selecting = !panning;
}

void mouseDragged() {
  if(galleryFiles!=null) return;
  if(mouseButton!=LEFT) {
    if(panning && mouseX<CANVAS && (panMoved || abs(mouseX-pressX)+abs(mouseY-pressY)>=4)) {
      preview.pan(mouseX-(panMoved?pmouseX:pressX),mouseY-(panMoved?pmouseY:pressY)); panMoved=true;
    }
    return;
  }
  if(draggingGuide>=0) { gui.apply(P.get("guide."+draggingGuide),(mouseY-guideCentre)/2); return; }
  if(railDrag>=0) { moveRail(); return; }
  if (gui.fabricDragging()) { gui.pickAt(); return; }
  if (measuring && measure != null && mouseX < CANVAS) { PVector q = toHoop(mouseX, mouseY); measure[2] = q.x; measure[3] = q.y; return; }
  if (xfMode >= 0) handlesDragged();
  else if (gui.active != null) gui.dragged();
  else if (panning && mouseX < CANVAS) preview.pan(mouseX - pmouseX, mouseY - pmouseY);
}

void mouseReleased() {
  draggingGuide=-1;
  if(railDrag>=0) { railDrag=-1; requestRebuild(); return; }
  // a handle pressed but not dragged: an ordinary click (selects)
  if (xfMode >= 0 && !handlesReleased()) selecting = true;
  if (selecting && gui.paletteFor == NO_PAINT) {
    boolean add = cmdDown || shiftDown;
    boolean click = abs(mouseX - pressX) + abs(mouseY - pressY) < 4;
    if (svgActive()) {
      if (click) selectShapeAt(mouseX, mouseY, add);
      else selectShapesIn(pressX, pressY, constrain(mouseX, 0, CANVAS), mouseY, add);
    } else if (click) selectObjectAt(mouseX, mouseY, add);
    else selectObjectsIn(pressX, pressY, constrain(mouseX, 0, CANVAS), mouseY, add);
  }
  // a right click that did not move: the shape's menu
  if (panning && !panMoved && mouseButton != CENTER && abs(mouseX - pressX) + abs(mouseY - pressY) < 4 && mouseX < CANVAS) {
    gui.paletteFor = NO_PAINT;
    openMenuAt(mouseX, mouseY);
  }
  selecting = panning = false;
  gui.released();
  if (needRebuild) requestRebuild();
}

// Two-finger scroll (or the wheel) on the preview pans it in any direction;
// with Cmd (or Ctrl) it zooms about the mouse. VIEW > "Scroll / two fingers"
// swaps the two. Trackpads send small fractional steps: used as they come, so
// panning and zooming are smooth. A sideways scroll arrives with Shift set.
void mouseWheel(processing.event.MouseEvent e) {
  int c = e.getCount();
  if(galleryFiles!=null) { if(c!=0) galleryMove(c>0?1:-1); return; }
  if(menuOpen()) { menu.clear(); return; }
  if(draggingGuide>=0 || railDrag>=0) return;
  gui.dropOpts = null;                // the list would no longer sit by its row
  if (mouseX >= CANVAS) { if (c != 0) gui.wheel(c); return; }
  double d = c;
  boolean sideways = e.isShiftDown();
  if (e.getNative() instanceof java.awt.event.MouseWheelEvent) {
    java.awt.event.MouseWheelEvent we = (java.awt.event.MouseWheelEvent) e.getNative();
    d = we.getPreciseWheelRotation();
    sideways = we.isShiftDown();
  }
  if (d == 0) return;
  boolean modifier = e.isMetaDown() || e.isControlDown() || cmdDown;
  boolean zoom = P.i("view.wheel") == 0 ? modifier : !modifier;
  if (zoom) preview.zoom((float) Math.pow(1.12, -d), mouseX, mouseY);
  else if (sideways) preview.pan((float) (-d * 18), 0);
  else preview.pan(0, (float) (-d * 18));
}

void keyReleased() {
  if (keyCode == 157 || keyCode == CONTROL) cmdDown = false;
  if (keyCode == SHIFT) shiftDown = false;
}

void keyPressed() {
  wake();
  if (keyCode == 157 || keyCode == CONTROL) { cmdDown = true; return; }
  if (keyCode == SHIFT) { shiftDown = true; return; }
  if(galleryFiles!=null) {
    if(key==ESC) { key=0; galleryFiles=null; }
    else if(keyCode==LEFT || keyCode==RIGHT) galleryMove(keyCode==LEFT?-1:1);
    return;
  }
  if(menuOpen()) { if(key==ESC) key=0; menu.clear(); return; }
  if(shiftDown && keyCode==java.awt.event.KeyEvent.VK_F10) { if(mouseX>=CANVAS) panelMenu(); else scopeMenu(); return; }
  if (!cmdDown && gui.searchKey()) return;          // typing in the settings search
  if (notesKey()) return;                           // typing in the project's notes
  if (key == ESC) {                 // Esc clears the selection (and must not quit)
    key = 0;
    if (machineCheckOpen) machineCheckOpen = false;
    else if (pickingStyle || barPopup != 0) { pickingStyle = false; barPopup = 0; } else if (measuring) { measuring = false; measure = null; } else if (gui.dropOpts != null) gui.dropOpts = null; else if (gui.fabricOpen) gui.fabricOpen = false; else if (menuOpen()) menu.clear(); else if (gui.paletteFor != NO_PAINT) gui.paletteFor = NO_PAINT; else { gui.sel.clear(); objSel.clear(); afterSelection(); }
    return;
  }
  // Backspace / Delete: the selected shapes (or objects) are deleted; Cmd+Z brings them back
  if ((key == BACKSPACE || key == DELETE) && !cmdDown) { deleteSelection(); return; }
  if (cmdDown) {
    char k = Character.toLowerCase(key);
    if (k == 's') saveProject(shiftDown);
    else if (k == 'o') openAny();
    else if (k == 'z') { if (shiftDown) redo(); else undo(); }
    else if (k == 'y') redo();
    else if (k == 'a') { if (svgActive()) selectAllShapes(); else { objSel.clear(); for (int i = 0; i < objShapes.size(); i++) if (objShapes.get(i) != null) objSel.append(i); } }
    else if (k == 'n') replaceWork(() -> newProject());
    else if (k == 'e') exportDesign(null);
    else if (k == 'f') { gui.searchFocus = true; }
    else if (key == '=' || key == '+') { for (float s : UI_SIZES) if (s > ui + 0.01f) { setUiSize(s); break; } }
    else if (key == '-') { float best = -1; for (float s : UI_SIZES) if (s < ui - 0.01f) best = s; if (best > 0) setUiSize(best); }
    return;
  }
  if (key == TAB || (key == CODED && (keyCode == UP || keyCode == DOWN || keyCode == LEFT || keyCode == RIGHT))) {
    gui.keyNav(key == TAB ? TAB : keyCode, shiftDown);
    if (needRebuild) requestRebuild();
    return;
  }
  if (key == ' ') preview.togglePlay();
  else if (key == CODED && keyCode == java.awt.event.KeyEvent.VK_HOME) preview.seek(0);
  else if (key == CODED && keyCode == java.awt.event.KeyEvent.VK_END) preview.seek(plan.cmds.size());
  else if (key == ',') preview.seek(preview.colourStart(-1));
  else if (key == '.') preview.seek(preview.colourStart(1));
  else if (key == 'e' || key == 'E') exportDesign(null);
  else if (key == 'r' || key == 'R') { P.set("gen.seed", (int) random(1000)); rebuild(); }
  else if (key == 'f' || key == 'F') preview.fit();
  else if (key == '1' || key == '2' || key == '3') { P.set("view.mode", key - '1'); preview.invalidate(); }
  else if (key == 'n' || key == 'N') { P.set("view.needles", P.b("view.needles") ? 0 : 1); preview.invalidate(); }
  else if (key == 'm' || key == 'M') { measuring = !measuring; measure = null; }
  else if (key == 'h') hideSelection();
  else if (key == 'H') showEverything();
  else if (key == 'i' || key == 'I') showOnlySelection();
  else if (key == 'j' || key == 'J') { P.set("view.travel", P.b("view.travel") ? 0 : 1); preview.invalidate(); }
  else if (key == 'o' || key == 'O') openAny();
  else if (key == '+' || key == '=') preview.zoom(1.3f, CANVAS / 2, CANVAS / 2);
  else if (key == '-' || key == '_') preview.zoom(1 / 1.3f, CANVAS / 2, CANVAS / 2);
}

// ---- Headless checks ----------------------------------------------------------
// Run with:  Processing cli --sketch=<folder> --output=<build dir> --force --run selftest
// 1. Every generator at default settings: export, read the JEF back, compare.
// 2. Sweep: every setting at each extreme, for every generator.
// 3. A blend sewn on top of an object in its second thread (ordering).
// 4. The E-key export path and a few playback frames.
void runSelfTest() {
  selftesting = true;
  int fails = 0;
  for (int g = 0; g < generators.length; g++) {
    if (g == SVG_GEN) continue;
    P.set("gen.type", g);
    rebuild();
    String base = sketchPath("exports/selftest_" + generators[g].name().toLowerCase().replace(' ', '_'));
    exportDesign(base);
    String err = verifyJef(base + ".jef", plan);
    String derr = verifyDst(base + ".dst", plan);
    if (err == null && derr != null) err = "DST " + derr;
    println("[selftest] " + generators[g].name() + ": " + (err == null ? "JEF and DST OK" : "MISMATCH " + err) + "   (" + status + ")");
    for (String s : report.lines) println("    " + s);
    for (String s : report.warnings) println("    WARNING " + s);
    if (err != null) fails++;
  }

  String tmp = sketchPath("exports/_sweep.jef");
  int cases = 0;
  for (int g = 0; g < generators.length; g++) {
    if (g == SVG_GEN) continue;
    P.set("gen.type", g);
    for (Param p : P.map.values()) {
      if (p.group.equals("VIEW") || p.id.equals("gen.type")) continue;
      String[] sg = generators[g].sweepGroups();
      if (sg != null && !java.util.Arrays.asList(sg).contains(p.group)) continue;
      float keep = p.v;
      FloatList values = new FloatList();
      if (p.type == T_SLIDER) { values.append(p.lo); values.append(p.hi); }
      else for (int o = 0; o <= round(p.hi); o++) values.append(o);
      for (float v : values) {
        p.v = v;
        cases++;
        String err = checkCurrent(tmp);
        // a fixed-size pattern maker may not fit the small hoop: the export refuses it, as it should
        if (err != null && (p.id.equals("m.hoop") || (p.id.startsWith("xf.") || p.id.startsWith("rep."))) && err.startsWith("Design leaves")) err = null;   // moved or enlarged past the hoop on purpose
        if (err != null) { fails++; println("[sweep] FAIL " + generators[g].name() + " " + p.id + "=" + v + ": " + err); }
      }
      p.v = keep;
    }
  }
  println("[sweep] " + cases + " setting extremes checked");

  // A blend A->B on layer 1 above a plain B object on layer 0: A must still come first.
  Design d = new Design(hoops[0]);
  int a = d.thread(0xff236e78, "A"), b = d.thread(0xffcc633e, "B");
  d.add(new FillObject(oneRing(circlePath(0, 0, 20, 64)), b, new FillStyle()), 0);
  d.add(new FillObject(oneRing(rectPath(-15, -15, 15, 15)), a, new FillStyle()).blend(b, (x, y) -> 0.5f + x / 20), 1);
  d.add(new FillObject(oneRing(rectPath(-15, 30, 15, 50)), b, new FillStyle()).blend(a, (x, y) -> 0.5f + x / 20), 1);
  StitchPlan pl = new Planner().plan(d);
  boolean orderOk = pl.spools.size() == 4 && pl.spools.get(0) == b && pl.spools.get(1) == a && pl.spools.get(2) == b && pl.spools.get(3) == a;
  println("[order] blend thread order " + (orderOk ? "OK" : "WRONG " + pl.spools));
  if (!orderOk) fails++;

  // Routing: a U shape, a ring with a hole and a comb, over several row angles,
  // spacings and blends. See routingCase() for what is measured.
  String[] setups = {"fill.angle=30", "fill.angle=0", "fill.angle=90", "fill.angle=-45", "fill.spacing=0.25", "fill.spacing=2",
    "fill.under=0", "fill.mode=1", "fill.mode=2", "blend=0", "blend=1", "blend=2", "blend=3"};
  for (String su : setups) {
    String id = su.substring(0, su.indexOf('='));
    float v = float(su.substring(su.indexOf('=') + 1)), keep = 0;
    boolean isBlend = id.equals("blend");
    if (isBlend) { keep = P.f("blend.mode"); P.set("blend.mode", v); } else { keep = P.f(id); P.set(id, v); }
    String err = routingCase(su, isBlend, su.equals("fill.angle=30"));
    if (err != null) { fails++; println("[routing] FAIL " + su + ": " + err); }
    P.set(isBlend ? "blend.mode" : id, keep);
  }

  // Settings that only matter in one mode, swept inside that mode (Blend field design).
  P.set("gen.type", 2);
  int cases2 = 0;
  for (int mode = 0; mode < 5; mode++) for (int fab = 0; fab < 2; fab++) {
    P.set("blend.mode", mode); P.set("blend.fabric", fab);
    String e0 = checkCurrent(tmp);
    println("[blend] mode " + mode + (fab == 1 ? " to fabric" : "") + ": " + report.jumps + " jumps, " + report.trims + " trims, " + plan.spools.size() + " colour blocks, " + status + (e0 == null ? "" : "  FAIL " + e0));
    if (e0 != null) fails++;
    for (Param p : P.inGroup("BLEND")) {
      if (p.id.equals("blend.mode") || p.id.equals("blend.fabric")) continue;
      float keep = p.v;
      FloatList values = new FloatList();
      if (p.type == T_SLIDER) { values.append(p.lo); values.append(p.hi); }
      else for (int o = 0; o <= round(p.hi); o++) values.append(o);
      for (float v : values) {
        p.v = v; cases2++;
        String err = checkCurrent(tmp);
        if (err != null) { fails++; println("[blend] FAIL mode " + mode + " fabric " + fab + " " + p.id + "=" + v + ": " + err); }
      }
      p.v = keep;
    }
  }
  // Overlay: B must not sew into A's needle holes.
  P.set("blend.mode", 2); P.set("blend.fabric", 0);
  checkCurrent(tmp);
  HashSet<Long> holesA = new HashSet<Long>();
  int bPts = 0, shared = 0;
  for (Cmd c : plan.cmds) if (c.type == C_STITCH && c.kind == K_TOP) {
    long key = round(c.x * 10) * 100000L + round(c.y * 10);
    if (plan.threads.get(c.thread).name.equals("A")) holesA.add(key);
    else if (plan.threads.get(c.thread).name.equals("B")) { bPts++; if (holesA.contains(key)) shared++; }
  }
  println("[overlay] " + shared + " of " + bPts + " thread-B needle points fall in a thread-A hole");
  P.set("blend.mode", 0);
  P.set("gen.type", 0); P.set("fill.mode", 2);
  for (String id : new String[] {"cross.size", "cross.passes", "fill.angle"}) {
    Param p = P.get(id);
    float keep = p.v;
    for (float v : new float[] {p.lo, p.hi}) {
      p.v = v; cases2++;
      String err = checkCurrent(tmp);
      if (err != null) { fails++; println("[cross] FAIL " + id + "=" + v + ": " + err); }
    }
    p.v = keep;
  }
  P.set("blend.mode", 3);
  checkCurrent(tmp);
  println("[sampler] with 2D dither: " + plan.spools.size() + " colour blocks, " + report.jumps + " jumps");
  P.set("blend.mode", 0); P.set("fill.mode", 0);
  new File(tmp).delete();
  println("[modes] " + cases2 + " mode-specific cases checked");

  // A deliberately broken object must be reported, not sewn.
  d = new Design(hoops[0]);
  d.thread(0xff000000, "A");
  d.add(new EmbObject() {
    ArrayList<StitchBlock> stitch() {
      ArrayList<PVector> pts = new ArrayList<PVector>();
      pts.add(new PVector(0, 0)); pts.add(new PVector(Float.NaN, 5)); pts.add(new PVector(10, 5));
      ArrayList<StitchBlock> out = new ArrayList<StitchBlock>();
      out.add(new StitchBlock(0, K_TOP, pts));
      return out;
    }
  }, 0);
  pl = new Planner().plan(d);
  boolean nanOk = !pl.problems.isEmpty();
  for (Cmd c : pl.cmds) if (!Float.isFinite(c.x) || !Float.isFinite(c.y)) nanOk = false;
  println("[nan] invalid coordinates " + (nanOk ? "caught" : "NOT caught"));
  if (!nanOk) fails++;

  P.set("gen.type", 0);
  rebuild();
  String made = exportDesign(null);
  if (made == null || verifyJef(made + ".jef", plan) != null) { fails++; println("[export] E-key export FAILED"); }
  else {
    println("[machine check] " + machineCheck.size() + " lines, all OK " + machineCheckOk() + (machineCheckOk() ? "  OK" : "  FAIL"));
    for (String c : machineCheck) println("    " + c);
    if (!machineCheckOk()) fails++;
    for (String ext : new String[] {".jef", ".dst", "_worksheet.svg", ".svg", ".png", "_settings.json", "_report.txt"}) new File(made + ext).delete();
  }
  preview.fit();
  preview.togglePlay();
  for (int i = 0; i < 5; i++) preview.draw();
  preview.zoom(2, 100, 100); preview.pan(10, -10);
  for (int m = 0; m < 3; m++) { P.set("view.mode", m); preview.renderAll(); }
  P.set("view.mode", 0);
  gui.draw();
  fails += runSvgTests();
  fails += newFeatureTests();
  println("[selftest] " + (fails == 0 ? "ALL OK" : fails + " FAILED"));
}

// Build with the current settings and check the result. Returns null if fine.
String checkCurrent(String jefPath) {
  try {
    build();
    if (!plan.problems.isEmpty()) return plan.problems.get(0);
    for (Cmd c : plan.cmds) if (!Float.isFinite(c.x) || !Float.isFinite(c.y)) return "non-finite point";
    if (report.stitches == 0) return "no stitches";
    if (report.outsideHoop) return "Design leaves hoop";
    if (report.longest > P.f("m.maxstitch") + 0.15f) return "stitch of " + report.longest + " mm";
    writeJef(jefPath, plan, design.hoop);
    return verifyJef(jefPath, plan);
  } catch (Exception e) {
    e.printStackTrace();
    return e.toString();
  }
}

// Fill three awkward shapes and measure the travel stitching:
//   jumps      how often the fill had to jump (one per shape is the entry jump)
//   on top     mm of travel lying over rows sewn earlier, more than 0.8 mm in
//              from the outline: this is what would show on the finished fill
//   at edge    the same within 0.8 mm of the outline (hidden by a border)
//   outside    mm of travel more than 0.5 mm outside the outline
String routingCase(String label, boolean blend, boolean savePicture) {
  try {
    Design d = new Design(hoops[0]);
    int a = d.thread(0xff236e78, "A"), b = d.thread(0xffcc633e, "B");
    ArrayList<PVector> u = new ArrayList<PVector>(), comb = new ArrayList<PVector>();
    float[][] uv = {{-80, -60}, {-60, -60}, {-60, -20}, {-40, -20}, {-40, -60}, {-20, -60}, {-20, 0}, {-80, 0}};
    float[][] cv = {{-80, 20}, {0, 20}, {0, 70}, {-10, 70}, {-10, 32}, {-25, 32}, {-25, 70}, {-35, 70}, {-35, 32}, {-50, 32}, {-50, 70}, {-60, 70}, {-60, 32}, {-80, 32}};
    for (float[] v : uv) u.add(new PVector(v[0], v[1]));
    for (float[] v : cv) comb.add(new PVector(v[0], v[1]));
    ArrayList<ArrayList<PVector>> ring = oneRing(circlePath(45, -30, 30, 96));
    ring.add(circlePath(45, -30, 14, 64));
    ArrayList<ArrayList<ArrayList<PVector>>> shapes = new ArrayList<ArrayList<ArrayList<PVector>>>();
    shapes.add(oneRing(u)); shapes.add(ring); shapes.add(oneRing(comb));
    for (ArrayList<ArrayList<PVector>> sh : shapes) {
      FillObject f = new FillObject(sh, a, new FillStyle());
      if (blend) f.blend(b, (x, y) -> 0.5f + (x + 40) / 60 + y / 200);
      d.add(f, 0);
    }
    StitchPlan pl = new Planner().plan(d);
    Report r = new Validator().check(pl, hoops[0]);
    if (!pl.problems.isEmpty()) return pl.problems.get(0);
    ArrayList<ArrayList<ArrayList<PVector>>> inner = new ArrayList<ArrayList<ArrayList<PVector>>>(), outer = new ArrayList<ArrayList<ArrayList<PVector>>>();
    for (ArrayList<ArrayList<PVector>> sh : shapes) { inner.add(offsetRings(sh, -0.8f)); outer.add(offsetRings(sh, 0.5f)); }
    HashSet<Long> sewn = new HashSet<Long>();
    float onTop = 0, onTopAlong = 0, atEdge = 0, outside = 0, travel = 0;
    float rowAng = radians(P.f("fill.angle"));
    boolean down = false;
    float px = 0, py = 0;
    for (Cmd c : pl.cmds) {
      if (!Float.isFinite(c.x) || !Float.isFinite(c.y)) return "non-finite point";
      if (c.type == C_JUMP) down = false;
      if (c.type == C_STITCH) {
        if (down && (c.kind == K_TRAVEL || c.kind == K_TOP)) {
          float len = dist(px, py, c.x, c.y);
          int n = max(1, ceil(len / 0.2f));
          for (int k = 0; k < n; k++) {
            float x = lerp(px, c.x, (k + 0.5f) / n), y = lerp(py, c.y, (k + 0.5f) / n);
            long cell = (long) floor(x / 0.4f + 5000) * 100000L + (long) floor(y / 0.4f + 5000);
            if (c.kind == K_TOP) { sewn.add(cell); continue; }
            travel += len / n;
            boolean in = false, deep = false;
            for (int q = 0; q < shapes.size(); q++) { if (insideRings(outer.get(q), x, y)) in = true; if (insideRings(inner.get(q), x, y)) deep = true; }
            if (!in) outside += len / n;
            else if (sewn.contains(cell)) {
              // a stitch within 20 degrees of the row direction lies along the rows
              boolean along = abs(sin(atan2(c.y - py, c.x - px) - rowAng)) < 0.34f;
              if (!deep) atEdge += len / n; else if (along) onTopAlong += len / n; else onTop += len / n;
            }
          }
        }
        down = true;
      }
      if (c.type == C_STITCH || c.type == C_JUMP) { px = c.x; py = c.y; }
    }
    String tmp = sketchPath("exports/_routing.jef");
    design = d; plan = pl; report = r;
    writeJef(tmp, pl, hoops[0]);
    String err = verifyJef(tmp, pl);
    new File(tmp).delete();
    println("[routing] " + label + ": " + r.jumps + " jumps, travel " + round(travel) + " mm, on top across rows " + nf(onTop, 1, 1) + " mm, on top along rows " + nf(onTopAlong, 1, 1) + " mm, at edge " + nf(atEdge, 1, 1) + " mm, outside " + nf(outside, 1, 1) + " mm");
    if (savePicture) {
      P.set("view.mode", 1);
      preview.fit(); preview.renderAll();
      preview.pg.save(sketchPath("exports/selftest_routing.png"));
      P.set("view.mode", 0);
    }
    return err;
  } catch (Exception e) {
    e.printStackTrace();
    return e.toString();
  }
}

// ---- SVG import checks -------------------------------------------------------
// The feature file in examples/, then any of the user's own files that exist.
int runSvgTests() {
  int fails = 0;
  String[] files = {
    sketchPath("examples/svg_features.svg"),
    System.getProperty("user.home") + "/Desktop/test_embroidery.svg",
    sketchPath("../glyph_moro/glyph_print.svg"),
    sketchPath("../PLOTS/MINERAL1.svg"),
    sketchPath("../PLOTS/CMYK1.svg")
  };
  for (String f : files) {
    if (!new File(f).isFile()) continue;
    svgDoc = null;
    P.set("svg.size", 0); P.set("svg.scale", 100);
    int t0 = millis();
    if (!loadSvg(f)) { fails++; println("[svg] FAIL could not load " + f); continue; }
    int ms = millis() - t0;
    String base = sketchPath("exports/selftest_svg_" + svgDoc.name.replaceAll("(?i)\\.svg$", "").toLowerCase());
    String made = exportDesign(base);
    String err = made == null ? status : verifyJef(base + ".jef", plan);
    println("[svg] " + svgDoc.name + ": " + svgDoc.layers.size() + " layers, " + svgDoc.itemCount() + " shapes, " + svgDoc.colours.size()
      + " colours, " + plan.spools.size() + " colour blocks, " + nfc(report.stitches) + " stitches, " + report.jumps + " jumps, "
      + nf(report.maxX - report.minX, 1, 1) + " x " + nf(report.maxY - report.minY, 1, 1) + " mm, " + ms + " ms" + (err == null ? "  JEF OK" : "  FAIL " + err));
    for (SvgLayer l : svgDoc.layers) println("      layer " + l.name + ": " + l.items.size() + " shapes");
    if (svgNote.length() > 0) println("     " + svgNote.trim());
    if (err != null) fails++;
  }

  // The user's test file first (it is larger than the hoop, so it gets fitted),
  // then the feature file: a new file must start again at real size.
  String userFile = System.getProperty("user.home") + "/Desktop/test_embroidery.svg";
  if (new File(userFile).isFile()) {
    svgDoc = null;
    loadSvg(userFile);
    // Its gradient runs from (81.77, 105.37) to (120.54, 161.85), moved by (3.45, 12.27).
    float g0 = fieldAt(85.22f, 117.65f), g1 = fieldAt(124.0f, 174.13f), gm = fieldAt(104.61f, 145.89f);
    boolean gOk = abs(g0) < 0.03f && abs(g1 - 1) < 0.03f && abs(gm - 0.5f) < 0.03f;
    println("[svg] test_embroidery gradient: start " + nf(g0, 1, 3) + ", middle " + nf(gm, 1, 3) + ", end " + nf(g1, 1, 3) + (gOk ? "  OK" : "  FAIL (expected 0, 0.5, 1)"));
    if (!gOk) fails++;
    println("[svg] test_embroidery size setting after load: " + P.fmt(P.get("svg.size")));
  }
  svgDoc = null;
  if (!loadSvg(sketchPath("examples/svg_features.svg"))) return fails + 1;
  boolean freshOk = P.i("svg.size") == 0;
  println("[svg] a new file starts at real size " + (freshOk ? "OK" : "FAIL (fit stuck from the previous file)"));
  if (!freshOk) fails++;
  // Real size: the stitches cover the drawing's own extent (mm units in this file),
  // centred on the hoop; pull compensation may add a fraction of a millimetre.
  Rectangle2D src = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) { if (src == null) src = (Rectangle2D) it.bounds.clone(); else src.add(it.bounds); }
  float sw = report.maxX - report.minX, sh = report.maxY - report.minY;
  boolean sizeOk = abs(sw - (float) src.getWidth()) < 1.5f && abs(sh - (float) src.getHeight()) < 1.5f && abs(report.minX + report.maxX) < 1.5f && abs(report.minY + report.maxY) < 1.5f;
  println("[svg] real size: drawing " + nf((float) src.getWidth(), 1, 1) + " x " + nf((float) src.getHeight(), 1, 1) + " mm, stitches " + nf(sw, 1, 1) + " x " + nf(sh, 1, 1)
    + " mm at x " + nf(report.minX, 1, 1) + ".." + nf(report.maxX, 1, 1) + ", y " + nf(report.minY, 1, 1) + ".." + nf(report.maxY, 1, 1) + (sizeOk ? "  OK" : "  FAIL"));
  if (!sizeOk) fails++;
  // Gradient geometry: horizontal, diagonal (bounding box), rotated by gradientTransform, radial.
  float[][] probes = {
    {11, 82, 0}, {30, 82, 0.5f}, {49, 82, 1},          // lg: left to right
    {56, 59, 0}, {69, 82, 0.5f}, {82, 105, 1},         // lgDiag: corner to corner
    {99, 59, 0}, {99, 82, 0.5f}, {99, 105, 1},         // lgRot: top to bottom
    {140, 82, -0.25f}, {161.5f, 82, 0.97f}             // radial: (r/22 - 0.2) / 0.8
  };
  boolean geoOk = true;
  String geo = "";
  for (float[] q : probes) {
    float v = fieldAt(q[0], q[1]);
    geo += " " + nf(v, 1, 2);
    if (abs(v - q[2]) > 0.04f) geoOk = false;
  }
  println("[svg] gradient geometry:" + geo + (geoOk ? "  OK" : "  FAIL"));
  if (!geoOk) fails++;
  // Gradients: the 3-stop red-white-blue keeps red and blue, the radial keeps yellow and teal.
  IntList want = new IntList(0xffff0909, 0xff1220ff, 0xffffcc00, 0xff236e78, 0xff483d8b);
  boolean gradOk = !svgDoc.colours.hasValue(0xffffffff);
  for (int c : want) gradOk &= svgDoc.colours.hasValue(c);
  println("[svg] colours incl. gradient ends and the name darkslateblue " + (gradOk ? "OK" : "FAIL") + ": " + svgDoc.colours.size() + " colours, " + svgDoc.unknownColours + " unknown");
  if (!gradOk || svgDoc.unknownColours > 0) fails++;
  // Unsupported text is reported, not sewn.
  println("[svg] unsupported elements counted: " + svgDoc.unsupported + (svgDoc.unsupported == 1 ? "  OK" : "  FAIL"));
  if (svgDoc.unsupported != 1) fails++;
  // Thread mapping: two SVG colours on one thread -> one thread fewer.
  int blocks = plan.spools.size();
  svgDoc.threadOf.put(0xffe9e2d0, 0xff236e78);
  rebuild();
  int threadsUsed = plan.threads.size();
  println("[svg] mapping #E9E2D0 onto #236E78: threads " + threadsUsed + ", colour blocks " + blocks + " -> " + plan.spools.size());
  if (threadsUsed != svgDoc.colours.size() - 1) { fails++; println("[svg] FAIL thread mapping"); }
  svgDoc.threadOf.clear();
  // Per-layer settings: cross stitch on "Fills" only changes that layer.
  SvgLayer fl = svgDoc.layers.get(0);
  rebuild();
  int before = plan.cmds.size();
  float[] rest = layerFootprint(1);
  fl.over.put("fill.mode", 2f);
  rebuild();
  float[] rest2 = layerFootprint(1);
  boolean layerOk = plan.cmds.size() != before && plan.problems.isEmpty() && abs(rest[0] - rest2[0]) < 1e-3f && abs(rest[1] - rest2[1]) < 1e-3f;
  println("[svg] layer override fill.mode=cross on 'Fills': commands " + before + " -> " + plan.cmds.size() + ", other layers unchanged " + (layerOk ? "OK" : "FAIL"));
  if (!layerOk) fails++;
  fl.over.clear();
  // Hiding a layer must not move the others.
  rebuild();
  float[] f1 = layerFootprint(1);
  fl.on = false; rebuild();
  float[] f2 = layerFootprint(1);
  fl.on = true; rebuild();
  boolean hideOk = abs(f1[0] - f2[0]) < 1e-3f && abs(f1[1] - f2[1]) < 1e-3f;
  println("[svg] hiding layer 'Fills' leaves 'Gradients' in place " + (hideOk ? "OK" : "FAIL"));
  if (!hideOk) fails++;
  // Session save / load keeps layers, overrides and threads.
  fl.over.put("fill.mode", 2f);
  svgDoc.threadOf.put(0xffcc633e, 0xffc04020);
  svgDoc.layers.get(2).on = false;
  svgDoc.grads.get("lg").stops = 1; svgDoc.grads.get("lg").swap = true; svgDoc.grads.get("lg").over.put("blend.mode", 4f);
  JSONObject js = sessionJSON();
  svgDoc = null;
  P.set("gen.type", 0);
  applySession(js);
  boolean sessOk = svgDoc != null && svgDoc.layers.get(0).over.containsKey("fill.mode") && !svgDoc.layers.get(2).on
    && svgDoc.threadOf.containsKey(0xffcc633e) && P.i("gen.type") == SVG_GEN
    && svgDoc.grads.get("lg").stops == 1 && svgDoc.grads.get("lg").swap && svgDoc.grads.get("lg").over.containsKey("blend.mode");
  for (GradInfo g : svgDoc.grads.values()) g.reset();
  println("[svg] session save/load " + (sessOk ? "OK" : "FAIL"));
  if (!sessOk) fails++;
  svgDoc.layers.get(2).on = true;
  svgDoc.threadOf.clear();
  for (SvgLayer l : svgDoc.layers) l.over.clear();
  rebuild();

  // The panel, clicked as a user would.
  fails += clickTests();
  fails += gradientTests();

  // Each gradient technique on the Gradients layer.
  SvgLayer gl = svgDoc.layers.get(1);
  for (int m = 0; m < 5; m++) {
    gl.over.put("blend.mode", (float) m);
    String err = checkCurrent(sketchPath("exports/_svg.jef"));
    println("[svg] Gradients layer, blend technique " + m + ": " + report.jumps + " jumps, " + plan.spools.size() + " colour blocks" + (err == null ? "" : "  FAIL " + err));
    if (err != null) fails++;
  }
  gl.over.clear();
  // Every layer-capable setting at its extremes, on each layer in turn.
  int cases = 0;
  for (SvgLayer l : svgDoc.layers) for (String g : LAYER_GROUPS) for (Param p : P.inGroup(g)) for (float v : new float[] {p.lo, p.hi}) {
    l.over.clear();
    l.over.put(p.id, v);
    cases++;
    String err = checkCurrent(sketchPath("exports/_svg.jef"));
    if (err != null && (p.id.startsWith("xf.") || p.id.startsWith("rep.")) && err.startsWith("Design leaves")) err = null;   // moved or enlarged past the hoop on purpose
    if (err != null) { fails++; println("[svg] FAIL layer " + l.name + " " + p.id + "=" + v + ": " + err); }
    l.over.clear();
  }
  // Units per inch and size settings.
  for (String id : new String[] {"svg.dpi", "svg.size", "svg.scale"}) {
    Param p = P.get(id);
    float keep = p.v;
    for (float v : new float[] {p.lo, p.hi}) {
      p.v = v; cases++;
      String err = checkCurrent(sketchPath("exports/_svg.jef"));
      if (err != null && !err.startsWith("Design leaves")) { fails++; println("[svg] FAIL " + id + "=" + v + ": " + err); }
    }
    p.v = keep;
  }
  new File(sketchPath("exports/_svg.jef")).delete();
  println("[svg] " + cases + " per-layer and SVG setting extremes checked");
  svgDoc = null;
  P.set("gen.type", 0); P.set("svg.size", 0);
  rebuild();
  return fails;
}

// Bounding-box centre of the stitches sewn in design layers that belong to SVG layer li.
float[] layerFootprint(int li) {
  float sx = 0, sy = 0;
  int n = 0;
  for (EmbObject o : design.objects) if (o.layer / 1000 == li && !o.off) for (StitchBlock b : o.stitch()) for (PVector v : b.pts) { sx += v.x; sy += v.y; n++; }
  return new float[] {n == 0 ? 0 : sx / n, n == 0 ? 0 : sy / n};
}

// Value of the gradient field (0 = thread A, 1 = thread B) at a point given in SVG units.
float fieldAt(float sx, float sy) {
  FillObject f = fillAt(sx, sy);
  if (f == null) return Float.NaN;
  PVector q = toMm(sx, sy);
  return f.field.at(q.x, q.y);
}
PVector toMm(float sx, float sy) {
  double[] q = {sx, sy};
  svgFin.transform(q, 0, q, 0, 1);
  return new PVector((float) q[0], (float) q[1]);
}
// The blend fill covering a point given in SVG units.
FillObject fillAt(float sx, float sy) {
  PVector q = toMm(sx, sy);
  for (EmbObject o : design.objects) if (o instanceof FillObject) {
    FillObject f = (FillObject) o;
    if (f.field != null && insideRings(f.rings, q.x, q.y)) return f;
  }
  return null;
}

// GRADIENTS tab: stops, bands, order, own settings, direction, density layers.
int gradientTests() {
  int fails = 0;
  String log = "";
  GradInfo lg = svgDoc.grads.get("lg");   // the 10..50 x 58..106 rectangle, red - white - blue, left to right
  // bands: red->white on the left half, white->blue on the right
  lg.stops = 1; rebuild();
  boolean ok = svgDoc.colours.hasValue(0xffffffff) && abs(fieldAt(20, 82) - 0.5f) < 0.04f && abs(fieldAt(40, 82) - 0.5f) < 0.04f
    && fillAt(20, 82) != fillAt(40, 82) && checkCurrent(sketchPath("exports/_svg.jef")) == null;
  log += ok ? " bands" : " BANDS(" + fieldAt(20, 82) + "," + fieldAt(40, 82) + ")";
  if (!ok) fails++;
  // two chosen stops: red (1) to white (2) over the left half
  lg.stops = 2; lg.stopA = 0; lg.stopB = 1; rebuild();
  ok = abs(fieldAt(20, 82) - 0.5f) < 0.04f && fieldAt(35, 82) > 0.99f && svgDoc.colours.hasValue(0xffffffff);
  log += ok ? " chosen-stops" : " CHOSEN-STOPS";
  if (!ok) fails++;
  // end colour first
  lg.reset(); lg.swap = true; rebuild();
  ok = abs(fieldAt(11, 82) - 0.975f) < 0.04f && plan.threads.get(fillAt(11, 82).thread).rgb == 0xff1220ff;
  log += ok ? " swap" : " SWAP";
  if (!ok) fails++;
  lg.reset();
  // own settings: only this gradient changes technique
  lg.over.put("blend.mode", 4f); rebuild();
  ok = fillAt(30, 82).st.blendMode == 4 && fillAt(69, 82).st.blendMode == 0 && checkCurrent(sketchPath("exports/_svg.jef")) == null;
  log += ok ? " own-settings" : " OWN-SETTINGS";
  if (!ok) fails++;
  // stitch direction (this gradient runs left to right)
  float[][] dirs = {{1, 0, 0}, {2, 0, HALF_PI}, {3, 30, radians(30)}, {1, 20, radians(20)}};
  ok = true;
  for (float[] dcase : dirs) {
    lg.over.put("blend.dir", dcase[0]); lg.over.put("blend.rowangle", dcase[1]); rebuild();
    if (abs(fillAt(30, 82).st.angle - dcase[2]) > 0.01f) ok = false;
  }
  lg.over.put("blend.dir", 0f); lg.over.put("blend.rowangle", 0f);
  lg.over.put("blend.mode", 1f); rebuild();
  ok &= abs(fillAt(30, 82).st.angle - HALF_PI) < 0.01f;                      // auto: line mix runs across
  lg.over.put("blend.mode", 4f); rebuild();
  ok &= abs(fillAt(30, 82).st.angle) < 0.01f;                                // auto: density layers run along
  log += ok ? " direction" : " DIRECTION";
  if (!ok) fails++;
  // density layers fade: red mostly on the left, blue mostly on the right, both directions
  for (int dir = 1; dir <= 2; dir++) {
    lg.over.put("blend.dir", (float) dir); rebuild();
    float mid = toMm(30, 82).x, top = toMm(30, 58).y, bottom = toMm(30, 106).y;
    int[] n = new int[4];   // red left, red right, blue left, blue right
    for (Cmd c : plan.cmds) if (c.type == C_STITCH && c.kind == K_TOP && c.y > top && c.y < bottom && c.x < toMm(50, 82).x + 1) {
      int rgb = plan.threads.get(c.thread).rgb;
      if (rgb == 0xffff0909) n[c.x < mid ? 0 : 1]++;
      if (rgb == 0xff1220ff) n[c.x < mid ? 2 : 3]++;
    }
    boolean fade = n[0] > 2 * n[1] && n[3] > 2 * n[2];
    log += fade ? " fade-" + (dir == 1 ? "parallel" : "perpendicular") : " FADE-" + dir + "(" + n[0] + "/" + n[1] + "," + n[2] + "/" + n[3] + ")";
    if (!fade) fails++;
  }
  // thread A held at 100 %, B fading in on top: A covers both halves
  lg.over.put("blend.dir", 1f); lg.over.put("blend.aend", 100f); rebuild();
  int redRight = 0;
  for (Cmd c : plan.cmds) if (c.type == C_STITCH && c.kind == K_TOP && plan.threads.get(c.thread).rgb == 0xffff0909 && c.x > toMm(35, 82).x && c.x < toMm(50, 82).x) redRight++;
  ok = redRight > 200 && checkCurrent(sketchPath("exports/_svg.jef")) == null;
  log += ok ? " a-held" : " A-HELD(" + redRight + ")";
  if (!ok) fails++;
  lg.reset();
  // per-layer stitch angle: fills of that layer only; gradients when switched on,
  // except one with a direction of its own
  SvgLayer fills = svgDoc.layers.get(0), grads = svgDoc.layers.get(1);
  fills.over.put("fill.angle", 60f); rebuild();
  FillObject rectFill = null, donut = null;
  PVector rp = toMm(35, 27), dp = toMm(104, 27);
  for (EmbObject o : design.objects) if (o instanceof FillObject) {
    FillObject f = (FillObject) o;
    if (insideRings(f.rings, rp.x, rp.y)) rectFill = f;
    if (insideRings(f.rings, dp.x, dp.y)) donut = f;
  }
  ok = rectFill != null && abs(rectFill.st.angle - radians(60)) < 0.01f && abs(fillAt(30, 82).st.angle) < 0.01f;
  grads.over.put("fill.angle", 45f); grads.over.put("svg.gradangle", 1f); rebuild();
  ok &= abs(fillAt(30, 82).st.angle - radians(45)) < 0.01f && abs(fillAt(69, 82).st.angle - radians(45)) < 0.01f;
  svgDoc.grads.get("lgDiag").over.put("blend.dir", 2f); rebuild();
  ok &= abs(fillAt(69, 82).st.angle - radians(45)) > 0.1f && abs(fillAt(30, 82).st.angle - radians(45)) < 0.01f;
  ok &= checkCurrent(sketchPath("exports/_svg.jef")) == null;
  log += ok ? " layer-angle" : " LAYER-ANGLE";
  if (!ok) fails++;
  fills.over.clear(); grads.over.clear(); svgDoc.grads.get("lgDiag").reset();
  // the slider in the LAYER tab, clicked for layer 0
  gui.layerSel = 0;
  gui.group = P.groups.indexOf("LAYER");
  float globalAngle = P.get("fill.angle").v;
  ok = gui.click("param:fill.angle") && fills.over.containsKey("fill.angle") && P.get("fill.angle").v == globalAngle
    && gui.click("param:svg.gradangle") && fills.over.get("svg.gradangle") == 1;
  log += ok ? " angle-slider" : " ANGLE-SLIDER";
  if (!ok) fails++;
  fills.over.clear(); gui.layerSel = -1;
  // per-layer density: 200 % halves the row spacing of that layer's fills and satins only
  float base = P.f("fill.spacing");
  fills.over.put("svg.density", 200f); rebuild();
  FillObject rf = null;
  PVector rq = toMm(35, 27);
  for (EmbObject o : design.objects) if (o instanceof FillObject && insideRings(((FillObject) o).rings, rq.x, rq.y)) rf = (FillObject) o;
  SatinObject wave = null;
  for (EmbObject o : design.objects) if (o instanceof SatinObject && o.layer / 1000 == 2) wave = (SatinObject) o;
  ok = rf != null && abs(rf.st.spacing - base / 2) < 1e-4f && abs(fillAt(30, 82).st.spacing - base) < 1e-4f
    && wave != null && abs(wave.st.spacing - P.f("satin.spacing")) < 1e-4f;
  svgDoc.layers.get(2).over.put("svg.density", 50f); rebuild();
  wave = null;
  for (EmbObject o : design.objects) if (o instanceof SatinObject && o.layer / 1000 == 2) wave = (SatinObject) o;
  ok &= wave != null && abs(wave.st.spacing - P.f("satin.spacing") * 2) < 1e-4f && checkCurrent(sketchPath("exports/_svg.jef")) == null;
  fills.over.clear(); svgDoc.layers.get(2).over.clear();
  gui.layerSel = 0;
  ok &= gui.click("param:svg.density") && fills.over.containsKey("svg.density") && P.get("svg.density").v == 100;
  log += ok ? " layer-density" : " LAYER-DENSITY";
  if (!ok) fails++;
  fills.over.clear(); gui.layerSel = -1;
  // several shapes selected: the tab stays put and edits all their gradients
  gui.group = P.groups.indexOf("GRADIENTS");
  selectAllShapes();
  boolean stays = P.groups.get(gui.group).equals("GRADIENTS");
  int nGrad = gui.gradTargets().size();
  boolean multi = stays && nGrad == svgDoc.gradientList().size() && gui.click("gparam:blend.mode");
  for (GradInfo g : svgDoc.gradientList()) multi &= g.over.containsKey("blend.mode");
  log += multi ? " many-gradients(" + nGrad + ")" : " MANY-GRADIENTS(" + stays + "," + nGrad + ")";
  if (!multi) fails++;
  for (GradInfo g : svgDoc.grads.values()) g.reset();
  gui.sel.clear(); gui.layerSel = -1;
  // the tab, clicked
  gui.group = P.groups.indexOf("GRADIENTS");
  GradInfo dg = svgDoc.grads.get("lgDiag");
  ok = gui.click("grad:lgDiag") && svgDoc.gradientList().get(gui.gradSel) == dg
    && gui.click("gstops") && dg.stops == 1
    && gui.click("gparam:blend.mode") && dg.over.containsKey("blend.mode") && dg.over.get("blend.mode") == 1
    && gui.click("gparam:blend.dir") && dg.over.get("blend.dir") == 1
    && gui.click("gswap") && dg.swap
    && gui.click("gcol:FF0909") && gui.paletteFor == 0xffff0909 && gui.click("swatch:33") && svgDoc.threadOf.get(0xffff0909) == (0xff000000 | JANOME[33])
    && gui.highlighted() != null && gui.highlighted().size() == dg.items.size() && gui.highlighted().containsAll(dg.items)
    && gui.click("greset") && dg.over.isEmpty() && dg.stops == 0 && !dg.swap;
  log += ok ? " clicks" : " CLICKS";
  if (!ok) fails++;
  // chosen-stop buttons
  ok = gui.click("grad:lg") && gui.click("gstops") && gui.click("gstops") && lg.stops == 2 && gui.click("gto-") && lg.b() == 1 && gui.click("gfrom+") && lg.a() == 1
    && gui.click("gtolist") && lg.b() == 2;          // the list, next stop after 2nd
  log += ok ? " stop-buttons" : " STOP-BUTTONS";
  if (!ok) fails++;
  for (GradInfo g : svgDoc.grads.values()) g.reset();
  svgDoc.threadOf.clear();
  gui.group = 0;
  rebuild();
  println("[gradients]" + log + (fails == 0 ? "  OK" : "  FAIL"));
  return fails;
}

// Simulated clicks on the panel (SVG must be loaded).
int clickTests() {
  int fails = 0;
  String log = "";
  int svgTab = P.groups.indexOf("SVG");
  gui.group = svgTab;
  boolean ok = gui.click("layer:1") && gui.layerSel == 1;
  log += ok ? " select-layer" : " SELECT-LAYER";
  if (!ok) fails++;
  float globalMode = P.get("fill.mode").v;
  ok = gui.click("tab:FILL") && gui.click("tile:" + round(globalMode + 1)) && svgDoc.layers.get(1).over.containsKey("fill.mode")
    && svgDoc.layers.get(1).over.get("fill.mode") == globalMode + 1 && P.get("fill.mode").v == globalMode;
  log += ok ? " layer-choice" : " LAYER-CHOICE";
  if (!ok) fails++;
  ok = gui.click("param:fill.spacing") && svgDoc.layers.get(1).over.containsKey("fill.spacing");
  log += ok ? " layer-slider" : " LAYER-SLIDER";
  if (!ok) fails++;
  ok = gui.click("reset") && svgDoc.layers.get(1).over.isEmpty();
  log += ok ? " reset-layer" : " RESET-LAYER";
  if (!ok) fails++;
  gui.group = svgTab;
  ok = gui.click("colour:236E78") && gui.paletteFor == 0xff236e78 && gui.click("swatch:10")
    && svgDoc.threadOf.containsKey(0xff236e78) && svgDoc.threadOf.get(0xff236e78) == (0xff000000 | JANOME[10]) && gui.paletteFor == NO_PAINT;
  boolean inPlan = false;
  for (EmbThread t : plan.threads) if (t.rgb == (0xff000000 | JANOME[10])) inPlan = true;
  ok &= inPlan;
  log += ok ? " thread-picker" : " THREAD-PICKER";
  if (!ok) fails++;
  ok = gui.click("check:2") && !svgDoc.layers.get(2).on && gui.click("check:2") && svgDoc.layers.get(2).on;
  log += ok ? " layer-checkbox" : " LAYER-CHECKBOX";
  if (!ok) fails++;
  ok = gui.click("layer:all") && gui.layerSel == -1;
  log += ok ? " all-layers" : " ALL-LAYERS";
  if (!ok) fails++;
  float before = P.get("fill.spacing").v;
  ok = gui.click("tab:FILL") && gui.click("param:fill.spacing") && P.get("fill.spacing").v != before;
  log += ok ? " shared-slider" : " SHARED-SLIDER";
  if (!ok) fails++;
  P.set("fill.spacing", before);
  svgDoc.threadOf.clear();
  for (SvgLayer l : svgDoc.layers) l.over.clear();
  gui.group = 0;
  rebuild();
  println("[svg] panel clicks:" + log + (fails == 0 ? "  OK" : "  FAIL"));
  return fails;
}

// ---- Hatches, satin styles, puff, generators, selection, projects, undo -------
int newFeatureTests() {
  int fails = 0;
  String tmp = sketchPath("exports/_new.jef");
  // every fill type on the Sampler's fills, every satin style, puff
  P.set("gen.type", 0);
  for (int m = 3; m <= 12; m++) {
    P.set("fill.mode", m);
    String e = checkCurrent(tmp);
    println("[hatch] fill type " + P.fmt(P.get("fill.mode")) + ": " + nfc(report.stitches) + " stitches, " + report.jumps + " jumps" + (e == null ? "" : "  FAIL " + e));
    if (e != null) fails++;
  }
  P.set("fill.mode", 3); P.set("fill.echo", 2);
  String e0 = checkCurrent(tmp);
  if (e0 != null) { fails++; println("[hatch] FAIL echo outlines: " + e0); }
  P.set("fill.mode", 0); P.set("fill.echo", 0);
  for (int st = 0; st <= 4; st++) {
    P.set("satin.style", st);
    String e = checkCurrent(tmp);
    println("[satin] style " + P.fmt(P.get("satin.style")) + ": " + nfc(report.stitches) + " stitches" + (e == null ? "" : "  FAIL " + e));
    if (e != null) fails++;
  }
  P.set("satin.style", 0);
  P.set("satin.puff", 1);
  String ep = checkCurrent(tmp);
  boolean foamLast = plan.spools.size() > 0 && plan.threads.get(plan.spools.get(plan.spools.size() - 1)).name.endsWith("(lay foam)");
  println("[puff] " + (ep == null && foamLast ? "OK" : "FAIL") + ": colour blocks " + plan.spools.size() + ", last block " + plan.threads.get(plan.spools.get(plan.spools.size() - 1)).name);
  if (ep != null || !foamLast) fails++;
  P.set("satin.puff", 0);
  // a gradient sewn as a shaded hatch: both threads present
  P.set("gen.type", 2); P.set("fill.mode", 3);
  String eh = checkCurrent(tmp);
  boolean twoInks = plan.spools.size() >= 2;
  println("[hatch] shaded gradient hatch " + (eh == null && twoInks ? "OK" : "FAIL") + ": " + plan.spools.size() + " colour blocks, " + nfc(report.stitches) + " stitches");
  if (eh != null || !twoInks) fails++;
  P.set("fill.mode", 0);
  // generators, image with a real picture file
  for (int g = 6; g <= 10; g++) {
    P.set("gen.type", g);
    String e = checkCurrent(tmp);
    println("[generator] " + generators[g].name() + ": " + nfc(report.stitches) + " stitches, " + plan.spools.size() + " colour blocks, " + report.jumps + " jumps, " + status + (e == null ? "" : "  FAIL " + e));
    if (e != null) fails++;
  }
  String pic = sketchPath("exports/selftest_rings.png");
  if (new File(pic).isFile()) {
    loadImageSource(pic);
    for (int m = 0; m < 4; m++) {
      P.set("img.mode", m);
      String e = checkCurrent(tmp);
      println("[image] " + P.fmt(P.get("img.mode")) + " from a real picture: " + nfc(report.stitches) + " stitches, " + plan.spools.size() + " colour blocks" + (e == null ? "" : "  FAIL " + e));
      if (e != null) fails++;
    }
    P.set("img.mode", 0);
    imagePath = null; sourceImage = null;
  }
  // stroke joining on plotter line art
  String cmyk = sketchPath("../PLOTS/CMYK1.svg");
  if (new File(cmyk).isFile()) {
    svgDoc = null; loadSvg(cmyk);
    int before = report.jumps;
    for (SvgLayer l : svgDoc.layers) l.over.put("svg.join", 1.5f);
    String e = checkCurrent(tmp);
    println("[join] CMYK1 jumps " + before + " -> " + report.jumps + " with strokes joined within 1.5 mm" + (e == null && report.jumps < before ? "  OK" : "  FAIL " + e));
    if (e != null || report.jumps >= before) fails++;
    for (SvgLayer l : svgDoc.layers) l.over.clear();
  }
  // multi-selection: select all, change a setting through the panel, every shape gets it
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  preview.fit();
  selectShapesIn(0, 0, CANVAS, CANVAS, false);
  int n = gui.sel.size();
  gui.group = P.groups.indexOf("FILL");
  boolean ok = n == svgDoc.itemCount() && gui.click("tile:1");
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) ok &= it.over.containsKey("fill.mode");
  ok &= P.get("fill.mode").v == 0 && checkCurrent(tmp) == null;
  // click one shape: only that one is selected; Cmd-click adds another
  gui.sel.clear();
  PVector rc = toMm(35, 27);
  selectShapeAt(preview.ox + rc.x * preview.scale, preview.oy + rc.y * preview.scale, false);
  PVector dc = toMm(104, 27);
  selectShapeAt(preview.ox + dc.x * preview.scale, preview.oy + dc.y * preview.scale, true);
  ok &= gui.sel.size() == 2;
  selectAllShapes();
  ok &= gui.sel.size() == svgDoc.itemCount();
  println("[select] area " + n + " shapes, click + Cmd-click, select all " + (ok ? "OK" : "FAIL"));
  if (!ok) fails++;
  // project: save, change everything, open again
  gui.sel.clear();
  svgDoc.layers.get(0).items.get(1).over.put("fill.angle", 70f);
  P.set("fill.spacing", 0.55f);
  String proj = sketchPath("exports/_test.stitchlab");
  writeProject(proj);
  newProject();
  boolean cleared = svgDoc == null && P.get("fill.spacing").v != 0.55f;
  openProject(proj);
  boolean back = svgDoc != null && P.get("fill.spacing").v == 0.55f && svgDoc.layers.get(0).items.get(1).over.containsKey("fill.angle")
    && svgDoc.layers.get(0).items.get(1).over.containsKey("fill.mode") && P.i("gen.type") == SVG_GEN;
  println("[project] save / new / open " + (cleared && back ? "OK" : "FAIL"));
  if (!(cleared && back)) fails++;
  // undo / redo
  selftesting = false;
  history.clear(); historyPos = -1; pushState();
  P.set("fill.spacing", 0.9f); rebuild();
  svgDoc.layers.get(1).over.put("blend.mode", 4f); rebuild();
  undo();
  boolean u1 = !svgDoc.layers.get(1).over.containsKey("blend.mode") && P.get("fill.spacing").v == 0.9f;
  undo();
  boolean u2 = P.get("fill.spacing").v == 0.55f;
  redo(); redo();
  boolean r2 = svgDoc.layers.get(1).over.containsKey("blend.mode") && P.get("fill.spacing").v == 0.9f;
  selftesting = true;
  println("[undo] undo, undo, redo, redo " + (u1 && u2 && r2 ? "OK" : "FAIL (" + u1 + "," + u2 + "," + r2 + ")"));
  if (!(u1 && u2 && r2)) fails++;
  new File(proj).delete(); new File(tmp).delete();
  // scattered strokes and knock-out on the plotter-style gradient study
  svgDoc = null; loadSvg(sketchPath("examples/scatter_gradient.svg"));
  P.set("fill.mode", 12);
  String es = checkCurrent(tmp);
  // knock-out: the square's fill must not cover the circle
  FillObject sq = null;
  for (EmbObject o : design.objects) if (o instanceof FillObject && areaOf(((FillObject) o).rings) > 8000) sq = (FillObject) o;
  float expected = 120 * 120 - PI * 36 * 36;
  boolean ko = sq != null && abs(areaOf(sq.rings) - expected) < expected * 0.02f;
  // separate strokes: long in light, short in dark (square: light at the top)
  float topLen = 0, botLen = 0; int topN = 0, botN = 0;
  float px = 0, py = 0; boolean down = false;
  for (Cmd c : plan.cmds) {
    if (c.type == C_JUMP) down = false;
    if (c.type == C_STITCH && c.kind == K_TOP) {
      if (down) { float L = dist(px, py, c.x, c.y), my = (py + c.y) / 2, mx = (px + c.x) / 2;
        if (abs(mx) > 45 && my < -40) { topLen += L; topN++; } if (abs(mx) > 45 && my > 40) { botLen += L; botN++; } }
      down = true;
    } else if (c.type == C_STITCH) down = true;
    if (c.type == C_STITCH || c.type == C_JUMP) { px = c.x; py = c.y; }
  }
  boolean lenOk = topN > 50 && botN > 5 && topLen / topN > 2 * botLen / botN && topN > 2 * botN;
  P.set("fill.mode", 11);
  String ec = checkCurrent(tmp);
  println("[scatter] separate: " + topN + " strokes top (mean " + nf(topLen / max(1, topN), 1, 1) + " mm), " + botN + " bottom (mean " + nf(botLen / max(1, botN), 1, 1) + " mm); knock-out " + (ko ? "OK" : "FAIL")
    + "; continuous " + (ec == null ? "OK" : ec) + (es == null && lenOk && ko && ec == null ? "  OK" : "  FAIL " + es));
  if (!(es == null && lenOk && ko && ec == null)) fails++;
  P.set("fill.mode", 0);
  fails += fabricTests(tmp);
  fails += handleTests(tmp);
  fails += usabilityTests(tmp);
  fails += researchTests(tmp);
  fails += research2Tests(tmp);
  fails += research3Tests(tmp);
  fails += quickTests(tmp);
  fails += sameDrawingTests(tmp);
  fails += viewTests(tmp);
  fails += prepTests(tmp);
  fails += tapestryTests(tmp);
  // a PNG with a transparent background: only its opaque disc is sewn
  PImage al = createImage(200, 200, ARGB);
  al.loadPixels();
  for (int j = 0; j < 200; j++) for (int i = 0; i < 200; i++) {
    boolean in = dist(i, j, 100, 100) < 70;
    al.pixels[j * 200 + i] = in ? color(255 * j / 200.0f, 255) : color(0, 0);
  }
  al.updatePixels();
  al.save(sketchPath("exports/_alpha.png"));
  P.set("gen.type", IMAGE_GEN); P.set("gen.scale", 100);
  loadImageSource(sketchPath("exports/_alpha.png"));
  boolean alphaOk = true;
  for (int m : new int[] {0, 1, 2, 4}) {
    P.set("img.mode", m);
    String e = checkCurrent(tmp);
    float w = report.maxX - report.minX, h = report.maxY - report.minY;
    // the disc is 70 mm across (100 mm picture, radius 70 of 200 px); its corners stay empty
    boolean inDisc = e == null && w < 76 && h < 76;
    if (!inDisc) { alphaOk = false; println("[png] FAIL mode " + m + ": " + nf(w, 1, 1) + " x " + nf(h, 1, 1) + " mm " + e); }
  }
  println("[png] transparent background not sewn " + (alphaOk ? "OK" : "FAIL"));
  if (!alphaOk) fails++;
  imagePath = null; sourceImage = null; P.set("img.mode", 0); P.set("gen.scale", 110);
  new File(sketchPath("exports/_alpha.png")).delete();
  // time estimate: slower machine, longer time; cuts and thread changes counted
  P.set("gen.type", 0); P.set("m.spm", 400); rebuild();
  float slow = report.seconds;
  P.set("m.spm", 800); rebuild();
  float fast = report.seconds;
  boolean timeOk = slow > fast && fast > report.stitches * 60 / 800.0f;
  println("[time] Sampler: " + minutes(slow) + " at 400 spm, " + minutes(fast) + " at 800 spm  (" + report.lines.get(report.lines.size() - 1) + ")" + (timeOk ? "  OK" : "  FAIL"));
  if (!timeOk) fails++;
  P.set("m.spm", 600);
  // thread weight: spacing follows thickness, per layer; stitches carry it; report names the needle
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  svgDoc.layers.get(0).over.put("thread.weight", 0f);       // Fills layer: 12 wt
  rebuild();
  float baseSp = P.f("fill.spacing");
  FillObject heavy = null, normal = fillAt(30, 82);
  PVector hq = toMm(35, 27);
  for (EmbObject o : design.objects) if (o instanceof FillObject && insideRings(((FillObject) o).rings, hq.x, hq.y)) heavy = (FillObject) o;
  boolean wOk = heavy != null && abs(heavy.st.spacing - baseSp * 0.55f / 0.38f) < 1e-3f && normal != null && abs(normal.st.spacing - baseSp) < 1e-3f;
  boolean carried = false, reported = false;
  for (Cmd c : plan.cmds) if (c.type == C_STITCH && abs(c.weight - 0.55f) < 1e-4f) carried = true;
  for (String l : report.lines) if (l.contains("12 wt thread: needle 90/14") && l.contains("40 wt thread: needle 75/11")) reported = true;
  String ew = checkCurrent(tmp);
  println("[weight] 12 wt on one layer: its spacing " + (heavy == null ? "?" : nf(heavy.st.spacing, 1, 3)) + " mm, others " + (normal == null ? "?" : nf(normal.st.spacing, 1, 3)) + " mm; stitches carry it " + carried + "; needles in report " + reported + (wOk && carried && reported && ew == null ? "  OK" : "  FAIL " + ew));
  if (!(wOk && carried && reported && ew == null)) fails++;
  svgDoc.layers.get(0).over.clear();
  // pattern makers: click an object, change it alone
  resetEverything(); rebuild(); preview.fit();
  int target = -1;
  for (int i = 0; i < design.objects.size(); i++) if (design.objects.get(i) instanceof SatinObject) { target = i; break; }
  boolean objOk = target >= 0;
  if (objOk) {
    Rectangle2D b = objShapes.get(target).getBounds2D();
    PVector c = new PVector((float) b.getCenterX(), (float) b.getCenterY());
    selectObjectAt(preview.ox + c.x * preview.scale, preview.oy + c.y * preview.scale, false);
    objOk = objSel.size() == 1 && objSel.get(0) == target;
    gui.group = P.groups.indexOf("VOLUME");
    gui.group = P.groups.indexOf("SATIN");
    objOk &= gui.click("param:satin.spacing");
    float mine = ((SatinObject) design.objects.get(target)).st.spacing, other = -1;
    for (int i = 0; i < design.objects.size(); i++) if (i != target && design.objects.get(i) instanceof SatinObject) { other = ((SatinObject) design.objects.get(i)).st.spacing; break; }
    objOk &= objOver.get(target).containsKey("satin.spacing") && abs(mine - objOver.get(target).get("satin.spacing")) < 1e-4f && abs(other - P.f("satin.spacing")) < 1e-4f && checkCurrent(tmp) == null;
    JSONObject js = sessionJSON();
    objOver.clear(); applySessionTo(js, null);
    objOk &= objOver.containsKey(target) && abs(((SatinObject) design.objects.get(target)).st.spacing - mine) < 1e-4f;
  }
  println("[objects] click a pattern maker's column and change it alone, saved in the project " + (objOk ? "OK" : "FAIL"));
  if (!objOk) fails++;
  objSel.clear(); objOver.clear();
  // the 200 x 360 frame: a tall composition fits, and both files read back
  P.set("m.hoop", 2); P.set("gen.type", COMP_GEN); P.set("gen.scale", 185); P.set("comp.ratio", 1.8f);
  String e36 = checkCurrent(tmp);
  String base36 = sketchPath("exports/selftest_re36b");
  exportDesign(base36);
  String d36 = verifyDst(base36 + ".dst", plan), j36 = verifyJef(base36 + ".jef", plan);
  boolean ok36 = e36 == null && d36 == null && j36 == null && report.maxY - report.minY > 250;
  println("[RE36b] tall composition " + nf(report.maxX - report.minX, 1, 1) + " x " + nf(report.maxY - report.minY, 1, 1) + " mm, JEF and DST " + (ok36 ? "OK" : "FAIL " + e36 + " " + d36 + " " + j36));
  if (!ok36) fails++;
  resetEverything(); rebuild();
  // every example project opens and gives a valid JEF
  File[] exs = new File(sketchPath("examples")).listFiles();
  int opened = 0;
  if (exs != null) for (File f : exs) if (f.getName().endsWith(".stitchlab")) {
    openProject(f.getAbsolutePath());
    String e = checkExample(tmp);
    if (e != null || report.stitches == 0) { fails++; println("[examples] FAIL " + f.getName() + ": " + e); }
    opened++;
  }
  println("[examples] " + opened + " example projects opened and exported" );
  new File(tmp).delete();
  svgDoc = null; for (Param p : P.map.values()) p.v = p.def; projectPath = null;
  rebuild();
  return fails;
}

// ---- Pictures for the README (--run makethumbs) ----------------------------------
// Every example in thread view, framed tightly on the design (not the whole hoop),
// saved as docs/img/<example>.jpg, 640 px square.
void makeThumbs() {
  selftesting = true;
  new File(sketchPath("docs/img")).mkdirs();
  File[] fs = new File(sketchPath("examples")).listFiles();
  java.util.Arrays.sort(fs);
  for (File f : fs) if (f.getName().endsWith(".stitchlab")) {
    openProject(f.getAbsolutePath());
    rebuild();
    P.set("view.mode", 0);
    float w = report.maxX - report.minX, h = report.maxY - report.minY;
    preview.scale = (CANVAS - 50) / max(1, max(w, h));
    preview.ox = CANVAS / 2 - (report.minX + report.maxX) / 2 * preview.scale;
    preview.oy = CANVAS / 2 - (report.minY + report.maxY) / 2 * preview.scale;
    preview.invalidate();
    preview.renderAll();
    PImage img = preview.pg.get();
    img.resize(640, 640);
    img.save(sketchPath("docs/img/" + f.getName().replace(".stitchlab", ".jpg")));
    println("[thumbs] " + f.getName());
  }
}

// ---- Example projects ----------------------------------------------------------
// --run makeexamples writes starting-point projects (and a preview of each) into
// examples/. They refer to the SVG and picture in that folder by relative path.
void makeExamples() {
  selftesting = true;
  String dir = sketchPath("examples/");
  // a test picture for the image examples
  ImageGen ig = (ImageGen) generators[IMAGE_GEN];
  ig.testImage().save(dir + "test_picture.png");
  String[][] ex = {
    {"01_hatch_sampler", "gen.type=5"},
    {"02_raised_satin_rings", "gen.type=3 pad.layers=3 pad.cords=2"},
    {"03_density_gradient_blob", "gen.type=2 blend.mode=4 blend.dir=1"},
    {"04_hatched_gradient_blob", "gen.type=2 fill.mode=3 hatch.spacing=1.1 hatch.wave=1"},
    {"05_woodblock_landscape", "gen.type=11 comp.recipe=0 gen.seed=7"},
    {"06_pattern_collage", "gen.type=11 comp.recipe=1 comp.palette=1 gen.seed=21 gen.count=9"},
    {"07_ink_and_gold_medallion", "gen.type=11 comp.recipe=2 comp.palette=3 gen.seed=4"},
    {"08_engraving_from_a_picture", "gen.type=10 img.mode=0", "image"},
    {"09_flow_lines_from_a_picture", "gen.type=10 img.mode=1", "image"},
    {"10_string_art", "gen.type=10 img.mode=3", "image"},
    {"11_tartan", "gen.type=6 tartan.sett=0"},
    {"12_rule_30_sampler", "gen.type=7 ca.rule=30"},
    {"13_plant_curve", "gen.type=8 curve.kind=5 curve.depth=5 curve.as=1"},
    {"14_lace_doily", "gen.type=9 lace.cells=50"},
    {"15_svg_feature_tour", "", "svg"},
    {"16_puff_satin_ribbons", "gen.type=1 satin.puff=1"},
    {"17_scatter_strokes_gradient", "fill.mode=12 view.fabric=1", "svg:scatter_gradient.svg"},
    // flowers.svg layers: 0 Leaves, 1 Stems, 2 Petals, 3 Centres; svg_features.svg: 0 Fills, 1 Gradients, 2 Lines.
    // "L2:key=value" sets a layer's own value.
    {"18_flowers_long_and_short", "L2:fill.mode=17 L0:fill.anglemode=1 L3:fill.mode=4 L1:svg.strokeas=1 L1:run.style=2 L1:run.decosize=1.4", "svg:flowers.svg"},
    {"19_flowers_fur_and_chain", "L2:fill.mode=16 L2:fur.len=5 L3:fill.mode=2 L3:cross.size=2 L0:fill.mode=17 L0:ls.tones=2 L1:svg.strokeas=1 L1:run.style=3 L1:run.decosize=1.6", "svg:flowers.svg"},
    {"20_flowers_outlines_only", "svg.fills=0 svg.outline=1 svg.outlinew=0.5 run.style=1 svg.knocklines=1", "svg:flowers.svg"},
    {"21_flowers_tapestry_one_cloth", "L2:fill.mode=17 L0:fill.anglemode=1 L3:fill.mode=4 L1:svg.strokeas=1 L1:run.style=2 tap.on=1 tap.size=0 tap.w=450 tap.h=450", "svg:flowers.svg"},
    {"22_flowers_tapestry_panels_turned", "L2:fill.mode=17 L0:fill.anglemode=1 tap.on=1 tap.size=0 tap.w=420 tap.h=420 tap.mode=1 tap.turn=2", "svg:flowers.svg"},
    {"23_hand_embroidery_line_styles", "linestyles", "svg"},
    {"24_fine_satin_lines", "L2:svg.strokeas=2 L2:svg.strokew=0.8", "svg"},
    {"25_simplified_to_save_time", "m.simplify=50", "svg"},
    {"26_motif_and_floral_fills", "L0:fill.mode=15 L1:fill.mode=14", "svg"},
    {"27_applique", "L0:app.on=1", "svg"},
    {"28_radial_fans", "gen.type=12 fill.mode=18 fan.sweep=290 hatch.spacing=2.2"},
    {"29_tile_study", "gen.type=12 fill.mode=19 tile.unit=2 tile.pitch=8 hatch.spacing=1.5 hatch.connect=1"},
    {"30_guided_lines", "gen.type=12 fill.mode=20 hatch.spacing=1.1 guide.1=-3 guide.3=3"},
    {"31_turning_satin", "gen.type=14 satin.spacing=0.45"},
    {"32_curved_letters", "gen.type=13 gen.scale=146 letter.bow=18 fill.texture=1"},
    {"33_tatami_card", "gen.type=12 fill.mode=0 fill.texture=3 fill.spacing=0.45"},
    {"34_calibration_sample", "gen.type=15"},
    {"35_pebbles_sashiko_scales_truchet", "hatch.passes=2 I0.0:fill.mode=21 I0.1:fill.mode=23 I0.2:fill.mode=24 I0.3:fill.mode=22 I0.4:fill.mode=21 I0.5:fill.mode=23 I0.6:fill.mode=22 I0.7:fill.mode=24 L1:fill.mode=23 I1.1:fill.mode=22 I1.2:fill.mode=24 I1.1:pat.size=4", "svg"},
    {"36_all_line_styles", "L0:svg.strokeas=1 run.decosize=2.5 I0.0:run.style=1 I0.1:run.style=2 I0.2:run.style=3 I0.3:run.style=4 I0.4:run.style=5 I0.5:run.style=6 I0.6:run.style=7 I0.7:run.style=8 I0.8:run.style=9 I0.9:run.style=10 I0.10:run.style=11 I0.11:run.style=12 I0.12:run.style=13 I0.13:run.style=14 I0.14:run.style=15 I0.15:run.style=16", "svg:lines.svg"}
  };
  boolean all = false;
  if (args != null) for (String a : args) if (a.equals("all")) all = true;
  for (String[] e : ex) {
    if (!all && new File(dir + e[0] + ".stitchlab").exists()) continue;      // only new ones (add "all" to write every one again)
    resetEverything();
    projectPath = null;
    if (e.length > 2 && e[2].equals("image")) loadImageSource(dir + "test_picture.png");
    if (e.length > 2 && e[2].startsWith("svg:")) loadSvg(dir + e[2].substring(4));
    if (e.length > 2 && e[2].equals("svg")) {
      loadSvg(dir + "svg_features.svg");
      // a few layer, shape and gradient choices to show what can be set
      svgDoc.layers.get(0).over.put("fill.mode", 4f);
      svgDoc.layers.get(0).items.get(1).over.put("fill.mode", 5f);
      svgDoc.grads.get("lg").stops = 1;
      svgDoc.grads.get("rg").over.put("blend.mode", 4f);
      svgDoc.layers.get(2).over.put("satin.style", 2f);
    }
    for (String kv : e[1].split(" ")) {
      if (kv.equals("linestyles") && svgDoc != null) {            // every line of the Lines layer in another hand-embroidery style
        SvgLayer ll = svgDoc.layers.get(2);
        ll.over.put("svg.strokeas", 1f);
        for (int i = 0; i < ll.items.size(); i++) ll.items.get(i).over.put("run.style", (float) (i % 5 + 1));
      } else if (kv.startsWith("I") && kv.indexOf(':') > 0 && kv.indexOf('=') > 0 && svgDoc != null) {     // "I0.3:key=value": a shape's own value
        String[] li = kv.substring(1, kv.indexOf(':')).split("\\.");
        String kv2 = kv.substring(kv.indexOf(':') + 1);
        SvgLayer layer = svgDoc.layers.get(int(li[0]));
        if (int(li[1]) < layer.items.size()) layer.items.get(int(li[1])).over.put(kv2.substring(0, kv2.indexOf('=')), float(kv2.substring(kv2.indexOf('=') + 1)));
      } else if (kv.startsWith("L") && kv.indexOf(':') > 0 && kv.indexOf('=') > 0 && svgDoc != null) {
        int li = int(kv.substring(1, kv.indexOf(':')));
        String kv2 = kv.substring(kv.indexOf(':') + 1);
        svgDoc.layers.get(li).over.put(kv2.substring(0, kv2.indexOf('=')), float(kv2.substring(kv2.indexOf('=') + 1)));
      } else if (kv.indexOf('=') > 0) P.set(kv.substring(0, kv.indexOf('=')), float(kv.substring(kv.indexOf('=') + 1)));
    }
    rebuild();
    preview.fit();
    JSONObject exNotes = new File(dir + "example_notes.json").isFile() ? loadJSONObject(dir + "example_notes.json") : null;
    if (exNotes != null && exNotes.hasKey(e[0])) notesByLang = exNotes.getJSONObject(e[0]);     // the example's explanation (ca / en)
    writeProject(dir + e[0] + ".stitchlab", true);
    P.set("view.mode", 0);          // the picture in thread view (the view is not part of the project)
    preview.invalidate();
    preview.renderAll();
    preview.pg.save(dir + e[0] + ".png");
    println("[examples] " + e[0] + ": " + nfc(report.stitches) + " stitches, " + plan.spools.size() + " colour blocks");
  }
}

// ---- Selecting the objects of a pattern maker ----------------------------------
// Every pattern maker's design can be clicked too: each column, fill or line is
// an object, numbered in the order the pattern maker makes them. Settings given
// to an object are read while that object is being made (Params.f), so they
// work with any pattern maker. The numbering follows the design: changing a
// pattern maker's count or seed can move them onto other objects.
IntList objSel = new IntList();
HashMap<Integer, HashMap<String, Float>> objOver = new HashMap<Integer, HashMap<String, Float>>();
ArrayList<java.awt.Shape> objShapes = new ArrayList<java.awt.Shape>();
// the design a pattern maker is making (per thread: the background build's own)
ThreadLocal<Design> buildingTL = new ThreadLocal<Design>();
Design building() { return buildingTL.get(); }
int lastGen = -1;

java.awt.Shape objectShape(EmbObject o) {
  if (o instanceof FillObject) {
    Path2D.Float p = new Path2D.Float(Path2D.WIND_EVEN_ODD);
    for (ArrayList<PVector> r : ((FillObject) o).rings) { p.moveTo(r.get(0).x, r.get(0).y); for (PVector v : r) p.lineTo(v.x, v.y); p.closePath(); }
    return p;
  }
  if (o instanceof SatinObject) {
    SatinObject s = (SatinObject) o;
    Path2D.Float p = new Path2D.Float();
    p.moveTo(s.L.get(0).x, s.L.get(0).y);
    for (PVector v : s.L) p.lineTo(v.x, v.y);
    for (int i = s.R.size() - 1; i >= 0; i--) p.lineTo(s.R.get(i).x, s.R.get(i).y);
    p.closePath();
    return p;
  }
  if (o instanceof RunObject) {
    Path2D.Float p = new Path2D.Float();
    ArrayList<PVector> path = ((RunObject) o).path;
    p.moveTo(path.get(0).x, path.get(0).y);
    for (PVector v : path) p.lineTo(v.x, v.y);
    return new BasicStroke(1.6f).createStrokedShape(p);
  }
  return null;
}

// The topmost object under a point of the preview, or -1.
int objectAt(float sx, float sy) {
  float x = (sx - preview.ox) / preview.scale, y = (sy - preview.oy) / preview.scale;
  for (int i = objShapes.size() - 1; i >= 0; i--) {
    java.awt.Shape s = objShapes.get(i);
    if (s != null && !objViewHidden.hasValue(i) && s.getBounds2D().contains(x, y) && s.contains(x, y)) return i;
  }
  return -1;
}

void selectObjectAt(float sx, float sy, boolean add) {
  int i = objectAt(sx, sy);
  if (!add) objSel.clear();
  if (i >= 0) { if (add && objSel.hasValue(i)) objSel.removeValue(i); else if (!objSel.hasValue(i)) objSel.append(i); }
  afterObjectSelection();
}

void selectObjectsIn(float x0, float y0, float x1, float y1, boolean add) {
  if (!add) objSel.clear();
  Rectangle2D r = new Rectangle2D.Float((min(x0, x1) - preview.ox) / preview.scale, (min(y0, y1) - preview.oy) / preview.scale, abs(x1 - x0) / preview.scale, abs(y1 - y0) / preview.scale);
  for (int i = 0; i < objShapes.size(); i++) if (objShapes.get(i) != null && objShapes.get(i).intersects(r) && !objSel.hasValue(i)) objSel.append(i);
  afterObjectSelection();
}

void afterObjectSelection() {
  if (objSel.size() == 0) { status = L("Nothing selected: the stitch tabs change the whole design"); return; }
  if (P.groups.get(gui.group).equals("DESIGN")) {
    EmbObject o = design.objects.get(objSel.get(0));
    gui.group = P.groups.indexOf(o instanceof SatinObject ? "SATIN" : o instanceof RunObject ? "RUN" : "FILL");
  }
  status = objSel.size() + L(objSel.size() == 1 ? " object selected: the stitch tabs now change it only (orange = own value)" : " objects selected: the stitch tabs now change them only (orange = own value)");
}

// Fabric (don't sew), see-through stops, per-shape threads, the right-click menu.
int fabricTests(String tmp) {
  int f = 0;
  // 1. white set to fabric: one black thread, thick at the bottom of the square, thin at its top
  svgDoc = null; loadSvg(sketchPath("examples/scatter_gradient.svg"));
  svgDoc.threadOf.put(0xffffffff, FABRIC);
  rebuild();
  String e1 = checkCurrent(tmp);
  int[] tb = topBottomStitches();
  boolean one = design.threads.size() == 1 && (design.threads.get(0).rgb & 0xffffff) == 0;
  boolean fade = tb[1] > 100 && tb[1] > 4 * tb[0];       // dense at the black end, nearly bare at the white end
  println("[fabric] white = fabric: " + design.threads.size() + " thread(s); square stitches top " + tb[0] + ", bottom " + tb[1] + (e1 == null && one && fade ? "  OK" : "  FAIL " + e1));
  if (!(e1 == null && one && fade)) f++;
  // 2. a see-through stop in the file reads as fabric by itself
  String svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"100mm\" height=\"100mm\" viewBox=\"0 0 100 100\"><defs>"
    + "<linearGradient id=\"g\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" style=\"stop-color:#203080;stop-opacity:0\"/><stop offset=\"1\" stop-color=\"#203080\"/></linearGradient>"
    + "</defs><rect x=\"10\" y=\"10\" width=\"80\" height=\"80\" fill=\"url(#g)\"/></svg>";
  saveStrings(sketchPath("exports/_clear.svg"), new String[] {svg});
  svgDoc = null; loadSvg(sketchPath("exports/_clear.svg"));
  String e2 = checkCurrent(tmp);
  boolean clearOk = svgDoc.colours.hasValue(FABRIC) && design.threads.size() == 1 && plan.cmds.size() > 200;
  println("[fabric] stop-opacity 0 read as fabric: colours " + svgDoc.colours.size() + ", threads " + design.threads.size() + (e2 == null && clearOk ? "  OK" : "  FAIL " + e2));
  if (!(e2 == null && clearOk)) f++;
  new File(sketchPath("exports/_clear.svg")).delete();
  // 3. one shape's own thread; the other shape keeps the colour's thread; saved in the project
  svgDoc = null; loadSvg(sketchPath("examples/scatter_gradient.svg"));
  SvgItem circle = null, square = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it.bounds.getWidth() < 100) circle = it; else square = it;
  final int red = 0xff000000 | JANOME[10];
  circle.threadOf.put(0xff000000, red);
  rebuild();
  boolean redUsed = false, blackUsed = false;
  for (EmbThread t : design.threads) { if (t.rgb == red) redUsed = true; if ((t.rgb & 0xffffff) == 0) blackUsed = true; }
  JSONObject j = sessionJSON();
  circle.threadOf.clear();
  applySessionTo(JSONObject.parse(j.toString()), svgDoc);
  boolean saved = circle.threadOf.containsKey(0xff000000) && circle.threadOf.get(0xff000000) == red && square.threadOf.isEmpty();
  svgDoc.threadOf.put(0xffffffff, FABRIC);
  JSONObject j2 = sessionJSON(); svgDoc.threadOf.clear();
  applySessionTo(JSONObject.parse(j2.toString()), svgDoc);
  boolean fabSaved = svgDoc.threadOf.containsKey(0xffffffff) && svgDoc.threadOf.get(0xffffffff) == FABRIC;
  String e3 = checkCurrent(tmp);
  println("[shape thread] circle red, square black " + (redUsed && blackUsed) + "; saved " + saved + "; fabric saved " + fabSaved + (redUsed && blackUsed && saved && fabSaved && e3 == null ? "  OK" : "  FAIL " + e3));
  if (!(redUsed && blackUsed && saved && fabSaved && e3 == null)) f++;
  // 4. right click on the circle: selects it, menu offers its threads; the thread item opens the picker for it alone
  preview.fit();
  double[] c = {70, 70};
  svgFin.transform(c, 0, c, 0, 1);       // SVG units -> hoop mm
  float sx = (float) (preview.ox + c[0] * preview.scale), sy = (float) (preview.oy + c[1] * preview.scale);
  gui.sel.clear();
  openMenuAt(sx, sy);
  boolean selOk = gui.sel.size() == 1 && gui.sel.get(0) == circle;
  int threadItem = -1;
  for (int i = 0; i < menu.size(); i++) if (menu.get(i).label.startsWith("Thread for")) { threadItem = i; break; }
  if (threadItem >= 0) { mouseX = round(menuX + 20); mouseY = round(menuY + 4 + threadItem * MENU_ROW + 10); menuPressed(); }
  boolean pickerOk = gui.paletteFor != NO_PAINT && gui.paletteOnlySel && !menuOpen();
  gui.paletteFor = NO_PAINT; gui.sel.clear();
  println("[menu] right click selects the circle " + selOk + ", " + menu.size() + " items, thread entry opens the picker " + pickerOk + (selOk && pickerOk ? "  OK" : "  FAIL"));
  if (!(selOk && pickerOk)) f++;
  circle.threadOf.clear(); svgDoc.threadOf.clear();
  // 5. Backspace deletes the selected shape; saved in the project; undo and "bring back" restore it
  rebuild();
  int before = report.stitches;
  gui.sel.clear(); gui.sel.add(circle);
  key = BACKSPACE; keyCode = BACKSPACE; keyPressed();
  int after = report.stitches;
  boolean gone = circle.removed && gui.sel.isEmpty() && after < before && shapeAt(sx, sy) != circle;
  JSONObject js = sessionJSON();
  circle.removed = false;
  applySessionTo(JSONObject.parse(js.toString()), svgDoc);
  boolean kept = circle.removed;
  selftesting = false; history.clear(); historyPos = -1;
  circle.removed = false; rebuild();                          // state 0: circle there
  gui.sel.add(circle); deleteSelection();                     // state 1: deleted
  undo();
  boolean undone = !circle.removed;
  selftesting = true;
  circle.removed = true; restoreRemoved();
  boolean back = !circle.removed && report.stitches == before;
  // a pattern maker's object
  P.set("gen.type", 0); rebuild();
  int sb = report.stitches;
  objSel.clear(); objSel.append(0); deleteSelection();
  boolean objGone = objRemoved.hasValue(0) && report.stitches < sb && objShapes.get(0) == null;
  JSONObject jo = sessionJSON(); objRemoved.clear();
  applySessionTo(JSONObject.parse(jo.toString()), svgDoc);
  boolean objKept = objRemoved.hasValue(0);
  restoreRemoved();
  boolean delOk = gone && kept && undone && back && objGone && objKept && report.stitches == sb;
  println("[delete] shape: stitches " + before + " -> " + after + " " + gone + ", saved " + kept + ", undo " + undone + ", bring back " + back + "; object " + objGone + ", saved " + objKept + (delOk ? "  OK" : "  FAIL"));
  if (!delOk) f++;
  return f;
}

// Stitches in the square's side strips, top part and bottom part (hoop mm).
int[] topBottomStitches() {
  int[] n = new int[2];
  for (Cmd c : plan.cmds) if (c.type == C_STITCH && abs(c.x) > 45) { if (c.y < -40) n[0]++; if (c.y > 40) n[1]++; }
  return n;
}

// ---- Deleting shapes -------------------------------------------------------------
IntList objRemoved = new IntList();     // pattern-maker objects deleted (by number)

int removedCount() {
  int n = 0;
  if (svgDoc != null) for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it.removed) n++;
  return n;
}

void deleteSelection() {
  int n = 0;
  if (svgActive()) {
    for (SvgItem it : gui.sel) { it.removed = true; n++; }
    gui.sel.clear();
  } else {
    for (int i : objSel) if (!objRemoved.hasValue(i)) { objRemoved.append(i); n++; }
    objSel.clear();
  }
  if (n == 0) { status = L("Nothing selected to delete"); return; }
  rebuild();
  status = n + " " + L(n == 1 ? "deleted (Cmd+Z to undo)" : "deleted (Cmd+Z to undo) ");
}

void restoreRemoved() {
  if (svgActive()) { for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) it.removed = false; }
  else objRemoved.clear();
  rebuild();
  status = L("Deleted shapes are back");
}

// Transform handles: drag to move / scale / rotate, fit to the hoop.
int handleTests(String tmp) {
  int f = 0;
  svgDoc = null; loadSvg(sketchPath("examples/scatter_gradient.svg"));
  preview.fit();
  gui.sel.clear(); gui.layerSel = -1;
  gui.group = P.groups.indexOf("TRANSFORM");
  float[] b = screenBox();
  float cx = (b[0] + b[2]) / 2, cy = (b[1] + b[3]) / 2;
  // move: drag the whole design 40 px right
  mouseButton = LEFT; mouseX = round(cx); mouseY = round(cy);
  boolean grabbed = handlesPressed() && xfMode == 0;
  mouseX += 40; handlesDragged(); handlesReleased();
  float moved = P.f("xf.mx"), want = 40 / preview.scale;
  boolean moveOk = grabbed && abs(moved - want) < 0.6f;
  // scale: a corner dragged outwards to twice its distance from the centre
  b = screenBox(); cx = (b[0] + b[2]) / 2; cy = (b[1] + b[3]) / 2;
  mouseX = round(b[2]); mouseY = round(b[3]);
  boolean corner = handlesPressed() && xfMode == 1;
  mouseX = round(cx + 1.5f * (b[2] - cx)); mouseY = round(cy + 1.5f * (b[3] - cy));
  handlesDragged(); handlesReleased();
  boolean scaleOk = corner && abs(P.f("xf.scale") - 150) <= 2;
  // rotate: the round handle a quarter turn
  b = screenBox(); cx = (b[0] + b[2]) / 2; cy = (b[1] + b[3]) / 2;
  mouseX = round(cx); mouseY = round(b[1] - ROT_GAP);
  boolean rh = handlesPressed() && xfMode == 2;
  float r = cy - (b[1] - ROT_GAP);
  mouseX = round(cx + r); mouseY = round(cy);
  handlesDragged(); handlesReleased();
  boolean rotOk = rh && abs(P.f("xf.rot") - 90) <= 2;
  // fit to the hoop: fills RE36b (200 x 360) to 1 mm from an edge, centred
  P.set("xf.rot", 0);
  fitToHoop(1);
  Rectangle2D fb = targetBox();
  Hoop hp = hoops[P.i("m.hoop")];
  boolean fitOk = fb != null && abs((float) fb.getCenterX()) < 0.6f && abs((float) fb.getCenterY()) < 0.6f
    && (abs((float) fb.getWidth() - (hp.w - 2)) < 2.5f || abs((float) fb.getHeight() - (hp.h - 2)) < 2.5f) && fb.getWidth() <= hp.w && fb.getHeight() <= hp.h;
  String e = checkCurrent(tmp);
  // a layer: the handles change the layer's own values, not the whole design's
  for (Param p : P.inGroup("TRANSFORM")) p.v = p.def;
  gui.layerSel = 0; rebuild();
  b = screenBox(); cx = (b[0] + b[2]) / 2; cy = (b[1] + b[3]) / 2;
  mouseX = round(cx); mouseY = round(cy);
  handlesPressed(); mouseY += 30; handlesDragged(); handlesReleased();
  boolean layerOk = svgDoc.layers.get(0).over.containsKey("xf.my") && P.f("xf.my") == 0;
  println("[handles] move " + nf(moved, 1, 1) + " mm (want " + nf(want, 1, 1) + ") " + moveOk + ", scale " + P.f("xf.scale") + " " + scaleOk + ", rotate " + rotOk
    + ", fit " + (fb == null ? "?" : nf((float) fb.getWidth(), 1, 1) + " x " + nf((float) fb.getHeight(), 1, 1)) + " " + fitOk + ", layer " + layerOk + (moveOk && scaleOk && rotOk && fitOk && layerOk && e == null ? "  OK" : "  FAIL " + e));
  if (!(moveOk && scaleOk && rotOk && fitOk && layerOk && e == null)) f++;
  svgDoc.layers.get(0).over.clear(); gui.layerSel = -1;
  for (Param p : P.inGroup("TRANSFORM")) p.v = p.def;
  // several shapes scale and turn as one group
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  preview.fit();
  SvgItem s1 = null, s2 = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it.fill != NO_PAINT && !it.gradient) { if (s1 == null) s1 = it; else if (s2 == null && gui.layerOf(it) == gui.layerOf(s1)) s2 = it; }
  gui.sel.clear(); gui.sel.add(s1); gui.sel.add(s2);
  Rectangle2D a1 = s1.xf.createTransformedShape(s1.path).getBounds2D(), a2 = s2.xf.createTransformedShape(s2.path).getBounds2D();
  double d0 = dist((float) a1.getCenterX(), (float) a1.getCenterY(), (float) a2.getCenterX(), (float) a2.getCenterY());
  b = screenBox(); cx = (b[0] + b[2]) / 2; cy = (b[1] + b[3]) / 2;
  mouseX = round(b[2]); mouseY = round(b[3]);
  handlesPressed();
  mouseX = round(cx + 1.5f * (b[2] - cx)); mouseY = round(cy + 1.5f * (b[3] - cy));
  handlesDragged(); handlesReleased();
  Rectangle2D c1 = s1.xf.createTransformedShape(s1.path).getBounds2D(), c2 = s2.xf.createTransformedShape(s2.path).getBounds2D();
  double d1 = dist((float) c1.getCenterX(), (float) c1.getCenterY(), (float) c2.getCenterX(), (float) c2.getCenterY());
  float ratio = (float) (d1 / d0), sizeRatio = (float) (c1.getWidth() / a1.getWidth());
  boolean groupOk = abs(ratio - 1.5f) < 0.06f && abs(sizeRatio - 1.5f) < 0.06f;
  // fit the pair to the hoop: still a group (same proportions between them)
  fitToHoop(1);
  Rectangle2D g1 = s1.xf.createTransformedShape(s1.path).getBounds2D(), g2 = s2.xf.createTransformedShape(s2.path).getBounds2D();
  double d2 = dist((float) g1.getCenterX(), (float) g1.getCenterY(), (float) g2.getCenterX(), (float) g2.getCenterY());
  float keep = (float) ((d2 / d0) / (g1.getWidth() / a1.getWidth()));
  Rectangle2D fb2 = targetBox();
  boolean groupFit = abs(keep - 1) < 0.04f && fb2 != null && abs((float) fb2.getCenterX()) < 0.6f && abs((float) fb2.getCenterY()) < 0.6f;
  println("[handles] group of 2: distance x" + nf(ratio, 1, 2) + ", size x" + nf(sizeRatio, 1, 2) + "; fit keeps the group " + nf(keep, 1, 3) + (groupOk && groupFit ? "  OK" : "  FAIL"));
  if (!(groupOk && groupFit)) f++;
  s1.over.clear(); s2.over.clear(); gui.sel.clear();
  gui.group = 0;
  return f;
}

// Every label, choice, page and tip has its Catalan text; search, steps, moving a selection.
int usabilityTests(String tmp) {
  int f = 0;
  loadLang();
  if (HELP.isEmpty()) fillHelp();
  ArrayList<String> missing = new ArrayList<String>();
  for (Param p : P.map.values()) {
    if (!uiCa.containsKey(p.label)) missing.add("label: " + p.label);
    if (p.opts != null) for (String o : p.opts) if (!uiCa.containsKey(o)) missing.add("option: " + o);
    if (!HELP.containsKey(p.id)) missing.add("no tip (English): " + p.id);
  }
  for (String[] sec : gui.SECTIONS) for (int k = 0; k < sec.length; k++) { String t = k == 0 ? sec[0] : gui.pageLabel(sec[k]); if (!uiCa.containsKey(t)) missing.add("page: " + t); }
  for (String id : HELP.keySet()) if (!helpCa().containsKey(id)) missing.add("tip: " + id);
  println("[catalan] " + (missing.isEmpty() ? "every label, choice, page and tip translated  OK" : missing.size() + " missing  FAIL: " + missing));
  if (!missing.isEmpty()) f++;
  // search: "gruix" (Catalan) and "weight" find the thread weight; nothing else is shown
  String was = lang;
  lang = "ca";
  gui.search = "gruix"; gui.draw();
  boolean foundCa = false; for (Hit h : gui.hits) if (h.tag.equals("param:thread.weight")) foundCa = true;
  lang = "en";
  gui.search = "weight"; gui.draw();
  boolean foundEn = false; for (Hit h : gui.hits) if (h.tag.equals("param:thread.weight")) foundEn = true;
  gui.search = ""; lang = was;
  // typing goes into the box (Backspace edits it, it does not delete shapes)
  gui.searchFocus = true;
  key = 'a'; keyCode = 0; keyPressed(); key = 'b'; keyPressed(); key = BACKSPACE; keyCode = BACKSPACE; keyPressed();
  boolean typed = gui.search.equals("a");
  key = ESC; keyPressed();
  boolean cleared = gui.search.length() == 0 && !gui.searchFocus;
  // steps: every page reachable, thread weight on 2 THREADS
  gui.goTo("THREADS"); gui.draw();
  boolean onThreads = false; for (Hit h : gui.hits) if (h.tag.equals("param:thread.weight")) onThreads = true;
  // moving a selected shape by dragging it, on a page that is not SIZE & PLACE
  svgDoc = null; loadSvg(sketchPath("examples/scatter_gradient.svg"));
  preview.fit();
  gui.goTo("FILL");
  SvgItem circle = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it.bounds.getWidth() < 100) circle = it;
  gui.sel.clear(); gui.sel.add(circle);
  Rectangle2D c0 = circle.xf.createTransformedShape(circle.path).getBounds2D();
  float sx = preview.ox + (float) c0.getCenterX() * preview.scale, sy = preview.oy + (float) c0.getCenterY() * preview.scale;
  mouseButton = LEFT; mouseX = round(sx); mouseY = round(sy);
  mousePressed(); mouseX += 30; mouseDragged(); mouseReleased();
  Rectangle2D c1 = circle.xf.createTransformedShape(circle.path).getBounds2D();
  float movedMm = (float) (c1.getCenterX() - c0.getCenterX());
  boolean dragMove = abs(movedMm - 30 / preview.scale) < 0.8f && gui.sel.contains(circle);
  // a shaky click (2 px) on it does not move it
  mouseX = round(sx + 30); mouseY = round(sy);
  mousePressed(); mouseX += 2; mouseDragged(); mouseReleased();
  Rectangle2D c2 = circle.xf.createTransformedShape(circle.path).getBounds2D();
  boolean steady = abs((float) (c2.getCenterX() - c1.getCenterX())) < 0.01f;
  circle.over.clear(); gui.sel.clear();
  // the banner's level list: pick the first layer; a gradient's stop from its list
  gui.goTo("FILL"); gui.layerSel = -1;
  boolean levelOk = gui.click("levellist") && gui.layerSel == 0 && gui.dropOpts == null;
  gui.layerSel = -1;
  // fabric colour: from 2 THREADS, a common fabric, then any colour from the square
  gui.goTo("THREADS");
  boolean fabOk = gui.click("param:view.fabricrgb") && gui.fabricOpen && gui.click("fabric:4") && P.i("view.fabric") == 4 && (fabricColour() & 0xffffff) == 0xf3ead8;
  fabOk &= gui.click("fabricsquare") && (fabricColour() & 0xffffff) != 0xf3ead8;
  key = ESC; keyPressed();
  fabOk &= !gui.fabricOpen;
  P.set("view.fabric", 0);
  // scrolling on the preview: moves the view; with Cmd it zooms; the setting swaps them
  preview.fit();
  float s0 = preview.scale, oy0 = preview.oy, ox0 = preview.ox;
  mouseX = 400; mouseY = 400;
  mouseWheel(new processing.event.MouseEvent(null, 0, processing.event.MouseEvent.WHEEL, 0, 400, 400, 0, 3));
  boolean panned = preview.scale == s0 && preview.oy != oy0;
  mouseWheel(new processing.event.MouseEvent(null, 0, processing.event.MouseEvent.WHEEL, processing.event.Event.SHIFT, 400, 400, 0, 3));
  boolean sideways = preview.ox != ox0;
  float oy1 = preview.oy;
  mouseWheel(new processing.event.MouseEvent(null, 0, processing.event.MouseEvent.WHEEL, processing.event.Event.META, 400, 400, 0, -3));
  boolean zoomed = preview.scale > s0 && preview.oy != oy1;
  P.set("view.wheel", 1);
  float s1 = preview.scale;
  mouseWheel(new processing.event.MouseEvent(null, 0, processing.event.MouseEvent.WHEEL, 0, 400, 400, 0, -3));
  boolean swapped = preview.scale > s1;
  P.set("view.wheel", 0); preview.fit();
  boolean wheelOk = panned && sideways && zoomed && swapped;
  // 2 THREADS: right-click a colour > select all its shapes
  gui.goTo("THREADS"); gui.sel.clear(); gui.draw();
  boolean colSel = false;
  for (int i = gui.hits.size() - 1; i >= 0; i--) if (gui.hits.get(i).tag.equals("tcolour:000000")) {
    Hit h = gui.hits.get(i);
    mouseX = round(h.x + 20); mouseY = round(h.y + 10); mouseButton = RIGHT;
    gui.pressed();
    int item = -1;
    for (int k = 0; k < menu.size(); k++) if (menu.get(k).label.startsWith("Select all shapes")) item = k;
    if (item >= 0) { mouseButton = LEFT; mouseX = round(menuX + 20); mouseY = round(menuY + 4 + item * MENU_ROW + 10); menuPressed(); }
    colSel = gui.sel.size() == 2;      // the square and the circle both use black
    break;
  }
  gui.sel.clear(); mouseButton = LEFT;
  wheelOk &= colSel;
  // 2 THREADS: a colour's own thickness: black in 12 wt, white stays 40 wt; kept in the project
  boolean wtOk = gui.click("tweight:000000");          // the list opens; the test helper takes the next option (12 wt)
  wtOk &= svgDoc.weightOf.containsKey(0xff000000) && svgDoc.weightOf.get(0xff000000) == 0;
  boolean heavy = false, standard = false;
  for (Cmd cm : plan.cmds) if (cm.type == C_STITCH) { if (abs(cm.weight - 0.55f) < 1e-4f) heavy = true; if (abs(cm.weight - 0.38f) < 1e-4f) standard = true; }
  JSONObject jw = sessionJSON(); svgDoc.weightOf.clear();
  applySessionTo(JSONObject.parse(jw.toString()), svgDoc);
  wtOk &= heavy && standard && svgDoc.weightOf.containsKey(0xff000000);
  svgDoc.weightOf.clear(); rebuild();
  wheelOk &= wtOk;
  // Fill type Satin: long rows from edge to edge, none longer than SATIN > Split stitches over
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  P.set("fill.mode", 13);
  String es = checkCurrent(tmp);
  float sum = 0, longest = 0; int n = 0;
  float qx = 0, qy = 0; boolean on = false;
  for (Cmd cm : plan.cmds) {
    if (cm.type == C_STITCH && cm.kind == K_TOP && on) { float L = dist(qx, qy, cm.x, cm.y); sum += L; n++; longest = max(longest, L); }
    on = cm.type == C_STITCH;
    if (cm.type == C_STITCH || cm.type == C_JUMP) { qx = cm.x; qy = cm.y; }
  }
  float mean = sum / max(1, n);
  boolean satinFill = es == null && mean > 2.5f && longest <= P.f("satin.maxlen") + 0.6f;
  // carved satin fills: the style adds needle points along diagonal / chevron / wave lines
  int plainSatin = report.stitches;
  boolean carved = true;
  for (int st = 2; st <= 4; st++) { P.set("satin.style", st); rebuild(); carved &= report.stitches > plainSatin * 1.2f && checkCurrent(tmp) == null; }
  P.set("satin.style", 0);
  satinFill &= carved;
  println("[satin fill] carved styles add pattern points " + carved);
  P.set("fill.mode", 0);
  println("[satin fill] mean top stitch " + nf(mean, 1, 2) + " mm, longest " + nf(longest, 1, 2) + " mm" + (satinFill ? "  OK" : "  FAIL " + es));
  wheelOk &= satinFill;
  boolean ok = wheelOk && fabOk && foundCa && foundEn && typed && cleared && onThreads && dragMove && steady && levelOk;
  println("[usability] search gruix " + foundCa + ", weight " + foundEn + "; typing " + typed + ", Esc " + cleared + "; thread weight on THREADS " + onThreads
    + "; drag a selected shape " + nf(movedMm, 1, 1) + " mm " + dragMove + ", shaky click " + steady + "; level list " + levelOk + "; fabric colour " + fabOk + "; scroll pans " + panned + ", sideways " + sideways + ", Cmd zooms " + zoomed + ", swapped " + swapped + "; right-click colour selects " + colSel + "; weight per colour " + wtOk + (ok ? "  OK" : "  FAIL"));
  if (!ok) f++;
  gui.group = 0;
  return f;
}

// ---- On the preview: start / end marks, size, the ruler -----------------------------
boolean measuring = false;
float[] measure;            // ruler ends in hoop mm: x0, y0, x1, y1

PVector toHoop(float sx, float sy) { return new PVector((sx - preview.ox) / preview.scale, (sy - preview.oy) / preview.scale); }

void drawMarks() {
  if (plan == null) return;
  textAlign(LEFT);
  // where the needle starts (green) and finishes (red)
  if (P.b("view.startend")) {
    Cmd first = null, last = null;
    for (Cmd c : plan.cmds) if (c.type == C_STITCH) { if (first == null) first = c; last = c; }
    if (first != null) {
      float fx = preview.ox + first.x * preview.scale, fy = preview.oy + first.y * preview.scale;
      float lx = preview.ox + last.x * preview.scale, ly = preview.oy + last.y * preview.scale;
      stroke(255); strokeWeight(1.5f);
      fill(60, 190, 90); ellipse(fx, fy, 11, 11);
      fill(230, 60, 60); ellipse(lx, ly, 11, 11);
      noStroke(); textSize(10);
      fill(60, 190, 90); text(L("start"), fx + 8, fy - 6);
      fill(230, 60, 60); text(L("end"), lx + 8, ly + 12);
    }
  }
  // size of the design and the hoop, always visible
  if (report != null && report.stitches > 0) {
    String s = nf(report.maxX - report.minX, 1, 1) + " x " + nf(report.maxY - report.minY, 1, 1) + " mm   ·   " + nfc(report.stitches) + " " + L("stitches") + "   ·   " + design.hoop.name.replaceAll("\\s+", " ");
    textSize(11); noStroke();
    float tw = textWidth(s);
    fill(26, 30, 34, 225); rect(12, H0 - 44, tw + 16, 20, 4);
    fill(171, 183, 181); text(s, 20, H0 - 30);
  }
  // too big for the hoop, or a tapestry: the parts, the seams and the order
  drawTapestryGrid();
  // a build running in the background
  if (buildBusy()) {
    String t = L("Calculating...") + "  " + nf((millis() - workerStart) / 1000f, 1, 1) + " s";
    textSize(13); float tw = textWidth(t);
    noStroke(); fill(26, 30, 34, 225); rect(CANVAS / 2 - tw / 2 - 12, 14, tw + 24, 26, 6);
    fill(255, 170, 80); textAlign(CENTER); text(t, CANVAS / 2, 32); textAlign(LEFT);
  }
  // the ruler
  if (measuring) {
    fill(255, 170, 80); textSize(12);
    text(L("Measuring: drag on the preview. M or Esc to stop."), 20, 76);
  }
  if (measure != null) {
    float ax = preview.ox + measure[0] * preview.scale, ay = preview.oy + measure[1] * preview.scale;
    float bx = preview.ox + measure[2] * preview.scale, by = preview.oy + measure[3] * preview.scale;
    stroke(255, 170, 80); strokeWeight(2); line(ax, ay, bx, by);
    noStroke(); fill(255, 170, 80); ellipse(ax, ay, 7, 7); ellipse(bx, by, 7, 7);
    float d = dist(measure[0], measure[1], measure[2], measure[3]);
    float ang = degrees(atan2(-(measure[3] - measure[1]), measure[2] - measure[0]));
    String t = nf(d, 1, 1) + " mm   " + nf(ang, 1, 0) + "°   (" + nf(abs(measure[2] - measure[0]), 1, 1) + " x " + nf(abs(measure[3] - measure[1]), 1, 1) + ")";
    textSize(12);
    fill(24, 28, 32, 220); rect(bx + 10, by - 10, textWidth(t) + 12, 20, 4);
    fill(255, 170, 80); text(t, bx + 16, by + 5);
  }
}

// The smallest of the machine's hoops that holds the design (centred on the hoop).
void smallestHoop() {
  if (report == null || report.stitches == 0) return;
  float needW = 2 * max(abs(report.minX), abs(report.maxX)), needH = 2 * max(abs(report.minY), abs(report.maxY));
  int best = -1;
  for (int i = 0; i < hoops.length; i++) if (hoops[i].w >= needW && hoops[i].h >= needH && (best < 0 || hoops[i].w * hoops[i].h < hoops[best].w * hoops[best].h)) best = i;
  if (best < 0) { status = L("No hoop is big enough: make the design smaller (FIT TO HOOP)."); return; }
  P.set("m.hoop", best);
  rebuild();
  status = L("Hoop: ") + hoops[best].name.replaceAll("\\s+", " ");
}

// Ideas from Artistic Digitizer, Wilcom and PE-DESIGN (RECERCA_altres_programes.md).
int researchTests(String tmp) {
  int f = 0;
  String log = "[research]";
  // fabric type: stretch knit = lighter rows, more pull compensation, underlay always; the report names the backing
  P.set("fabric.type", 0); FillStyle plain = new FillStyle();
  P.set("fabric.type", 6); FillStyle knit = new FillStyle(); SatinStyle ks = new SatinStyle();
  P.set("fill.under", 0);
  FillStyle knitNoUnder = new FillStyle();
  boolean fab = abs(knit.spacing - plain.spacing * 1.1f) < 1e-3f && abs(knit.pull - plain.pull - 0.15f) < 1e-3f && knitNoUnder.underlay && ks.underEdge;
  svgDoc = null; loadSvg(sketchPath("examples/scatter_gradient.svg"));
  boolean backing = false; for (String l : report.lines) if (l.contains("backing: cut-away")) backing = true;
  fab &= backing && checkCurrent(tmp) == null;
  P.set("fabric.type", 0); P.set("fill.under", 1);
  log += fab ? " fabric" : " FABRIC";
  // finish at the centre: the last move before the end is to (0, 0)
  P.set("m.endcentre", 1); rebuild();
  Cmd lastMove = null; for (Cmd c : plan.cmds) if (c.type == C_JUMP || c.type == C_STITCH) lastMove = c;
  boolean centre = lastMove != null && abs(lastMove.x) < 0.11f && abs(lastMove.y) < 0.11f && checkCurrent(tmp) == null;
  P.set("m.endcentre", 0);
  log += centre ? " end-centre" : " END-CENTRE";
  // copies: four circles round the hoop centre (the circle is centred, so offset it first)
  SvgItem circle = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it.bounds.getWidth() < 100) circle = it;
  circle.over.put("xf.mx", 30f); rebuild();
  int one = report.stitches;
  circle.over.put("rep.mode", 1f); circle.over.put("rep.count", 4f); rebuild();
  int four = report.stitches;
  boolean copies = four > one * 1.5f && checkCurrent(tmp) == null;
  circle.over.put("rep.mode", 2f); circle.over.put("rep.cols", 2f); circle.over.put("rep.rows", 1f); circle.over.put("rep.dx", 70f); rebuild();
  copies &= report.maxX - report.minX > 150 && circle.xf != null;
  circle.over.clear(); rebuild();
  log += copies ? " copies(" + one + "->" + four + ")" : " COPIES(" + one + "->" + four + ")";
  // the smallest hoop: this 120 mm design fits the SQ14b (140 x 140)
  smallestHoop();
  boolean hoopOk = hoops[P.i("m.hoop")].w == 140 && hoops[P.i("m.hoop")].h == 140;
  P.set("m.hoop", 2); rebuild();
  log += hoopOk ? " smallest-hoop" : " SMALLEST-HOOP";
  // the ruler: a drag of 50 px measures 50 / scale mm
  preview.fit();
  measuring = true; mouseButton = LEFT; mouseX = 300; mouseY = 300; mousePressed(); mouseX = 350; mouseDragged(); mouseReleased();
  boolean ruler = measure != null && abs(dist(measure[0], measure[1], measure[2], measure[3]) - 50 / preview.scale) < 0.05f;
  measuring = false; measure = null;
  log += ruler ? " ruler" : " RULER";
  // open fills travel along the edge: fewer jumps than with travel off
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  P.set("fill.mode", 3); P.set("hatch.spacing", 3);
  P.set("hatch.edgetravel", 0); rebuild();
  int jumpsOff = report.jumps;
  P.set("hatch.edgetravel", 40); rebuild();
  int jumpsOn = report.jumps;
  boolean edge = jumpsOn < jumpsOff && checkCurrent(tmp) == null;
  P.set("fill.mode", 0); P.set("hatch.edgetravel", 25); P.set("hatch.spacing", P.get("hatch.spacing").def);
  log += edge ? " edge-travel(" + jumpsOff + "->" + jumpsOn + ")" : " EDGE-TRAVEL(" + jumpsOff + "->" + jumpsOn + ")";
  // running lines: Auto passes from the line's width (some 1, some 3 or 5)
  P.set("svg.strokeas", 1); P.set("run.bean", 3); P.set("svg.join", 0); rebuild();
  boolean single = false, multi = false;
  for (EmbObject o : design.objects) if (o instanceof RunObject) { int ps = ((RunObject) o).st.passes; if (ps == 1) single = true; if (ps > 1) multi = true; }
  boolean passes = single && multi && checkCurrent(tmp) == null;
  P.set("svg.strokeas", 0); P.set("run.bean", 0); P.set("svg.join", P.get("svg.join").def);
  log += passes ? " auto-passes" : " AUTO-PASSES(" + single + "," + multi + ")";
  // satin random width on one side, and mirrored: valid designs
  P.set("satin.randw", 30);
  boolean rs = true;
  for (int m = 0; m < 4; m++) { P.set("satin.randside", m); rs &= checkCurrent(tmp) == null; }
  P.set("satin.randw", 0); P.set("satin.randside", 0);
  log += rs ? " satin-sides" : " SATIN-SIDES";
  boolean ok = fab && centre && copies && hoopOk && ruler && edge && passes && rs;
  println(log + (ok ? "  OK" : "  FAIL"));
  if (!ok) f++;
  rebuild();
  return f;
}

// ---- Simulator bar (bottom of the preview) ------------------------------------------
// Back to the start, previous colour, play / pause, next colour, the end, and
// three speeds. Home / End and , / . do the same from the keyboard.
ArrayList<float[]> simRects = new ArrayList<float[]>();
ArrayList<Runnable> simActs = new ArrayList<Runnable>();

void drawSimBar() {
  if (plan == null) return;
  simRects.clear(); simActs.clear();
  String[] lb = {"|◀", "◀◀", preview.playing ? "||" : "▶", "▶▶", "▶|", "×1", "×10", "×50"};
  final int[] speeds = {4, 40, 200};
  Runnable[] act = {
    () -> preview.seek(0),
    () -> preview.seek(preview.colourStart(-1)),
    () -> preview.togglePlay(),
    () -> preview.seek(preview.colourStart(1)),
    () -> preview.seek(plan.cmds.size()),
    () -> { P.set("view.speed", speeds[0]); if (!preview.playing) preview.togglePlay(); },
    () -> { P.set("view.speed", speeds[1]); if (!preview.playing) preview.togglePlay(); },
    () -> { P.set("view.speed", speeds[2]); if (!preview.playing) preview.togglePlay(); }};
  float bw = 34, bh = 24, gap = 3, total = lb.length * (bw + gap) + 10;
  float x = CANVAS / 2 - total / 2, y = H0 - 62;
  noStroke(); fill(26, 30, 34, 215); rect(x - 6, y - 4, total + 12, bh + 8, 6);
  textSize(11); textAlign(CENTER);
  int sp = P.i("view.speed");
  for (int i = 0; i < lb.length; i++) {
    float bx = x + i * (bw + gap) + (i >= 5 ? 10 : 0);
    boolean on = i == 2 && preview.playing || (i >= 5 && sp == speeds[i - 5]);
    boolean over = mouseX >= bx && mouseX < bx + bw && mouseY >= y && mouseY < y + bh;
    fill(on ? color(48, 91, 95) : over ? color(60, 72, 78) : color(44, 52, 58));
    rect(bx, y, bw, bh, 4);
    fill(226, 233, 226); text(lb[i], bx + bw / 2, y + 16);
    simRects.add(new float[] {bx, y, bw, bh});
    simActs.add(act[i]);
  }
  textAlign(LEFT);
}

boolean simBarPressed() {
  for (int i = 0; i < simRects.size(); i++) {
    float[] r = simRects.get(i);
    if (mouseX >= r[0] && mouseX < r[0] + r[2] && mouseY >= r[1] && mouseY < r[1] + r[3]) { simActs.get(i).run(); return true; }
  }
  return false;
}

// Priority 2 of the research: sewing order, stops, simulator, curved rows, motifs, worksheet.
int research2Tests(String tmp) {
  String log = "[research 2]";
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  // an item sewn last, then first: it is in the last / first colour block
  SvgItem pick = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (pick == null && it.fill != NO_PAINT && !it.gradient) pick = it;
  pick.over.put("seq.order", 2f); rebuild();
  boolean lastOk = blockHas(plan.spoolObjs.size() - 1, pick);
  pick.over.put("seq.order", 1f); rebuild();
  boolean firstOk = blockHas(0, pick);
  pick.over.clear(); rebuild();
  int blocks = plan.spools.size();
  // a stop before it: one more colour block, the same thread twice in a row
  SvgItem mid = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it.fill != NO_PAINT && !it.gradient && it != pick) mid = it;
  mid.over.put("seq.stop", 1f); rebuild();
  // the machine stops right before it: its first object opens a colour block (a new
  // block of the same thread if it was not one already)
  boolean opens = false;
  for (IntList l : plan.spoolObjs) if (l.size() > 0 && design.objects.get(l.get(0)).src == mid && design.objects.get(l.get(0)).stopBefore) opens = true;
  boolean stopOk = opens && plan.spools.size() >= blocks && checkCurrent(tmp) == null;
  mid.over.clear(); rebuild();
  log += (firstOk && lastOk ? " first/last" : " FIRST/LAST(" + firstOk + "," + lastOk + ")") + (stopOk ? " stop" : " STOP");
  // stitch type tiles: a click gives the selected shape its fill type
  gui.goTo("FILL"); gui.sel.clear(); gui.sel.add(mid);
  boolean tileOk = gui.click("tile:3") && mid.over.containsKey("fill.mode") && mid.over.get("fill.mode") == 3;
  tileOk &= gui.click("linetile:2") && mid.over.get("svg.strokeas") == 2;
  mid.over.clear(); gui.sel.clear(); rebuild();
  log += tileOk ? " tiles" : " TILES";
  // ORDER page: a colour block selects its shapes; the simulator jumps between blocks
  gui.goTo("ORDER"); gui.sel.clear();
  boolean pageOk = gui.click("block:0") && !gui.sel.isEmpty();
  gui.sel.clear();
  preview.seek(0); int c1 = preview.colourStart(1); preview.seek(c1); int c2 = preview.colourStart(1);
  boolean simOk = c1 > 0 && c2 > c1 && plan.cmds.get(c1 - 1).type == C_COLOR;
  preview.seek(plan.cmds.size());
  log += (pageOk ? " order-page" : " ORDER-PAGE") + (simOk ? " simulator" : " SIMULATOR");
  // curved rows: a valid design that differs from straight rows
  rebuild(); int straight = report.stitches; float sw = report.maxX - report.minX;
  P.set("fill.bend", 1); P.set("fill.bendamt", 12); rebuild();
  boolean arc = report.stitches != straight && checkCurrent(tmp) == null && abs((report.maxX - report.minX) - sw) < 2;
  P.set("fill.bend", 2); rebuild();
  arc &= checkCurrent(tmp) == null;
  P.set("fill.bend", 0);
  log += arc ? " curved-rows" : " CURVED-ROWS";
  // motif fill
  P.set("fill.mode", 14); P.set("motif.shape", 7); rebuild();
  int motifBlocks = 0; for (EmbObject o : design.objects) if (o instanceof FillObject) motifBlocks += o.stitch().size();
  boolean motifOk = motifBlocks > 10 && checkCurrent(tmp) == null;
  P.set("fill.mode", 0); P.set("motif.shape", 0); rebuild();
  log += motifOk ? " motifs(" + motifBlocks + ")" : " MOTIFS(" + motifBlocks + ")";
  // the worksheet: an SVG at real size (mm) with the stitches
  String ws = sketchPath("exports/_worksheet_test.svg");
  writeWorksheet(ws, plan, design.hoop, "test");
  XML x = loadXML(ws);
  boolean wsOk = x != null && x.getString("width").endsWith("mm") && x.getChildren("path").length > 3;
  new File(ws).delete();
  log += wsOk ? " worksheet" : " WORKSHEET";
  boolean ok = firstOk && lastOk && stopOk && pageOk && simOk && arc && motifOk && wsOk && tileOk;
  println(log + (ok ? "  OK" : "  FAIL"));
  gui.group = 0;
  return ok ? 0 : 1;
}
boolean blockHas(int s, SvgItem it) {
  if (s < 0 || s >= plan.spoolObjs.size()) return false;
  for (int i : plan.spoolObjs.get(s)) if (design.objects.get(i).src == it) return true;
  return false;
}

// Priority 3: photo satin bars, appliqué, floral vine, hoopings, print & stitch.
int research3Tests(String tmp) {
  String log = "[research 3]";
  // photo in satin bars: one thread, then CMYK in four
  P.set("gen.type", IMAGE_GEN); P.set("img.mode", 5); rebuild();
  int bars = 0; for (EmbObject o : design.objects) if (o instanceof SatinObject) bars++;
  boolean photo = bars > 20 && checkCurrent(tmp) == null;
  P.set("img.mode", 6); rebuild();
  photo &= design.threads.size() == 4 && checkCurrent(tmp) == null;
  // print & stitch: the picture at 300 ppi
  printBackground();
  File png = new File(sketchPath("exports/image_s" + P.i("gen.seed") + "_print.png"));
  boolean print = png.isFile() && png.length() > 1000;
  png.delete(); new File(sketchPath("exports/image_s" + P.i("gen.seed") + "_print.svg")).delete();
  P.set("img.mode", 0); P.set("gen.type", 0);
  log += (photo ? " photo-bars(" + bars + ")" : " PHOTO-BARS(" + bars + ")") + (print ? " print-bg" : " PRINT-BG");
  // appliqué: placement, then (stop) tack-down, then (stop) satin cover
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  SvgItem pick = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (pick == null && it.fill != NO_PAINT && !it.gradient) pick = it;
  pick.over.put("app.on", 1f); rebuild();
  int bp = -1, bt = -1, bc = -1;
  for (int s = 0; s < plan.spoolObjs.size(); s++) for (int i : plan.spoolObjs.get(s)) {
    EmbObject o = design.objects.get(i);
    if (o.src != pick) continue;
    if (o.step.equals("placement") && bp < 0) bp = s;
    if (o.step.equals("tack-down") && bt < 0) bt = s;
    if (o.step.equals("cover") && bc < 0) bc = s;
  }
  boolean app = bp >= 0 && bt > bp && bc > bt && checkCurrent(tmp) == null;
  pick.over.clear();
  log += app ? " applique(" + bp + "," + bt + "," + bc + ")" : " APPLIQUE(" + bp + "," + bt + "," + bc + ")";
  // floral vine
  P.set("fill.mode", 15); rebuild();
  int fb = 0; for (EmbObject o : design.objects) if (o instanceof FillObject) fb += o.stitch().size();
  boolean floral = fb > 5 && checkCurrent(tmp) == null;
  P.set("fill.mode", 0); rebuild();
  log += floral ? " floral(" + fb + ")" : " FLORAL(" + fb + ")";
  // hoopings: a design too big for the 200 x 200 hoop, split into parts
  svgDoc = null; loadSvg(sketchPath("examples/scatter_gradient.svg"));
  P.set("m.hoop", 0); P.set("xf.scale", 250); rebuild();
  boolean big = tooBigForHoop();
  int parts = hoopTiles().size();
  splitHoopings();
  boolean split = big && parts >= 2;
  int found = 0;
  for (File f : new File(sketchPath("exports")).listFiles()) if (f.getName().startsWith("scatter_gradient_tapestry")) {
    if (f.getName().endsWith(".jef")) { found++; split &= f.length() > 200; }
    f.delete();
  }
  split &= found == parts;
  P.set("xf.scale", 100); P.set("m.hoop", 2); rebuild();
  log += split ? " hoopings(" + parts + ")" : " HOOPINGS(" + parts + ")";
  boolean ok = photo && print && app && floral && split;
  println(log + (ok ? "  OK" : "  FAIL"));
  return ok ? 0 : 1;
}

// Mouse positions arrive in window pixels: back to the interface's own units.
@Override
protected void handleMouseEvent(processing.event.MouseEvent e) {
  wake();
  if(platform==MACOS && e.isControlDown() && e.getButton()==LEFT)
    e=new processing.event.MouseEvent(e.getNative(),e.getMillis(),e.getAction(),e.getModifiers(),e.getX(),e.getY(),RIGHT,e.getCount());
  if (abs(ui - 1) > 1e-4f || uiOffX > 0) e = new processing.event.MouseEvent(e.getNative(), e.getMillis(), e.getAction(), e.getModifiers(), round((e.getX() - uiOffX) / ui), round(e.getY() / ui), e.getButton(), e.getCount());
  super.handleMouseEvent(e);
}

// VIEW > Interface size: the window at that size (as large as the screen allows).
final float[] UI_SIZES = {1, 1.15f, 1.3f, 1.5f, 1.75f, 2};
void setUiSize(float f) {
  float most = min((displayWidth - 40) / (float) W0, (displayHeight - 90) / (float) H0);
  float g = min(f, most);
  surface.setSize(round(W0 * g), round(H0 * g));
  surface.setLocation(max(0, round((displayWidth - W0 * g) / 2)), max(25, round((displayHeight - H0 * g) / 2)));
  uiPref = f;
  savePrefs();
  status = g < f - 0.01f ? L("The screen is too small for that size: the window fills it. Resize the window by dragging its corner.") : L("Interface size: ") + round(g * 100) + " %";
}
float uiPref = 1, uiOffX = 0;

// Icons for options, styles, the floating bar, copying a style, hover preview, dial, badges.
int quickTests(String tmp) {
  String log = "[quick]";
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  preview.fit();
  SvgItem a = null, b = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it.fill != NO_PAINT && !it.gradient) { if (a == null) a = it; else if (b == null) b = it; }
  // a list with pictures draws and picks (Row shape: Arc)
  gui.goTo("FILL"); gui.sel.clear(); gui.sel.add(b);
  boolean icons = gui.click("param:fill.bend") && b.over.containsKey("fill.bend") && b.over.get("fill.bend") == 1;
  gui.openDrop(P.get("satin.style"), null, 300, 0); gui.draw(); icons &= gui.dropIconId != null; gui.dropOpts = null;
  b.over.clear();
  log += icons ? " option-icons" : " OPTION-ICONS";
  // a quick style on the selected shape
  gui.stylesOpen = false;
  boolean folded = gui.click("stylesfold") && gui.stylesOpen;
  boolean style = folded && gui.click("style:0") && b.over.containsKey("fill.mode") && b.over.get("fill.mode") == 13;
  b.over.clear(); rebuild();
  log += style ? " styles" : " STYLES";
  // the floating bar: opens the stitch types, a type applies to the selection
  gui.sel.clear(); gui.sel.add(b);
  draw();
  boolean bar = ovRects.size() >= 5;
  if (bar) { float[] r = ovRects.get(0); mouseX = round(r[0] + 5); mouseY = round(r[1] + 5); mouseButton = LEFT; overlayPressed(); }
  bar &= barPopup == 1;
  draw();
  if (bar) { float[] r = ovRects.get(ovRects.size() - 1); mouseX = round(r[0] + 5); mouseY = round(r[1] + 5); overlayPressed(); }
  bar &= barPopup == 0 && b.over.containsKey("fill.mode") && round(b.over.get("fill.mode")) == gui.FILL_SHORT.length - 1;
  b.over.clear(); rebuild();
  log += bar ? " floating-bar" : " FLOATING-BAR";
  // copy a style: a has cross-hatch; b, selected, takes it with the pipette
  a.over.put("fill.mode", 4f); rebuild();
  gui.sel.clear(); gui.sel.add(b);
  pickingStyle = true;
  Rectangle2D ab = a.xf.createTransformedShape(a.path).getBounds2D();
  mouseButton = LEFT; mouseX = round(preview.ox + (float) ab.getCenterX() * preview.scale); mouseY = round(preview.oy + (float) ab.getCenterY() * preview.scale);
  mousePressed(); mouseReleased();
  boolean copy = b.over.containsKey("fill.mode") && b.over.get("fill.mode") == 4 && !pickingStyle;
  a.over.clear(); b.over.clear(); rebuild();
  log += copy ? " copy-style" : " COPY-STYLE";
  // hover preview: resting on Meander shows it on the selection; leaving puts it back
  gui.sel.clear(); gui.sel.add(b);
  selftesting = false;
  P.set("view.hoverpreview", 1);
  hoverFill = 9; updateHoverPreview(); hoverStart = millis() - 1000; hoverFill = 9; updateHoverPreview();
  boolean shown = b.over.containsKey("fill.mode") && b.over.get("fill.mode") == 9 && previewing;
  hoverFill = -1; updateHoverPreview();
  boolean back = !b.over.containsKey("fill.mode") && !previewing;
  P.set("view.hoverpreview", 0);
  selftesting = true;
  log += shown && back ? " hover-preview" : " HOVER-PREVIEW(" + shown + "," + back + ")";
  // the angle dial: pointing at 45 degrees
  gui.sel.clear();
  gui.dialParam = P.get("fill.angle"); gui.dialCx = 500; gui.dialCy = 300; mouseX = 510; mouseY = 310; gui.dragged(); gui.released();
  boolean dial = round(P.f("fill.angle")) == 45;
  P.set("fill.angle", P.get("fill.angle").def); rebuild();
  log += dial ? " dial" : " DIAL";
  // select by kind: only the lines without fill
  gui.sel.clear(); gui.goTo("FILL");
  boolean lines = gui.click("selectkind") && !gui.sel.isEmpty();     // the test click takes the first entry: all shapes
  gui.selectKind(2);
  for (SvgItem it : gui.sel) lines &= it.fill == NO_PAINT && !it.gradient && it.stroke != NO_PAINT;
  int nLines = gui.sel.size();
  gui.selectKind(4);
  lines &= nLines > 0 && gui.sel.size() + nLines == svgDoc.itemCount() - removedCount() - 0;
  gui.sel.clear();
  log += lines ? " select-lines(" + nLines + ")" : " SELECT-LINES(" + nLines + ")";
  // badges draw
  P.set("view.badges", 1); draw(); P.set("view.badges", 0);
  log += " badges";
  gui.sel.clear(); gui.group = 0;
  boolean ok = icons && style && bar && copy && shown && back && dial && lines;
  println(log + (ok ? "  OK" : "  FAIL"));
  return ok ? 0 : 1;
}

// build timing (the "timing" argument prints it)
float timeGen, timePlan, timeStitch, timeCheck;
HashMap<String, Float> timeByKind = new HashMap<String, Float>();

// ---- Rest when idle ---------------------------------------------------------------------
// Each frame copies the whole preview to the screen. When nothing moves (no input
// for a moment, nothing playing or still being drawn) the window refreshes only a
// few times a second; any mouse or key event brings it back to full speed.
int lastInput = 0;
boolean resting = false;
void wake() { lastInput = millis(); if (resting) { resting = false; frameRate(60); } }
void restIfIdle() {
  boolean busy = buildBusy() || finished != null || preview.playing || preview.drawn < preview.playhead || previewing || xfMode >= 0 || gui.active != null || gui.searchFocus
    || pendingSvg != null || pendingOpen != null || needRebuild || shot != null;
  if (busy) { lastInput = max(lastInput, millis() - 1000); if (resting) { resting = false; frameRate(60); } return; }
  if (!resting && millis() - lastInput > 1500) { resting = true; frameRate(5); }
}

// The speed-ups must not change what is sewn: every example built with the exact
// geometry and with the faster one gives the same needle points (to the machine's 0.1 mm).
boolean exactGeometry = false;
// Speed-ups. The index gives exactly the same answers. Thinning outlines and flattening
// curves move points by under 0.05 mm, which still shifts a few stitches: they stay off
// (they changed a huge drawing by thousands of stitches, so they are not offered).
boolean geoSimplify = false, geoFlatten = false, geoIndex = true, geoTesting = false;
int sameDrawingTests(String tmp) {
  int worstExtra = 0; float worstMove = 0; String worst = "";
  File[] exs = new File(sketchPath("examples")).listFiles();
  java.util.Arrays.sort(exs);
  int n = 0;
  for (File f : exs) {
    if (!f.getName().endsWith(".stitchlab")) continue;
    openProject(f.getAbsolutePath());
    P.set("m.geoengine", 0);          // this check is about Java's own speed-ups (Clipper2 is compared below)
    exactGeometry = true; rebuild();
    ArrayList<PVector> a = needlePoints();
    exactGeometry = false; rebuild();
    ArrayList<PVector> b = needlePoints();
    int extra = abs(a.size() - b.size());
    float move = 0;
    if (extra == 0) for (int i = 0; i < a.size(); i++) move = max(move, PVector.dist(a.get(i), b.get(i)));
    if (extra > worstExtra || (extra == worstExtra && move > worstMove)) { worstExtra = extra; worstMove = move; worst = f.getName(); }
    n++;
  }
  if (worstExtra > 0) {
    // which speed-up changes it?
    openProject(sketchPath("examples/" + worst));
    exactGeometry = true; rebuild(); ArrayList<PVector> ref = needlePoints(); exactGeometry = false;
    exactGeometry = true; rebuild(); int again = abs(needlePoints().size() - ref.size()); ArrayList<PVector> ref2 = needlePoints(); exactGeometry = false;
    float mv = 0; if (again == 0) for (int i = 0; i < ref.size(); i++) mv = max(mv, PVector.dist(ref.get(i), ref2.get(i)));
    println("   exact built twice: " + again + " stitches differ, largest move " + mv);
    geoTesting = true;
    String[] names = {"simplify", "flatten", "index"};
    for (int t = 0; t < 3; t++) {
      geoSimplify = t == 0; geoFlatten = t == 1; geoIndex = t == 2;
      rebuild();
      println("   only " + names[t] + ": " + abs(needlePoints().size() - ref.size()) + " stitches differ");
    }
    geoSimplify = geoFlatten = false; geoIndex = true; geoTesting = false;
  }
  // Clipper2 against Java's geometry, example by example (a report: Clipper2 is optional)
  for (File f : exs) {
    if (!f.getName().endsWith(".stitchlab")) continue;
    openProject(f.getAbsolutePath());
    P.set("m.geoengine", 0); long t0 = System.nanoTime(); rebuild(); float tj = (System.nanoTime() - t0) / 1e6f;
    ArrayList<PVector> a = needlePoints();
    P.set("m.geoengine", 1); t0 = System.nanoTime(); rebuild(); float tc = (System.nanoTime() - t0) / 1e6f;
    ArrayList<PVector> b = needlePoints();
    P.set("m.geoengine", 1);
    int same = 0; for (int i = 0; i < min(a.size(), b.size()); i++) if (PVector.dist(a.get(i), b.get(i)) < 0.05f) same++;
    println("   clipper2 " + f.getName() + ": " + a.size() + " vs " + b.size() + " stitches, " + nf(100f * same / max(1, a.size()), 1, 1) + " % identical, " + nf(tj, 1, 0) + " ms vs " + nf(tc, 1, 0) + " ms");
  }
  boolean ok = worstExtra == 0 && worstMove <= 0.1f;
  println("[same drawing] " + n + " examples, exact vs faster geometry: " + (worstExtra == 0 ? "same stitch counts, largest move " + nf(worstMove, 1, 3) + " mm" : worstExtra + " stitches differ in " + worst) + (ok ? "  OK" : "  FAIL"));
  return ok ? 0 : 1;
}
ArrayList<PVector> needlePoints() {
  ArrayList<PVector> out = new ArrayList<PVector>();
  for (Cmd c : plan.cmds) if (c.type == C_STITCH) out.add(new PVector(round(c.x * 10) / 10.0f, round(c.y * 10) / 10.0f));
  return out;
}

float signedArea(ArrayList<PVector> r) { float a = 0; for (int i = 0; i < r.size(); i++) { PVector p = r.get(i), q = r.get((i + 1) % r.size()); a += p.x * q.y - q.x * p.y; } return a / 2; }

// ---- What the preview shows -----------------------------------------------------------
// Shapes, layers or objects can be hidden from the preview while working on others;
// they are still sewn and exported. H hides the selection, I shows only the
// selection, Shift+H shows everything again.
IntList objViewHidden = new IntList();     // pattern-maker objects hidden from the view
boolean hiddenInView(int obj) {
  if (obj < 0 || design == null || obj >= design.objects.size()) return false;
  Object src = design.objects.get(obj).src;
  if (src instanceof SvgItem) {
    SvgItem it = (SvgItem) src;
    if (it.viewHidden) return true;
    SvgLayer l = gui.layerOf(it);
    return l != null && l.viewHidden;
  }
  return objViewHidden.hasValue(obj);
}
int hiddenCount() {
  int n = objViewHidden.size();
  if (svgDoc != null) for (SvgLayer l : svgDoc.layers) { if (l.viewHidden) n += l.items.size(); else for (SvgItem it : l.items) if (it.viewHidden) n++; }
  return n;
}
void hideSelection() {
  int n = 0;
  if (svgActive()) { for (SvgItem it : gui.sel) { it.viewHidden = true; n++; } gui.sel.clear(); }
  else { for (int i : objSel) if (!objViewHidden.hasValue(i)) { objViewHidden.append(i); n++; } objSel.clear(); }
  preview.invalidate();
  status = n + " " + L("hidden from the view (still sewn). Shift+H shows everything.");
}
void showOnlySelection() {
  if (svgActive()) {
    if (gui.sel.isEmpty()) return;
    for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) it.viewHidden = !gui.sel.contains(it);
  } else {
    if (objSel.size() == 0) return;
    objViewHidden.clear();
    for (int i = 0; i < design.objects.size(); i++) if (!objSel.hasValue(i)) objViewHidden.append(i);
  }
  preview.invalidate();
  status = L("Only the selection is shown (the rest is still sewn). Shift+H shows everything.");
}
void showEverything() {
  objViewHidden.clear();
  if (svgDoc != null) for (SvgLayer l : svgDoc.layers) { l.viewHidden = false; for (SvgItem it : l.items) it.viewHidden = false; }
  preview.invalidate();
  status = L("Everything is shown");
}

// Hiding from the view: not drawn, not selectable, still sewn exactly the same.
int viewTests(String tmp) {
  svgDoc = null; loadSvg(sketchPath("examples/scatter_gradient.svg"));
  preview.fit();
  int before = report.stitches;
  SvgItem circle = null;
  for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it.bounds.getWidth() < 100) circle = it;
  Rectangle2D cb = circle.xf.createTransformedShape(circle.path).getBounds2D();
  float sx = preview.ox + (float) cb.getCenterX() * preview.scale, sy = preview.oy + (float) cb.getCenterY() * preview.scale;
  gui.sel.clear(); gui.sel.add(circle);
  hideSelection();
  boolean hidden = circle.viewHidden && shapeAt(sx, sy) != circle && hiddenCount() == 1;
  int drawnHidden = 0; for (Cmd c : plan.cmds) if (c.type == C_STITCH && hiddenInView(c.obj)) drawnHidden++;
  rebuild();
  boolean sewn = report.stitches == before && drawnHidden > 100;
  // only the selection: the square selected, the circle (shown again) hidden
  showEverything();
  SvgItem square = null; for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it != circle) square = it;
  gui.sel.clear(); gui.sel.add(square); showOnlySelection();
  boolean only = circle.viewHidden && !square.viewHidden;
  showEverything();
  boolean all = hiddenCount() == 0;
  // a layer's eye
  svgDoc.layers.get(0).viewHidden = true;
  boolean layerEye = hiddenInView(0) || hiddenCount() > 0;
  showEverything(); gui.sel.clear();
  // right-click on the background: its colour (and the fabric's when on the fabric)
  openMenuAt(4, 4);            // a corner of the preview: outside the hoop
  boolean bgItem = false, fabItem = false;
  for (MenuItem m : menu) { if (m.label.startsWith("Background colour")) bgItem = true; if (m.label.startsWith("Fabric colour")) fabItem = true; }
  menu.clear();
  openMenuAt(preview.ox + 2, preview.oy + 2);      // the hoop centre: on the fabric (the circle is hidden from clicks only when hidden; here empty fabric?)
  boolean fabThere = false; for (MenuItem m : menu) if (m.label.startsWith("Fabric colour")) fabThere = true;
  menu.clear(); gui.sel.clear();
  gui.openPicker(true); boolean bgPicker = gui.fabricOpen && gui.pickBg; gui.fabricOpen = false; gui.pickBg = false;
  boolean bgOk = bgItem && !fabItem && bgPicker && P.get("view.travel").def == 0 && !P.b("view.travel");
  println("[view] background menu " + bgItem + ", picker " + bgPicker + ", jumps off by default " + (P.get("view.travel").def == 0) + (bgOk ? "  OK" : "  FAIL"));
  boolean ok = hidden && sewn && only && all && layerEye && bgOk;
  println("[view] hide " + hidden + " (" + drawnHidden + " stitches not drawn), still sewn " + sewn + ", only selection " + only + ", show all " + all + ", layer eye " + layerEye + (ok ? "  OK" : "  FAIL"));
  return ok ? 0 : 1;
}


// Large tapestry in parts: every part only holds stitches of the whole design
// (cut, never changed), every part fits its hoop, the files pass the machine check.
int tapestryTests(String tmp) {
  int fails = 0;
  for (int run = 0; run < 3; run++) {
    int mode = run == 1 ? 1 : 0;
    svgDoc = null; loadSvg(sketchPath("examples/scatter_gradient.svg"));
    P.set("tap.on", 1); P.set("tap.size", 0); P.set("tap.w", 420); P.set("tap.h", 300); P.set("tap.mode", mode);
    P.set("m.hoop", run == 2 ? 2 : 0); P.set("tap.turn", run == 2 ? 2 : 0);     // the third run: RE36b turned 90 degrees
    rebuild();
    TapGrid g = currentGrid();
    java.util.HashSet<Long> whole = new java.util.HashSet<Long>();
    for (Cmd c : plan.cmds) if (c.type == C_STITCH) whole.add(round(c.x * 10) * 100000L + round(c.y * 10));
    ArrayList<TapPart> parts = tapParts(g);
    int kept = 0, other = 0, outside = 0, partStitches = 0;
    for (TapPart tp : parts) {
      tp.plan = new Planner().plan(tp.design);
      int reg = tp.design.threads.size() - 1;
      for (Cmd c : tp.plan.cmds) if (c.type == C_STITCH) {
        partStitches++;
        if (abs(c.x) > g.hoop.w / 2 || abs(c.y) > g.hoop.h / 2) outside++;
        if (c.thread == reg || c.kind == K_LOCK || c.kind == K_TRAVEL) continue;
        float ux = g.turned ? c.y : c.x, uy = g.turned ? -c.x : c.y;      // a turned part: back to the design's direction
        int kx = round((ux + tp.centre.x) * 10), ky = round((uy + tp.centre.y) * 10);
        boolean found = false;     // within 0.1 mm (rounding after the move)
        for (int ax = -1; ax <= 1 && !found; ax++) for (int ay = -1; ay <= 1 && !found; ay++) found = whole.contains((kx + ax) * 100000L + ky + ay);
        if (found) kept++; else { other++; if (other <= 3) println("    not in the whole design: part " + tp.name + " kind " + c.kind + " at " + nf(c.x + tp.centre.x, 1, 2) + ", " + nf(c.y + tp.centre.y, 1, 2)); }
      }
    }
    String base = tapestryExport();
    int files = 0;
    boolean checks = base != null;
    for (String l : machineCheck) if (l.startsWith("!")) { checks = false; println("    " + l); }
    for (File f : new File(sketchPath("exports")).listFiles()) if (base != null && f.getAbsolutePath().startsWith(base)) { if (f.getName().endsWith(".jef")) files++; f.delete(); }
    float same = kept / (float) max(1, kept + other);
    boolean ok = g.parts() >= (run == 2 ? 2 : 4) && files == g.parts() && outside == 0 && same > 0.98f && checks && (run != 2 || g.turned);
    println("[tapestry " + (run == 2 ? "turned hoop" : mode == 0 ? "one cloth" : "panels") + "] " + (g.turned ? "(turned) " : "") + g.parts() + " parts (" + g.cols + " x " + g.rows + "), " + files + " .jef, "
      + nf(100 * same, 1, 1) + " % of part stitches are stitches of the whole design, " + outside + " outside the hoop, machine checks " + checks
      + ", stitches " + nfc(partStitches) + " vs " + nfc(report.stitches) + (ok ? "  OK" : "  FAIL"));
    if (!ok) fails++;
  }
  // automatic direction: never more parts than either fixed direction
  P.set("tap.on", 1); P.set("m.hoop", 2); P.set("tap.w", 2000); P.set("tap.h", 300);      // a low, wide piece
  int[] counts = new int[3];
  P.set("tap.turn", 0);
  counts[0] = tapGrid(-210, -150, 210, 150).parts();                  // 420 x 300 mm on RE36b: 3 parts upright, 4 turned
  counts[1] = tapGrid(-210, -150, 210, 150, false).parts();
  counts[2] = tapGrid(-210, -150, 210, 150, true).parts();
  boolean autoOk = counts[0] == min(counts[1], counts[2]) && counts[1] != counts[2];
  println("[tapestry direction] automatic " + counts[0] + " parts, upright " + counts[1] + ", turned " + counts[2] + (autoOk ? "  OK" : "  FAIL"));
  if (!autoOk) fails++;
  P.set("tap.turn", 0); P.set("tap.on", 0); P.set("tap.mode", 0); P.set("m.hoop", 2); rebuild();
  return fails;
}

// Fine satin lines, simplification, hairy stitch, the prepare page.
int prepTests(String tmp) {
  int fails = 0;
  // a 0.6 mm satin line stays under 1 mm wide (pull compensation is held back on fine lines)
  ArrayList<PVector> l = new ArrayList<PVector>(), r = new ArrayList<PVector>();
  for (int i = 0; i <= 20; i++) { l.add(new PVector(i, 0.3f)); r.add(new PVector(i, -0.3f)); }
  SatinObject so = new SatinObject(l, r, 0, new SatinStyle(), true);
  float widest = 0;
  for (StitchBlock sb : so.stitch()) if (sb.kind == K_TOP) for (PVector p : sb.pts) widest = max(widest, 2 * abs(p.y));
  boolean fine = widest > 0.55f && widest < 1.0f;
  println("[fine satin] a 0.6 mm line is sewn " + nf(widest, 1, 2) + " mm wide" + (fine ? "  OK" : "  FAIL"));
  if (!fine) fails++;

  // simplification: 0 gives exactly the same stitches; 60 % gives fewer, and the report says so
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  P.set("m.simplify", 0); rebuild();
  ArrayList<PVector> s0 = needlePoints();
  P.set("m.simplify", 60); rebuild();
  int s60 = report.stitches;
  boolean said = false;
  for (String ln : report.lines) if (ln.startsWith(L("simplified "))) said = ln.contains("->");
  P.set("m.simplify", 0); rebuild();
  boolean same0 = needlePoints().equals(s0);
  boolean simpOk = same0 && s60 < s0.size() * 0.9f && said;
  println("[simplify] 0 % identical " + same0 + ", 60 %: " + s60 + " of " + s0.size() + " stitches, report says it " + said + (simpOk ? "  OK" : "  FAIL"));
  if (!simpOk) fails++;

  // fur fill: builds, the same twice, inside the shapes' bounds
  P.set("fill.mode", 16); rebuild();
  ArrayList<PVector> f1 = needlePoints();
  rebuild();
  boolean furSame = needlePoints().equals(f1);
  boolean furOk = furSame && report.stitches > 1000 && plan.problems.isEmpty();
  println("[fur] " + report.stitches + " stitches, deterministic " + furSame + (furOk ? "  OK" : "  FAIL"));
  if (!furOk) fails++;
  P.set("fill.mode", 0);

  // decorative line styles: each one sews, and differently from the plain line
  P.set("svg.strokeas", 1); rebuild();
  int plain = report.stitches;
  String decoLog = "";
  boolean decoOk = true;
  for (int k = 1; k <= 5; k++) {
    P.set("run.style", k); rebuild();
    decoLog += " " + k + ":" + report.stitches;
    if (report.stitches == plain || report.stitches == 0 || !plan.problems.isEmpty()) decoOk = false;
  }
  P.set("run.style", 0); P.set("svg.strokeas", 0); rebuild();
  println("[line styles] plain " + plain + "," + decoLog + (decoOk ? "  OK" : "  FAIL"));
  if (!decoOk) fails++;

  // outlines only: fills off, and the edge of shapes without a line sewn in their fill colour
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  P.set("svg.fills", 0); rebuild();
  int linesOnly = report.stitches, topFills = 0;
  P.set("svg.outline", 1); rebuild();
  int withOutlines = report.stitches;
  boolean noFill = true;
  for (Cmd c : plan.cmds) if (c.type == C_STITCH && c.kind == K_TOP && c.obj >= 0 && design.objects.get(c.obj) instanceof FillObject) noFill = false;
  P.set("svg.outline", 0); P.set("svg.fills", 1); rebuild();
  boolean outlineOk = withOutlines > linesOnly && noFill && plan.problems.isEmpty();
  println("[outlines] lines only " + linesOnly + " stitches, with the outlines of shapes without a line " + withOutlines + ", no fills sewn " + noFill + (outlineOk ? "  OK" : "  FAIL"));
  if (!outlineOk) fails++;

  // long & short: the lightest end found on a petal at every turn, and the shading sewn in shades
  boolean endsOk = true;
  for (int deg = 0; deg < 360; deg += 15) {
    ArrayList<PVector> petal = new ArrayList<PVector>();
    float a = radians(deg);
    for (float t = 0; t <= 1.001f; t += 0.02f) {             // flat base 6 mm wide at y=-8, pointed tip at y=-33
      float w = 3 * (1 - t) * (1 + 0.6f * sin(PI * t)), y = -8 - 25 * t;
      petal.add(new PVector(w, y));
    }
    for (float t = 1; t >= -0.001f; t -= 0.02f) { float w = 3 * (1 - t) * (1 + 0.6f * sin(PI * t)); petal.add(new PVector(-w, -8 - 25 * t)); }
    for (PVector p : petal) p.set(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
    ArrayList<ArrayList<PVector>> rr = new ArrayList<ArrayList<PVector>>(); rr.add(petal);
    float ax = shapeAxis(rr);
    int sign = lightEndSign(rr, ax, 0);
    PVector tip = new PVector(33 * sin(a), -33 * cos(a));
    if ((tip.x * cos(ax) + tip.y * sin(ax)) * sign <= 0) endsOk = false;
  }
  svgDoc = null; loadSvg(sketchPath("examples/flowers.svg"));
  P.set("fill.mode", 17); rebuild();
  int shades = 0;
  for (EmbThread t : design.threads) if (t.name.contains(" light ") || t.name.contains(" dark ")) shades++;
  boolean lsOk = endsOk && shades >= 6 && report.stitches > 3000 && plan.problems.isEmpty();
  println("[long & short] pointed end found at every turn " + endsOk + ", " + shades + " shades made, " + report.stitches + " stitches" + (lsOk ? "  OK" : "  FAIL"));
  if (!lsOk) fails++;
  P.set("fill.mode", 0); P.set("fill.anglemode", 1); rebuild();
  boolean along = report.stitches > 0 && plan.problems.isEmpty();
  P.set("fill.anglemode", 0); rebuild();
  println("[stitch direction] along each shape builds " + along + (along ? "  OK" : "  FAIL"));
  if (!along) fails++;

  // notes: an example opens with its notes in the interface's language; typed notes are kept in the project
  openProject(sketchPath("examples/18_flowers_long_and_short.stitchlab"));
  String keepLang = lang;
  lang = "ca"; String ca = currentNotes(); lang = "en"; String en = currentNotes(); lang = keepLang;
  boolean bilingual = ca.length() > 20 && en.length() > 20 && !ca.equals(en) && gui.P_groupIs("NOTES");
  notesFocus = true; key = 'x'; keyCode = 0; notesKey(); notesFocus = false;
  JSONObject sj = sessionJSON();
  boolean typed = projectNotes.endsWith("x") && notesByLang == null && sj.getString("notes", "").endsWith("x");
  resetEverything(); applySessionTo(sj, null);
  boolean kept = projectNotes.endsWith("x");
  resetEverything(); rebuild();
  boolean notesOk = bilingual && typed && kept;
  println("[notes] example opens on its notes in ca and en " + bilingual + ", typing keeps them " + typed + ", saved and read back " + kept + (notesOk ? "  OK" : "  FAIL"));
  if (!notesOk) fails++;

  // the EXAMPLES list in the top bar opens an example
  gui.goTo("DESIGN"); gui.draw();
  boolean button = false;
  for (Hit h : gui.hits) if (h.tag.equals("file:EXAMPLES ▾")) button = true;
  boolean exOk=galleryTest(button);
  if (!exOk) fails++;
  resetEverything(); projectPath = null; rebuild();

  // calibration sample: fits the smallest hoop, and the measurements give the right settings
  resetEverything(); P.set("gen.type", CAL_GEN); rebuild();
  boolean calFits = report.stitches > 2000 && report.maxX - report.minX < 130 && report.maxY - report.minY < 130 && plan.problems.isEmpty();
  float sp0 = P.f("fill.spacing"), sat0 = P.f("satin.pull"), fp0 = P.f("fill.pull");
  P.set("cal.best", 4); P.set("cal.sqw", 38.6f); P.set("cal.sqh", 39.2f); P.set("cal.sat3", 2.6f);
  int lines = calSuggestions().length;
  calApply(); rebuild();
  boolean calMath = lines == 4 && abs(P.f("fill.spacing") - sp0 / 1.1f) < 0.011f && abs(P.f("satin.pull") - (sat0 + 0.2f)) < 0.051f
    && abs(P.f("fill.pull") - (fp0 + 0.7f)) < 0.051f && abs(P.f("tap.shrink") - 2) < 0.051f && P.f("cal.sqw") == 0;
  boolean calOk = calFits && calMath;
  println("[calibration] sample " + nf(report.maxX - report.minX, 1, 1) + " x " + nf(report.maxY - report.minY, 1, 1) + " mm, fits every hoop " + calFits + ", suggestions applied right " + calMath + (calOk ? "  OK" : "  FAIL"));
  if (!calOk) fails++;
  resetEverything(); rebuild();

  // fewer thread cuts: fewer trims on the flowers, and every travel stitch lies under a later
  // stitch of a thread no lighter than its own
  openProject(sketchPath("examples/18_flowers_long_and_short.stitchlab"));
  P.set("m.fewtrims", 0); rebuild();
  int trims0 = report.trims;
  P.set("m.fewtrims", 1); rebuild();
  int trims1 = report.trims, travelPts = 0, uncovered = 0;
  float[] lumOf = new float[plan.threads.size()];
  for (int t = 0; t < lumOf.length; t++) { int rgb = plan.threads.get(t).rgb; lumOf[t] = (0.2126f * (rgb >> 16 & 255) + 0.7152f * (rgb >> 8 & 255) + 0.0722f * (rgb & 255)) / 255; }
  for (int i = 1; i < plan.cmds.size(); i++) {
    Cmd c = plan.cmds.get(i), pc = plan.cmds.get(i - 1);
    if (c.type != C_STITCH || c.kind != K_TRAVEL || pc.type != C_STITCH) continue;
    for (float t = 0.25f; t < 1; t += 0.25f) {
      float px = lerp(pc.x, c.x, t), py = lerp(pc.y, c.y, t);
      travelPts++;
      boolean hid = false;
      for (int k = i + 1; k < plan.cmds.size() && !hid; k++) {
        Cmd a = plan.cmds.get(k - 1), b = plan.cmds.get(k);
        if (a.type != C_STITCH || b.type != C_STITCH || b.kind == K_TRAVEL || lumOf[b.thread] > lumOf[c.thread] + 0.081f) continue;
        float vx = b.x - a.x, vy = b.y - a.y, len2 = vx * vx + vy * vy;
        float u = len2 < 1e-9f ? 0 : constrain(((px - a.x) * vx + (py - a.y) * vy) / len2, 0, 1);
        if (dist(px, py, a.x + u * vx, a.y + u * vy) < 0.8f) hid = true;
      }
      if (!hid) uncovered++;
    }
  }
  P.set("m.fewtrims", 0);
  boolean fewOk = trims1 < trims0 * 0.8f && plan.travelsHidden > 0 && uncovered <= travelPts / 100;
  println("[fewer cuts] flowers: " + trims0 + " -> " + trims1 + " trims, " + plan.travelsHidden + " hidden travels, " + uncovered + " of " + travelPts + " travel points not covered later" + (fewOk ? "  OK" : "  FAIL"));
  if (!fewOk) fails++;
  resetEverything(); rebuild();

  // pattern fills: pebbles, sashiko, scales, Truchet each sew, the same every time
  svgDoc = null; loadSvg(sketchPath("examples/svg_features.svg"));
  String patLog = ""; boolean patOk = true;
  for (int m = 21; m <= 24; m++) {
    P.set("fill.mode", m); rebuild();
    ArrayList<PVector> first = needlePoints(); int st1 = report.stitches;
    rebuild();
    boolean same = needlePoints().equals(first);
    patLog += " " + m + ":" + st1 + (same ? "" : "(differs)");
    if (st1 < 1500 || !same || !plan.problems.isEmpty()) patOk = false;
  }
  P.set("fill.mode", 0); rebuild();
  println("[pattern fills]" + patLog + (patOk ? "  OK" : "  FAIL"));
  if (!patOk) fails++;

  // the stitch-type filters (All, Solid, Open lines, Texture, Shading, favourites) all draw,
  // and every fill type has a family
  gui.goTo("FILL"); boolean filtersOk = gui.fillFamily.length >= gui.FILL_SHORT.length;
  try { for (int f = 0; f < gui.fillFilters.length; f++) { gui.fillFilter = f; gui.draw(); } } catch (Exception e) { filtersOk = false; e.printStackTrace(); }
  gui.fillFilter = 0;
  println("[stitch filters] every filter draws, " + gui.fillFamily.length + " families for " + gui.FILL_SHORT.length + " fill types" + (filtersOk ? "  OK" : "  FAIL"));
  if (!filtersOk) fails++;

  // ALL IN ONE page: the stitch tiles pick, the type's own settings follow
  gui.goTo("EASY"); gui.sel.clear(); gui.draw();
  boolean easyTile = gui.click("tile:16") && round(P.f("fill.mode")) == 16;
  gui.draw();
  boolean furRow = false, links = false;
  for (int sc = 0; sc <= 1600 && !furRow; sc += 200) {     // further down now that there are more tiles: scroll
    gui.scrollY = sc; gui.draw();
    for (Hit h : gui.hits) if (h.tag != null && h.tag.equals("param:fur.len")) furRow = true;
  }
  gui.scrollY = 0; gui.draw();
  for (int sc = 0; sc <= 1600 && !links; sc += 200) {      // the links are further down: scroll
    gui.scrollY = sc; gui.draw();
    for (Hit h : gui.hits) if (h.tag != null && h.tag.startsWith("easylink:")) links = true;
  }
  gui.scrollY = 0;
  P.set("fill.mode", 0); rebuild();
  boolean easyOk = easyTile && furRow && links;
  println("[all in one] tile " + easyTile + ", fur settings shown " + furRow + ", links " + links + (easyOk ? "  OK" : "  FAIL"));
  if (!easyOk) fails++;
  return fails;
}
