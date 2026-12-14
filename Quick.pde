// ---- Quick tools: styles, the floating bar, copying a style, hover preview, badges --
// Everything here acts on what the panel's settings act on: the selected shapes,
// else the layer chosen in the banner, else the whole design.

// Styles: several settings at once, picked from a picture.
class QuickStyle {
  String name; String icon; int iconKind;   // icon: a setting with pictures, and which option
  String[] ids; float[] vals;
  QuickStyle(String name, String icon, int iconKind, String[] ids, float[] vals) { this.name = name; this.icon = icon; this.iconKind = iconKind; this.ids = ids; this.vals = vals; }
}
final QuickStyle[] STYLES = {
  new QuickStyle("Shiny satin", "fill.mode", 13, new String[] {"fill.mode", "fill.bend"}, new float[] {13, 0}),
  new QuickStyle("Dense tatami", "fill.mode", 0, new String[] {"fill.mode", "fill.spacing", "fill.bend"}, new float[] {0, 0.36f, 0}),
  new QuickStyle("Flowing rows", "fill.bend", 2, new String[] {"fill.mode", "fill.bend", "fill.bendamt", "fill.bendwl"}, new float[] {0, 2, 6, 40}),
  new QuickStyle("Pencil sketch", "fill.mode", 8, new String[] {"fill.mode", "hatch.spacing"}, new float[] {8, 1.8f}),
  new QuickStyle("Engraving", "fill.mode", 3, new String[] {"fill.mode", "hatch.spacing", "hatch.wave"}, new float[] {3, 1.0f, 0}),
  new QuickStyle("Woodcut", "fill.mode", 4, new String[] {"fill.mode", "hatch.spacing"}, new float[] {4, 1.6f}),
  new QuickStyle("Stipple", "fill.mode", 9, new String[] {"fill.mode", "hatch.spacing"}, new float[] {9, 2.2f}),
  new QuickStyle("Plotter", "fill.mode", 12, new String[] {"fill.mode"}, new float[] {12}),
  new QuickStyle("Confetti", "fill.mode", 14, new String[] {"fill.mode", "motif.shape"}, new float[] {14, 7}),
  new QuickStyle("Garden", "fill.mode", 15, new String[] {"fill.mode"}, new float[] {15}),
  new QuickStyle("Quilted", "fill.mode", 1, new String[] {"fill.mode", "fill.echo"}, new float[] {0, 3}),
  new QuickStyle("Cross stitch", "fill.mode", 2, new String[] {"fill.mode"}, new float[] {2}),
};

void applyStyle(QuickStyle s) {
  for (int i = 0; i < s.ids.length; i++) gui.apply(P.get(s.ids[i]), s.vals[i]);
  status = L("Style: ") + L(s.name);
}

// A row of style tiles (3 STITCHES > FILL, and the floating bar).
float styleTiles(float x, float y, float w, int cols, boolean tagged) {
  float tw = (w - (cols - 1) * 5) / cols, th = 46;
  for (int i = 0; i < STYLES.length; i++) {
    final QuickStyle s = STYLES[i];
    float tx = x + (i % cols) * (tw + 5), ty = y + (i / cols) * (th + 5);
    boolean over = mouseX >= tx && mouseX < tx + tw && mouseY >= ty && mouseY < ty + th;
    noStroke(); fill(over ? color(56, 66, 72) : color(40, 47, 52)); rect(tx, ty, tw, th, 4);
    stroke(200, 208, 205); strokeWeight(1); noFill();
    float ix = tx + 6, iy = ty + 5, iw = tw - 12, ih = th - 20;
    if (tagged) {
      // in the panel: inside the scrolling list, and the list's own clip put back after
      float c0 = max(iy, gui.clipTop), c1 = min(iy + ih, gui.clipBottom);
      if (c1 > c0) { clip(ix, c0, iw, c1 - c0); choiceIcon(s.icon, s.iconKind, ix, iy, iw, ih); }
      clip(CANVAS, gui.clipTop, PANEL_W, gui.clipBottom - gui.clipTop);
    } else {
      clip(ix, iy, iw, ih);
      choiceIcon(s.icon, s.iconKind, ix, iy, iw, ih);
      noClip();
    }
    noStroke(); fill(206, 211, 207); textSize(9); textAlign(CENTER); text(L(s.name), tx + tw / 2, ty + th - 5); textAlign(LEFT);
    if (tagged) { gui.hits.add(new Hit(tx, ty, tw, th, () -> applyStyle(s))); gui.tag("style:" + i); }
    else overlay(tx, ty, tw, th, () -> { applyStyle(s); barPopup = 0; });
  }
  return y + ceil(STYLES.length / (float) cols) * (th + 5);
}

