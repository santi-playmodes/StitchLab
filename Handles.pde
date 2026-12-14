// ---- Transform handles on the preview ------------------------------------------
// With the TRANSFORM tab open, a box with handles surrounds what the tab changes:
// the selected shapes (or objects), else the layer chosen in the banner, else
// the whole design. Drag inside to move, a corner to scale, the round handle
// above to rotate (Shift: steps of 15 degrees). The values land in the same
// TRANSFORM settings the sliders show; the design is rebuilt on release.
// "FIT TO HOOP" scales and centres the same target to fill the sewing field.

class XfTarget {
  HashMap<String, Float> m;    // null: the whole design (the sliders' own values)
  AffineTransform outer;       // linear part of the transforms above this level
  float scale, rot, mx, my;    // values when the drag started
  double px, py;               // where its own transform turns about, in hoop mm (several shapes: a group)
}

// The point a shape's own TRANSFORM turns about, in hoop mm: its centre, moved
// by its own move, then carried by its layer's and the whole design's transforms
// (the same steps as the SVG generator's).
double[] itemPivot(SvgItem it) {
  Rectangle2D ib = svgFin.createTransformedShape(it.bounds).getBounds2D();
  double[] c = {ib.getCenterX() + xfValue(it.over, "xf.mx"), ib.getCenterY() + xfValue(it.over, "xf.my")};
  SvgLayer l = gui.layerOf(it);
  if (l != null) {
    Rectangle2D lb = null;
    for (SvgItem o : l.items) { Rectangle2D b = svgFin.createTransformedShape(o.bounds).getBounds2D(); if (lb == null) lb = b; else lb.add(b); }
    xfFrom(l.over, lb.getCenterX(), lb.getCenterY()).transform(c, 0, c, 0, 1);
  }
  xfFrom(null, 0, 0).transform(c, 0, c, 0, 1);
  return c;
}

// Several targets scaled by f and turned by a (radians) as one group about (gx, gy):
// each keeps its own scale / turn, and its pivot moves to where the group puts it.
void groupTransform(ArrayList<XfTarget> ts, double gx, double gy, float f, float a) {
  if (ts.size() < 2) return;
  for (XfTarget t : ts) {
    double dx = t.px - gx, dy = t.py - gy;
    double nx = gx + f * (dx * Math.cos(a) - dy * Math.sin(a)), ny = gy + f * (dx * Math.sin(a) + dy * Math.cos(a));
    double[] v = {nx - t.px, ny - t.py};
    try { t.outer.createInverse().deltaTransform(v, 0, v, 0, 1); } catch (Exception e) { }
    xfSet(t, "xf.mx", t.mx + (float) v[0]);
    xfSet(t, "xf.my", t.my + (float) v[1]);
  }
}

final float HANDLE = 7, ROT_GAP = 26;
int xfMode = -1;               // -1 none, 0 move, 1 scale, 2 rotate
float xfPressX, xfPressY;
float[] xfBox;                 // screen box at drag start: x0, y0, x1, y1
ArrayList<XfTarget> xfTargets;

// On any tab while shapes (or objects) are selected; for a layer or the whole
// design only on the SIZE & PLACE (TRANSFORM) page.
boolean transformPage() { return P.groups.get(gui.group).equals("TRANSFORM") && gui.search.length() == 0; }
boolean handlesOn() {
  if (plan == null || gui.paletteFor != NO_PAINT || menuOpen()) return false;
  return transformPage() || !gui.picks().isEmpty();
}

float xfGet(XfTarget t, String id) { return xfValue(t.m, id); }
void xfSet(XfTarget t, String id, float v) {
  Param p = P.get(id);
  float s = P.snap(p, v);
  if (t.m == null) p.v = s; else if (s == p.def) t.m.remove(id); else t.m.put(id, s);
}

