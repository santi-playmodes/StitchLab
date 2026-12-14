// ---- Large tapestry in parts (5 SIZE & PLACE > TAPESTRY) --------------------------------
// A design of any size, sewn hoop by hoop. The design is built whole, at its final
// size; its stitches are then cut into parts on a grid:
//
//   - Parts are as big as the hoop allows. Between two parts runs a seam; in "one
//     cloth" mode neighbouring parts overlap by MACHINE > Overlap between hoopings,
//     and the seam runs down the middle of that strip.
//   - The seam can be toothed: a zig-zag line instead of a straight one, so the
//     join does not show as a straight line across the work.
//   - The stitches of each side reach a little past the seam (Stitches overlap at
//     the seam), so no fabric shows between the parts.
//   - Stitches are cut, not shapes: rows of a fill continue on the same lattice and
//     angle in the next part. Small objects that fit inside one hooping are never
//     cut: they go whole to the part that holds their centre.
//   - One cloth: two registration crosses on every seam shared by two parts. The
//     earlier part sews them at its end (in a basting thread); the later part starts
//     by sewing the same crosses, then stops: they must fall on the ones already
//     sewn before the embroidery starts. A worksheet per part shows them at 1:1.
//   - Separate panels: each part on its own piece of cloth; the seam line is sewn
//     first in basting thread, as the line to join the panels along afterwards.
//   - Order: from the centre outwards (each part touches one already sewn), or row
//     by row in a zig-zag.
//   - Shrink compensation scales the whole design up a little, because dense
//     embroidery pulls the cloth in and the error adds up over many parts.
//
// Export writes for every part a .jef, a .dst, a worksheet and its machine check,
// plus a map of all parts (SVG in mm) and a text with the steps.

boolean tapOn() { return P.b("tap.on"); }

// Turning the tapestry on keeps the design as it is: its size becomes the
// tapestry's size (rounded up to the centimetre), to be changed from there.
void setTapestry(boolean on) {
  if (on && report != null && report.stitches > 0) {
    P.set("tap.w", constrain(ceil((report.maxX - report.minX) / 10) * 10, 100, 5000));
    P.set("tap.h", constrain(ceil((report.maxY - report.minY) / 10) * 10, 100, 5000));
    P.set("tap.size", 1);       // keep it exactly; "fit" then gives about the same size
  }
  gui.apply(P.get("tap.on"), on ? 1 : 0);
}

class TapGrid {
  int cols = 1, rows = 1;
  float sx, sy, pitchX, pitchY, ov, uw, uh, teeth, period, e;
  boolean panels;
  boolean turned;         // the hoop turned 90 degrees: parts are wide instead of tall
  Hoop hoop;
  int[] order;            // part numbers in sewing order (index = r * cols + c)
  int parts() { return cols * rows; }
  String name(int k) { return "" + (char) ('A' + (k / cols) % 26) + (k % cols + 1); }
  float tri(float u) { float f = u - floor(u); return f < 0.5f ? 4 * f - 1 : 3 - 4 * f; }   // -1..1
  // where seam c (between column c-1 and c, c = 1..cols-1) is at height y
  float seamX(int c, float y) { return sx + c * pitchX + ov / 2 + (teeth > 0 ? teeth * tri(y / period) : 0); }
  float seamY(int r, float x) { return sy + r * pitchY + ov / 2 + (teeth > 0 ? teeth * tri(x / period + 0.25f) : 0); }
  // is (x, y) inside part (r, c), its seams pushed out by grow
  boolean inCell(int r, int c, float x, float y, float grow) {
    if (c > 0 && x < seamX(c, y) - grow) return false;
    if (c < cols - 1 && x > seamX(c + 1, y) + grow) return false;
    if (r > 0 && y < seamY(r, x) - grow) return false;
    if (r < rows - 1 && y > seamY(r + 1, x) + grow) return false;
    return true;
  }
  int cellOf(float x, float y) {
    int c = 0, r = 0;
    while (c < cols - 1 && x > seamX(c + 1, y)) c++;
    while (r < rows - 1 && y > seamY(r + 1, x)) r++;
    return r * cols + c;
  }
  // the hooping of a part: the hoop's usable field, in design mm
  Rectangle2D tile(int k) {
    int r = k / cols, c = k % cols;
    return new Rectangle2D.Float(sx + c * pitchX, sy + r * pitchY, uw, uh);
  }
  PVector centre(int k) { Rectangle2D t = tile(k); return new PVector((float) t.getCenterX(), (float) t.getCenterY()); }
}