// ---- Clickable things drawn over the preview -----------------------------------------
ArrayList<float[]> ovRects = new ArrayList<float[]>();
ArrayList<Runnable> ovActs = new ArrayList<Runnable>();
void overlay(float x, float y, float w, float h, Runnable act) { ovRects.add(new float[] {x, y, w, h}); ovActs.add(act); }
boolean overlayPressed() {
  for (int i = ovRects.size() - 1; i >= 0; i--) {
    float[] r = ovRects.get(i);
    if (mouseX >= r[0] && mouseX < r[0] + r[2] && mouseY >= r[1] && mouseY < r[1] + r[3]) { ovActs.get(i).run(); if (needRebuild) requestRebuild(); return true; }
  }
  if (barPopup != 0) { barPopup = 0; return true; }    // a click elsewhere closes the open popup
  return false;
}

// ---- Floating bar next to the selection ------------------------------------------------
int barPopup = 0;          // 0 none, 1 stitch types, 2 styles
// Generated lines already have a fixed geometry. Imported strokes can
// change their treatment. Neither uses the area-fill parameter.
String selectionStitchTarget() {
  if(svgActive()) {
    for(SvgItem it:gui.editShapes()) if(it.gradient || it.fill!=NO_PAINT) return "FILL";
    return "STROKE";
  }
  boolean run=false,satin=false;
  for(int i:objSel) if(i>=0 && i<design.objects.size()) {
    EmbObject obj=design.objects.get(i);
    if(obj instanceof RunObject) run=true;
    else if(obj instanceof SatinObject) satin=true;
    else return "FILL";
  }
  return run && satin ? "BOTH" : run ? "RUN" : satin ? "SATIN" : "FILL";
}
void drawSelectionBar() {
  ovRects.clear(); ovActs.clear();
  if (railEditing() || plan == null || gui.picks().isEmpty() || gui.paletteFor != NO_PAINT || menuOpen() || gui.dropOpts != null || xfMode >= 0) { barPopup = 0; return; }
  float[] b = screenBox();
  if (b == null) return;
  float bw = 34, bh = 28, n = 5, total = n * (bw + 4) + 4;
  float x = constrain((b[0] + b[2]) / 2 - total / 2, 8, CANVAS - total - 8);
  float y = b[1] - ROT_GAP - bh - 16;
  if (y < 50) y = min(b[3] + 26, H0 - 110);
  noStroke(); fill(26, 30, 34, 235); rect(x - 4, y - 4, total + 4, bh + 8, 7);
  final String target=selectionStitchTarget();
  final boolean strokes=target.equals("STROKE"), area=target.equals("FILL");
  final Param fm=P.get(strokes?"svg.strokeas":"fill.mode");
  final String[] labels=strokes?gui.LINE_SHORT:gui.FILL_SHORT;
  int cur = gui.mixed(fm) ? -1 : round(gui.shown(fm));
  // 1 stitch type
  if(!area && !strokes) {
    cur=target.equals("RUN")?1:target.equals("SATIN")?2:-1;
    if(barPopup==1) barPopup=0;
  }
  barButton(x, y, bw, bh, barPopup == 1, () -> {
    if(area || strokes) barPopup=barPopup==1?0:1;
    else {
      barPopup=0;
      if(target.equals("BOTH")) { menu.clear(); objectMenu(); placeMenu(mouseX,mouseY); }
      else gui.goTo(target);
    }
  });
  stroke(226, 233, 226); noFill(); clip(x + 4, y + 4, bw - 8, bh - 8);
  if(cur>=0 && !area) gui.lineIcon(cur,x+4,y+4,bw-8,bh-8);
  else if (cur >= 0) gui.fillIcon(cur, x + 4, y + 4, bw - 8, bh - 8); else { noStroke(); fill(226); textAlign(CENTER); text("?", x + bw / 2, y + 19); textAlign(LEFT); }
  noClip();
  // 2 thread of the first colour of the selection
  float x2 = x + bw + 4;
  final int col = firstColourOfSelection();
  barButton(x2, y, bw, bh, false, () -> { if (col != NO_PAINT) { gui.paletteOnlySel = true; gui.paletteFor = col; } });
  if (col != NO_PAINT) {
    int t = gui.currentThread(col, gui.shapesUsing(col), true);
    gui.threadSwatch(t != NO_PAINT ? t : col, x2 + 7, y + 7, bw - 14, bh - 14);
  }
  // 3 styles
  float x3 = x2 + bw + 4;
  barButton(x3, y, bw, bh, barPopup == 2, () -> barPopup = barPopup == 2 ? 0 : 2);
  noStroke(); fill(226, 233, 226); textSize(16); textAlign(CENTER); text("✦", x3 + bw / 2, y + 20); textAlign(LEFT);
  // 4 copy a style from another shape
  float x4 = x3 + bw + 4;
  barButton(x4, y, bw, bh, pickingStyle, () -> { pickingStyle = !pickingStyle; status = pickingStyle ? L("Click the shape whose style you want to copy (Esc: cancel)") : ""; });
  stroke(226, 233, 226); strokeWeight(1.5f); noFill();
  line(x4 + 10, y + bh - 7, x4 + bw - 12, y + 9); ellipse(x4 + bw - 11, y + 9, 7, 7);    // a pipette
  // 5 delete
  float x5 = x4 + bw + 4;
  barButton(x5, y, bw, bh, false, () -> deleteSelection());
  stroke(230, 110, 100); strokeWeight(2); line(x5 + 11, y + 8, x5 + bw - 11, y + bh - 8); line(x5 + bw - 11, y + 8, x5 + 11, y + bh - 8);
  noStroke();
  // tooltips on the bar
  String[] tips = {"Stitch type", "Thread", "Styles", "Copy the style of another shape", "Delete"};
  for (int i = 0; i < 5; i++) {
    float bx = x + i * (bw + 4);
    if (mouseX >= bx && mouseX < bx + bw && mouseY >= y && mouseY < y + bh) {
      String t = L(tips[i]); textSize(11);
      fill(24, 28, 32, 235); rect(bx, y + bh + 6, textWidth(t) + 12, 18, 3);
      fill(236, 234, 224); text(t, bx + 6, y + bh + 19);
    }
  }
  // the open popup
  if (barPopup == 1) {
    float pw = min(5,labels.length)*68+8, ph = ceil(labels.length/5.0f) * 52 + 12;
    float px = constrain(x, 8, CANVAS - pw - 8), py = y + bh + 10 + ph > H0 - 10 ? y - ph - 10 : y + bh + 10;
    noStroke(); fill(26, 30, 34, 240); rect(px, py, pw, ph, 7);
    for (int i = 0; i < labels.length; i++) {
      final int k = i;
      float tx = px + 6 + (i % 5) * 68, ty = py + 6 + (i / 5) * 52;
      boolean over = mouseX >= tx && mouseX < tx + 64 && mouseY >= ty && mouseY < ty + 48;
      if (over && area) hoverFill = k;
      noStroke(); fill(k == cur ? color(48, 91, 95) : over ? color(56, 66, 72) : color(40, 47, 52)); rect(tx, ty, 64, 48, 4);
      stroke(226, 233, 226); strokeWeight(1); noFill(); clip(tx + 5, ty + 4, 54, 28);
      if(strokes) gui.lineIcon(k,tx+5,ty+4,54,28);
      else gui.fillIcon(k, tx + 5, ty + 4, 54, 28);
      noClip();
      noStroke(); fill(226, 233, 226); textSize(9); textAlign(CENTER); text(L(labels[k]), tx + 32, ty + 44); textAlign(LEFT);
      overlay(tx, ty, 64, 48, () -> { commitPreview(); gui.apply(fm, k); barPopup = 0; });
    }
  }
  if (barPopup == 2) {
    float pw = 4 * 80 + 3 * 5 + 12, ph = 3 * 51 + 12;
    float px = constrain(x, 8, CANVAS - pw - 8), py = y + bh + 10 + ph > H0 - 10 ? y - ph - 10 : y + bh + 10;
    noStroke(); fill(26, 30, 34, 240); rect(px, py, pw, ph, 7);
    styleTiles(px + 6, py + 6, pw - 12, 4, false);
  }
}