// What the handles act on now (same rule as the tab: shapes, else layer, else all).
ArrayList<XfTarget> currentTargets() {
  ArrayList<XfTarget> out = new ArrayList<XfTarget>();
  AffineTransform whole = linearOf(xfFrom(null, 0, 0));
  ArrayList<Gui.Pick> ks = gui.picks();
  if (!ks.isEmpty()) {
    int n = 0;
    for (Gui.Pick k : ks) {
      XfTarget t = new XfTarget();
      t.m = k.over;
      t.outer = new AffineTransform(whole);
      if (k.item != null) {
        SvgLayer l = gui.layerOf(k.item); if (l != null) t.outer.concatenate(linearOf(xfFrom(l.over, 0, 0)));
        double[] c = itemPivot(k.item); t.px = c[0]; t.py = c[1];
      } else if (n < objSel.size() && objSel.get(n) < objShapes.size() && objShapes.get(objSel.get(n)) != null) {
        Rectangle2D b = objShapes.get(objSel.get(n)).getBounds2D(); t.px = b.getCenterX(); t.py = b.getCenterY();
      }
      n++;
      out.add(t);
    }
  } else if (svgActive() && gui.editLayer() != null) {
    XfTarget t = new XfTarget();
    t.m = gui.editLayer().over; t.outer = whole;
    out.add(t);
  } else {
    XfTarget t = new XfTarget();
    t.m = null; t.outer = new AffineTransform();
    out.add(t);
  }
  return out;
}

AffineTransform linearOf(AffineTransform a) {
  return new AffineTransform(a.getScaleX(), a.getShearY(), a.getShearX(), a.getScaleY(), 0, 0);
}

// Bounds of the target in hoop mm, as sewn now.
Rectangle2D targetBox() {
  Rectangle2D box = null;
  ArrayList<Gui.Pick> ks = gui.picks();
  if (svgActive()) {
    ArrayList<SvgItem> items = new ArrayList<SvgItem>();
    if (!ks.isEmpty()) { for (Gui.Pick k : ks) if (k.item != null) items.add(k.item); }
    else if (gui.editLayer() != null) items.addAll(gui.editLayer().items);
    else if (report != null && report.stitches > 0)        // the whole design: as sewn (copies included)
      return new Rectangle2D.Float(report.minX, report.minY, report.maxX - report.minX, report.maxY - report.minY);
    else for (SvgLayer l : svgDoc.layers) if (l.on) items.addAll(l.items);
    for (SvgItem it : items) {
      if (it.removed || it.xf == null) continue;
      Rectangle2D b = it.xf.createTransformedShape(it.path).getBounds2D();
      if (it.stroke != NO_PAINT) { double m = it.strokeW * Math.sqrt(Math.abs(it.xf.getDeterminant())) / 2; b.setRect(b.getX() - m, b.getY() - m, b.getWidth() + 2 * m, b.getHeight() + 2 * m); }
      if (box == null) box = b; else box.add(b);
    }
  } else if (objSel.size() > 0) {
    for (int i : objSel) if (i < objShapes.size() && objShapes.get(i) != null) {
      Rectangle2D b = objShapes.get(i).getBounds2D();
      if (box == null) box = b; else box.add(b);
    }
  } else if (report != null && report.stitches > 0) {
    box = new Rectangle2D.Float(report.minX, report.minY, report.maxX - report.minX, report.maxY - report.minY);
  }
  return box;
}

float[] screenBox() {
  Rectangle2D b = targetBox();
  if (b == null) return null;
  return new float[] {preview.ox + (float) b.getMinX() * preview.scale, preview.oy + (float) b.getMinY() * preview.scale,
    preview.ox + (float) b.getMaxX() * preview.scale, preview.oy + (float) b.getMaxY() * preview.scale};
}

// 0 move, 1 scale (corner), 2 rotate, -1 nothing
int handleAt(float x, float y) {
  float[] b = screenBox();
  if (b == null) return -1;
  float cx = (b[0] + b[2]) / 2;
  if (dist(x, y, cx, b[1] - ROT_GAP) < HANDLE + 3) return 2;
  float[][] cs = {{b[0], b[1]}, {b[2], b[1]}, {b[0], b[3]}, {b[2], b[3]}};
  for (float[] c : cs) if (abs(x - c[0]) < HANDLE + 3 && abs(y - c[1]) < HANDLE + 3) return 1;
  if (x > b[0] && x < b[2] && y > b[1] && y < b[3]) {
    if (transformPage()) return 0;
    // elsewhere: a drag that starts on a selected shape moves the selection
    if (svgActive()) { SvgItem it = shapeAt(x, y); return it != null && gui.sel.contains(it) ? 0 : -1; }
    int i = objectAt(x, y);
    return i >= 0 && objSel.hasValue(i) ? 0 : -1;
  }
  return -1;
}