// The grid for a design spanning (x0, y0) - (x1, y1) mm. Hoop direction:
// automatic takes the one that gives fewer parts (upright when they tie).
TapGrid tapGrid(float x0, float y0, float x1, float y1) {
  int dir = P.i("tap.turn");
  if (dir == 1) return tapGrid(x0, y0, x1, y1, false);
  if (dir == 2) return tapGrid(x0, y0, x1, y1, true);
  TapGrid up = tapGrid(x0, y0, x1, y1, false), turned = tapGrid(x0, y0, x1, y1, true);
  return turned.parts() < up.parts() ? turned : up;
}
TapGrid tapGrid(float x0, float y0, float x1, float y1, boolean turn) {
  TapGrid g = new TapGrid();
  g.hoop = hoops[P.i("m.hoop")];
  g.panels = P.i("tap.mode") == 1;
  g.turned = turn && g.hoop.w != g.hoop.h;
  g.uw = (g.turned ? g.hoop.h : g.hoop.w) - 6; g.uh = (g.turned ? g.hoop.w : g.hoop.h) - 6;
  g.e = P.f("tap.seamover") / 2;
  g.ov = g.panels ? 0 : P.f("m.overlap");
  if (g.panels) { g.uw -= 2 * g.e + 1; g.uh -= 2 * g.e + 1; }      // the stitches past the seam must still fit
  g.teeth = g.panels || P.i("tap.seam") == 1 ? 0 : min(P.f("tap.teeth"), max(0, g.ov / 2 - g.e - 1));
  g.period = max(4, 4 * g.teeth);
  g.pitchX = g.uw - g.ov; g.pitchY = g.uh - g.ov;
  float dx = P.f("tap.dx"), dy = P.f("tap.dy");
  float W = x1 - x0, H = y1 - y0;
  g.cols = W + 2 * abs(dx) <= g.uw ? 1 : max(1, ceil((W + 2 * abs(dx) - g.ov) / g.pitchX));
  g.rows = H + 2 * abs(dy) <= g.uh ? 1 : max(1, ceil((H + 2 * abs(dy) - g.ov) / g.pitchY));
  float spanX = g.cols * g.pitchX + g.ov, spanY = g.rows * g.pitchY + g.ov;
  if (g.panels) { spanX = g.cols * g.uw; spanY = g.rows * g.uh; g.pitchX = g.uw; g.pitchY = g.uh; }
  g.sx = (x0 + x1) / 2 - spanX / 2 + (g.cols > 1 ? dx : 0);
  g.sy = (y0 + y1) / 2 - spanY / 2 + (g.rows > 1 ? dy : 0);
  // order: from the centre outwards (each part next to one already sewn), or rows in a zig-zag
  int n = g.parts();
  g.order = new int[n];
  if (P.i("tap.order") == 1) {
    int k = 0;
    for (int r = 0; r < g.rows; r++) for (int i = 0; i < g.cols; i++) g.order[k++] = r * g.cols + (r % 2 == 0 ? i : g.cols - 1 - i);
  } else {
    float cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
    boolean[] done = new boolean[n];
    int first = g.cellOf(cx, cy);
    g.order[0] = first; done[first] = true;
    for (int k = 1; k < n; k++) {
      int best = -1; float bd = Float.MAX_VALUE;
      for (int q = 0; q < n; q++) if (!done[q]) {
        int r = q / g.cols, c = q % g.cols;
        boolean touches = (c > 0 && done[q - 1]) || (c < g.cols - 1 && done[q + 1]) || (r > 0 && done[q - g.cols]) || (r < g.rows - 1 && done[q + g.cols]);
        if (!touches) continue;
        float d = PVector.dist(g.centre(q), new PVector(cx, cy));
        if (d < bd) { bd = d; best = q; }
      }
      g.order[k] = best; done[best] = true;
    }
  }
  return g;
}

// The grid of the current design (null before the first build).
TapGrid currentGrid() {
  if (report == null || report.stitches == 0) return null;
  float s = 1 + P.f("tap.shrink") / 100;
  return tapGrid(report.minX * s, report.minY * s, report.maxX * s, report.maxY * s);
}