void barButton(float x, float y, float w, float h, boolean on, Runnable act) {
  boolean over = mouseX >= x && mouseX < x + w && mouseY >= y && mouseY < y + h;
  noStroke(); fill(on ? color(48, 91, 95) : over ? color(60, 72, 78) : color(44, 52, 58)); rect(x, y, w, h, 5);
  overlay(x, y, w, h, act);
}

int firstColourOfSelection() {
  for (SvgItem it : gui.editShapes()) {
    if (it.gradient) return it.grad.usedColours().get(0);
    if (it.fill != NO_PAINT) return it.fill;
    if (it.stroke != NO_PAINT) return it.stroke;
  }
  return NO_PAINT;
}

// ---- Copy a style: the next shape clicked gives its stitch settings to the selection ----
boolean pickingStyle = false;
final String[] STYLE_GROUPS = {"LAYER", "RUN", "SATIN", "VOLUME", "FILL", "HATCH", "BLEND"};

boolean styleSourcePressed() {
  if (!pickingStyle || mouseButton != LEFT || mouseX >= CANVAS) return false;
  pickingStyle = false;
  ArrayList<Gui.Pick> targets = gui.picks();
  Gui.Pick src = null;
  if (svgActive()) { SvgItem it = shapeAt(mouseX, mouseY); if (it != null) src = gui.new Pick(it.over, it); }
  else { int i = objectAt(mouseX, mouseY); if (i >= 0) { if (!objOver.containsKey(i)) objOver.put(i, new HashMap<String, Float>()); src = gui.new Pick(objOver.get(i), null); src.objectIndex=i; } }
  if (src == null) { status = L("No shape there: nothing copied"); return true; }
  int n = 0;
  for (String g : STYLE_GROUPS) for (Param p : P.inGroup(g)) {
    if (p.id.startsWith("seq.") || p.id.startsWith("app.")) continue;
    float v = gui.valueOf(src, p);
    for (Gui.Pick k : targets) if (k.over != src.over) { k.over.put(p.id, v); n++; }
  }
  rebuild();
  status = n > 0 ? L("Style copied to ") + targets.size() + " " + L(targets.size() == 1 ? "shape" : "shapes") : L("Nothing to copy");
  return true;
}