boolean handlesPressed() {
  if (!handlesOn() || mouseButton != LEFT || cmdDown) return false;
  int h = handleAt(mouseX, mouseY);
  if (h < 0) return false;
  xfMode = h; xfPressX = mouseX; xfPressY = mouseY;
  xfBox = screenBox();
  xfTargets = currentTargets();
  for (XfTarget t : xfTargets) startValues(t);
  return true;
}

// the drag so far: move (dx, dy screen px), scale factor, rotation (radians)
float[] xfDelta() {
  float cx = (xfBox[0] + xfBox[2]) / 2, cy = (xfBox[1] + xfBox[3]) / 2;
  float dx = 0, dy = 0, f = 1, a = 0;
  if (xfMode == 0) { dx = mouseX - xfPressX; dy = mouseY - xfPressY; }
  if (xfMode == 1) f = max(0.05f, dist(mouseX, mouseY, cx, cy) / max(1, dist(xfPressX, xfPressY, cx, cy)));
  if (xfMode == 2) {
    a = atan2(mouseY - cy, mouseX - cx) - atan2(xfPressY - cy, xfPressX - cx);
    if (shiftDown) a = radians(round(degrees(a) / 15) * 15);
  }
  return new float[] {dx, dy, f, a};
}

void handlesDragged() {
  if (xfMode < 0) return;
  if (abs(mouseX - xfPressX) + abs(mouseY - xfPressY) < 4) return;
  float[] d = xfDelta();
  for (XfTarget t : xfTargets) {
    if (xfMode == 0) {
      double[] v = {d[0] / preview.scale, d[1] / preview.scale};
      try { t.outer.createInverse().deltaTransform(v, 0, v, 0, 1); } catch (Exception e) { }
      xfSet(t, "xf.mx", t.mx + (float) v[0]);
      xfSet(t, "xf.my", t.my + (float) v[1]);
    }
    if (xfMode == 1) xfSet(t, "xf.scale", t.scale * d[2]);
    if (xfMode == 2) {
      float r = t.rot + degrees(d[3]);
      while (r > 180) r -= 360;
      while (r < -180) r += 360;
      xfSet(t, "xf.rot", r);
    }
  }
  // several shapes: scaled and turned as one group about the box's centre
  if (xfMode > 0) groupTransform(xfTargets, ((xfBox[0] + xfBox[2]) / 2 - preview.ox) / preview.scale, ((xfBox[1] + xfBox[3]) / 2 - preview.oy) / preview.scale, d[2], d[3]);
  status = xfMode == 0 ? L("Move") : xfMode == 1 ? L("Scale") + " " + round(d[2] * 100) + " %" : L("Rotate") + " " + round(degrees(d[3])) + "°";
}

boolean handlesReleased() {
  if (xfMode < 0) return false;
  boolean moved = abs(mouseX - xfPressX) + abs(mouseY - xfPressY) >= 4;
  if (!moved) for (XfTarget t : xfTargets) { xfSet(t, "xf.scale", t.scale); xfSet(t, "xf.rot", t.rot); xfSet(t, "xf.mx", t.mx); xfSet(t, "xf.my", t.my); }
  xfMode = -1;
  if (moved) requestRebuild();
  return moved;        // a click without moving (a shaky one too) still selects
}