// Two crosses on every seam shared by parts a and b (a's row/column next to b's),
// on the seam line, at a quarter and three quarters of the part of the seam the
// design covers.
ArrayList<PVector> seamCrosses(TapGrid g, int a, int b) {
  ArrayList<PVector> out = new ArrayList<PVector>();
  int ra = a / g.cols, ca = a % g.cols, rb = b / g.cols, cb = b % g.cols;
  float s = 1 + P.f("tap.shrink") / 100;
  float x0 = report.minX * s, x1 = report.maxX * s, y0 = report.minY * s, y1 = report.maxY * s;
  if (ra == rb && abs(ca - cb) == 1) {
    int c = max(ca, cb);
    float lo = max(y0, g.sy + ra * g.pitchY + g.ov / 2 + 8), hi = min(y1, g.sy + ra * g.pitchY + g.uh - g.ov / 2 - 8);
    if (hi - lo < 10) { lo = g.sy + ra * g.pitchY + 10; hi = g.sy + ra * g.pitchY + g.uh - 10; }
    for (float t : new float[] {0.25f, 0.75f}) { float y = lerp(lo, hi, t); out.add(new PVector(g.seamX(c, y), y)); }
  } else if (ca == cb && abs(ra - rb) == 1) {
    int r = max(ra, rb);
    float lo = max(x0, g.sx + ca * g.pitchX + g.ov / 2 + 8), hi = min(x1, g.sx + ca * g.pitchX + g.uw - g.ov / 2 - 8);
    if (hi - lo < 10) { lo = g.sx + ca * g.pitchX + 10; hi = g.sx + ca * g.pitchX + g.uw - 10; }
    for (float t : new float[] {0.25f, 0.75f}) { float x = lerp(lo, hi, t); out.add(new PVector(x, g.seamY(r, x))); }
  }
  return out;
}

ArrayList<PVector> crossPath(PVector m, float dx, float dy) {
  float a = 3;
  ArrayList<PVector> p = new ArrayList<PVector>();
  float[][] v = {{0, 0}, {-a, 0}, {a, 0}, {0, 0}, {0, -a}, {0, a}, {0, 0}};
  for (float[] q : v) p.add(new PVector(m.x + q[0] + dx, m.y + q[1] + dy));
  return p;
}

// A part's objects: precomputed stitch blocks, moved to the part's hoop centre.
class BlocksObject extends EmbObject {
  ArrayList<StitchBlock> blocks;
  float w = 0.38f;
  float weight() { return w; }
  BlocksObject(ArrayList<StitchBlock> blocks) { this.blocks = blocks; }
  ArrayList<StitchBlock> stitch() {
    ArrayList<StitchBlock> out = new ArrayList<StitchBlock>();
    for (StitchBlock b : blocks) {
      StitchBlock c = new StitchBlock(b.thread, b.kind, new ArrayList<PVector>());
      for (PVector p : b.pts) c.pts.add(p.copy());
      c.join = b.join; c.reversible = b.reversible; c.weight = b.weight;
      out.add(c);
    }
    return out;
  }
}

StitchBlock blockLike(StitchBlock b, ArrayList<PVector> pts) {
  StitchBlock c = new StitchBlock(b.thread, b.kind, pts);
  c.join = b.join; c.reversible = b.reversible; c.weight = b.weight;
  return c;
}

// The part of the blocks inside part (r, c): every stitch whose middle is inside
// (seams pushed out by the overlap) is kept; a short gap is sewn across along the
// seam, a long one starts a new block.
ArrayList<StitchBlock> cutBlocks(ArrayList<StitchBlock> in, TapGrid g, int r, int c, float dx, float dy) {
  ArrayList<StitchBlock> out = new ArrayList<StitchBlock>();
  for (StitchBlock b : in) {
    ArrayList<PVector> cur = null;
    PVector lastIn = null;
    for (int i = 1; i < b.pts.size(); i++) {
      PVector p = b.pts.get(i - 1), q = b.pts.get(i);
      boolean keep = g.inCell(r, c, (p.x + q.x) / 2, (p.y + q.y) / 2, g.e);
      if (!keep) continue;
      PVector pp = new PVector(p.x + dx, p.y + dy), qq = new PVector(q.x + dx, q.y + dy);
      if (cur != null && lastIn != null && (lastIn.x != pp.x || lastIn.y != pp.y)) {
        // a gap: sew across it if short and along the seam, else start again
        boolean across = PVector.dist(lastIn, pp) <= 4 && g.inCell(r, c, (lastIn.x + pp.x) / 2 - dx, (lastIn.y + pp.y) / 2 - dy, g.e + 1);
        if (!across) { if (cur.size() >= 2) out.add(blockLike(b, cur)); cur = null; }
      }
      if (cur == null) { cur = new ArrayList<PVector>(); cur.add(pp); }
      else if (lastIn == null || lastIn.x != pp.x || lastIn.y != pp.y) cur.add(pp);
      cur.add(qq);
      lastIn = qq;
    }
    if (cur != null && cur.size() >= 2) out.add(blockLike(b, cur));
  }
  return out;
}