// ---- Hover preview: resting on a stitch type shows it on the selection -----------------
int hoverFill = -1;              // the stitch-type tile under the mouse this frame (panel or bar)
int previewKind = -1, hoverSinceKind = -1;
int hoverStart = 0, lastBuildMs = 0;
IdentityHashMap<HashMap<String, Float>, Float> previewBefore;   // each pick's own fill type before the preview (null: none)
boolean previewing = false;

void updateHoverPreview() {
  int k = menuOpen() || galleryFiles!=null ? -1 : hoverFill;
  hoverFill = -1;
  // off unless asked for (VIEW): trying types as the mouse passes made the panel jump
  if (!P.b("view.hoverpreview")) { if (previewBefore != null) endPreview(); return; }
  if (k != hoverSinceKind) { hoverSinceKind = k; hoverStart = millis(); }
  boolean slow = k == 7 || k == 11 || k == 12 || lastBuildMs > 350;
  if (previewKind>=0 && previewKind!=k) endPreview();
  if (k >= 0 && !slow && k != previewKind && millis() - hoverStart > 350 && !gui.picks().isEmpty()) {
    Param fm=P.get("fill.mode");
    if(!gui.mixed(fm) && round(gui.shown(fm))==k) return;
    previewBefore = new IdentityHashMap<HashMap<String, Float>, Float>();
    for (Gui.Pick p : gui.picks()) previewBefore.put(p.over, p.over.get("fill.mode"));
    previewing = true;
    for (Gui.Pick p : gui.picks()) p.over.put("fill.mode", (float) k);
    previewKind = k;
    rebuild();
  }
}
void endPreview() {
  if (previewBefore == null) { previewKind = -1; return; }
  for (HashMap<String, Float> m : previewBefore.keySet()) { Float v = previewBefore.get(m); if (v == null) m.remove("fill.mode"); else m.put("fill.mode", v); }
  previewBefore = null; previewKind = -1;
  rebuild();
  previewing = false;
}
// a click on a tile: the previewed value is put back first, then the click applies it (with undo)
void commitPreview() {
  if (previewBefore == null) return;
  for (HashMap<String, Float> m : previewBefore.keySet()) { Float v = previewBefore.get(m); if (v == null) m.remove("fill.mode"); else m.put("fill.mode", v); }
  previewBefore = null; previewKind = -1; previewing = false;
}