void drawHandles() {
  if (!handlesOn()) return;
  float[] b = xfMode >= 0 ? xfBox : screenBox();
  if (b == null) return;
  pushMatrix();
  float cx = (b[0] + b[2]) / 2, cy = (b[1] + b[3]) / 2;
  if (xfMode >= 0) {
    float[] d = xfDelta();
    translate(cx + d[0], cy + d[1]); rotate(d[3]); scale(d[2]); translate(-cx, -cy);
  }
  float k = xfMode == 1 ? 1 / xfDelta()[2] : 1;       // handles keep their size while scaling
  noFill(); stroke(255, 170, 80); strokeWeight(1.5f * k);
  rect(b[0], b[1], b[2] - b[0], b[3] - b[1]);
  line(cx, b[1], cx, b[1] - ROT_GAP);
  fill(34, 39, 44); strokeWeight(1.5f * k);
  float hs = HANDLE * k;
  float[][] cs = {{b[0], b[1]}, {b[2], b[1]}, {b[0], b[3]}, {b[2], b[3]}};
  for (float[] c : cs) rect(c[0] - hs, c[1] - hs, 2 * hs, 2 * hs);
  fill(255, 170, 80); noStroke();
  ellipse(cx, b[1] - ROT_GAP, 2 * hs + 2, 2 * hs + 2);
  popMatrix();
  // what the handles act on, and the size
  Rectangle2D mm = targetBox();
  if (mm != null && xfMode < 0) {
    String what = !gui.picks().isEmpty() ? L("selection") : svgActive() && gui.editLayer() != null ? L("layer") + " " + gui.editLayer().name : L("whole design");
    fill(255, 170, 80); textSize(11); textAlign(LEFT);
    text(what + "   " + nf((float) mm.getWidth(), 1, 1) + " x " + nf((float) mm.getHeight(), 1, 1) + " mm", b[0], b[3] + 16);
  }
  int h = xfMode >= 0 ? xfMode : handleAt(mouseX, mouseY);
  cursor(h == 0 ? MOVE : h == 1 ? CROSS : h == 2 ? HAND : ARROW);
}

// Scale and centre the target so it fills the hoop's sewing field (margin in mm on each side).
void fitToHoop(float margin) {
  boolean was = selftesting;
  selftesting = true;                  // one undo step, not one per pass
  try { fitPasses(margin); } finally { selftesting = was; }
  if (!selftesting) pushState();
}
void fitPasses(float margin) {
  Hoop hp = hoops[P.i("m.hoop")];
  ArrayList<XfTarget> ts = currentTargets();
  for (int pass = 0; pass < 3; pass++) {
    Rectangle2D b = targetBox();
    if (b == null || b.getWidth() < 0.01) return;
    float k = (float) Math.min((hp.w - 2 * margin) / b.getWidth(), (hp.h - 2 * margin) / b.getHeight());
    if (pass == 0 && ts.size() > 1) {
      // a group: each shape scaled, and its place scaled about the group's centre
      for (XfTarget t : ts) { startValues(t); xfSet(t, "xf.scale", t.scale * k); }
      groupTransform(ts, b.getCenterX(), b.getCenterY(), k, 0);
      rebuild();
      continue;
    }
    for (XfTarget t : ts) {
      if (pass == 0) xfSet(t, "xf.scale", xfGet(t, "xf.scale") * k);
      double[] v = {-b.getCenterX(), -b.getCenterY()};
      if (pass == 0) { v[0] *= k; v[1] *= k; }
      try { t.outer.createInverse().deltaTransform(v, 0, v, 0, 1); } catch (Exception e) { }
      xfSet(t, "xf.mx", xfGet(t, "xf.mx") + (float) v[0]);
      xfSet(t, "xf.my", xfGet(t, "xf.my") + (float) v[1]);
    }
    rebuild();
  }
  Rectangle2D b = targetBox();
  if (b != null) status = L("Fitted to the hoop: ") + nf((float) b.getWidth(), 1, 1) + " x " + nf((float) b.getHeight(), 1, 1) + " mm";
}

// Centre the target in the hoop without changing its size.
void centreInHoop() {
  boolean was = selftesting;
  selftesting = true;
  try { centrePasses(); } finally { selftesting = was; }
  if (!selftesting) pushState();
}
void centrePasses() {
  ArrayList<XfTarget> ts = currentTargets();
  for (int pass = 0; pass < 2; pass++) {
    Rectangle2D b = targetBox();
    if (b == null) return;
    for (XfTarget t : ts) {
      double[] v = {-b.getCenterX(), -b.getCenterY()};
      try { t.outer.createInverse().deltaTransform(v, 0, v, 0, 1); } catch (Exception e) { }
      xfSet(t, "xf.mx", xfGet(t, "xf.mx") + (float) v[0]);
      xfSet(t, "xf.my", xfGet(t, "xf.my") + (float) v[1]);
    }
    rebuild();
  }
  status = L("Centred in the hoop");
}

void startValues(XfTarget t) { t.scale = xfGet(t, "xf.scale"); t.rot = xfGet(t, "xf.rot"); t.mx = xfGet(t, "xf.mx"); t.my = xfGet(t, "xf.my"); }