ArrayList<StitchBlock> movedBlocks(ArrayList<StitchBlock> in, float dx, float dy) {
  ArrayList<StitchBlock> out = new ArrayList<StitchBlock>();
  for (StitchBlock b : in) {
    ArrayList<PVector> pts = new ArrayList<PVector>();
    for (PVector p : b.pts) pts.add(new PVector(p.x + dx, p.y + dy));
    out.add(blockLike(b, pts));
  }
  return out;
}

class TapPart {
  int index, cell;
  String name;
  Design design;
  StitchPlan plan;
  Report report;
  PVector centre;
}

// Every part as a design of its own, in sewing order.
ArrayList<TapPart> tapParts(TapGrid g) {
  ArrayList<TapPart> parts = new ArrayList<TapPart>();
  float s = 1 + P.f("tap.shrink") / 100;
  // the whole design's stitches, once, in design mm (scaled for shrinking)
  ArrayList<ArrayList<StitchBlock>> all = new ArrayList<ArrayList<StitchBlock>>();
  int[] whole = new int[design.objects.size()];
  for (int i = 0; i < design.objects.size(); i++) {
    EmbObject o = design.objects.get(i);
    ArrayList<StitchBlock> bl = new ArrayList<StitchBlock>();
    whole[i] = -1;
    if (!o.off) {
      for (StitchBlock b : o.stitch()) {
        if (b.pts.size() < 2) continue;
        ArrayList<PVector> pts = new ArrayList<PVector>();
        for (PVector p : b.pts) pts.add(new PVector(p.x * s, p.y * s));
        StitchBlock c = blockLike(b, pts); c.weight = o.weight();
        bl.add(c);
      }
      // small enough for one hooping: never cut, it goes to the part holding its centre
      float ax = Float.MAX_VALUE, ay = Float.MAX_VALUE, bx = -Float.MAX_VALUE, by = -Float.MAX_VALUE;
      for (StitchBlock b : bl) for (PVector p : b.pts) { ax = min(ax, p.x); ay = min(ay, p.y); bx = max(bx, p.x); by = max(by, p.y); }
      if (!bl.isEmpty()) {
        int k = g.cellOf((ax + bx) / 2, (ay + by) / 2);
        Rectangle2D t = g.tile(k);
        float m = 0.5f;
        boolean inside = ax >= t.getMinX() + m && bx <= t.getMaxX() - m && ay >= t.getMinY() + m && by <= t.getMaxY() - m;
        boolean crosses = false;
        for (int q = 0; q < g.parts() && !crosses; q++) if (q != k) {
          int r = q / g.cols, c = q % g.cols;
          for (StitchBlock b : bl) { for (PVector p : b.pts) if (g.inCell(r, c, p.x, p.y, -0.01f)) { crosses = true; break; } if (crosses) break; }
        }
        if (inside || !crosses) whole[i] = k;
      }
    }
    all.add(bl);
  }
  boolean[] sewn = new boolean[g.parts()];
  for (int n = 0; n < g.parts(); n++) {
    int k = g.order[n], r = k / g.cols, c = k % g.cols;
    TapPart tp = new TapPart();
    tp.index = n; tp.cell = k; tp.name = g.name(k);
    Rectangle2D t = g.tile(k);
    tp.centre = g.panels ? new PVector((float) t.getCenterX(), (float) t.getCenterY()) : g.centre(k);
    float dx = -tp.centre.x, dy = -tp.centre.y;
    Design part = new Design(g.hoop);
    part.threads.addAll(design.threads);
    int reg = part.thread(0xffaaa294, L("registration (basting)"));   // a mid grey: visible on the worksheet and on light cloth
    // neighbours
    int[] nb = {c > 0 ? k - 1 : -1, c < g.cols - 1 ? k + 1 : -1, r > 0 ? k - g.cols : -1, r < g.rows - 1 ? k + g.cols : -1};
    if (g.panels) {
      // the seam lines of this panel, first, as the line to join the panels along
      ArrayList<PVector> edge = new ArrayList<PVector>();
      float l = (float) t.getMinX(), rr = (float) t.getMaxX(), tp0 = (float) t.getMinY(), bt = (float) t.getMaxY();
      edge.add(new PVector(l + dx, tp0 + dy)); edge.add(new PVector(rr + dx, tp0 + dy)); edge.add(new PVector(rr + dx, bt + dy)); edge.add(new PVector(l + dx, bt + dy)); edge.add(new PVector(l + dx, tp0 + dy));
      RunStyle bs = new RunStyle(); bs.len = 3;
      RunObject ro = new RunObject(edge, reg, bs); ro.step = "seam line";
      part.add(ro, -2000000);
    } else {
      // crosses on the seams with parts already sewn: sewn first, then a stop
      for (int q : nb) if (q >= 0 && sewn[q]) for (PVector m : seamCrosses(g, k, q)) {
        RunStyle bs = new RunStyle(); bs.len = 1.5f;
        RunObject ro = new RunObject(crossPath(m, dx, dy), reg, bs); ro.step = "registration check";
        part.add(ro, -2000000);
      }
    }
    for (int i = 0; i < design.objects.size(); i++) {
      EmbObject o = design.objects.get(i);
      if (all.get(i).isEmpty()) continue;
      ArrayList<StitchBlock> mine = whole[i] >= 0 ? (whole[i] == k ? movedBlocks(all.get(i), dx, dy) : new ArrayList<StitchBlock>()) : cutBlocks(all.get(i), g, r, c, dx, dy);
      if (mine.isEmpty()) continue;
      BlocksObject bo = new BlocksObject(mine);
      bo.thread = o.thread; bo.layer = o.layer; bo.stopBefore = o.stopBefore; bo.src = o.src; bo.step = o.step; bo.w = o.weight();
      part.objects.add(bo);
    }
    if (!g.panels) {
      // crosses for the parts still to come: sewn last, on top
      for (int q : nb) if (q >= 0 && !sewn[q]) for (PVector m : seamCrosses(g, k, q)) {
        RunStyle bs = new RunStyle(); bs.len = 1.5f;
        RunObject ro = new RunObject(crossPath(m, dx, dy), reg, bs); ro.step = "registration for the next part";
        part.add(ro, 2000000);
      }
    }
    if (g.turned) turnPart(part);
    tp.design = part;
    sewn[k] = true;
    parts.add(tp);
  }
  return parts;
}