// ---- Badges: the stitch type drawn on each shape (VIEW > Stitch type on shapes) ----------
void drawBadges() {
  if (!P.b("view.badges") || !svgActive() || plan == null) return;
  for (SvgLayer l : svgDoc.layers) if (l.on) for (SvgItem it : l.items) {
    if (it.removed || it.xf == null || (it.fill == NO_PAINT && !it.gradient)) continue;
    Rectangle2D b = it.xf.createTransformedShape(it.path).getBounds2D();
    float sx = preview.ox + (float) b.getCenterX() * preview.scale, sy = preview.oy + (float) b.getCenterY() * preview.scale;
    if (sx < 0 || sx > CANVAS || sy < 0 || sy > H0) continue;
    int k = round(gui.valueOf(it, P.get("fill.mode")));
    noStroke(); fill(26, 30, 34, 210); rect(sx - 16, sy - 11, 32, 22, 4);
    stroke(255, 255, 255); strokeWeight(1); noFill();
    clip(sx - 13, sy - 8, 26, 16);
    gui.fillIcon(k, sx - 13, sy - 8, 26, 16);
    noClip(); noStroke();
  }
}

// ---- The angle shown on the shape while the angle setting is touched -----------------------
void drawAngleHint() {
  String id = gui.dialParam != null ? gui.dialParam.id : gui.hoverTag != null && gui.hoverTag.equals("param:fill.angle") ? "fill.angle" : null;
  if (id == null || !id.equals("fill.angle") || plan == null) return;
  float[] b = !gui.picks().isEmpty() ? screenBox() : null;
  if (b == null && report != null && report.stitches > 0) b = new float[] {preview.ox + report.minX * preview.scale, preview.oy + report.minY * preview.scale, preview.ox + report.maxX * preview.scale, preview.oy + report.maxY * preview.scale};
  if (b == null) return;
  float a = radians(gui.shown(P.get("fill.angle")));
  float cx = (b[0] + b[2]) / 2, cy = (b[1] + b[3]) / 2, r = dist(b[0], b[1], b[2], b[3]) / 2;
  clip(b[0], b[1], b[2] - b[0], b[3] - b[1]);
  stroke(255, 170, 80, 200); strokeWeight(2);
  for (float d = -r; d <= r; d += max(8, r / 6)) {
    float ox = -sin(a) * d, oy = cos(a) * d;
    line(cx + ox - cos(a) * r, cy + oy - sin(a) * r, cx + ox + cos(a) * r, cy + oy + sin(a) * r);
  }
  noClip(); noStroke();
}