// The hoop turned 90 degrees: the part's stitches are turned a quarter turn
// clockwise into the hoop (the top of the design goes to the right of the hoop).
PVector turned(PVector p) { return new PVector(-p.y, p.x); }
void turnPart(Design part) {
  for (EmbObject o : part.objects) {
    if (o instanceof BlocksObject) for (StitchBlock b : ((BlocksObject) o).blocks) for (int i = 0; i < b.pts.size(); i++) b.pts.set(i, turned(b.pts.get(i)));
    else if (o instanceof RunObject) { ArrayList<PVector> p = ((RunObject) o).path; for (int i = 0; i < p.size(); i++) p.set(i, turned(p.get(i))); }
  }
}

// Export every part. Returns the base path, or null.
String tapestryExport() {
  rebuild();
  TapGrid g = currentGrid();
  if (g == null) { status = L("Nothing to sew"); return null; }
  new File(sketchPath("exports")).mkdirs();
  String stem = P.i("gen.type") == SVG_GEN && svgDoc != null ? svgDoc.name.replaceAll("(?i)\\.svg$", "") : generators[P.i("gen.type")].name() + "_s" + P.i("gen.seed");
  String base = sketchPath("exports/" + stem.toLowerCase().replace(' ', '_') + "_tapestry");
  ArrayList<TapPart> parts = tapParts(g);
  ArrayList<String> written = new ArrayList<String>();      // this export's files, taken away again if a part is refused
  ArrayList<String> steps = new ArrayList<String>(), check = new ArrayList<String>();
  int total = 0; float secs = 0;
  boolean allOk = true;
  for (TapPart tp : parts) {
    tp.plan = new Planner().plan(tp.design);
    Validator v = new Validator(); v.large = false;
    tp.report = v.check(tp.plan, g.hoop);
    String pb = base + "_" + nf(tp.index + 1, 2) + "_" + tp.name;
    try {
      written.add(pb + ".jef"); written.add(pb + ".dst"); written.add(pb + "_worksheet.svg");
      writeJef(pb + ".jef", tp.plan, g.hoop, tp.report);
      writeDst(pb + ".dst", tp.plan, tp.report);
      writeWorksheet(pb + "_worksheet.svg", tp.plan, g.hoop, new File(pb).getName(), tp.report);
    } catch (Exception e) {
      // one part refused: take away the parts already written, so no half tapestry is left
      for (String w : written) new File(w).delete();
      status = L("Export refused: ") + L("part") + " " + (tp.index + 1) + " (" + tp.name + "): " + e.getMessage();
      return null;
    }
    ArrayList<String> mc = machineCheck(pb, tp.plan, g.hoop);
    boolean ok = true;
    for (String l : mc) if (l.startsWith("!")) ok = false;
    allOk &= ok;
    total += tp.report.stitches; secs += tp.report.seconds;
    check.add((ok ? "OK  " : "!  ") + L("Part") + " " + (tp.index + 1) + " (" + tp.name + "): " + nfc(tp.report.stitches) + " " + L("stitches") + ", " + minutes(tp.report.seconds));
    if (!ok) for (String l : mc) if (l.startsWith("!")) check.add("!     " + l.substring(1).trim());
  }
  // the map and the steps
  writeTapestryMap(base + "_map.svg", g, parts);
  steps.add(L("Tapestry in ") + parts.size() + L(" parts (") + g.cols + " x " + g.rows + "), " + L("hoop ") + g.hoop.name.replaceAll("\\s+", " ") + ", " + nfc(total) + " " + L("stitches") + ", " + L("about ") + minutes(secs) + L(" of sewing, plus re-hooping."));
  if (g.turned) steps.add(L("The hoop is turned 90 degrees: hoop the cloth turned a quarter turn clockwise, with the top of the design towards the right side of the hoop. The worksheets show each part as it sits in the hoop."));
  steps.add(L("Size ") + nf((report.maxX - report.minX) * (1 + P.f("tap.shrink") / 100), 1, 0) + " x " + nf((report.maxY - report.minY) * (1 + P.f("tap.shrink") / 100), 1, 0) + " mm. " + L("Map: ") + new File(base + "_map.svg").getName());
  steps.add("");
  if (g.panels) {
    steps.add(L("Separate panels: cut one piece of cloth per part, at least the hoop's size plus a margin."));
    steps.add(L("Each panel starts by sewing its seam line in basting thread; the embroidery reaches a little past it."));
    steps.add(L("Afterwards join the panels right sides together along those lines, and remove the basting."));
  } else {
    steps.add(L("One cloth, re-hooped part by part. Use a firm stabiliser all over (or float the cloth on an adhesive one), and the same tension every time."));
    steps.add(L("Every part ends with crosses (in basting thread) where the next parts will go. Every part after the first starts with the same crosses: hoop so that the printed crosses of its worksheet fall on the sewn ones, move the design with the machine's position keys until the needle falls on the centre of the first cross, sew the crosses, check they fall on the old ones (the machine stops), then go on."));
    steps.add(L("Basting thread: a light thread, or water-soluble thread, since some crosses end up under the embroidery."));
    steps.add(L("Before the whole tapestry, sew the first two parts as a test, and check the seam."));
  }
  steps.add("");
  for (TapPart tp : parts) {
    PVector cc = tp.centre;
    steps.add(L("Part") + " " + (tp.index + 1) + " (" + tp.name + "): " + L("hoop centre at ") + nf(cc.x, 1, 1) + ", " + nf(cc.y, 1, 1) + L(" mm from the design centre; ") + nfc(tp.report.stitches) + " " + L("stitches") + ", " + minutes(tp.report.seconds) + ", " + (tp.plan.spools.size()) + " " + L("threads (in the order of the worksheet)"));
  }
  saveStrings(base + "_steps.txt", steps.toArray(new String[0]));
  machineCheck = new ArrayList<String>();
  machineCheck.add("i  " + L("Tapestry: ") + parts.size() + L(" parts, each with its .jef, .dst and worksheet; a map and the steps (.txt)"));
  machineCheck.addAll(check);
  machineCheck.add("i  " + L("Not yet confirmed on a real machine: sew the first two parts as a test."));
  machineCheckOpen = !selftesting;
  status = L("Written ") + parts.size() + L(" parts of the tapestry to the exports folder: ") + new File(base).getName() + "_01...";
  println(status);
  return base;
}

// All the parts on one page, in mm: stitches thin, hoopings dashed, seams, names and order.
void writeTapestryMap(String path, TapGrid g, ArrayList<TapPart> parts) {
  float s = 1 + P.f("tap.shrink") / 100;
  float x0 = min(report.minX * s, g.sx) - 20, y0 = min(report.minY * s, g.sy) - 20;
  float x1 = max(report.maxX * s, g.sx + (g.cols - 1) * g.pitchX + g.uw) + 20, y1 = max(report.maxY * s, g.sy + (g.rows - 1) * g.pitchY + g.uh) + 20;
  ArrayList<String> o = new ArrayList<String>();
  o.add("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + nfp(x1 - x0) + "mm\" height=\"" + nfp(y1 - y0) + "mm\" viewBox=\"" + nfp(x0) + " " + nfp(y0) + " " + nfp(x1 - x0) + " " + nfp(y1 - y0) + "\">");
  o.add("<rect x=\"" + nfp(x0) + "\" y=\"" + nfp(y0) + "\" width=\"" + nfp(x1 - x0) + "\" height=\"" + nfp(y1 - y0) + "\" fill=\"#f4f1ea\"/>");
  // the stitches, faint
  StringBuilder d = null; int th = 0;
  for (Cmd c : plan.cmds) {
    if (c.type == C_STITCH) { if (d == null) { d = new StringBuilder("M"); th = c.thread; } else d.append(" L"); d.append(nfp(c.x * s)).append(' ').append(nfp(c.y * s)); }
    else if (d != null) { o.add("<path d=\"" + d + "\" fill=\"none\" stroke=\"#" + hex(plan.threads.get(th).rgb, 6) + "\" stroke-width=\"0.35\" opacity=\"0.55\"/>"); d = null; }
  }
  if (d != null) o.add("<path d=\"" + d + "\" fill=\"none\" stroke=\"#" + hex(plan.threads.get(th).rgb, 6) + "\" stroke-width=\"0.35\" opacity=\"0.55\"/>");
  // hoopings and seams
  for (int k = 0; k < g.parts(); k++) {
    Rectangle2D t = g.tile(k);
    o.add("<rect x=\"" + nfp((float) t.getX()) + "\" y=\"" + nfp((float) t.getY()) + "\" width=\"" + nfp((float) t.getWidth()) + "\" height=\"" + nfp((float) t.getHeight()) + "\" fill=\"none\" stroke=\"#3a6fb0\" stroke-width=\"0.5\" stroke-dasharray=\"4 3\"/>");
  }
  for (String seam : seamPaths(g, 1)) o.add("<path d=\"" + seam + "\" fill=\"none\" stroke=\"#e07020\" stroke-width=\"0.8\"/>");
  for (TapPart tp : parts) {
    PVector c = g.centre(tp.cell);
    if (g.panels) { Rectangle2D t = g.tile(tp.cell); c = new PVector((float) t.getCenterX(), (float) t.getCenterY()); }
    o.add("<circle cx=\"" + nfp(c.x) + "\" cy=\"" + nfp(c.y) + "\" r=\"9\" fill=\"#ffffff\" stroke=\"#3a6fb0\" stroke-width=\"0.8\"/>");
    o.add("<text x=\"" + nfp(c.x) + "\" y=\"" + nfp(c.y + 3) + "\" font-size=\"8\" text-anchor=\"middle\" font-family=\"sans-serif\" fill=\"#203040\">" + (tp.index + 1) + "</text>");
    o.add("<text x=\"" + nfp(c.x) + "\" y=\"" + nfp(c.y + 16) + "\" font-size=\"5\" text-anchor=\"middle\" font-family=\"sans-serif\" fill=\"#203040\">" + tp.name + "</text>");
  }
  o.add("</svg>");
  saveStrings(path, o.toArray(new String[0]));
}

// The seams as SVG path data (design mm), sampled every `step` mm.
ArrayList<String> seamPaths(TapGrid g, float step) {
  ArrayList<String> out = new ArrayList<String>();
  float yTop = g.sy, yBot = g.sy + (g.rows - 1) * g.pitchY + g.uh, xL = g.sx, xR = g.sx + (g.cols - 1) * g.pitchX + g.uw;
  for (int c = 1; c < g.cols; c++) {
    StringBuilder d = new StringBuilder();
    for (float y = yTop; y <= yBot; y += step) d.append(d.length() == 0 ? "M" : " L").append(nfp(g.seamX(c, y))).append(' ').append(nfp(y));
    out.add(d.toString());
  }
  for (int r = 1; r < g.rows; r++) {
    StringBuilder d = new StringBuilder();
    for (float x = xL; x <= xR; x += step) d.append(d.length() == 0 ? "M" : " L").append(nfp(x)).append(' ').append(nfp(g.seamY(r, x)));
    out.add(d.toString());
  }
  return out;
}

// On the preview: the hoopings dashed, the seams, and each part's number in sewing order.
void drawTapestryGrid() {
  if (!(tapOn() || tooBigForHoop())) return;
  TapGrid g = currentGrid();
  if (g == null || g.parts() < 2) return;
  float s = 1 + P.f("tap.shrink") / 100;
  float sc = preview.scale / s;     // the preview shows the design unscaled: draw the grid shrunk back
  textSize(12);
  for (int k = 0; k < g.parts(); k++) {
    Rectangle2D t = g.tile(k);
    float ax = preview.ox + (float) t.getMinX() * sc, ay = preview.oy + (float) t.getMinY() * sc;
    float bw = (float) t.getWidth() * sc, bh = (float) t.getHeight() * sc;
    stroke(90, 140, 220, 160); strokeWeight(1); noFill();
    for (float q = 0; q < bw; q += 10) { line(ax + q, ay, ax + min(q + 5, bw), ay); line(ax + q, ay + bh, ax + min(q + 5, bw), ay + bh); }
    for (float q = 0; q < bh; q += 10) { line(ax, ay + q, ax, ay + min(q + 5, bh)); line(ax + bw, ay + q, ax + bw, ay + min(q + 5, bh)); }
  }
  stroke(235, 120, 40); strokeWeight(1.5f); noFill();
  float yTop = g.sy, yBot = g.sy + (g.rows - 1) * g.pitchY + g.uh, xL = g.sx, xR = g.sx + (g.cols - 1) * g.pitchX + g.uw;
  float stepMm = max(0.5f, 2 / sc);
  for (int c = 1; c < g.cols; c++) { beginShape(); for (float y = yTop; y <= yBot; y += stepMm) vertex(preview.ox + g.seamX(c, y) * sc, preview.oy + y * sc); endShape(); }
  for (int r = 1; r < g.rows; r++) { beginShape(); for (float x = xL; x <= xR; x += stepMm) vertex(preview.ox + x * sc, preview.oy + g.seamY(r, x) * sc); endShape(); }
  noStroke();
  for (int n = 0; n < g.parts(); n++) {
    int k = g.order[n];
    Rectangle2D t = g.tile(k);
    float cx = preview.ox + (float) t.getCenterX() * sc, cy = preview.oy + (float) t.getCenterY() * sc;
    fill(255, 255, 255, 220); ellipse(cx, cy, 30, 30);
    fill(40, 60, 90); textAlign(CENTER); textSize(13); text(n + 1, cx, cy + 1); textSize(9); text(g.name(k), cx, cy + 11); textAlign(LEFT);
  }
}

// A line for the report: how many parts, and the time.
String tapestryLine() {
  TapGrid g = currentGrid();
  if (g == null || g.parts() < 2) return null;
  return L("tapestry: ") + g.parts() + L(" parts (") + g.cols + " x " + g.rows + L(") of the hoop ") + g.hoop.name.replaceAll("\\s+", " ") + (g.turned ? L(" turned 90 degrees") : "") + L(", plus about 10 min to re-hoop each");
}
