// ---- Preview -----------------------------------------------------------------
// Draws the StitchPlan (never the design shapes), so what you see is what the
// needle will do. Stitches are drawn in sewing order into an off-screen buffer,
// a slice per frame, so large designs stay responsive.
//
//   Thread     shaded thread; brightness follows stitch direction (sheen) and
//              the thread-stack map (relief), which is how padding shows up.
//   Technical  thin lines coloured by role: underlay, padding, top, travel, ties.
//   Density    needle penetrations per mm2; red is above the warning level.

class Preview {
  PGraphics pg;
  float scale = 4, ox = CANVAS / 2, oy = CANVAS / 2;
  int drawn = 0, playhead = 0, hoverX = -1, hoverY = -1;
  SvgItem hoverItem = null;

  void drawShape(java.awt.Shape sh) {
    double[] c = new double[6];
    boolean open = false;
    for (PathIterator pi = sh.getPathIterator(null, 0.2); !pi.isDone(); pi.next()) {
      int t = pi.currentSegment(c);
      if (t == PathIterator.SEG_MOVETO) { if (open) endShape(CLOSE); beginShape(); open = true; }
      if (t == PathIterator.SEG_CLOSE) { if (open) endShape(CLOSE); open = false; continue; }
      vertex(ox + (float) c[0] * scale, oy + (float) c[1] * scale);
    }
    if (open) endShape(CLOSE);
  }

  // + / - / fit buttons on the preview
  final String[] ZOOM = {"+", "-", "FIT"};
  int zoomButton(float mx, float my) {
    for (int i = 0; i < 3; i++) if (mx >= CANVAS - 150 + i * 46 && mx < CANVAS - 108 + i * 46 && my >= 12 && my < 42) return i;
    return -1;
  }
  void zoomButtons() {
    for (int i = 0; i < 3; i++) {
      float x = CANVAS - 150 + i * 46;
      noStroke(); fill(zoomButton(mouseX, mouseY) == i ? color(48, 91, 95) : color(34, 39, 44, 220)); rect(x, 12, 42, 30, 5);
      fill(236, 234, 224); textAlign(CENTER); textSize(i < 2 ? 18 : 11); text(ZOOM[i], x + 21, i < 2 ? 34 : 31); textAlign(LEFT);
    }
    int n = svgActive() ? gui.editShapes().size() : objSel.size();
    if (n > 0) {
      String t = n + " " + (lang.equals("ca") ? (n == 1 ? "seleccionada" : "seleccionades") : "selected") + "   " + L("Esc: clear");
      textSize(12); noStroke(); fill(110, 50, 40, 230); rect(12, 12, textWidth(t) + 20, 30, 5);
      fill(236, 234, 224); text(t, 22, 32);
    }
  }

  void outline(SvgItem it) {
    double[] c = new double[6];
    boolean open = false;
    for (PathIterator pi = new Path2D.Double(it.path, itemXf(it)).getPathIterator(null, 0.2); !pi.isDone(); pi.next()) {
      int t = pi.currentSegment(c);
      if (t == PathIterator.SEG_MOVETO) { if (open) endShape(); beginShape(); open = true; }
      if (t == PathIterator.SEG_CLOSE) { if (open) endShape(CLOSE); open = false; continue; }
      vertex(ox + (float) c[0] * scale, oy + (float) c[1] * scale);
    }
    if (open) endShape();
  }
  boolean dirty = true, playing = false, down = false;
  float px, py;
  float LIGHT = radians(35);

  float pgScale = 1;      // the preview is drawn at the interface's scale, so it stays sharp
  Preview() { pg = createGraphics(CANVAS, CANVAS); }
  // (createGraphics already gives the image the screen's pixel density)
  void resizePg(float s) { pgScale = s; pg = createGraphics(round(CANVAS * s), round(CANVAS * s)); invalidate(); }

  void invalidate() { dirty = true; }
  void fit() {
    // the hoop, or the whole design when it is larger (split into hoopings)
    float sw = design.hoop.w, sh = design.hoop.h;
    if (report != null && report.stitches > 0) {
      sw = max(sw, 2 * max(abs(report.minX), abs(report.maxX)) + 10);
      sh = max(sh, 2 * max(abs(report.minY), abs(report.maxY)) + 10);
    }
    scale = (CANVAS - 70) / max(sw, sh);
    ox = oy = CANVAS / 2;
    invalidate();
  }
  void pan(float dx, float dy) { ox += dx; oy += dy; invalidate(); }
  void zoom(float f, float mx, float my) {
    f = constrain(scale * f, 2, 80) / scale;
    ox = mx + (ox - mx) * f; oy = my + (oy - my) * f; scale *= f;
    invalidate();
  }
  // simulator: play from a command, jump without playing, colour-block starts
  void playFrom(int i) { stopPlaybackAt=-1; playhead = constrain(i, 0, plan.cmds.size()); playing = true; }
  void seek(int i) { stopPlaybackAt=-1; playhead = constrain(i, 0, plan.cmds.size()); playing = false; }
  int colourStart(int dir) {
    if (dir < 0) {
      for (int i = min(playhead, plan.cmds.size()) - 2; i > 0; i--) if (plan.cmds.get(i).type == C_COLOR) return i;
      return 0;
    }
    for (int i = playhead; i < plan.cmds.size(); i++) if (plan.cmds.get(i).type == C_COLOR) return i + 1;
    return plan.cmds.size();
  }
  void togglePlay() {
    if (playhead >= plan.cmds.size()) { playhead = 0; invalidate(); }
    playing = !playing;
  }

  void draw() {
    int total = plan.cmds.size();
    if (playing) {
      playhead = min(total, playhead + P.i("view.speed"));
      if(stopPlaybackAt>=0 && playhead>=stopPlaybackAt) seek(stopPlaybackAt);
      if (playhead >= total) playing = false;
    }
    playhead = min(playhead, total);
    if (dirty || playhead < drawn) { base(); dirty = false; }
    render(min(playhead, drawn + 20000));
    // copied 1:1 onto the screen's pixels (a scaled image each frame kept a processor core busy)
    pushMatrix(); resetMatrix();
    image(pg, uiOffX, 0);
    popMatrix();
    // selection box while dragging, and the shape under the mouse
    if (selecting && abs(mouseX - pressX) + abs(mouseY - pressY) >= 4) {
      stroke(255, 170, 80); strokeWeight(1); fill(255, 170, 80, 30);
      rect(min(pressX, mouseX), min(pressY, mouseY), abs(mouseX - pressX), abs(mouseY - pressY));
    }
    if (!svgActive() && mouseX < CANVAS && mouseY < CANVAS - 26 && !selecting && !panning) {
      int oi = objectAt(mouseX, mouseY);
      if (oi >= 0) { noFill(); stroke(255, 200); strokeWeight(1); drawShape(objShapes.get(oi)); }
    }
    if (svgActive() && mouseX < CANVAS && mouseY < CANVAS - 26 && !selecting && !panning) {
      if (mouseX != hoverX || mouseY != hoverY) { hoverX = mouseX; hoverY = mouseY; hoverItem = shapeAt(mouseX, mouseY); }
      if (hoverItem != null) {
        noFill(); stroke(255, 200); strokeWeight(1);
        outline(hoverItem);
        noStroke(); fill(16, 20, 24, 220); textSize(11);
        String lbl = hoverItem.name + "  (" + gui.layerOf(hoverItem).name + ")" + (hoverItem.over.isEmpty() ? "" : "  own settings: " + hoverItem.over.size());
        rect(mouseX + 12, mouseY + 12, textWidth(lbl) + 12, 18, 4);
        fill(236, 234, 224); text(lbl, mouseX + 18, mouseY + 25);
      }
    }
    // selected things: a translucent orange wash and a strong outline
    for (java.awt.Shape sh : gui.highlightedObjects()) { fill(255, 150, 40, 60); stroke(255, 120, 20); strokeWeight(3); drawShape(sh); }
    ArrayList<SvgItem> hl = gui.highlighted();
    if (hl != null) {
      fill(255, 150, 40, 60); stroke(255, 120, 20); strokeWeight(3);
      double[] c = new double[6];
      for (SvgItem it : hl) {
        boolean open = false;
        for (PathIterator pi = new Path2D.Double(it.path, itemXf(it)).getPathIterator(null, 0.2); !pi.isDone(); pi.next()) {
          int t = pi.currentSegment(c);
          if (t == PathIterator.SEG_MOVETO) { if (open) endShape(); beginShape(); open = true; }
          if (t == PathIterator.SEG_CLOSE) { if (open) endShape(CLOSE); open = false; continue; }
          vertex(ox + (float) c[0] * scale, oy + (float) c[1] * scale);
        }
        if (open) endShape();
      }
    }
    if (playhead < total && playhead > 0) {
      Cmd c = plan.cmds.get(playhead - 1);
      noFill(); stroke(255, 60, 60); strokeWeight(1.5f);
      ellipse(ox + c.x * scale, oy + c.y * scale, 12, 12);
    }
    zoomButtons();
    noStroke(); fill(26, 30, 34, 210); rect(0, CANVAS - 26, CANVAS, 26);
    fill(206, 211, 207); textSize(12); textAlign(LEFT);
    String st = status;
    while (st.length() > 10 && textWidth(st) > CANVAS - 200) st = st.substring(0, st.length() - 2);
    text(st.length() < status.length() ? st + "…" : st, 12, CANVAS - 9);
    textAlign(RIGHT);
    text((drawn < playhead ? "drawing...   " : "") + nfc(playhead) + " / " + nfc(total), CANVAS - 12, CANVAS - 9);
    textAlign(LEFT);
  }

  void renderAll() {
    playhead = plan.cmds.size();
    base();
    dirty = false;
    render(playhead);
  }

  void base() {
    int fabric = fabricColour();
    Hoop h = design.hoop;
    pg.beginDraw();
    pg.background(bgColour);
    pg.scale(pgScale); pg.translate(ox, oy); pg.scale(scale);
    pg.noStroke(); pg.fill(fabric);
    pg.rect(-h.w / 2, -h.h / 2, h.w, h.h);
    // a tapestry: the cloth goes under the whole design, with a margin
    if (tapOn() && report != null && report.stitches > 0) pg.rect(report.minX - 20, report.minY - 20, report.maxX - report.minX + 40, report.maxY - report.minY + 40);
    if (P.i("view.mode") == 2) {
      float hot = P.i("m.hot");
      for (int i = 0; i < report.heat.length; i++) for (int j = 0; j < report.heat[0].length; j++) {
        int v = report.heat[i][j];
        if (v == 0) continue;
        if (v > hot) pg.fill(230, 40, 40);
        else pg.fill(lerpColor(0xff2a6f97, 0xffffd23f, v / hot));
        pg.rect(i - report.hw, j - report.hh, 1, 1);
      }
    }
    if (P.b("view.texture")) {          // a plain weave, faintly
      pg.strokeWeight(0.18f);
      for (float t = -h.w / 2; t <= h.w / 2; t += 0.45f) { pg.stroke(brightness(fabric) > 128 ? 0 : 255, 9); pg.line(t, -h.h / 2, t, h.h / 2); }
      for (float t = -h.h / 2; t <= h.h / 2; t += 0.45f) { pg.stroke(brightness(fabric) > 128 ? 255 : 0, 10); pg.line(-h.w / 2, t, h.w / 2, t); }
    }
    pg.stroke(brightness(fabric) > 128 ? 0 : 255, 28); pg.strokeWeight(1 / scale);
    // the 1 cm grid of one hoop (not on a tapestry: there the hoopings are drawn instead)
    if (!tapOn()) {
      for (float x = -floor(h.w / 20) * 10; x <= h.w / 2; x += 10) pg.line(x, -h.h / 2, x, h.h / 2);
      for (float y = -floor(h.h / 20) * 10; y <= h.h / 2; y += 10) pg.line(-h.w / 2, y, h.w / 2, y);
    }
    pg.stroke(brightness(fabric) > 128 ? 0 : 255, 90);
    pg.line(-3, 0, 3, 0); pg.line(0, -3, 0, 3);
    pg.endDraw();
    drawn = 0; down = false; px = py = 0;
  }

  void render(int upTo) {
    if (drawn >= upTo) return;
    int mode = P.i("view.mode");
    boolean needles = P.b("view.needles"), travel = P.b("view.travel");
    float w = P.f("view.thread"), relief = P.f("view.relief");
    LIGHT = radians(P.f("view.light"));
    int[] kindCol = {0xff2aa7d6, 0xfff09a28, 0, 0xffb44fd0, 0xffe5383b};
    pg.beginDraw();
    pg.scale(pgScale); pg.translate(ox, oy); pg.scale(scale);
    pg.strokeCap(ROUND); pg.noFill();
    for (; drawn < upTo; drawn++) {
      Cmd c = plan.cmds.get(drawn);
      if (c.type == C_JUMP) {
        if (travel && drawn > 0) { pg.stroke(255, 50, 50, 150); pg.strokeWeight(1 / scale); pg.line(px, py, c.x, c.y); }
        down = false;
      } else if (c.type == C_STITCH && hiddenInView(c.obj)) {
        down = false;          // hidden from the view (VIEW / H): not drawn, still sewn
      } else if (c.type == C_STITCH) {
        if (down) {
          int rgb = plan.threads.get(c.thread).rgb;
          // outside the hoop's sewing field: drawn red, so it shows before sewing
          if (!tapOn() && (abs(c.x) > design.hoop.w / 2 + 0.05f || abs(c.y) > design.hoop.h / 2 + 0.05f)) rgb = 0xffe5383b;
          if (mode == 0) {
            float mx = (px + c.x) / 2, my = (py + c.y) / 2;
            float k = 0.78f + 0.3f * sq(cos(atan2(c.y - py, c.x - px) - LIGHT));
            k *= constrain(1 + relief * (0.07f * (report.stackAt(mx - 1, my - 1) - report.stackAt(mx + 1, my + 1))
              + 0.02f * (report.stackAt(mx, my) - 2.5f)), 0.55f, 1.4f);
            float tw = w * c.weight / 0.38f;     // VIEW > Thread width is for 40 wt
            pg.stroke(0, 45); pg.strokeWeight(tw * 1.15f);
            pg.line(px + 0.1f, py + 0.12f, c.x + 0.1f, c.y + 0.12f);
            pg.stroke(shade(rgb, k)); pg.strokeWeight(tw);
            pg.line(px, py, c.x, c.y);
            pg.stroke(shade(rgb, min(k * 1.18f, 1.35f)), 150); pg.strokeWeight(tw * 0.3f);
            pg.line(px, py, c.x, c.y);
          } else {
            pg.stroke(c.kind == K_TOP ? rgb : kindCol[c.kind], mode == 2 ? 70 : 255);
            pg.strokeWeight(1.2f / scale);
            pg.line(px, py, c.x, c.y);
          }
        }
        if (needles) { pg.stroke(0, 190); pg.strokeWeight(2.4f / scale); pg.point(c.x, c.y); }
        down = true;
      }
      if (c.type == C_STITCH || c.type == C_JUMP) { px = c.x; py = c.y; }
    }
    pg.endDraw();
  }

  int shade(int rgb, float k) {
    float r = red(rgb) * k, g = green(rgb) * k, b = blue(rgb) * k;
    if (k > 1) { float t = (k - 1) * 0.6f; r = lerp(r, 255, t); g = lerp(g, 255, t); b = lerp(b, 255, t); }
    return color(constrain(r, 0, 255), constrain(g, 0, 255), constrain(b, 0, 255));
  }
}

// ---- Side panel, generated from the parameter registry ------------------------
// Every clickable thing registers a Hit while it is drawn; a click runs the
// topmost Hit under the mouse. Parameter rows come from the registry.
//
// With an SVG in use, the stitch tabs (LAYER, RUN, SATIN, VOLUME, FILL, BLEND)
// edit either the shared settings or one layer's own values, chosen in the
// banner above the rows or by clicking a layer in the SVG tab.

class Hit {
  float x, y, w, h;
  Runnable act;
  String tag = "";       // names the control, for the self-test
  Hit(float x, float y, float w, float h, Runnable act) { this.x = x; this.y = y; this.w = w; this.h = h; this.act = act; }
  boolean in(float mx, float my) { return mx >= x && mx < x + w && my >= y && my < y + h; }
}

final String[] LAYER_GROUPS = {"TRANSFORM", "LAYER", "RUN", "SATIN", "VOLUME", "FILL", "HATCH", "BLEND"};

boolean svgActive() { return svgDoc != null && (P.i("gen.type") == SVG_GEN || P.i("gen.type") == COMP_GEN); }

class Gui {
  ArrayList<SvgItem> sel = new ArrayList<SvgItem>();   // shapes picked in the preview
  int scrollY = 0, contentH = 0;  // scrolling of the settings list
  String focusTag = null, hoverTag = null, lastClickTag = null;
  int hoverSince = 0, lastClickTime = 0;
  int group = 0, layerSel = -1, paletteFor = NO_PAINT, layerScroll = 0, colourScroll = 0, gradSel = 0, gradScroll = 0;
  Param active = null;
  GradInfo activeGrad = null;     // set while a slider of a gradient's own settings is dragged
  final int x0 = CANVAS + 20, w = PANEL_W - 40, tabsY = 52, rowH = 29, reportY = 676, listRow = 21;
  ArrayList<Hit> hits = new ArrayList<Hit>();
  float listTop = 0, colX = 0;

  void tag(String t) { hits.get(hits.size() - 1).tag = t; }
  // Self-test: click the control with this tag, as a user would.
  boolean click(String t) {
    draw();
    // scrolled out of sight: scroll down to it, as a person would
    for (int tries = 0; tries < 12 && !visibleTag(t) && contentH > 0; tries++) { scrollY += 250; draw(); }
    if (!visibleTag(t)) { scrollY = 0; draw(); }
    for (int i = hits.size() - 1; i >= 0; i--) if (hits.get(i).tag.equals(t)) {
      Hit h = hits.get(i);
      mouseX = round(h.x + h.w / 2); mouseY = round(h.y + h.h / 2); mouseButton = LEFT;
      pressed();
      released();
      if (dropOpts != null) {
        int next = (dropCurrent + 1) % dropOpts.length;
        draw();
        for (int k = hits.size() - 1; k >= 0; k--) if (hits.get(k).tag.equals("opt:" + next)) {
          Hit o = hits.get(k);
          mouseX = round(o.x + o.w / 2); mouseY = round(o.y + o.h / 2);
          pressed(); released();
          break;
        }
      }
      if (needRebuild) rebuild();
      return true;
    }
    if (t.startsWith("tab:") && P.groups.indexOf(t.substring(4)) >= 0) { goTo(t.substring(4)); return true; }
    return false;
  }

  boolean visibleTag(String t) { for (Hit h : hits) if (h.tag.equals(t)) return true; return false; }
  boolean perLayer(String g) { for (String s : LAYER_GROUPS) if (s.equals(g)) return true; return false; }
  SvgLayer editLayer() { return svgActive() && layerSel >= 0 && layerSel < svgDoc.layers.size() ? svgDoc.layers.get(layerSel) : null; }
  // The selected shapes still present in the loaded SVG.
  ArrayList<SvgItem> editShapes() {
    ArrayList<SvgItem> out = new ArrayList<SvgItem>();
    if (!svgActive()) return out;
    for (SvgItem it : sel) if (layerOf(it) != null) out.add(it);
    return out;
  }
  // ---- what a change applies to -------------------------------------------------
  // A "pick" is one selected thing: an SVG / Composition shape, or an object of a
  // pattern maker (a column, a fill, a line). Each has its own settings map.
  class Pick {
    HashMap<String, Float> over;
    int objectIndex=-1;
    SvgItem item;      // null for a pattern maker's object
    Pick(HashMap<String, Float> over, SvgItem item) { this.over = over; this.item = item; }
  }
  ArrayList<Pick> picks() {
    ArrayList<Pick> out = new ArrayList<Pick>();
    if (svgActive()) { for (SvgItem it : editShapes()) out.add(new Pick(it.over, it)); }
    else if (P.i("gen.type") != SVG_GEN && P.i("gen.type") != COMP_GEN) for (int i : objSel) {
      if (!objOver.containsKey(i)) objOver.put(i, new HashMap<String, Float>());
      Pick pick=new Pick(objOver.get(i),null); pick.objectIndex=i; out.add(pick);
    }
    return out;
  }
  // What applies to one pick: its own value, else its layer's (SVG), else the composition's.
  float valueOf(Pick k, Param p) {
    if (k.over.containsKey(p.id)) return k.over.get(p.id);
    if(p.id.equals("fill.mode") && k.objectIndex>=0 && design!=null && k.objectIndex<design.objects.size()
        && sharedFillGenerator!=P.i("gen.type")) {
      EmbObject obj=design.objects.get(k.objectIndex);
      if(obj instanceof FillObject) {
        int recipe=((FillObject)obj).st.recipeMode;
        if(recipe>=0) return recipe;
      }
    }
    if (p.group.equals("TRANSFORM")) return p.def;      // a transform adds to the level above; it is not inherited
    if (k.item != null) { SvgLayer l = layerOf(k.item); if (l != null && l.over.containsKey(p.id)) return l.over.get(p.id); }
    return p.v;
  }
  float valueOf(SvgItem it, Param p) { return valueOf(new Pick(it.over, it), p); }
  boolean own(Param p) {
    if (!perLayer(p.group)) return false;
    ArrayList<Pick> ks = picks();
    if (!ks.isEmpty()) { for (Pick k : ks) if (k.over.containsKey(p.id)) return true; return false; }
    SvgLayer l = editLayer();
    return l != null && l.over.containsKey(p.id);
  }
  float shown(Param p) {
    if (perLayer(p.group)) {
      ArrayList<Pick> ks = picks();
      if (!ks.isEmpty()) return valueOf(ks.get(0), p);
      SvgLayer l = editLayer();
      if (l != null && l.over.containsKey(p.id)) return l.over.get(p.id);
      if (l != null && p.group.equals("TRANSFORM")) return p.def;
    }
    return p.v;
  }
  // Several things selected with different values.
  boolean mixed(Param p) {
    ArrayList<Pick> ks = picks();
    if(p.id.equals("fill.mode") && ks.isEmpty() && !svgActive() && design!=null && hasRecipeFills(P.i("gen.type"))) {
      for(EmbObject obj:design.objects) if(!obj.off && obj instanceof FillObject) {
        FillStyle fs=((FillObject)obj).st;
        if((fs.satin?13:fs.mode)!=round(p.v)) return true;
      }
    }
    if (!perLayer(p.group) || ks.size() < 2) return false;
    float v = valueOf(ks.get(0), p);
    for (Pick k : ks) if (valueOf(k, p) != v) return true;
    return false;
  }

  // Change a value at the level being edited.
  void apply(Param p, float v) {
    float before = shown(p), s = P.snap(p, v);
    boolean wasMixed = mixed(p);
    ArrayList<Pick> ks = perLayer(p.group) ? picks() : new ArrayList<Pick>();
    boolean newOverride=false;
    if(p.id.equals("fill.mode") && ks.isEmpty() && hasRecipeFills(P.i("gen.type"))) {
      newOverride=sharedFillGenerator!=P.i("gen.type");
      sharedFillGenerator=P.i("gen.type");
    }
    if (!ks.isEmpty()) for (Pick k : ks) {
      if(!k.over.containsKey(p.id)) newOverride=true;
      k.over.put(p.id, s);
    }
    else if (perLayer(p.group) && editLayer() != null) editLayer().over.put(p.id, s);
    else p.v = s;
    if (s != before || wasMixed || newOverride) changed(p);
  }
  // Back to the value of the level above (double-click on a setting).
  void resetParam(Param p) {
    ArrayList<Pick> ks = perLayer(p.group) ? picks() : new ArrayList<Pick>();
    if (!ks.isEmpty()) for (Pick k : ks) k.over.remove(p.id);
    else if (perLayer(p.group) && editLayer() != null) editLayer().over.remove(p.id);
    else {
      p.v = p.def;
      if(p.id.equals("fill.mode")) sharedFillGenerator=-1;
    }
    changed(p);
    status = L("Reset ") + L(p.label);
  }

  void button(float x, float y, float bw, float bh, String label, boolean on, Runnable act) {
    noStroke(); fill(on ? color(48, 91, 95) : color(44, 52, 58)); rect(x, y, bw, bh, 4);
    String lb = L(label);
    textSize(11);
    float lw = textWidth(lb);
    if (lw > bw - 6) textSize(max(7, 11 * (bw - 6) / lw));      // long words (Catalan) shrink to fit
    fill(226, 233, 226); textAlign(CENTER); text(lb, x + bw / 2, y + bh / 2 + 4); textAlign(LEFT); textSize(11);
    hits.add(new Hit(x, y, bw, bh, act));
  }

  // The panel as numbered steps, in the order a design is made; each step has
  // one or more pages (the parameter groups). The groups themselves (and so
  // projects, per-layer rules and tests) are unchanged: only where they show.
  final String[][] SECTIONS = {
    {"1 DESIGN", "DESIGN", "SVG", "NOTES"},
    {"2 THREADS", "THREADS"},
    {"3 STITCHES", "EASY", "FILL", "SATIN", "RUN", "HATCH", "VOLUME", "LAYER"},
    {"4 GRADIENTS", "GRADIENTS", "BLEND"},
    {"5 SIZE & PLACE", "TRANSFORM"},
    {"6 SEW", "MACHINE", "ORDER", "VIEW"},
    {"7 TAPESTRY", "TAPESTRY"}
  };
  final int contentTop = 140;
  // Settings a beginner rarely needs: folded under "MORE OPTIONS" (still shown
  // when they hold a value of their own at the level being edited).
  final java.util.HashSet<String> ADVANCED = new java.util.HashSet<String>(java.util.Arrays.asList(
    "fill.stagger", "fill.pull", "fill.jagged", "fill.randoffset", "fill.under", "fill.underspacing", "fill.underinset", "fill.edgewalk", "fill.travel", "fill.echogap", "cross.passes",
    "satin.pull", "satin.maxlen", "satin.short", "satin.shortdist", "satin.shortinset", "satin.ucenter", "satin.uedge", "satin.uzig", "satin.randsplit", "satin.uinset", "satin.uzigspacing", "satin.puffspacing",
    "hatch.connect", "hatch.inset", "hatch.minlen", "hatch.turb", "hatch.noise", "scatter.gamma", "scatter.spill", "scatter.follow",
    "blend.kernel", "blend.cell", "blend.cellrows", "blend.period", "blend.profile", "blend.open", "blend.field", "blend.width", "blend.rowangle", "blend.minrun", "blend.overlap", "blend.conn",
    "svg.join", "svg.satinmin", "svg.strokew", "svg.order", "svg.gradangle", "svg.dpi",
    "pad.spacing", "pad.min", "pad.max",
    "m.jefhoop", "m.maxstitch", "m.minstitch", "m.connect", "m.trim", "m.lock", "m.locklen", "m.trimcmd", "m.group", "m.optimize", "m.trimsec", "m.colorsec", "m.hot",
    "view.thread", "view.light", "view.speed", "view.texture", "view.startend", "hatch.edgetravel", "satin.randside"));
  boolean showAll = false;          // MORE OPTIONS open
  boolean stylesOpen = false;       // FILL > Quick styles unfolded
  String search = "";               // the settings search box
  boolean searchFocus = false;
  int stepOf(String g) { for (int i = 0; i < SECTIONS.length; i++) for (int k = 1; k < SECTIONS[i].length; k++) if (SECTIONS[i][k].equals(g)) return i; return 0; }
  boolean P_groupIs(String g) { return P.groups.get(group).equals(g); }
  String pageLabel(String g) { return g.equals("LAYER") ? "GENERAL" : g.equals("EASY") ? "ALL IN ONE" : g; }
  void goTo(String g) { fillFilter=0; int gi = P.groups.indexOf(g); if (gi >= 0) { group = gi; scrollY = 0; focusTag = null; search = ""; searchFocus = false; } }
  // a folded setting still shows when it holds its own value here
  boolean folded(Param p) {
    if (showAll || !ADVANCED.contains(p.id)) return false;
    return !own(p) && shown(p) == p.def;
  }

  void draw() {
    hits.clear();
    noStroke(); fill(34, 39, 44); rect(CANVAS, 0, PANEL_W, H0);
    textAlign(LEFT);
    fill(236, 234, 224); textSize(20); text(L("STITCH LAB"), x0, 33);
    // project buttons
    String[] lb = {"EXAMPLES ▾", "NEW", "OPEN", "SAVE", "SAVE AS", "UNDO", "REDO"};
    Runnable[] act = {() -> openExamples(), () -> replaceWork(() -> newProject()), () -> openAny(), () -> saveProject(false), () -> saveProject(true), () -> undo(), () -> redo()};
    float bx = x0 + w - 7 * 49;
    drawLangButton();
    for (int i = 0; i < 7; i++) { button(bx + i * 49, 14, 46, 24, lb[i], i == 3 && historyPos >= 0 && savedState != null && !history.get(historyPos).equals(savedState), act[i]); tag("file:" + lb[i]); }
    // the steps, then the pages of the current step
    int step = stepOf(P.groups.get(group));
    float sw = w / (float) SECTIONS.length;
    for (int i = 0; i < SECTIONS.length; i++) {
      final String first = SECTIONS[i][1];
      button(x0 + i * sw, 48, sw - 4, 26, SECTIONS[i][0], i == step, () -> goTo(first));
      tag("step:" + i);
    }
    String[] pages = SECTIONS[step];
    if (pages.length >= 2) {
      float pw = w / max(6.0f, pages.length - 1);
      for (int i = 1; i < pages.length; i++) {
        final String pg = pages[i];
        final int gi = P.groups.indexOf(pg);
        if (gi < 0) continue;
        int fmode = round(valueFor("fill.mode", null));
        boolean idle = pg.equals("HATCH") && (fmode < 3 || fmode == 13 || fmode == 16 || fmode == 17);   // greyed: the fill type is not a hatch
        button(x0 + (i - 1) * pw, 78, pw - 4, 22, pageLabel(pg), gi == group && search.length() == 0, () -> goTo(pg));
        if (idle) { fill(34, 39, 44, 150); noStroke(); rect(x0 + (i - 1) * pw, 78, pw - 4, 22, 4); }
        tag("tab:" + pg);
      }
    }
    searchBox(x0, 106, w-168, 26);
    button(x0+w-162,106,162,26,clip(scopeName(),22)+"  …",false,()->scopeMenu()); tag("scope");
    // the settings, scrolling between contentTop and the report
    float top = contentTop, bottom = reportY - 34;
    int first = hits.size();
    StitchLab.this.clip(CANVAS, top, PANEL_W, bottom - top);
    clipTop = top; clipBottom = bottom;
    float y = top + 4 - scrollY, start = y;
    String g = P.groups.get(group);
    if (search.length() > 0) { y = searchResults(y); g = ""; }
    else if ((perLayer(g) || g.equals("THREADS") || g.equals("ORDER") || g.equals("EASY")) && svgActive()) y = layerBanner(y);
    else if (perLayer(g) || g.equals("THREADS") || g.equals("ORDER") || g.equals("EASY")) y = objectBanner(y);
    if (g.length() > 0 && hiddenCount() > 0 && (perLayer(g) || g.equals("THREADS") || g.equals("ORDER") || g.equals("SVG") || g.equals("EASY"))) {
      fill(255, 170, 80); textSize(11);
      text(hiddenCount() + " " + L("hidden from the view (still sewn)"), x0, y + 12);
      button(x0 + w - 150, y - 2, 148, 20, "SHOW EVERYTHING", false, () -> showEverything());
      tag("showall");
      y += 26;
    }
    if (g.equals("THREADS")) y = threadsPage(y);
    if (g.equals("EASY")) y = easyPage(y);
    if (g.equals("NOTES")) y = notesPage(y);
    if (g.equals("TAPESTRY")) y = tapestryPage(y);
    if (g.equals("SVG") && svgActive()) {      // the next step, in one click
      button(x0, y, w, 26, L("NEXT: PREPARE THE STITCHES (ALL IN ONE PAGE)") + "  >", true, () -> goTo("EASY"));
      tag("easygo");
      y += 34;
    }
    if (g.equals("ORDER")) y = orderPage(y);
    if (g.equals("VIEW")) {
      // the size of the whole interface (kept for next time); the window can also be resized by its corner
      int cur = 0;
      for (int i = 0; i < UI_SIZES.length; i++) if (abs(UI_SIZES[i] - ui) < abs(UI_SIZES[cur] - ui)) cur = i;
      String[] names = new String[UI_SIZES.length];
      for (int i = 0; i < names.length; i++) names[i] = round(UI_SIZES[i] * 100) + " %";
      choiceList("Interface size (text and buttons)", names, cur, y, (k) -> setUiSize(UI_SIZES[k]), "uisize");
      y += 30;
    }
    if (g.equals("MACHINE")) {
      button(x0, y, 300, 24, "WORKSHEET TO PRINT (1:1)", false, () -> worksheetOnly());
      tag("worksheet");
      y += 30;
      button(x0, y, 300, 24, "PRINT & STITCH: BACKGROUND TO PRINT", false, () -> printBackground());
      tag("printbg");
      y += 32;
    }
    // a setting from another tab that belongs here too (the same setting, not a copy)
    if (g.equals("TRANSFORM")) { paramRow(P.get("m.hoop"), y); y += rowH; }
    if (g.equals("SATIN") && round(valueFor("fill.mode", null)) == 13 && round(shown(P.get("satin.style"))) == 1) {
      fill(255, 170, 80); textSize(12);
      text(L("E-stitch (blanket) is an edge stitch: it is used on satin lines. Satin fills are sewn as normal satin; the carved styles work on them."), x0, y + 4, w, 40);
      y += 44;
    }
    if (g.equals("SATIN") && svgActive() && round(shown(P.get("svg.strokeas"))) != 2) {
      // satin is how lines (strokes) are sewn: say so, and offer it in one click
      fill(255, 170, 80); textSize(12);
      text(L("Satin sews lines (strokes) as smooth, shiny columns, and filled shapes when their Fill type is Satin. Now lines are sewn in satin only when wider than the Auto width (3 STITCHES > GENERAL)."), x0, y + 4, w, 50);
      button(x0, y + 50, 250, 24, "SEW ALL LINES IN SATIN", true, () -> apply(P.get("svg.strokeas"), 2));
      tag("satinon");
      button(x0 + 256, y + 50, 250, 24, "FILL THE SHAPES IN SATIN", true, () -> apply(P.get("fill.mode"), 13));
      tag("satinfill");
      y += 84;
    }
    if (g.equals("FILL") && round(valueFor("fill.mode", null)) == 13) {
      fill(255, 170, 80); textSize(12);
      text(L("Satin fill: its density, pull compensation, longest stitch and underlay are on the SATIN page. The row angle is below."), x0, y + 4, w, 40);
      button(x0, y + 40, 200, 22, "SATIN SETTINGS  >", false, () -> goTo("SATIN"));
      tag("gosatin");
      y += 70;
    }
    if (g.equals("HATCH") && round(valueFor("fill.mode", null)) < 3) {
      fill(255, 170, 80); textSize(12);
      text(L("These settings are used when FILL > Fill type is a Hatch, Meander or Space-filling curve."), x0, y + 4, w, 40);
      y += 40;
    }
    if (g.equals("FILL")) {
      y = stitchTiles(y);
      // quick styles, folded by default (a click on the title opens them)
      button(x0, y, w, 22, (stylesOpen ? "▾ " : "▸ ") + L("Quick styles (several settings at once)"), stylesOpen, () -> stylesOpen = !stylesOpen);
      tag("stylesfold");
      y += 28;
      if (stylesOpen) y = styleTiles(x0, y, w, 6, true) + 6;
    }
    if(g.equals("HATCH") && round(shown(P.get("fill.mode")))==20) {
      y=guidePanel(y);
      y=easyRows(new String[]{"guide.0","guide.1","guide.2","guide.3","guide.4"},y);
    }
    int foldedN = 0;
    for (Param p : P.inGroup(g)) if (relevant(p, null)) {
      if (g.equals("TAPESTRY")) break;                        // laid out by tapestryPage
      if(p.id.equals("guide.0")) y=guidePanel(y);
      if (p.id.equals("fill.mode") && g.equals("FILL")) continue;     // chosen with the tiles above
      if (p.id.equals("thread.weight")) continue;            // in 2 THREADS
      if (p.id.startsWith("seq.")) continue;                 // on 6 SEW > ORDER
      if (folded(p)) { foldedN++; continue; }
      // LAYER: the fill angle sits here too, just before the gradient switch
      if (p.id.equals("svg.gradangle")) { paramRow(P.get("fill.angle"), y, "Stitch angle of fills (deg)"); y += rowH; }
      paramRow(p, y); y += rowH;
      if(p.id.equals("gen.type") && P.i("gen.type")>=CARD_GEN) {
        if(P.i("gen.type")==TYPE_GEN) { button(x0,y,w,26,L("Edit text")+" · "+clip(letterText,40),true,()->editLetters()); y+=34; }
        if(P.i("gen.type")==RAIL_GEN) { textSize(13); fill(222); text(L("Drag the paired dots on the canvas to shape the satin."),x0,y+14); y+=26;
          button(x0,y,w,24,"Reset rails",false,()->{ rails=defaultRails(); needRebuild=true; }); y+=32; }
        if(P.i("gen.type")==CARD_GEN) { textSize(13); fill(222); text(L("Columns vary spacing by −20%, 0%, +20%. Rows turn by −30°, 0°, +30°."),x0,y+4,w,42); y+=46; }
        y=easyLink("STITCHES",P.i("gen.type")==RAIL_GEN?"SATIN":"EASY",y);
      }
    }
    if (foldedN > 0 || (showAll && g.length() > 0 && hasAdvanced(g))) {
      button(x0, y + 2, 220, 22, showAll ? "▾ FEWER OPTIONS" : L("▸ MORE OPTIONS") + " (" + foldedN + ")", showAll, () -> showAll = !showAll);
      tag("moreopts");
      y += 32;
    }
    if (g.equals("SVG")) y = svgSection(y + 4);
    if (g.equals("TRANSFORM")) {
      y += 6;
      button(x0, y, 170, 24, "FIT TO HOOP", false, () -> fitToHoop(1));
      tag("fithoop");
      button(x0 + 176, y, 170, 24, "CENTRE IN HOOP", false, () -> centreInHoop());
      tag("centrehoop");
      button(x0 + 352, y, 168, 24, "MEASURE  (M)", measuring, () -> { measuring = !measuring; measure = null; });
      tag("measure");
      y += 30;
      button(x0, y, 346, 24, "PICK THE SMALLEST HOOP THAT FITS", false, () -> smallestHoop());
      tag("autohoop");
      if (tooBigForHoop() && !tapOn()) {
        y += 30;
        fill(255, 170, 80); textSize(11);
        text(L("Larger than the hoop: it can be sewn in ") + hoopTiles().size() + L(" hoopings (dashed on the preview)."), x0, y + 14);
        y += 22;
        button(x0, y, 346, 24, "SEW IT AS A TAPESTRY IN PARTS  >", true, () -> { setTapestry(true); goTo("TAPESTRY"); });
        tag("split");
      }
      fill(171, 183, 181); textSize(11);
      text(L("On the preview: drag inside the box to move, a corner to scale,\nthe round handle to rotate (Shift: 15 degree steps)."), x0, y + 42);
      y += 66;
    }
    if (g.equals("DESIGN") && P.i("gen.type") == CAL_GEN) {
      // the calibration sample: how to use it, what the measurements say, and apply
      fill(200, 214, 210); textSize(12);
      text(L("Sew this sample on the cloth and with the thread of your piece, with a stabiliser. Then measure it with a ruler and type the numbers above: the suggestions appear here."), x0, y + 4, w, 50);
      y += 52;
      String[] sug = calSuggestions();
      fill(255, 214, 150); textSize(12);
      for (String sline : sug) { text(sline, x0, y + 4, w, 34); y += 34; }
      if (sug.length > 0) { button(x0, y, w, 26, L("APPLY THESE SETTINGS"), true, () -> calApply()); tag("calapply"); y += 34; }
    }
    if (g.equals("DESIGN") && P.i("gen.type") == COMP_GEN) {
      fill(171, 183, 181); textSize(11);
      text(L("The shapes behave like an SVG: click them to give them their own settings;\nthe SVG and GRADIENTS tabs list their layers, colours and gradients."), x0, y + 12);
      button(x0, y + 34, 200, 24, "EXPORT SHAPES SVG", false, () -> exportShapesSvg());
      tag("exportShapes");
      y += 66;
    }
    if (g.equals("GRADIENTS")) y = gradientSection(y);
    contentH = round(y - start);
    noClip();
    // controls scrolled out of view cannot be clicked
    for (int i = hits.size() - 1; i >= first; i--) { Hit h = hits.get(i); if (h.y + h.h / 2 < top || h.y + h.h / 2 > bottom) hits.remove(i); }
    int maxScroll = max(0, contentH - round(bottom - top) + 8);
    scrollY = constrain(scrollY, 0, maxScroll);
    if (maxScroll > 0) {
      float bh = (bottom - top) * (bottom - top) / (contentH + 8), by = top + (bottom - top - bh) * scrollY / maxScroll;
      noStroke(); fill(60, 72, 78); rect(CANVAS + PANEL_W - 10, top, 5, bottom - top, 3);
      fill(150, 170, 172); rect(CANVAS + PANEL_W - 10, by, 5, bh, 3);
    }

    // Keep an overview at a readable size. The complete report scrolls independently.
    y=reportY-27;
    stroke(64,78,82); line(x0,y-6,x0+w,y-6); noStroke();
    fill(238,236,227); textSize(15);
    text(nfc(report.stitches)+" "+L("stitches")+"     ·     "+minutes(report.seconds),x0,y+18);
    button(x0+w-146,y,146,24,"Full report…",false,()->fullReport()); tag("issues");
    y+=35;
    textSize(13); fill(195,206,206);
    String size=report.stitches>0?nf(report.maxX-report.minX,1,1)+" × "+nf(report.maxY-report.minY,1,1)+" mm":"—";
    text(size+"    ·    "+design.hoop.name,x0,y+12);
    text(plan.spools.size()+" "+L("colour blocks")+"    ·    "+report.trims+" "+L("trims")+"    ·    "+report.jumps+" "+L("jumps"),x0,y+34);
    y+=47;
    if(previousView!=null || report.hotCells>0) {
      button(x0,y,w,24,previousView!=null?L("Return to view"):report.hotCells+" mm²    ·    "+L("Zoom to densest point")+"   ›",true,()->locateHeat());
      tag("issues"); y+=29;
    }
    textSize(12);
    String issue=report.warnings.isEmpty()?L("No warnings"):report.warnings.get(0);
    if(report.warnings.size()>1) issue+="   +"+(report.warnings.size()-1);
    fill(report.warnings.isEmpty()?color(122,202,157):color(255,154,114));
    text(clip(issue,72),x0,y+13);
    hits.add(new Hit(x0,y-2,w,22,()->{ issueMenu(); placeMenu(mouseX,mouseY); })); tag("issues");
    if(hiddenCount()>0) {fill(255,170,80);text(hiddenCount()+" "+L("hidden from the view (still sewn)"),x0,y+34);}
    else if(tapOn() && tapestryLine()!=null) {fill(183,209,211); text(clip(tapestryLine(),74),x0,y+34);}
    else if(!report.lines.isEmpty()) {fill(161,178,180); text(clip(report.lines.get(min(1,report.lines.size()-1)),76),x0,y+34);}
    float bw = w / 4.0f;
    button(x0, H0 - 78, bw - 4, 30, "JEF + DST  (E)", true, () -> exportDesign(null));
    tag("export");
    button(x0 + bw, H0 - 78, bw - 4, 30, "PLAY  (Space)", false, () -> preview.togglePlay());
    button(x0 + 2 * bw, H0 - 78, bw - 4, 30, "FIT  (F)", false, () -> preview.fit());
    button(x0 + 3 * bw, H0 - 78, bw - 4, 30, "NEW SEED  (R)", false, () -> { P.set("gen.seed", (int) random(1000)); needRebuild = true; });
    fill(120, 130, 132); textSize(11);
    String hint = "Click: select  Cmd+click: add  Drag: area  Cmd+A: all  Esc: none  Right-click: menu  Two fingers: move  Cmd+two fingers: zoom";
    String hl = L(hint);
    if (textWidth(hl) > w) textSize(11 * w / textWidth(hl));
    text(hl, x0, H0 - 26);
    textSize(11);
    if (paletteFor != NO_PAINT) palette();
    if (fabricOpen) fabricPicker();
    if (dropOpts != null) dropdown();
    else if (!menuOpen()) tooltip();
  }

  // Info tip for the setting or tab under the mouse, after a short rest.
  void tooltip() {
    String t = null;
    for (int i = hits.size() - 1; i >= 0; i--) if (hits.get(i).in(mouseX, mouseY)) { t = hits.get(i).tag; break; }
    if (paletteFor != NO_PAINT && t != null && !(t.equals("fabric") || t.equals("keepcolour") || t.equals("threadscope"))) t = null;
    if (t == null || !t.equals(hoverTag)) { hoverTag = t; hoverSince = millis(); return; }
    if (millis() - hoverSince < 450) return;
    String id = t.startsWith("style:") ? "ui:styles" : t.startsWith("dial:") ? t.substring(5) : t.startsWith("tile:") ? "fill.mode" : t.startsWith("linetile:") ? "svg.strokeas" : t.startsWith("param:") ? t.substring(6) : t.startsWith("gparam:") ? t.substring(7) : t.startsWith("tab:") || t.startsWith("step:") || t.equals("search") || t.equals("moreopts") ? t : t.startsWith("check:") || t.startsWith("layer:") ? "ui:layers" : t.startsWith("colour:") ? "ui:colours" : t.equals("fabric") || t.equals("keepcolour") || t.equals("threadscope") || t.equals("ui:lang") || t.equals("fithoop") || t.equals("centrehoop") || t.equals("measure") || t.equals("autohoop") || t.equals("worksheet") || t.equals("split") || t.equals("printbg") || t.equals("showall") || t.equals("easygo") || t.equals("tapexport") || t.equals("tapon") || t.equals("file:EXAMPLES ▾") || t.equals("calapply") ? t : t.startsWith("eye:") ? "eye" : null;
    if (id == null) return;
    String text = helpFor(id);
    if (text.length() == 0) return;
    if (id.startsWith("step:")) {   // say which pages the step holds
      String[] sec = SECTIONS[int(id.substring(5))];
      String list = "";
      for (int k = 1; k < sec.length; k++) list += (k > 1 ? ", " : "") + L(pageLabel(sec[k]));
      text += "\n" + L("Pages: ") + list;
    }
    if (P.map.containsKey(id)) {
      Param p = P.get(id);
      String level = !perLayer(p.group) ? "" : "  " + L(!picks().isEmpty() ? "Applies to: the selected shapes." : editLayer() != null ? "Applies to: this layer." : "Applies to: the whole design.");
      text += "\n" + (p.type == T_SLIDER ? L("Range ") + P.fmtV(p, p.lo) + L(" to ") + P.fmtV(p, p.hi) + L(", default ") + P.fmtV(p, p.def) + "." : L("Default: ") + L(P.fmtV(p, p.def)) + ".") + level + "  " + L("Double-click to reset.");
    }
    textSize(12);
    float tw = 330, lines = ceil(textWidth(text) / (tw - 26)) + 3;
    float tx = min(mouseX + 14, W0 - tw - 6), ty = mouseY + 18;
    float th = lines * 16 + 12;
    if (ty + th > H0 - 6) ty = mouseY - th - 8;
    noStroke(); fill(16, 20, 24, 240); rect(tx, ty, tw, th, 6);
    fill(236, 234, 224); text(text, tx + 10, ty + 8, tw - 20, th - 10);
  }

  void paramRow(Param p, float y) { paramRow(p, y, p.label); }
  void paramRow(Param p, float y, String label) {
    if (p.id.equals("view.fabricrgb")) { fabricRow(y); return; }
    final Param fp = p;
    float v = shown(p);
    boolean mine = own(p);
    fill(206, 211, 207); textSize(12); text(L(label), x0, y + 11);
    textAlign(RIGHT);
    fill(mine ? color(255, 170, 80) : p.type == T_SLIDER ? color(236, 234, 224) : color(120, 200, 200));
    String valText = (mixed(p) ? L("mixed  ") : "") + L(P.fmtV(p, v)) + (p.type == T_CHOICE ? "  ▾" : "");
    text(valText, x0 + w, y + 11);
    if (p.type == T_CHOICE && hasIcons(p.id) && !mixed(p)) {
      // a picture of the chosen option, just left of its name
      float iw = 30, ih = 16, ix = x0 + w - textWidth(valText) - iw - 8;
      stroke(mine ? color(255, 170, 80) : color(120, 200, 200)); strokeWeight(1); noFill();
      float c0 = max(y - 3, clipTop), c1 = min(y - 3 + ih, clipBottom);
      if (c1 > c0) { StitchLab.this.clip(ix, c0, iw, c1 - c0); choiceIcon(p.id, round(v), ix, y - 3, iw, ih); }
      StitchLab.this.clip(CANVAS, clipTop, PANEL_W, clipBottom - clipTop);
      noStroke();
      fill(mine ? color(255, 170, 80) : p.type == T_SLIDER ? color(236, 234, 224) : color(120, 200, 200));
    }
    textAlign(LEFT);
    if (("param:" + p.id).equals(focusTag)) { noFill(); stroke(120, 200, 200); strokeWeight(1); rect(x0 - 6, y - 5, w + 12, rowH, 4); noStroke(); }
    if (p.type == T_SLIDER) {
      float kx = map(v, p.lo, p.hi, x0, x0 + w);
      stroke(60, 72, 78); strokeWeight(4); line(x0, y + 20, x0 + w, y + 20);
      stroke(mine ? color(220, 140, 60) : color(96, 170, 171)); line(x0, y + 20, kx, y + 20);
      noStroke(); fill(p == active ? 255 : 210); ellipse(kx, y + 20, 10, 10);
    }
    final float rowY = y;
    if (p.id.equals("fill.angle") || p.id.equals("xf.rot") || p.id.equals("img.barangle") || p.id.equals("blend.rowangle")) {
      // a dial: drag round it to set the angle (the stitch rows are drawn on the shape meanwhile)
      final float dcx = x0 + w * 0.6f, dcy = y + 6;
      float a = radians(shown(p));
      noFill(); stroke(dialParam == p ? color(255, 170, 80) : color(120, 140, 142)); strokeWeight(1.2f);
      ellipse(dcx, dcy, 20, 20);
      stroke(255, 170, 80); strokeWeight(2); line(dcx - cos(a) * 9, dcy - sin(a) * 9, dcx + cos(a) * 9, dcy + sin(a) * 9);
      noStroke();
      dialAt = new float[] {dcx, dcy};
    } else dialAt = null;
    if (p.id.equals(pendingDrop) && frameCount > 3) { pendingDrop = null; openDrop(p, null, y, round(shown(p))); }
    hits.add(new Hit(x0, y - 4, w, rowH, () -> {
      if (fp.type == T_SLIDER) { active = fp; dragged(); }
      else if (fp.type == T_TOGGLE) apply(fp, shown(fp) > 0.5f ? 0 : 1);
      else openDrop(fp, null, rowY, round(shown(fp)));
    }));
    tag("param:" + p.id);
    if (dialAt != null) {
      final float dcx = dialAt[0], dcy = dialAt[1];
      hits.add(new Hit(dcx - 12, dcy - 12, 24, 24, () -> { dialParam = fp; dialCx = dcx; dialCy = dcy; dragged(); }));
      tag("dial:" + p.id);
    }
  }

  // Which settings the rows below change: all layers, or one layer's own.
  float layerBanner(float y) {
    final SvgLayer l = editLayer();
    final ArrayList<SvgItem> ss = editShapes();
    noStroke(); fill(!ss.isEmpty() ? color(110, 50, 40) : l == null ? color(42, 52, 58) : color(86, 60, 30)); rect(x0, y, w, 26, 4);
    button(x0 + 3, y + 3, 24, 20, "<", false, () -> cycleLayer(-1));
    tag("prevLayer");
    button(x0 + 30, y + 3, 24, 20, ">", false, () -> cycleLayer(1));
    tag("nextLayer");
    fill(236, 234, 224); textSize(12);
    String name = ss.size() == 1 ? L("Shape: ") + clip(ss.get(0).name, 14) + L(" in ") + clip(layerOf(ss.get(0)).name, 10)
      : ss.size() > 1 ? ss.size() + " " + L("shapes selected  (changes go to all)")
      : l == null ? L("Whole composition   (click shapes to edit them)") : L("Layer: ") + clip(l.name, 20) + "   " + L("(orange = its own)");
    text(name + (ss.isEmpty() ? "  ▾" : ""), x0 + 62, y + 18);
    if (ss.isEmpty()) {
      // what the settings below change: pick it from a list
      final String[] levels = new String[svgDoc.layers.size() + 1];
      levels[0] = L("Whole composition (all layers)");
      for (int i = 0; i < svgDoc.layers.size(); i++) levels[i + 1] = L("Layer: ") + svgDoc.layers.get(i).name + "   (" + svgDoc.layers.get(i).items.size() + ")";
      final float rowY = y + 6;
      hits.add(new Hit(x0 + 58, y, w - 150, 26, () -> openList(levels, layerSel + 1, rowY, (k) -> { layerSel = k - 1; sel.clear(); })));
      tag("levellist");
    }
    if (!ss.isEmpty()) {
      button(x0 + w - 234, y + 3, 72, 20, "DELETE", false, () -> deleteSelection());
      tag("deleteSel");
      button(x0 + w - 158, y + 3, 70, 20, "DESELECT", false, () -> sel.clear());
      tag("deselect");
      button(x0 + w - 85, y + 3, 82, 20, "RESET SHAPES", false, () -> { for (SvgItem it : ss) it.over.clear(); needRebuild = true; });
      tag("resetShape");
    } else if (l != null) { button(x0 + w - 86, y + 3, 83, 20, "RESET LAYER", false, () -> { l.over.clear(); needRebuild = true; }); tag("reset"); }
    else if (removedCount() > 0) { button(x0 + w - 150, y + 3, 147, 20, L("Bring back deleted") + " (" + removedCount() + ")", false, () -> restoreRemoved()); tag("restoreRemoved"); }
    // select by kind: all, filled, lines without fill, gradients, invert
    float sbx = ss.isEmpty() && l == null && removedCount() == 0 ? x0 + w - 120 : x0 + w - 330;
    if (ss.isEmpty()) {
      final float rowY = y + 6;
      button(sbx, y + 3, 116, 20, "SELECT  ▾", false, () -> openList(SELECT_KINDS, -1, rowY, (k) -> selectKind(k)));
      tag("selectkind");
    }
    return y + 34;
  }

  // Pattern makers: the banner says whether changes go to the whole design or
  // to the objects clicked in the preview.
  float objectBanner(float y) {
    int n = objSel.size();
    noStroke(); fill(n > 0 ? color(110, 50, 40) : color(42, 52, 58)); rect(x0, y, w, 26, 4);
    fill(236, 234, 224); textSize(12);
    text(n == 0 ? L("Whole design   (click a column, fill or line to edit it alone)") : n + " " + L(n == 1 ? "object selected  (changes go to it)" : "objects selected  (changes go to all)"), x0 + 8, y + 18);
    if (n > 0) {
      button(x0 + w - 234, y + 3, 72, 20, "DELETE", false, () -> deleteSelection());
      tag("deleteSel");
      button(x0 + w - 158, y + 3, 70, 20, "DESELECT", false, () -> objSel.clear());
      tag("deselect");
      button(x0 + w - 85, y + 3, 82, 20, "RESET THEM", false, () -> { for (int i : objSel) objOver.remove(i); needRebuild = true; });
      tag("resetShape");
    } else if (objRemoved.size() > 0) { button(x0 + w - 150, y + 3, 147, 20, L("Bring back deleted") + " (" + objRemoved.size() + ")", false, () -> restoreRemoved()); tag("restoreRemoved"); }
    return y + 34;
  }

  void cycleLayer(int d) {
    if (svgDoc == null) return;
    sel.clear();
    int n = svgDoc.layers.size() + 1;
    layerSel = Math.floorMod(layerSel + 1 + d, n) - 1;
  }

  String clip(String s, int n) { return s.length() <= n ? s : s.substring(0, n - 1) + "…"; }

  float svgSection(float y) {
    fill(236, 234, 224); textSize(13);
    text(svgDoc == null ? "No SVG loaded" : clip(svgDoc.name, 34), x0, y + 16);
    button(x0 + w - 190, y, 92, 24, "OPEN SVG", true, () -> openSvg());
    button(x0 + w - 94, y, 92, 24, "RELOAD", false, () -> { if (svgDoc != null && svgDoc == fileDoc) loadSvg(svgDoc.path); });
    y += 34;
    textSize(12);
    if (svgDoc == null) {
      fill(171, 183, 181);
      text(L("Open an SVG (Inkscape or Illustrator). Filled shapes become fills,\nstrokes become running stitch or satin, gradient fills become\ntwo-thread blends. Each layer gets its own settings; each colour\nits own thread."), x0, y + 4);
      return y + 80;
    }
    if (!svgActive()) {
      fill(255, 170, 80); text(L("The design generator is not the SVG file."), x0, y + 14);
      button(x0 + w - 150, y, 148, 22, "SEW THE SVG", true, () -> { P.set("gen.type", SVG_GEN); needRebuild = true; });
      y += 30;
    }
    float colW = (w - 16) / 2;
    colX = x0 + colW + 16;
    listTop = y + 22;
    int rows = max(3, min(14, floor((reportY - 24 - listTop) / listRow)));
    fill(141, 170, 172); textSize(11);
    text(L("LAYERS   click name = edit its settings"), x0, y + 12);
    text(L("COLOURS > THREADS   click to choose"), colX, y + 12);
    textSize(12);

    // layers: the first row means "all layers"
    int n = svgDoc.layers.size() + 1;
    layerScroll = constrain(layerScroll, 0, max(0, n - rows));
    for (int r = 0; r < rows && r + layerScroll < n; r++) {
      final int li = r + layerScroll - 1;
      float ry = listTop + r * listRow;
      boolean chosen = li == layerSel;
      noStroke(); fill(chosen ? color(86, 60, 30) : color(40, 47, 52)); rect(x0, ry, colW, listRow - 2, 3);
      if (li < 0) {
        fill(226, 233, 226); text(L("All layers (shared settings)"), x0 + 8, ry + 14);
        hits.add(new Hit(x0, ry, colW, listRow - 2, () -> { layerSel = -1; sel.clear(); }));
        tag("layer:all");
        continue;
      }
      final SvgLayer l = svgDoc.layers.get(li);
      stroke(150); strokeWeight(1); fill(l.on ? color(96, 170, 171) : color(40, 47, 52)); rect(x0 + 6, ry + 4, 11, 11, 2); noStroke();
      hits.add(new Hit(x0, ry, 24, listRow - 2, () -> { l.on = !l.on; needRebuild = true; }));
      tag("check:" + li);
      fill(l.on ? color(226, 233, 226) : color(130, 138, 140));
      text(clip(l.name, 20), x0 + 24, ry + 14);
      textAlign(RIGHT); fill(l.over.isEmpty() ? color(130, 138, 140) : color(255, 170, 80));
      text(l.items.size() + (l.over.isEmpty() ? "" : "  *" + l.over.size()), x0 + colW - 6, ry + 14);
      textAlign(LEFT);
      hits.add(new Hit(x0 + 24, ry, colW - 24, listRow - 2, () -> { layerSel = li; sel.clear(); }));
      tag("layer:" + li);
      // the eye: shown on the preview or hidden from it (still sewn; the box on the left says whether it is sewn)
      float ex = x0 + colW - 58, ey = ry + 9;
      noFill(); stroke(l.viewHidden ? color(110, 118, 120) : color(206, 211, 207)); strokeWeight(1.2f);
      arc(ex, ey + 4, 16, 12, PI + 0.3f, TWO_PI - 0.3f); arc(ex, ey - 4, 16, 12, 0.3f, PI - 0.3f);
      if (l.viewHidden) line(ex - 7, ey + 5, ex + 7, ey - 5); else { noStroke(); fill(206, 211, 207); ellipse(ex, ey, 4, 4); }
      noStroke();
      hits.add(new Hit(ex - 10, ry, 20, listRow - 2, () -> { l.viewHidden = !l.viewHidden; preview.invalidate(); }));
      tag("eye:" + li);
    }
    if (layerScroll > 0) { fill(171, 183, 181); text(L("▲"), x0 + colW - 14, listTop - 6); }
    if (layerScroll + rows < n) { fill(171, 183, 181); text(L("▼ ") + (n - rows - layerScroll) + " more", x0, listTop + rows * listRow + 12); }

    // colours
    int m = svgDoc.colours.size();
    colourScroll = constrain(colourScroll, 0, max(0, m - rows));
    for (int r = 0; r < rows && r + colourScroll < m; r++) {
      final int c = svgDoc.colours.get(r + colourScroll);
      float ry = listTop + r * listRow;
      noStroke(); fill(40, 47, 52); rect(colX, ry, colW, listRow - 2, 3);
      boolean mapped = svgDoc.threadOf.containsKey(c);
      int t = mapped ? svgDoc.threadOf.get(c) : c;
      threadSwatch(c, colX + 5, ry + 3, 22, listRow - 8);
      fill(206, 211, 207); text(c == FABRIC ? L("clear") : "#" + hex(c, 6), colX + 32, ry + 14);
      text(L(">"), colX + 100, ry + 14);
      threadSwatch(t, colX + 116, ry + 3, 22, listRow - 8);
      int own = shapesOwning(c);
      fill(mapped || own > 0 ? color(255, 170, 80) : color(130, 138, 140));
      text((mapped ? threadLabel(t) : L("as in SVG")) + (own > 0 ? "  +" + own + " " + L("own") : ""), colX + 144, ry + 14);
      hits.add(new Hit(colX, ry, colW, listRow - 2, () -> { if (mouseButton == RIGHT) colourMenu(c, false); else paletteFor = c; }));
      tag("colour:" + hex(c, 6));
    }
    if (colourScroll + rows < m) { fill(171, 183, 181); text(L("▼ ") + (m - rows - colourScroll) + " more", colX, listTop + rows * listRow + 12); }
    return listTop + rows * listRow + 16;
  }

  String threadLabel(int rgb) {
    for (EmbThread t : inventory) if (t.rgb == rgb) return t.name;
    if (rgb == FABRIC) return L("fabric (not sewn)");
    for (int i = 1; i < JANOME.length; i++) if ((0xff000000 | JANOME[i]) == rgb) return "Janome " + i;
    return "#" + hex(rgb, 6);
  }

  // Thread picker: the 78 colours of the Janome chart that JEF files refer to.
  boolean myThreads = false;      // thread picker: my threads.csv instead of the Janome chart
  void palette() {
    final int c = paletteFor;
    final ArrayList<SvgItem> owners = shapesUsing(c);
    final boolean only = paletteOnlySel && !owners.isEmpty();
    int[] chart = JANOME;
    String[] names = null;
    if (myThreads && inventory.size() > 0) {
      chart = new int[inventory.size() + 1];
      names = new String[inventory.size() + 1];
      for (int i = 0; i < inventory.size(); i++) { chart[i + 1] = inventory.get(i).rgb & 0xffffff; names[i + 1] = inventory.get(i).name; }
    }
    hits.add(new Hit(CANVAS, 0, PANEL_W, H0, () -> paletteFor = NO_PAINT));     // click outside closes
    float cs = 40, px = x0, py = 190;
    noStroke(); fill(22, 26, 30); rect(px - 10, py - 56, w + 20, 6 * cs + 108 + (owners.isEmpty() ? 0 : 34), 6);
    fill(236, 234, 224); textSize(13);
    text(L("Thread for ") + (c == FABRIC ? L("the see-through stops") : L("SVG colour #") + hex(c, 6)) + (only ? "  " + L("(only the selected shapes)") : ""), px + 28, py - 28);
    threadSwatch(c, px, py - 42, 20, 20);
    button(px + w - 230, py - 46, 228, 22, myThreads ? "SHOWING MY THREADS (threads.csv)" : "SHOWING JANOME CHART", myThreads, () -> myThreads = !myThreads);
    tag("inventory");
    String hoverName = null;
    for (int i = 1; i < min(chart.length, 105); i++) {
      final int t = 0xff000000 | chart[i];
      float x = px + ((i - 1) % 13) * cs, y = py + ((i - 1) / 13) * cs;
      if (names != null && mouseX >= x && mouseX < x + cs && mouseY >= y && mouseY < y + cs) hoverName = names[i];
      boolean cur = currentThread(c, owners, only) == t;
      if (cur) { fill(255, 170, 80); rect(x, y, cs, cs, 3); }
      fill(t); rect(x + 3, y + 3, cs - 6, cs - 6, 3);
      fill(brightness(t) > 140 ? 0 : 255, 160); textSize(9); text(i, x + 6, y + 14);
      hits.add(new Hit(x, y, cs, cs, () -> setThread(c, t, owners, only)));
      tag("swatch:" + i);
    }
    float by = py + max(6, ceil((min(chart.length, 105) - 1) / 13.0f)) * cs + 10;
    if (hoverName != null) { fill(236, 234, 224); textSize(12); text(hoverName, px + 28, py - 10); }
    button(px, by, 160, 24, "KEEP SVG COLOUR", false, () -> setThread(c, NO_PAINT, owners, only));
    tag("keepcolour");
    button(px + 166, by, 160, 24, "FABRIC (DON'T SEW)", currentThread(c, owners, only) == FABRIC, () -> setThread(c, FABRIC, owners, only));
    tag("fabric");
    // Reuse another colour's thread: one spool for both.
    fill(171, 183, 181); textSize(11); text(L("or same as:"), px + 338, by + 16);
    float sx = px + 404;
    for (int k = 0; k < svgDoc.colours.size() && sx < px + w - 20; k++) {
      final int other = svgDoc.colours.get(k);
      if (other == c) continue;
      final int t = svgDoc.threadOf.containsKey(other) ? svgDoc.threadOf.get(other) : other;
      if (t == FABRIC) continue;
      threadSwatch(t, sx, by + 2, 20, 20);
      hits.add(new Hit(sx, by + 2, 20, 20, () -> setThread(c, t, owners, only)));
      sx += 24;
    }
    // Which shapes the choice is for: all shapes with this colour, or only the selected ones.
    if (!owners.isEmpty()) {
      float oy = by + 34;
      button(px, oy, 250, 24, "ALL SHAPES WITH THIS COLOUR", !only, () -> paletteOnlySel = false);
      tag("threadscope");
      button(px + 256, oy, 250, 24, L("ONLY THE SELECTED SHAPES") + " (" + owners.size() + ")", only, () -> paletteOnlySel = true);
      tag("threadscope");
    }
  }

  boolean paletteOnlySel = false;    // thread picker with shapes selected: change only those (right-click > Thread sets it)
  // Selected shapes that use an SVG colour (fill, stroke or gradient stop).
  ArrayList<SvgItem> shapesUsing(int c) {
    ArrayList<SvgItem> out = new ArrayList<SvgItem>();
    for (SvgItem it : sel) if (usesColour(it, c)) out.add(it);
    return out;
  }
  boolean usesColour(SvgItem it, int c) {
    if (it.stroke == c) return true;
    if (it.gradient) return it.grad.usedColours().hasValue(c);
    return it.fill == c;
  }
  // The thread a colour is sewn with now (for the selected shapes when "only" is on).
  int currentThread(int c, ArrayList<SvgItem> owners, boolean only) {
    if (only) {
      int t = owners.get(0).threadOf.containsKey(c) ? owners.get(0).threadOf.get(c) : NO_PAINT;
      for (SvgItem it : owners) if ((it.threadOf.containsKey(c) ? it.threadOf.get(c) : NO_PAINT) != t) return NO_PAINT;
      if (t != NO_PAINT) return t;
    }
    return svgDoc.threadOf.containsKey(c) ? svgDoc.threadOf.get(c) : NO_PAINT;
  }
  // t = NO_PAINT goes back to the SVG's own colour (or, for single shapes, to the colour's choice).
  void setThread(int c, int t, ArrayList<SvgItem> owners, boolean only) {
    if (only) { for (SvgItem it : owners) { if (t == NO_PAINT) it.threadOf.remove(c); else it.threadOf.put(c, t); } }
    else if (t == NO_PAINT) svgDoc.threadOf.remove(c);
    else svgDoc.threadOf.put(c, t);
    paletteFor = NO_PAINT; needRebuild = true;
  }
  int shapesOwning(int c) {
    int n = 0;
    for (SvgLayer l : svgDoc.layers) for (SvgItem it : l.items) if (it.threadOf.containsKey(c)) n++;
    return n;
  }
  // A thread swatch; the bare fabric shows as cloth with a cross.
  void threadSwatch(int t, float x, float y, float sw, float sh) {
    if (t != FABRIC) { noStroke(); fill(t); rect(x, y, sw, sh, 2); return; }
    noStroke(); fill(214, 206, 188); rect(x, y, sw, sh, 2);
    stroke(150, 140, 120); strokeWeight(1);
    line(x + 3, y + 3, x + sw - 3, y + sh - 3); line(x + sw - 3, y + 3, x + 3, y + sh - 3);
    noStroke();
  }

  void pressed() {
    if(mouseButton==RIGHT) { panelMenu(); return; }
    searchFocus = false;
    notesDone();          // a click anywhere ends typing in the notes (a click on them starts it again)
    for (int i = hits.size() - 1; i >= 0; i--) if (hits.get(i).in(mouseX, mouseY)) {
      Hit h = hits.get(i);
      boolean dbl = h.tag.length() > 0 && h.tag.equals(lastClickTag) && millis() - lastClickTime < 400;
      lastClickTag = h.tag; lastClickTime = millis();
      if (dbl && h.tag.startsWith("param:")) { resetParam(P.get(h.tag.substring(6))); lastClickTag = null; return; }
      if (dbl && h.tag.startsWith("gparam:")) {
        for (GradInfo g : gradTargets()) g.over.remove(h.tag.substring(7));
        needRebuild = true;
        lastClickTag = null; return;
      }
      if (h.tag.startsWith("param:")) focusTag = h.tag;
      h.act.run();
      return;
    }
  }

  boolean hasAdvanced(String g) { for (Param p : P.inGroup(g)) if (ADVANCED.contains(p.id) && relevant(p, null)) return true; return false; }

  // ---- drop-down list for settings with several options ---------------------------
  // Picking an option changes the setting once (no stepping through slow ones).
  String pendingDrop;
  float dropY;
  int dropCurrent;
  final float DROP_ROW = 24;

  String[] dropOpts;
  String dropIconId;           // the setting whose options have pictures (or null)
  java.util.function.IntConsumer dropAct;
  void openDrop(final Param p, final GradInfo gi, float rowY, int current) {
    openList(p.opts, current, rowY, (opt) -> { if (gi != null) setGradAll(p, opt); else apply(p, opt); });
    dropIconId = p.id;
  }
  float dropWidth = 300;
  void openList(String[] opts, int current, float rowY, java.util.function.IntConsumer act) {
    dropOpts = opts; dropAct = act; dropY = rowY; dropCurrent = current;      // open while dropOpts != null
    dropIconId = null; dropWidth = 300;
  }

  // The example projects (examples/*.stitchlab), by their title in the interface's language.

  void openExamples() {
    File[] fs = new File(sketchPath("examples")).listFiles();
    if (fs == null) { status = L("No examples folder"); return; }
    final ArrayList<File> files = new ArrayList<File>();
    for (File f : fs) if (f.getName().endsWith(".stitchlab")) files.add(f);
    java.util.Collections.sort(files);
    JSONObject info = new File(sketchPath("examples/example_notes.json")).isFile() ? loadJSONObject(sketchPath("examples/example_notes.json")) : null;
    String[] names = new String[files.size()];
    for (int i = 0; i < files.size(); i++) {
      String stem = files.get(i).getName().replaceAll("\\.stitchlab$", "");
      String title = stem.replaceAll("^\\d+_", "").replace('_', ' ');
      if (info != null && info.hasKey(stem) && info.getJSONObject(stem).hasKey("title")) {
        JSONObject t = info.getJSONObject(stem).getJSONObject("title");
        title = t.getString(lang, t.getString("en", title));
      }
      names[i] = stem.replaceAll("_.*$", "") + "   " + title;
    }
    showGallery(files,names);
  }

  void dropdown() {
    final String[] opts = dropOpts;
    final java.util.function.IntConsumer act = dropAct;
    int n = opts.length;
    boolean pics = hasIcons(dropIconId);
    float row = min(pics ? 30 : DROP_ROW, (H0 - 40) / (float) n);      // a long list (many layers) still fits
    float lw = pics ? 340 : dropWidth, lh = n * row + 8;
    float lx = x0 + w - lw, ly = dropY + 18;
    if (ly + lh > H0 - 8) ly = max(8, dropY - lh - 4);      // not enough room below: open upwards
    // a click anywhere else closes it
    hits.add(new Hit(0, 0, W0, H0, () -> dropOpts = null));
    tag("dropclose");
    noStroke(); fill(0, 100); rect(lx + 3, ly + 4, lw, lh, 5);
    fill(30, 35, 40); stroke(80, 96, 100); strokeWeight(1); rect(lx, ly, lw, lh, 5); noStroke();
    textSize(12); textAlign(LEFT);
    for (int i = 0; i < n; i++) {
      final int opt = i;
      float ry = ly + 4 + i * row;
      boolean over = mouseX >= lx && mouseX < lx + lw && mouseY >= ry && mouseY < ry + row;
      if (i == dropCurrent) { fill(48, 91, 95); rect(lx + 3, ry, lw - 6, row, 3); }
      else if (over) { fill(60, 72, 78); rect(lx + 3, ry, lw - 6, row, 3); }
      fill(i == dropCurrent ? color(255, 255, 255) : color(226, 233, 226));
      if (pics) {
        stroke(i == dropCurrent ? color(255) : color(200, 208, 205)); strokeWeight(1); noFill();
        float iw = 44, ih = row - 8;
        StitchLab.this.clip(lx + 8, ry + 4, iw, ih);
        choiceIcon(dropIconId, i, lx + 8, ry + 4, iw, ih);
        noClip();
        noStroke(); fill(i == dropCurrent ? color(255, 255, 255) : color(226, 233, 226));
        text(L(opts[i]), lx + 62, ry + row / 2 + 5);
      } else
      text((i == dropCurrent ? "✓  " : "    ") + L(opts[i]), lx + 10, ry + row / 2 + 5);
      hits.add(new Hit(lx, ry, lw, row, () -> {
        dropOpts = null;
        act.accept(opt);
      }));
      tag("opt:" + i);
    }
  }

  // ---- settings search --------------------------------------------------------
  void searchBox(float x, float y, float bw, float bh) {
    noStroke(); fill(searchFocus ? color(24, 28, 32) : color(44, 52, 58)); rect(x, y, bw, bh, 4);
    if (searchFocus) { noFill(); stroke(96, 170, 171); strokeWeight(1); rect(x, y, bw, bh, 4); noStroke(); }
    textSize(13); textAlign(LEFT);
    boolean empty = search.length() == 0;
    fill(empty ? color(140, 150, 152) : color(236, 234, 224));
    String shownText = empty && !searchFocus ? "⌕  " + L("Search a setting (Cmd+F): thread, size, angle...") : search + (searchFocus && (millis() / 500) % 2 == 0 ? "|" : "");
    text(clip(shownText,44), x + 10, y + bh / 2 + 5);
    hits.add(new Hit(x, y, bw - (empty ? 0 : 30), bh, () -> searchFocus = true));
    tag("search");
    if (!empty) { button(x + bw - 28, y + 3, 24, bh - 6, "×", false, () -> { search = ""; searchFocus = false; }); tag("searchclear"); }
  }

  String fold(String t) {
    return java.text.Normalizer.normalize(t.toLowerCase(), java.text.Normalizer.Form.NFD).replaceAll("\\p{M}", "");
  }
  boolean matches(String q, String... texts) {
    for (String t : texts) if (t != null && fold(t).contains(q)) return true;
    return false;
  }

  // Every setting (any tab) whose name, tab or tip has the words typed.
  float searchResults(float y) {
    String q = fold(search.trim());
    int n = 0;
    String lastGroup = null;
    // pages whose name matches: a button to go there
    for (String[] sec : SECTIONS) for (int k = 1; k < sec.length; k++) {
      final String pg = sec[k];
      if (matches(q, L(pageLabel(pg)), pageLabel(pg), L(sec[0]), sec[0], helpFor("tab:" + pg))) {
        button(x0, y, 250, 22, L(sec[0]) + "  >  " + L(pageLabel(pg)), false, () -> goTo(pg));
        tag("searchpage:" + pg);
        y += 26; n++;
      }
    }
    for (Param p : P.map.values()) {
      boolean byOption=false;
      if(p.opts!=null) for(String opt:p.opts) if(matches(q,opt,L(opt))) byOption=true;
      if (!byOption && !matches(q, L(p.label), p.label, helpFor(p.id), L(p.group))) continue;
      if (!relevant(p,null)) {
        final String dest=p.id.startsWith("hatch.")?"FILL":p.group;
        button(x0,y,w,22,L(p.label)+"  ·  "+L("Inactive")+"  ›  "+L(pageLabel(dest)),false,()->goTo(dest)); y+=26; n++; continue;
      }
      String g = p.id.equals("thread.weight") ? "THREADS" : p.group;
      if (!g.equals(lastGroup)) {
        fill(141, 170, 172); textSize(11);
        text(L(SECTIONS[stepOf(g)][0]) + "  >  " + L(pageLabel(g)), x0, y + 14);
        final String pg = g;
        hits.add(new Hit(x0, y, w, 18, () -> goTo(pg)));
        y += 20; lastGroup = g;
      }
      paramRow(p, y); y += rowH; n++;
    }
    if (n == 0) { fill(171, 183, 181); textSize(12); text(L("Nothing found. Try another word, or browse the numbered steps above."), x0, y + 14); y += 24; }
    return y;
  }

  boolean searchKey() {
    if (!searchFocus) return false;
    if (key == ESC) { key = 0; search = ""; searchFocus = false; return true; }
    if (key == ENTER || key == RETURN || key == TAB) { searchFocus = false; return true; }
    if (key == BACKSPACE) { if (search.length() > 0) search = search.substring(0, search.length() - 1); scrollY = 0; return true; }
    if (key != CODED && key >= ' ' && key != DELETE) { search += key; scrollY = 0; return true; }
    return key != CODED;
  }

  // Right-click on a colour: select every shape that uses it, or change its thread.
  void colourMenu(final int c, final boolean onlySel) {
    menu.clear();
    menuHeader((c == FABRIC ? L("clear") : "#" + hex(c, 6)) + "   (" + shapesWithColour(c).size() + " " + L("shapes") + ")");
    menuItem(L("Select all shapes with this colour"), () -> { sel.clear(); sel.addAll(shapesWithColour(c)); afterSelection(); });
    menuItem(L("Add them to the selection"), () -> { for (SvgItem it : shapesWithColour(c)) if (!sel.contains(it)) sel.add(it); afterSelection(); });
    menuItem(L("Change its thread..."), () -> { paletteOnlySel = onlySel; paletteFor = c; });
    menuX = min(mouseX, W0 - MENU_W - 4);
    menuY = min(mouseY, H0 - menu.size() * MENU_ROW - 8);
  }
  ArrayList<SvgItem> shapesWithColour(int c) {
    ArrayList<SvgItem> out = new ArrayList<SvgItem>();
    if (svgDoc != null) for (SvgLayer l : svgDoc.layers) if (l.on) for (SvgItem it : l.items) if (!it.removed && usesColour(it, c)) out.add(it);
    return out;
  }

  // ---- Stitch type tiles (3 STITCHES > FILL) -----------------------------------------
  // A picture of every fill type (and, for drawings, of how lines are sewn):
  // a click gives it to the selected shapes, else the layer, else the whole design.
  final String[] FILL_SHORT = {"Tatami", "Contour", "Cross stitch", "Hatch", "Cross-hatch", "Concentric", "Spiral", "Flow",
    "Scribble", "Meander", "Curve", "Strokes", "Loose strokes", "Satin", "Motifs", "Floral", "Fur", "Long & short","Fan","Repeat","Guide", "Pebbles", "Sashiko", "Scales", "Truchet"};
  final String[] LINE_SHORT = {"Auto", "Running", "Satin", "Ripple"};
  float clipTop, clipBottom;
  int fillFilter;
  final String[] fillFilters={"All","Solid","Open lines","Texture","Shading","★"};
  // the filter family of each fill type (1 solid, 2 open lines, 3 texture, 4 shading), by fill.mode
  final int[] fillFamily={1,1,3,2,2,2,2,2,2,2,2,4,4,1,3,3,4,4,2,3,2, 3,2,2,2};    // 21 pebbles, 22 sashiko, 23 scales, 24 Truchet
  int familyOf(int mode) { return mode < fillFamily.length ? fillFamily[mode] : 2; }    // a type added later without a family: open lines
  float stitchTiles(float y) {
    fill(141, 170, 172); textSize(11);
    text(L(picks().isEmpty() ? (editLayer() != null ? "Stitch type of this layer's fills" : "Stitch type of the fills") : "Stitch type of the selected shapes"), x0, y + 10);
    y += 16;
    Param fm = P.get("fill.mode");
    int cur = mixed(fm) || previewing ? -1 : round(shown(fm));      // a type only being tried is not marked as chosen
    int cols = 6;
    for(int i=0;i<fillFilters.length;i++) {
      final int f=i;
      button(x0+i*(w+6)/6.0f,y,(w+6)/6.0f-6,21,fillFilters[i],fillFilter==i,()->fillFilter=f);
      tag("family:"+i);
    }
    y+=27;
    int pos=0;
    float tw = (w - (cols - 1) * 6) / cols, th = 64;
    for (int i = 0; i < FILL_SHORT.length; i++) {
      final int k = i;
      if(fillFilter!=0 && (fillFilter==5?!favourite(i):familyOf(i)!=fillFilter)) continue;
      float tx=x0+(pos%cols)*(tw+6),ty=y+(pos/cols)*(th+6);
      pos++;
      tile(tx, ty, tw, th, k, false, k == cur, (favourite(i)?"★ ":"")+L(FILL_SHORT[i]), () -> { commitPreview(); apply(P.get("fill.mode"), k); });
      if (mouseX >= tx && mouseX < tx + tw && mouseY >= ty && mouseY < ty + th && mouseY > clipTop && mouseY < clipBottom) hoverFill = k;
      tag("tile:" + k);
    }
    if(pos==0) { fill(172,194,194); textSize(12); text(L("Right-click a fill to add it to favourites."),x0,y+14); y+=25; }
    y+=ceil(pos/(float)cols)*(th+6)+4;
    if (svgActive()) {
      fill(141, 170, 172); textSize(11); text(L("Lines (strokes) sewn as"), x0, y + 10);
      y += 16;
      Param sa = P.get("svg.strokeas");
      int lc = mixed(sa) ? -1 : round(shown(sa));
      for (int i = 0; i < LINE_SHORT.length; i++) {
        final int k = i;
        float tx = x0 + i * (tw + 6);
        tile(tx, y, tw, 52, k, true, k == lc, LINE_SHORT[i], () -> apply(P.get("svg.strokeas"), k));
        tag("linetile:" + k);
      }
      y += 60;
    }
    return y + 4;
  }

  void tile(float tx, float ty, float tw, float th, int kind, boolean line, boolean on, String label, Runnable act) {
    boolean over = mouseX >= tx && mouseX < tx + tw && mouseY >= ty && mouseY < ty + th;
    noStroke(); fill(on ? color(48, 91, 95) : over ? color(56, 66, 72) : color(40, 47, 52)); rect(tx, ty, tw, th, 5);
    if (on) { noFill(); stroke(255, 170, 80); strokeWeight(1.5f); rect(tx, ty, tw, th, 5); noStroke(); }
    float ix = tx + 8, iy = ty + 6, iw = tw - 16, ih = th - 24;
    stroke(on ? color(255, 255, 255) : color(200, 208, 205)); strokeWeight(1); noFill();
    // the picture stays inside its tile (and inside the scrolling list)
    float cy0 = max(iy, clipTop), cy1 = min(iy + ih, clipBottom);
    if (cy1 > cy0) {
      StitchLab.this.clip(ix, cy0, iw, cy1 - cy0);
      if (line) lineIcon(kind, ix, iy, iw, ih); else fillIcon(kind, ix, iy, iw, ih);
      StitchLab.this.clip(CANVAS, clipTop, PANEL_W, clipBottom - clipTop);
    }
    noStroke(); fill(on ? color(255, 255, 255) : color(206, 211, 207)); textSize(10); textAlign(CENTER);
    text(L(label), tx + tw / 2, ty + th - 6); textAlign(LEFT);
    hits.add(new Hit(tx, ty, tw, th, act));
  }

  // small pictures of each stitch type, drawn in (x, y, w, h)
  void fillIcon(int k, float x, float y, float w, float h) {
    float cx = x + w / 2, cy = y + h / 2, r = min(w, h) / 2;
    Random ir = new Random(7 + k);      // its own randomness: the global one belongs to the design
    switch (k) {
      case 0: for (float v = 0; v < h; v += 2.5f) line(x, y + v, x + w, y + v); break;                       // tatami: dense rows
      case 1: for (float d = 0; d < r; d += 3) rect(x + d * w / h, y + d, w - 2 * d * w / h, h - 2 * d, 3); break;   // contour
      case 2: for (float a = x; a < x + w - 4; a += 6) for (float b = y; b < y + h - 4; b += 6) { line(a, b, a + 5, b + 5); line(a + 5, b, a, b + 5); } break;
      case 3: for (float d = -h; d < w; d += 6) line(x + d, y + h, x + d + h, y); break;
      case 4: for (float d = -h; d < w; d += 6) { line(x + d, y + h, x + d + h, y); line(x + d, y, x + d + h, y + h); } break;
      case 5: for (float d = 3; d < r * 1.4f; d += 3.5f) ellipse(cx, cy, 2 * d * w / h, 2 * d); break;
      case 6: { float px = cx, py = cy; for (float a = 0; a < 6 * PI; a += 0.2f) { float rr = a * r / (6 * PI) * 1.4f; float qx = cx + rr * cos(a) * w / h, qy = cy + rr * sin(a); line(px, py, qx, qy); px = qx; py = qy; } } break;
      case 7: for (float v = 2; v < h; v += 5) { float px = x, py = y + v; for (float u = 0; u <= w; u += 3) { float qy = y + v + 3 * sin(u * 0.15f + v * 0.3f); line(px, py, x + u, qy); px = x + u; py = qy; } } break;
      case 8: { float px = cx, py = cy; for (int i = 0; i < 60; i++) { float qx = constrain(px + rnd(ir, -9, 9), x, x + w), qy = constrain(py + rnd(ir, -7, 7), y, y + h); line(px, py, qx, qy); px = qx; py = qy; } } break;
      case 9: { float px = x, py = y + 3; boolean right = true; for (float v = y + 3; v < y + h; v += 5) { float qx = right ? x + w : x; float wob = 2; line(px, py, qx, v + wob); line(qx, v + wob, qx, v + 5); px = qx; py = v + 5; right = !right; } } break;
      case 10: { float s = min(w, h) / 4; float ox = cx - 2 * s, oy = cy - 2 * s; int[][] pts = {{0,0},{0,1},{1,1},{1,0},{2,0},{3,0},{3,1},{2,1},{2,2},{3,2},{3,3},{2,3},{1,3},{1,2},{0,2},{0,3}}; for (int i = 1; i < pts.length; i++) line(ox + pts[i-1][0] * s + s / 2, oy + pts[i-1][1] * s + s / 2, ox + pts[i][0] * s + s / 2, oy + pts[i][1] * s + s / 2); } break;
      case 11: { float px = cx, py = cy; for (int i = 0; i < 40; i++) { float a = rnd(ir, TWO_PI), l = rnd(ir, 2, 7); float qx = constrain(px + l * cos(a), x, x + w), qy = constrain(py + l * sin(a), y, y + h); line(px, py, qx, qy); px = qx; py = qy; } } break;
      case 12: for (int i = 0; i < 26; i++) { float px = rnd(ir, x, x + w), py = rnd(ir, y, y + h), a = rnd(ir, TWO_PI), l = rnd(ir, 2, 6); line(px, py, px + l * cos(a), py + l * sin(a)); } break;
      case 13: { boolean up = true; float px = x, py = y; for (float u = 0; u <= w; u += 2) { float qy = up ? y + h : y; line(px, py, x + u, qy); px = x + u; py = qy; up = !up; } } break;
      case 15: { float px = x, py = cy; for (float u = 0; u <= w; u += 2) { float qy = cy + 4 * sin(u * 0.15f); line(px, py, x + u, qy); px = x + u; py = qy; }
        for (int i = 0; i < 5; i++) { float u = x + 6 + i * (w - 12) / 4, vy = cy + 4 * sin((u - x) * 0.15f); float sd = i % 2 == 0 ? -1 : 1;
          if (i == 2) { line(u, vy, u + 3, vy + sd * 8); ellipse(u + 3, vy + sd * 10, 6, 6); } else { beginShape(); vertex(u, vy); quadraticVertex(u + 6, vy + sd * 2, u + 4, vy + sd * 8); quadraticVertex(u, vy + sd * 5, u, vy); endShape(); } } } break;
      case 18: for(int i=0;i<19;i++){float a=TWO_PI*i/19;line(cx+3*cos(a),cy+3*sin(a),cx+w*.48f*cos(a),cy+h*.48f*sin(a));} break;
      case 19: for(float u=x;u<x+w;u+=12) for(float v=y;v<y+h;v+=12) {quad(u,v+6,u+6,v,u+12,v+6,u+6,v+12);} break;
      case 20: for(float v=y+4;v<y+h;v+=5) bezier(x,v,x+w*.35f,v-14,x+w*.65f,v+14,x+w,v); break;
      case 21: { float[][] pb = {{.2f,.3f,.17f},{.5f,.25f,.12f},{.78f,.35f,.16f},{.33f,.72f,.14f},{.63f,.7f,.18f},{.9f,.75f,.08f},{.08f,.75f,.07f}}; for (float[] q : pb) ellipse(x + q[0] * w, y + q[1] * h, q[2] * 2 * h, q[2] * 2 * h); } break;
      case 22: { float p = 6; Random hr = new Random(3); for (float v = y + 3; v < y + h; v += p) { int bt = hr.nextInt(2); for (float u = x + bt * p; u + p <= x + w; u += 2 * p) line(u, v, u + p, v); }
        for (float u = x + 3; u < x + w; u += p) { int bt = hr.nextInt(2); for (float v = y + bt * p; v + p <= y + h; v += 2 * p) line(u, v, u, v + p); } } break;
      case 23: { float R = 7; int rw = 0; for (float v = y + R; v < y + h + R; v += R, rw++) for (float u = x + (rw % 2 == 0 ? 0 : R); u < x + w + R; u += 2 * R) { arc(u, v, 2 * R, 2 * R, PI, TWO_PI); arc(u, v, R, R, PI, TWO_PI); } } break;
      case 24: { float t = 8; Random tr = new Random(5); for (float v = y; v < y + h; v += t) for (float u = x; u < x + w; u += t) { if (tr.nextBoolean()) { arc(u, v, t, t, 0, HALF_PI); arc(u + t, v + t, t, t, PI, PI + HALF_PI); } else { arc(u + t, v, t, t, HALF_PI, PI); arc(u, v + t, t, t, -HALF_PI, 0); } } } break;
      case 17: { int[] sh = {235, 190, 140}; for (float u = x; u < x + w; u += 1.6f) { float b1 = y + h / 3 + ((round((u - x) / 1.6f) % 2 == 0) ? 3 : -3), b2 = y + 2 * h / 3 + ((round((u - x) / 1.6f) % 2 == 0) ? -3 : 3); stroke(sh[0]); line(u, y, u, b1); stroke(sh[1]); line(u, b1 - 1, u, b2); stroke(sh[2]); line(u, b2 - 1, u, y + h); } stroke(226, 233, 226); } break;
      case 16: for (float v = y + 2; v < y + h - 4; v += 7) for (float u = x; u < x + w; u += 2) { float l = rnd(ir, 3, 9), a = rnd(ir, -0.4f, 0.4f) - HALF_PI; line(u, v + 7, u + l * cos(a) * 0.5f, min(y + h, v + 7) + l * sin(a)); } break;
      case 14: for (int i = 0; i < 7; i++) { float px = rnd(ir, x + 5, x + w - 5), py = rnd(ir, y + 5, y + h - 5), rr = rnd(ir, 2.5f, 5); if (i % 2 == 0) ellipse(px, py, 2 * rr, 2 * rr); else { beginShape(); for (int j = 0; j <= 10; j++) { float a = TWO_PI * j / 10 - HALF_PI, q = j % 2 == 0 ? rr : rr * 0.45f; vertex(px + q * cos(a), py + q * sin(a)); } endShape(); } } break;
    }
  }
  float rnd(Random r, float a) { return r.nextFloat() * a; }
  float rnd(Random r, float a, float b) { return a + r.nextFloat() * (b - a); }
  void lineIcon(int k, float x, float y, float w, float h) {
    float cy = y + h / 2;
    if (k == 0) { strokeWeight(1); line(x, cy - 6, x + w * 0.45f, cy - 6); strokeWeight(3.5f); line(x + w * 0.55f, cy + 4, x + w, cy + 4); strokeWeight(1); }
    if (k == 1) { float px = x; for (float u = 0; u <= w; u += 4) { line(px, cy + 2 * sin(px * 0.2f), x + u, cy + 2 * sin((x + u) * 0.2f)); px = x + u; } }
    if (k == 2) { boolean up = true; float px = x, py = cy - 5; for (float u = 0; u <= w; u += 1.6f) { float qy = up ? cy + 5 : cy - 5; line(px, py, x + u, qy); px = x + u; py = qy; up = !up; } }
    if (k == 3) for (int i = -2; i <= 2; i++) { float px = x; for (float u = 0; u <= w; u += 4) { float qy = cy + i * 3.5f + 1.5f * sin((x + u) * 0.25f); line(px, cy + i * 3.5f + 1.5f * sin(px * 0.25f), x + u, qy); px = x + u; } }
  }

  final String[] SELECT_KINDS = {"All shapes", "Only filled shapes", "Only lines without fill", "Shapes with a gradient", "Invert the selection"};
  void selectKind(int k) {
    if (!svgActive()) return;
    ArrayList<SvgItem> was = new ArrayList<SvgItem>(sel);
    sel.clear();
    for (SvgLayer l : svgDoc.layers) if (l.on) for (SvgItem it : l.items) {
      if (it.removed) continue;
      boolean filled = it.fill != NO_PAINT || it.gradient;
      boolean take = k == 0 || (k == 1 && filled) || (k == 2 && !filled && it.stroke != NO_PAINT) || (k == 3 && it.gradient) || (k == 4 && !was.contains(it));
      if (take) sel.add(it);
    }
    afterSelection();
    status = sel.size() + " " + L(sel.size() == 1 ? "shape" : "shapes") + "   " + L(SELECT_KINDS[k]);
  }

  // ---- 6 SEW > ORDER: the colour blocks in sewing order ---------------------------
  // Each row: its thread, stitches, the shapes in it; click to select them,
  // ▶ to play the preview from there. The selection's order and stop are set above.
  float orderPage(float y) {
    paramRow(P.get("seq.order"), y); y += rowH;
    paramRow(P.get("seq.stop"), y); y += rowH;
    fill(171, 183, 181); textSize(11);
    text(L("Colour blocks in sewing order. Click one to select its shapes; ▶ plays from there.\nA stop (⏸) is a colour change to the same thread: the machine waits for you."), x0, y + 8);
    y += 40;
    if (plan == null) return y;
    int[] stitches = new int[plan.spools.size()];
    int[] startCmd = new int[plan.spools.size()];
    int sp = -1;
    for (int i = 0; i < plan.cmds.size(); i++) {
      Cmd c = plan.cmds.get(i);
      if (c.type == C_COLOR || (sp < 0 && c.type == C_STITCH)) { sp++; if (sp < startCmd.length) startCmd[sp] = i; }
      if (c.type == C_STITCH && sp >= 0 && sp < stitches.length) stitches[sp]++;
    }
    for (int s = 0; s < plan.spools.size(); s++) {
      final int si = s;
      EmbThread t = plan.threads.get(plan.spools.get(s));
      boolean stop = s > 0 && plan.spools.get(s) == plan.spools.get(s - 1) || (s > 0 && t.name.endsWith("(lay foam)"));
      noStroke(); fill(40, 47, 52); rect(x0, y, w, 24, 3);
      fill(150, 158, 160); textSize(12); text((s + 1) + ".", x0 + 6, y + 16);
      threadSwatch(t.rgb, x0 + 30, y + 4, 22, 16);
      fill(206, 211, 207);
      String objs = s < plan.spoolObjs.size() ? plan.spoolObjs.get(s).size() + " " + L("objects") : "";
      if (s < plan.spoolObjs.size() && plan.spoolObjs.get(s).size() > 0) {
        String stp = design.objects.get(plan.spoolObjs.get(s).get(0)).step;
        if (stp.length() > 0) objs = L("appliqué: ") + L(stp) + "   " + objs;
      }
      text(clip((stop ? "⏸ " : "") + threadLabel(t.rgb), 22) + "   " + nfc(stitches[s]) + " " + L("stitches") + "   " + objs, x0 + 60, y + 16);
      hits.add(new Hit(x0, y, w - 34, 24, () -> selectBlock(si)));
      tag("block:" + s);
      final int from = startCmd[s];
      button(x0 + w - 30, y + 2, 28, 20, "▶", false, () -> { preview.playFrom(from); });
      tag("playblock:" + s);
      y += 28;
    }
    return y + 8;
  }

  // the shapes (or objects) sewn in one colour block become the selection
  void selectBlock(int s) {
    if (plan == null || s >= plan.spoolObjs.size()) return;
    IntList objs = plan.spoolObjs.get(s);
    if (svgActive()) {
      sel.clear();
      for (int i : objs) if (i < design.objects.size() && design.objects.get(i).src instanceof SvgItem) {
        SvgItem it = (SvgItem) design.objects.get(i).src;
        if (!sel.contains(it)) sel.add(it);
      }
      afterSelection();
    } else {
      objSel.clear();
      for (int i : objs) if (!objSel.hasValue(i)) objSel.append(i);
      afterObjectSelection();
    }
  }

  // ---- 2 THREADS: thickness, and the thread of every colour ----------------------
  // ---- 1 DESIGN > NOTES: the project's own text ------------------------------------
  float notesPage(float y) {
    fill(141, 170, 172); textSize(11);
    text(L("Notes of this project: what it is, how it was made, what to try. They are saved with the project."), x0, y + 4, w, 30);
    y += 32;
    String t = currentNotes();
    textSize(13);
    float lh = 18, lines = 1;
    for (String para : t.split("\n", -1)) lines += max(1, ceil(textWidth(para) / (w - 24)));
    float bh = max(220, lines * lh + 30);
    noStroke(); fill(notesFocus ? color(24, 28, 32) : color(38, 45, 50)); rect(x0, y, w, bh, 5);
    if (notesFocus) { noFill(); stroke(96, 170, 171); strokeWeight(1); rect(x0, y, w, bh, 5); noStroke(); }
    boolean empty = t.length() == 0;
    fill(empty && !notesFocus ? color(120, 130, 132) : color(226, 233, 226));
    textLeading(lh);
    String shown = empty && !notesFocus ? L("Click here to write notes.") : t + (notesFocus && (millis() / 500) % 2 == 0 ? "|" : "");
    text(shown, x0 + 12, y + 10, w - 24, bh - 16);
    hits.add(new Hit(x0, y, w, bh, () -> { notesFocus = true; }));
    tag("notes");
    y += bh + 8;
    fill(120, 130, 132); textSize(11);
    text(L("Enter: new line   Cmd+V: paste   Esc or a click outside: done"), x0, y + 4);
    return y + 24;
  }

  // ---- 7 TAPESTRY: everything for a piece larger than the hoop, on one page ---------
  // A switch, then numbered parts in the order they are decided: the size, the
  // hoop, how the parts are joined, the seams, the order; then what it gives and
  // the export. The settings are the TAPESTRY group (and the hoop).
  float tapestryPage(float y) {
    boolean on = tapOn();
    button(x0, y, w, 32, on ? L("ON: THE PIECE IS SEWN IN PARTS  (click to turn off)") : L("TURN ON: SEW A PIECE LARGER THAN THE HOOP, IN PARTS"), on, () -> setTapestry(!tapOn()));
    tag("tapon");
    y += 40;
    TapGrid tg = currentGrid();
    float s = 1 + P.f("tap.shrink") / 100;
    if (!on) {
      fill(200, 214, 210); textSize(12);
      text(L("A tapestry is cut into parts as big as the hoop. Each part is sewn in its turn: on one cloth that is hooped again for every part, lined up with registration crosses, or on separate panels that are sewn together afterwards. Turning it on does not change your design: then give it the size you want."), x0, y, w, 80);
      y += 84;
      if (report != null && report.stitches > 0 && tg != null) {
        fill(171, 183, 181); textSize(11);
        text(L("Now: ") + nf(report.maxX - report.minX, 1, 0) + " x " + nf(report.maxY - report.minY, 1, 0) + " mm, " + (tg.parts() < 2 ? L("it fits in one hooping.") : tg.parts() + L(" parts with this hoop.")), x0, y + 4);
        y += 24;
      }
      return y;
    }
    y = easyHeader("1   " + L("Size of the piece"), y);
    y = easyRows(new String[] {"tap.size", "tap.w", "tap.h"}, y);
    y = easyHeader("2   " + L("Hoop"), y);
    y = easyRows(new String[] {"m.hoop", "tap.turn"}, y);
    if (tg != null) {
      fill(171, 183, 181); textSize(11);
      text(L("Each part up to ") + nf(tg.uw, 1, 0) + " x " + nf(tg.uh, 1, 0) + " mm" + (tg.turned ? L(" (hoop turned 90 degrees)") : "") + ".", x0, y + 2);
      y += 22;
    }
    y = easyHeader("3   " + L("How the parts are joined"), y);
    float cw = (w - 8) / 2;
    String[][] cards = {{"One cloth", "One piece of cloth, hooped again for every part. Registration crosses on the seams line the parts up."},
                        {"Separate panels", "Each part on its own cloth; you sew the panels together afterwards along a sewn line."}};
    for (int i = 0; i < 2; i++) {
      final int k = i;
      boolean sel = P.i("tap.mode") == k;
      float cx = x0 + i * (cw + 8);
      button(cx, y, cw, 62, "", sel, () -> apply(P.get("tap.mode"), k));
      tag("tapmode:" + k);
      fill(sel ? color(255, 255, 255) : color(226, 233, 226)); textSize(12); text(L(cards[i][0]), cx + 8, y + 16);
      fill(sel ? color(220, 236, 232) : color(171, 183, 181)); textSize(10); text(L(cards[i][1]), cx + 8, y + 22, cw - 14, 40);
    }
    y += 70;
    if (P.i("tap.mode") == 0) y = easyRows(new String[] {"m.overlap"}, y);
    y = easyHeader("4   " + L("Seams between the parts"), y);
    y = easyRows(new String[] {"tap.seam", "tap.teeth", "tap.seamover", "tap.dx", "tap.dy"}, y);
    y = easyHeader("5   " + L("Order and shrinking"), y);
    y = easyRows(new String[] {"tap.order", "tap.shrink"}, y);
    y = easyHeader("6   " + L("Result"), y);
    if (!svgActive() && P.i("tap.size") == 0) {
      fill(255, 170, 80); textSize(11);
      text(L("Fitting to the tapestry size works on SVG drawings and compositions; this design keeps its size."), x0, y + 4, w, 34);
      y += 36;
    }
    if (tg != null) {
      fill(200, 214, 210); textSize(12);
      String info = L("Size ") + nf((report.maxX - report.minX) * s, 1, 0) + " x " + nf((report.maxY - report.minY) * s, 1, 0) + " mm:  " + tg.parts() + L(" parts (") + tg.cols + " x " + tg.rows + L(") of the hoop ") + tg.hoop.name.replaceAll("\\s+", " ") + (tg.turned ? L(" turned 90 degrees") : "")
        + ".  " + nfc(report.stitches) + " " + L("stitches") + ", " + L("about ") + minutes(report.seconds) + L(" of sewing, plus re-hooping.");
      text(info, x0, y + 4, w, 50);
      y += 52;
      fill(171, 183, 181); textSize(11);
      text(L("On the preview: the hoopings dashed, the seams in orange, and the sewing order."), x0, y, w, 20);
      y += 22;
    }
    button(x0, y, w, 30, L("EXPORT ALL PARTS (.jef .dst, map, worksheets, steps)"), true, () -> tapestryExport());
    tag("tapexport");
    y += 38;
    fill(171, 183, 181); textSize(11);
    String how = P.i("tap.mode") == 0
      ? L("How to sew it: part 1 first. Every next part starts with crosses that must fall on the ones already sewn (its worksheet shows where); the machine stops after them so you can check. Sew the first two parts as a test.")
      : L("How to sew it: one piece of cloth per part. Each panel starts with its seam line in basting thread; join the panels along those lines afterwards.");
    text(how, x0, y, w, 60);
    return y + 64;
  }

  // ---- 3 STITCHES > ALL IN ONE ---------------------------------------------------------
  // What is needed to prepare an embroidery, on one page: the stitch type of the
  // fills and lines, the main settings of the type chosen, the thread, the order and
  // the whole design's hoop, fabric and simplification. The same settings as on
  // their own pages (not copies): a change here is a change there. Each part ends
  // with a link to its full page.
  final String[][] EASY_FILL = {
    {"fill.anglemode", "fill.angle", "fill.spacing", "fill.under"},   // 0 tatami
    {"fill.spacing"},                                              // 1 contour
    {"cross.size", "cross.passes"},                                // 2 cross stitch
    {"fill.angle", "hatch.spacing", "hatch.wave"},                 // 3 hatch
    {"fill.angle", "hatch.spacing", "hatch.cross"},                // 4 cross-hatch
    {"hatch.spacing"}, {"hatch.spacing"}, {"hatch.spacing", "hatch.noise"}, {"hatch.spacing"}, {"hatch.spacing"}, {"hatch.spacing"},
    {"scatter.density", "scatter.minlen", "scatter.maxlen"}, {"scatter.density", "scatter.minlen", "scatter.maxlen"},
    {"fill.angle", "satin.spacing", "satin.style"},                // 13 satin
    {"motif.shape", "motif.min", "motif.max"},                     // 14 motifs
    {"floral.leaf", "floral.gap", "floral.flowers"},               // 15 floral
    {"fill.angle", "fur.style", "fur.len", "fur.rand", "fur.step", "fur.spill", "fur.curl"},             // 16 fur
    {"fill.anglemode", "ls.tones", "ls.contrast", "ls.light", "ls.rand", "ls.shaperand"},
    {"fill.angle","hatch.spacing","fan.sweep","fan.core","hatch.cx","hatch.cy"},
    {"tile.unit","tile.pitch","tile.shift","tile.mirror","fill.angle","hatch.spacing"},
    {"fill.angle","hatch.spacing","guide.0","guide.1","guide.2","guide.3","guide.4"},
    {"pat.size", "hatch.passes", "hatch.len"},                     // 21 pebbles
    {"pat.size", "fill.angle", "hatch.passes", "hatch.len"},       // 22 sashiko
    {"pat.size", "pat.rings", "fill.angle", "hatch.passes"},      // 23 scales
    {"pat.size", "fill.angle", "hatch.passes", "hatch.len"}        // 24 Truchet
  };
  float easyHeader(String t, float y) {
    fill(141, 170, 172); textSize(11); text(L(t), x0, y + 14);
    stroke(60, 70, 76); line(x0, y + 19, x0 + w, y + 19); noStroke();
    return y + 24;
  }
  float easyRows(String[] ids, float y) {
    for (String id : ids) {
      Param p = P.get(id);
      if (p == null || !relevant(p, null)) continue;
      paramRow(p, y); y += rowH;
    }
    return y;
  }
  float easyLink(String label, final String page, float y) {
    button(x0 + w - 230, y, 228, 20, L(label) + "  >", false, () -> goTo(page));
    tag("easylink:" + page);
    return y + 26;
  }
  float easyPage(float y) {
    y = stitchTiles(y);
    int fm = constrain(round(valueFor("fill.mode", null)), 0, EASY_FILL.length - 1);
    y = easyHeader("Settings of this stitch type", y);
    if(fm==20) y=guidePanel(y);
    y = easyRows(EASY_FILL[fm], y);
    y = easyLink(fm == 13 ? "All satin settings" : (fm >= 3 && fm <= 12 || fm>=18) ? "All hatch settings" : "All fill settings", fm == 13 ? "SATIN" : (fm >= 3 && fm <= 12 || fm>=18) ? "HATCH" : "FILL", y);
    y = easyHeader("Lines (strokes)", y);
    int sa = round(valueFor("svg.strokeas", null));
    if (svgActive()) y = easyRows(new String[] {"svg.fills", "svg.strokes", "svg.outline", "svg.outlinew"}, y);
    if (svgActive()) y = easyRows(sa == 0 ? new String[] {"svg.satinmin", "svg.strokew"} : sa == 2 ? new String[] {"svg.strokew"} : new String[0], y);
    if (!svgActive() || sa != 2) y = easyRows(new String[] {"run.style", "run.len", "run.decosize", "run.knotgap", "run.bean"}, y);
    y = easyLink("All line settings", "RUN", y);
    y = easyHeader("Thread and sewing order", y);
    y = easyRows(new String[] {"thread.weight", "seq.order", "seq.stop"}, y);
    y = easyLink("Threads and colours", "THREADS", y);
    y = easyHeader("Whole design", y);
    y = easyRows(new String[] {"m.hoop", "fabric.type", "m.simplify", "m.fewtrims"}, y);
    return y;
  }

  float threadsPage(float y) {
    paramRow(P.get("thread.weight"), y); y += rowH;
    paramRow(P.get("fabric.type"), y); y += rowH;
    if (fabricType() > 0) { fill(171, 183, 181); textSize(11); text(L("Backing to use: ") + L(FAB_BACKING[fabricType()]), x0, y + 4); y += 18; }
    fabricRow(y); y += rowH;
    fill(171, 183, 181); textSize(11);
    if (!svgActive()) {
      if (P.map.containsKey("gen.palette") && relevant(P.get("gen.palette"), null)) { paramRow(P.get("gen.palette"), y); y += rowH; }
      text(L("This pattern maker chooses its own threads (DESIGN > Palette).\nThreads used now:"), x0, y + 12);
      y += 36;
      if (design != null) for (EmbThread t : design.threads) {
        threadSwatch(t.rgb, x0, y, 22, 16);
        fill(206, 211, 207); textSize(12); text(threadLabel(t.rgb), x0 + 30, y + 13);
        y += 20;
      }
      return y + 8;
    }
    ArrayList<SvgItem> ss = editShapes();
    text(ss.isEmpty() ? L("Click a colour to choose its thread (all shapes with that colour); right-click to select its shapes.\nFABRIC (DON'T SEW) leaves the fabric bare: a gradient fades into it with one thread.")
      : L("Colours of the selected shapes. A thread chosen here goes to these shapes only."), x0, y + 12);
    y += 40;
    IntList cols = new IntList();
    if (ss.isEmpty()) cols = svgDoc.colours;
    else for (SvgItem it : ss) {
      if (it.gradient) { for (int k : it.grad.usedColours()) if (!cols.hasValue(k)) cols.append(k); }
      else if (it.fill != NO_PAINT && !cols.hasValue(it.fill)) cols.append(it.fill);
      if (it.stroke != NO_PAINT && !cols.hasValue(it.stroke)) cols.append(it.stroke);
    }
    final boolean onlySel = !ss.isEmpty();
    for (int r = 0; r < cols.size(); r++) {
      final int c = cols.get(r);
      noStroke(); fill(40, 47, 52); rect(x0, y, w, 26, 4);
      threadSwatch(c, x0 + 6, y + 4, 26, 18);
      fill(206, 211, 207); textSize(12);
      text(c == FABRIC ? L("clear") : "#" + hex(c, 6), x0 + 40, y + 17);
      text("→", x0 + 116, y + 17);
      int t = onlySel ? currentThread(c, shapesUsing(c), true) : (svgDoc.threadOf.containsKey(c) ? svgDoc.threadOf.get(c) : NO_PAINT);
      boolean mapped = t != NO_PAINT;
      threadSwatch(mapped ? t : c, x0 + 138, y + 4, 26, 18);
      int own = shapesOwning(c);
      fill(mapped || own > 0 ? color(255, 170, 80) : color(150, 158, 160));
      text((mapped ? threadLabel(t) : L("as in SVG")) + (!onlySel && own > 0 ? "  +" + own + " " + L("own") : ""), x0 + 172, y + 17);
      fill(141, 170, 172); textAlign(RIGHT); text(L("change") + "  >", x0 + w - 8, y + 17); textAlign(LEFT);
      hits.add(new Hit(x0, y, w, 26, () -> {
        if (mouseButton == RIGHT) colourMenu(c, onlySel);
        else { paletteOnlySel = onlySel; paletteFor = c; }
      }));
      tag("tcolour:" + hex(c, 6));
      if (!onlySel) {
        // this colour's own thickness (a shape's own value still wins)
        final String[] wopts = {"Same as the layer", "12 wt (heavy)", "30 wt", "40 wt (standard)", "60 wt (fine)"};
        final int wcur = svgDoc.weightOf.containsKey(c) ? svgDoc.weightOf.get(c) + 1 : 0;
        float wx = x0 + w - 186;
        noStroke(); fill(wcur > 0 ? color(86, 60, 30) : color(52, 62, 68)); rect(wx, y + 3, 100, 20, 3);
        fill(wcur > 0 ? color(255, 170, 80) : color(190, 198, 196)); textSize(11);
        String wl = wcur == 0 ? L("thickness") : WEIGHT_NAME[wcur - 1];
        text(wl + "  ▾", wx + 6, y + 17); textSize(12);
        final float rowY = y;
        hits.add(new Hit(wx, y + 3, 100, 20, () -> openList(wopts, wcur, rowY, (k) -> {
          if (k == 0) svgDoc.weightOf.remove(c); else svgDoc.weightOf.put(c, k - 1);
          needRebuild = true;
        })));
        tag("tweight:" + hex(c, 6));
      }
      y += 30;
    }
    if (removedCount() > 0) {
      button(x0, y + 4, 260, 22, L("Bring back deleted shapes") + " (" + removedCount() + ")", false, () -> restoreRemoved());
      tag("restoreRemoved");
      y += 32;
    }
    return y + 8;
  }

  // ---- keyboard: Tab = next tab, Up/Down = choose a setting, Left/Right = change it
  void keyNav(int code, boolean shift) {
    if (code == TAB) {
      ArrayList<String> order = new ArrayList<String>();
      for (String[] sec : SECTIONS) for (int i = 1; i < sec.length; i++) order.add(sec[i]);
      int k = order.indexOf(P.groups.get(group));
      group = P.groups.indexOf(order.get(Math.floorMod(k + (shift ? -1 : 1), order.size())));
      scrollY = 0; focusTag = null;
      return;
    }
    ArrayList<String> rows = new ArrayList<String>();
    for (Hit h : hits) if (h.tag.startsWith("param:") && !rows.contains(h.tag)) rows.add(h.tag);
    if (rows.isEmpty()) return;
    int k = focusTag == null ? -1 : rows.indexOf(focusTag);
    if (code == UP || code == DOWN) {
      k = constrain(k + (code == DOWN ? 1 : -1), 0, rows.size() - 1);
      focusTag = rows.get(k);
      return;
    }
    if (k < 0) return;
    Param p = P.get(focusTag.substring(6));
    float v = shown(p);
    if (code == LEFT || code == RIGHT) {
      int d = code == RIGHT ? 1 : -1;
      if (p.type == T_SLIDER) apply(p, v + d * p.step * (shift ? 10 : 1));
      else if (p.type == T_TOGGLE) apply(p, d > 0 ? 1 : 0);
      else apply(p, Math.floorMod(round(v) + d, p.opts.length));
    }
  }

  Param dialParam;
  float dialCx, dialCy;
  float[] dialAt;
  void dragged() {
    if (dialParam != null) {
      float a = degrees(atan2(mouseY - dialCy, mouseX - dialCx));
      if (dialParam.hi <= 90.5f) a = ((a + 90) % 180 + 180) % 180 - 90;     // rows: a line, so -90..90
      apply(dialParam, constrain(round(a), dialParam.lo, dialParam.hi));
      return;
    }
    if (active == null) return;
    float v = map(constrain(mouseX, x0, x0 + w), x0, x0 + w, active.lo, active.hi);
    if (activeGrad != null) setGradAll(active, v);
    else apply(active, v);
  }

  boolean fabricEdited=false;
  void released() {
    if(fabricEdited && !selftesting) pushState();
    fabricEdited=false;
    active = null; activeGrad = null; dialParam = null; }

  // ---- which settings apply -----------------------------------------------------
  // A BLEND setting is shown only when the technique uses it.
  float valueFor(String id, GradInfo gi) { Param p = P.get(id); return gi != null ? gradShown(gi, p) : shown(p); }
  boolean relevant(Param p, GradInfo gi) {
    String id = p.id;
    if (p.group.equals("DESIGN")) {
      String gname = generators[P.i("gen.type")].name();
      if(id.startsWith("letter.")) return P.i("gen.type")==TYPE_GEN;
      if (id.startsWith("tartan.")) return gname.equals("Tartan");
      if (id.startsWith("ca.")) return gname.equals("Automata sampler") && (!id.equals("ca.rule") || P.i("ca.kind") < 2);
      if (id.startsWith("curve.")) return gname.equals("Curves");
      if (id.startsWith("lace.")) return gname.equals("Lace");
      if (id.startsWith("img.")) {
        if (!gname.equals("Image")) return false;
        int m = P.i("img.mode");
        if (id.equals("img.colours") || id.equals("img.cell")) return m == 2;
        if (id.equals("img.bar") || id.equals("img.barangle")) return m == 5 || m == 6;
        if (id.equals("img.pins") || id.equals("img.chords") || id.equals("img.fade")) return m == 3;
        if (id.equals("img.invert")) return m != 2;
        return true;
      }
      if (id.startsWith("comp.")) return gname.equals("Composition");
      if (id.startsWith("cal.")) return P.i("gen.type") == CAL_GEN;      // the calibration sample's measurements
      if(P.i("gen.type")>=CARD_GEN) return id.equals("gen.type") || id.equals("gen.palette") || (P.i("gen.type")==TYPE_GEN && id.equals("gen.scale"));
      if (gname.equals("Composition")) return !id.equals("gen.width") && !id.equals("gen.palette");
      if (gname.equals("SVG file") || gname.equals("Image")) return id.equals("gen.type") || id.equals("gen.seed") || (gname.equals("Image") && id.equals("gen.scale"));
      return true;
    }
    int fm = round(valueFor("fill.mode", gi));
    if(id.startsWith("tile.")) return fm==19;
    if(id.startsWith("fan.")) return fm==18;
    if(id.startsWith("guide.")) return fm==20 || (fm==0 || fm==13) && round(valueFor("fill.bend",gi))==3;
    if(id.equals("fill.texture")) return fm==0;
    if (id.startsWith("cross.")) return fm == 2;
    if (id.equals("fill.len") || id.equals("fill.stagger") || id.equals("fill.pull") || id.equals("fill.jagged") || id.equals("fill.randoffset")) return fm == 0;
    if (id.equals("fill.spacing")) return fm <= 1 || fm == 17;
    if (id.equals("fill.travel") || id.startsWith("fill.under") || id.equals("fill.edgewalk")) return fm <= 1;
    if (id.equals("fill.echogap")) return valueFor("fill.echo", gi) > 0;
    if (id.startsWith("scatter.")) return fm == 11 || fm == 12;
    if (id.startsWith("rep.")) {
      if (!svgActive()) return false;
      int rm = round(valueFor("rep.mode", gi));
      if (id.equals("rep.count")) return rm == 1;
      if (id.equals("rep.cols") || id.equals("rep.rows") || id.equals("rep.dx") || id.equals("rep.dy")) return rm == 2;
      return true;
    }
    if (id.equals("satin.randside")) return valueFor("satin.randw", gi) > 0;
    if (id.equals("fill.bend")) return fm == 0 || fm == 13;
    if (id.equals("fill.bendamt")) return (fm == 0 || fm == 13) && valueFor("fill.bend", gi) > 0.5f && valueFor("fill.bend",gi)<3;
    if (id.equals("fill.bendwl")) return (fm == 0 || fm == 13) && round(valueFor("fill.bend", gi)) == 2;
    if (id.startsWith("motif.")) return fm == 14;
    if (id.startsWith("floral.")) return fm == 15;
    if (id.equals("fur.basegap")) return fm == 16 && valueFor("fur.base", gi) > 0.5f;
    if (id.equals("fur.spill") || id.equals("fur.curl")) return fm == 16 && round(valueFor("fur.style", gi)) == 0;
    if (id.equals("pat.rings")) return fm == 23;
    if (id.startsWith("pat.")) return fm >= 21 && fm <= 24;
    if (id.startsWith("fur.")) return fm == 16;
    if (id.startsWith("ls.")) return fm == 17;
    if (id.equals("fill.anglemode")) return svgActive() && fm != 2;
    if (id.equals("fill.angle") && svgActive() && (fm == 17 || valueFor("fill.anglemode", gi) > 0.5f)) return false;
    if (id.startsWith("tap.") && !id.equals("tap.on")) {
      if (!tapOn()) return false;
      if (id.equals("tap.w") || id.equals("tap.h")) return P.i("tap.size") == 0;
      if (id.equals("tap.seam")) return P.i("tap.mode") == 0;
      if (id.equals("tap.teeth")) return P.i("tap.mode") == 0 && P.i("tap.seam") == 0;
      return true;
    }
    if (id.equals("run.decosize")) { int rs = round(valueFor("run.style", gi)); return rs > 1 && rs != 8 && rs != 9; }
    if (id.equals("run.knotgap")) return round(valueFor("run.style", gi)) == 4;
    if (id.equals("run.bean")) return round(valueFor("run.style", gi)) == 0;
    if (id.equals("app.width")) return valueFor("app.on", gi) > 0.5f;
    if (id.equals("svg.outlinew")) return valueFor("svg.outline", gi) > 0.5f;
    // the SVG-only settings of the LAYER tab are hidden for other designs
    if (id.startsWith("svg.") && p.group.equals("LAYER") && !svgActive()) return id.equals("svg.density");
    if (id.startsWith("hatch.")) {
      if (fm == 14 || fm == 15) return id.equals("hatch.len") || id.equals("hatch.passes");
      if (fm >= 21 && fm <= 24) return id.equals("hatch.len") || id.equals("hatch.passes") || id.equals("hatch.connect") || id.equals("hatch.edgetravel") || id.equals("hatch.inset");
      if (fm >= 11 && fm<18) return false;
      if (fm < 3) return id.equals("hatch.spacing");
      int wave = round(valueFor("hatch.wave", gi));
      if (id.equals("hatch.cross")) return fm == 4 || (gi != null || svgActive());
      if (id.equals("hatch.layers")) return fm == 4;
      if (id.equals("hatch.wave")) return fm == 3 || fm == 4;
      if (id.equals("hatch.amp") || id.equals("hatch.wl")) return (fm == 3 || fm == 4) && wave > 0;
      if (id.equals("hatch.noise")) return fm == 7;
      if (id.equals("hatch.turb")) return fm == 7 || fm == 8;
      if (id.equals("hatch.cx") || id.equals("hatch.cy")) return fm == 6 || fm==18;
      if (id.equals("hatch.jitter")) return fm == 3 || fm == 4 || fm == 9;
      return true;
    }
    if (id.equals("satin.carve")) return round(valueFor("satin.style", gi)) >= 1;
    if (id.equals("satin.puffspacing")) return valueFor("satin.puff", gi) > 0.5f;
    if (!id.startsWith("blend.")) return true;
    int m = round(valueFor("blend.mode", gi)), pat = round(valueFor("blend.pattern", gi));
    boolean fab = valueFor("blend.fabric", gi) > 0.5f, rowsPattern = m == 0 || m == 1 || m == 4;
    if (id.equals("blend.pattern")) return rowsPattern;
    if (id.equals("blend.period")) return rowsPattern && (pat == 3 || pat == 4);
    if (id.equals("blend.kernel") || id.equals("blend.cell") || id.equals("blend.cellrows")) return m == 3;
    if (id.equals("blend.open")) return fab && (m == 1 || m == 2);
    if (id.equals("blend.astart") || id.equals("blend.aend")) return m == 4;
    if (id.equals("blend.bstart") || id.equals("blend.bend")) return m == 4 && !fab;
    if (id.equals("blend.minrun") || id.equals("blend.conn")) return gi == null && (m == 0 || m == 3 || m == 4);
    if (id.equals("blend.overlap")) return gi == null && m == 0;
    if (id.equals("blend.field") || id.equals("blend.width")) return gi == null && !svgActive();   // an SVG gradient sets these itself
    return true;
  }

  // ---- GRADIENTS tab ------------------------------------------------------------
  SvgLayer layerOf(SvgItem it) {
    for (SvgLayer l : svgDoc.layers) if (l.items.contains(it)) return l;
    return null;
  }
  // A gradient's own value, else its layer's, else the shared one.
  float gradShown(GradInfo gi, Param p) {
    if (gi.over.containsKey(p.id)) return gi.over.get(p.id);
    SvgLayer l = gi.items.isEmpty() ? null : layerOf(gi.items.get(0));
    if (l != null && l.over.containsKey(p.id)) return l.over.get(p.id);
    return p.v;
  }
  // The gradients the GRADIENTS tab changes: those of the selected shapes, else
  // those in the chosen layer, else the one picked in the list.
  ArrayList<GradInfo> gradTargets() {
    ArrayList<GradInfo> out = new ArrayList<GradInfo>();
    if (!svgActive()) return out;
    ArrayList<SvgItem> ss = editShapes();
    if (!ss.isEmpty()) { for (SvgItem it : ss) if (it.gradient && !out.contains(it.grad)) out.add(it.grad); return out; }
    SvgLayer l = editLayer();
    if (l != null) { for (SvgItem it : l.items) if (it.gradient && !out.contains(it.grad)) out.add(it.grad); return out; }
    ArrayList<GradInfo> gl = svgDoc.gradientList();
    if (!gl.isEmpty()) out.add(gl.get(constrain(gradSel, 0, gl.size() - 1)));
    return out;
  }
  void setGradAll(Param p, float v) { for (GradInfo g : gradTargets()) setGrad(g, p, v); }
  boolean gradMixed(Param p) {
    ArrayList<GradInfo> gt = gradTargets();
    for (GradInfo g : gt) if (gradShown(g, p) != gradShown(gt.get(0), p)) return true;
    return false;
  }

  void setGrad(GradInfo gi, Param p, float v) {
    float before = gradShown(gi, p), s = P.snap(p, v);
    gi.over.put(p.id, s);
    if (s != before) needRebuild = true;
  }

  // Outlines (in hoop mm) of the selected pattern-maker objects.
  ArrayList<java.awt.Shape> highlightedObjects() {
    ArrayList<java.awt.Shape> out = new ArrayList<java.awt.Shape>();
    if (svgActive()) return out;
    for (int i : objSel) if (i < objShapes.size() && objShapes.get(i) != null) out.add(objShapes.get(i));
    return out;
  }

  ArrayList<SvgItem> highlighted() {
    if (!svgActive()) return null;
    if (!P.groups.get(group).equals("GRADIENTS")) return editShapes().isEmpty() ? null : editShapes();
    ArrayList<SvgItem> out = new ArrayList<SvgItem>();
    for (GradInfo g : gradTargets()) out.addAll(g.items);
    return out.isEmpty() ? null : out;
  }

  void gradientBar(GradInfo gi, float x, float y, float bw, float bh) {
    noStroke();
    for (int i = 0; i < bw; i++) { fill(gi.colourAt(i / max(1, bw - 1))); rect(x + i, y, 1.2f, bh); }
  }

  float gradientSection(float y) {
    textSize(12);
    if (!svgActive()) {
      fill(171, 183, 181);
      text(L("Open an SVG with gradient fills (SVG tab). Each gradient is listed\nhere with its own settings: which stops become threads, which\nis sewn first, the technique, the stitch direction and the density."), x0, y + 14);
      return y + 60;
    }
    final ArrayList<GradInfo> gl = svgDoc.gradientList();
    if (gl.isEmpty()) { fill(171, 183, 181); text(L("This SVG has no gradient fills."), x0, y + 14); return y + 24; }
    gradSel = constrain(gradSel, 0, gl.size() - 1);
    final ArrayList<GradInfo> targets = gradTargets();
    fill(141, 170, 172); textSize(11);
    text(L("GRADIENTS   click one to select its shapes (Cmd+click: add)"), x0, y + 10);
    if (!targets.isEmpty()) {
      button(x0 + w - 110, y - 4, 108, 20, targets.size() > 1 ? "RESET THEM" : "RESET GRADIENT", false, () -> { for (GradInfo g : targets) g.reset(); needRebuild = true; });
      tag("greset");
    }
    y += 18;
    int rows = 3, n = gl.size();
    gradScroll = constrain(gradScroll, 0, max(0, n - rows));
    textSize(12);
    for (int r = 0; r < rows && r + gradScroll < n; r++) {
      final int k = r + gradScroll;
      final GradInfo g = gl.get(k);
      float ry = y + r * 22;
      noStroke(); fill(targets.contains(g) ? color(86, 60, 30) : color(40, 47, 52)); rect(x0, ry, w, 20, 3);
      gradientBar(g, x0 + 6, ry + 4, 110, 12);
      boolean custom = !g.over.isEmpty() || g.stops != 0 || g.swap;
      fill(226, 233, 226); text(clip(g.id, 26), x0 + 126, ry + 15);
      textAlign(RIGHT); fill(custom ? color(255, 170, 80) : color(130, 138, 140));
      text(L(g.radial ? "radial" : "linear") + "  " + g.n() + " " + L("stops") + "  " + g.items.size() + " " + L(g.items.size() == 1 ? "shape" : "shapes") + (custom ? "  *" : ""), x0 + w - 6, ry + 15);
      textAlign(LEFT);
      // picking a gradient selects its shapes, so the tab and the preview agree
      hits.add(new Hit(x0, ry, w, 20, () -> {
        gradSel = k;
        if (!(cmdDown || shiftDown)) sel.clear();
        for (SvgItem it : g.items) if (!sel.contains(it) && !it.removed) sel.add(it);
        if (!g.items.isEmpty()) layerSel = svgDoc.layers.indexOf(layerOf(g.items.get(0)));
      }));
      tag("grad:" + g.id);
    }
    if (n > rows) { fill(171, 183, 181); textSize(11); textAlign(RIGHT); text((gradScroll + rows < n ? "▼ " : "") + n + " " + L("gradients, scroll for more"), x0 + w, y + rows * 22 + 9); textAlign(LEFT); textSize(12); }
    y += rows * 22 + 12;
    if (targets.isEmpty()) {
      fill(255, 170, 80); text(L("The selected shapes have no gradient. Pick one in the list, or press Esc."), x0, y + 12);
      return y + 24;
    }
    final GradInfo gi = targets.get(0);
    if (targets.size() > 1) {
      fill(255, 170, 80); text(targets.size() + " gradients selected: changes go to all of them (values shown: the first)", x0, y + 10);
      y += 20;
    }

    // the selected gradient: its stops, numbered, the sewn ones highlighted
    gradientBar(gi, x0, y, w, 14);
    IntList used = new IntList();
    for (int[] pr : gi.pairs()) for (int s : pr) if (!used.hasValue(s)) used.append(s);
    if (used.size() == 0) used.append(gi.a());
    for (int i = 0; i < gi.n(); i++) {
      float sx = x0 + gi.offs.get(i) * w;
      boolean u = used.hasValue(i);
      stroke(u ? color(255, 170, 80) : color(150)); strokeWeight(u ? 2 : 1); line(sx, y - 2, sx, y + 18);
      noStroke(); fill(u ? color(255, 170, 80) : color(150)); textSize(10);
      textAlign(i == 0 ? LEFT : i == gi.n() - 1 ? RIGHT : CENTER); text(i + 1, sx, y + 28); textAlign(LEFT);
    }
    y += 36;
    textSize(12);
    final String[] modes = {"First and last stop", "Every stop (bands)", "Two chosen stops"};
    choiceList("Colours sewn", modes, gi.stops, y, (ns) -> { for (GradInfo g : targets) g.stops = ns; needRebuild = true; }, "gstops");
    y += 26;
    if (gi.stops == 2) {
      stopRow("From stop", gi, true, y); y += 26;
      stopRow("To stop", gi, false, y); y += 26;
    }
    // threads of the colours sewn (shared colour table: same as the SVG tab)
    fill(206, 211, 207); text(L("Threads"), x0, y + 13);
    float sx = x0 + 110;
    IntList cols = gi.usedColours();
    if (gi.swap) cols.reverse();
    for (int k = 0; k < cols.size(); k++) {
      final int c = cols.get(k);
      int t = svgDoc.threadOf.containsKey(c) ? svgDoc.threadOf.get(c) : c;
      threadSwatch(c, sx, y + 2, 16, 16);
      threadSwatch(t, sx + 18, y + 2, 16, 16);
      hits.add(new Hit(sx, y, 36, 20, () -> paletteFor = c));
      tag("gcol:" + hex(c, 6));
      sx += 44;
      if (k + 1 < cols.size()) { fill(150); text(L(">"), sx - 7, y + 14); }
    }
    fill(130, 138, 140); textSize(11); text(L("SVG colour / thread: click to change"), x0 + w - 190, y + 14); textSize(12);
    y += 26;
    choiceList("Sewn first", new String[] {"Start colour", "End colour"}, gi.swap ? 1 : 0, y, (ns) -> { for (GradInfo g : targets) g.swap = ns == 1; needRebuild = true; }, "gswap");
    y += 30;
    for (Param p : P.inGroup("BLEND")) if (relevant(p, gi)) { gradParamRow(p, y, gi); y += 26; }
    return y;
  }

  // A row whose options open in a drop-down list (any list, not only a setting's).
  void choiceList(String label, final String[] opts, final int current, float y, final java.util.function.IntConsumer act, String t) {
    fill(206, 211, 207); text(L(label), x0, y + 13);
    textAlign(RIGHT); fill(120, 200, 200); text(L(opts[current]) + "  ▾", x0 + w, y + 13); textAlign(LEFT);
    final float rowY = y - 4;
    hits.add(new Hit(x0, y, w, 22, () -> openList(opts, current, rowY, act)));
    tag(t);
  }

  void choiceRow(String label, String value, float y, Runnable act, String t) {
    fill(206, 211, 207); text(L(label), x0, y + 13);
    textAlign(RIGHT); fill(120, 200, 200); text(L(value) + "  >", x0 + w, y + 13); textAlign(LEFT);
    hits.add(new Hit(x0, y, w, 22, act));
    tag(t);
  }

  void stopRow(String label, final GradInfo gi, final boolean from, float y) {
    fill(206, 211, 207); text(L(label), x0, y + 13);
    int s = from ? gi.a() : gi.b();
    noStroke(); fill(gi.cols.get(s)); rect(x0 + w - 120, y + 2, 16, 16, 2);
    fill(120, 200, 200); text(L("stop ") + (s + 1) + "  ▾", x0 + w - 98, y + 13);
    // the stop itself: a list of every stop (the arrows step one at a time)
    final String[] names = new String[gi.n()];
    for (int i = 0; i < names.length; i++) names[i] = L("stop ") + (i + 1) + "   (" + round(gi.offs.get(i) * 100) + " %,  #" + hex(gi.cols.get(i), 6) + ")";
    final float rowY = y - 4;
    final int cur = s;
    hits.add(new Hit(x0 + w - 124, y, 72, 20, () -> openList(names, cur, rowY, (k) -> moveStop(gi, from, k - (from ? gi.a() : gi.b())))));
    tag(from ? "gfromlist" : "gtolist");
    button(x0 + w - 50, y, 22, 20, "<", false, () -> moveStop(gi, from, -1));
    tag(from ? "gfrom-" : "gto-");
    button(x0 + w - 24, y, 22, 20, ">", false, () -> moveStop(gi, from, 1));
    tag(from ? "gfrom+" : "gto+");
  }
  void moveStop(GradInfo gi, boolean from, int d) {
    for (GradInfo g : gradTargets()) {
      if (from) g.stopA = constrain(g.a() + d, 0, g.n() - 1);
      else g.stopB = constrain(g.b() + d, 0, g.n() - 1);
    }
    needRebuild = true;
  }

  void gradParamRow(Param p, float y, final GradInfo gi) {
    final Param fp = p;
    float v = gradShown(gi, p);
    boolean mine = gi.over.containsKey(p.id);
    fill(206, 211, 207); textSize(12); text(L(p.label), x0, y + 11);
    textAlign(RIGHT);
    fill(mine ? color(255, 170, 80) : p.type == T_SLIDER ? color(236, 234, 224) : color(120, 200, 200));
    text((gradMixed(p) ? L("mixed  ") : "") + L(P.fmtV(p, v)) + (p.type == T_CHOICE ? "  ▾" : ""), x0 + w, y + 11);
    textAlign(LEFT);
    if (p.type == T_SLIDER) {
      float kx = map(v, p.lo, p.hi, x0, x0 + w);
      stroke(60, 72, 78); strokeWeight(4); line(x0, y + 19, x0 + w, y + 19);
      stroke(mine ? color(220, 140, 60) : color(96, 170, 171)); line(x0, y + 19, kx, y + 19);
      noStroke(); fill(p == active ? 255 : 210); ellipse(kx, y + 19, 10, 10);
    }
    final float rowY = y;
    hits.add(new Hit(x0, y - 3, w, 26, () -> {
      float cur = gradShown(gi, fp);
      if (fp.type == T_SLIDER) { active = fp; activeGrad = gi; dragged(); }
      else if (fp.type == T_TOGGLE) setGradAll(fp, cur > 0.5f ? 0 : 1);
      else openDrop(fp, gi, rowY, round(cur));
    }));
    tag("gparam:" + p.id);
  }

  void wheel(int d) {
    if (paletteFor != NO_PAINT) return;
    String g = P.groups.get(group);
    // the SVG lists and the gradient list scroll themselves; elsewhere the settings scroll
    if (g.equals("SVG") && svgDoc != null && mouseY > listTop && mouseY < reportY - 24) { if (mouseX < colX) layerScroll += d; else colourScroll += d; return; }
    if (g.equals("GRADIENTS") && mouseY > contentTop + 18 && mouseY < contentTop + 18 + 66) { gradScroll += d; return; }
    scrollY += d * 24;
  }

  // View settings only redraw; everything else rebuilds when the mouse is released.
  // ---- fabric colour ---------------------------------------------------------------
  // A row with the colour; a click opens a picker: common fabrics, and any colour
  // from a hue strip and a saturation / brightness square.
  boolean fabricOpen = false;
  final int[] FABRICS = {0xe9e4d6, 0x17181a, 0xf7f7f4, 0x1c2740, 0xf3ead8, 0xd9cdb4, 0xb9a27c, 0x8c8c88, 0x4a4d50,
    0x3c4f6e, 0x5b7fa3, 0x2f4a3a, 0x6b7a4a, 0x8a2b2b, 0xc96f5a, 0xe8b9b0, 0x6e4a6e, 0xd8c27a};
  final String[] FABRIC_NAMES = {"Linen", "Black", "White", "Navy", "Cream", "Natural cotton", "Kraft", "Grey", "Charcoal",
    "Denim", "Chambray", "Forest", "Olive", "Brick red", "Terracotta", "Blush", "Plum", "Mustard"};
  float fabH = 0, fabS = 0, fabB = 0.9f;      // picker state (hue 0..1)

  void fabricRow(float y) {
    int c = fabricColour();
    fill(206, 211, 207); textSize(12); text(L("Fabric colour"), x0, y + 11);
    noStroke(); fill(c); stroke(120); strokeWeight(1); rect(x0 + w - 150, y - 2, 40, 20, 3); noStroke();
    fill(120, 200, 200); textAlign(RIGHT); text("#" + hex(c, 6) + "  ▾", x0 + w, y + 13); textAlign(LEFT);
    hits.add(new Hit(x0, y - 4, w, rowH, () -> openPicker(false)));
    tag("param:view.fabricrgb");
  }

  void setPickerFrom(int c) {
    colorMode(HSB, 1);
    fabH = hue(c); fabS = saturation(c); fabB = brightness(c);
    colorMode(RGB, 255);
  }

  void setFabric(int rgb) {
    rgb &= 0xffffff;
    int preset = -1;
    for (int i = 0; i < 4; i++) if (FABRICS[i] == rgb) preset = i;
    P.set("view.fabric", preset >= 0 ? preset : 4);
    P.set("view.fabricrgb", rgb);
    preview.invalidate();
  }

  float pickX() { return x0 + 10; }
  float pickY() { return 150; }
  final float SQ = 200, STRIP = 22;

  // the same picker sets the fabric (part of the design) or the preview's background (a preference)
  boolean pickBg = false;
  final int[] BGS = {0x1a1e22, 0x000000, 0x3a3f44, 0x6b7075, 0xa7abae, 0xd9dbdc, 0xffffff, 0x4a4540, 0x1c2740, 0x23342b};
  final String[] BG_NAMES = {"Studio dark", "Black", "Dark grey", "Mid grey", "Light grey", "Very light grey", "White", "Warm grey", "Navy", "Deep green"};
  void openPicker(boolean background) { pickBg = background; fabricOpen = true; setPickerFrom(background ? bgColour : fabricColour()); }
  int pickerColour() { return pickBg ? bgColour : fabricColour(); }
  void pickerSet(int c) {
    if (pickBg) { bgColour = 0xff000000 | (c & 0xffffff); preview.invalidate(); savePrefs(); }
    else { setFabric(c); fabricEdited=true; }
  }
  void pickerDone() { fabricOpen = false; if (!pickBg) pushState(); }

  void fabricPicker() {
    float px = pickX(), py = pickY();
    final int[] pal = pickBg ? BGS : FABRICS;
    String[] names = pickBg ? BG_NAMES : FABRIC_NAMES;
    hits.add(new Hit(0, 0, W0, H0, () -> pickerDone()));      // click outside: done
    tag("fabricclose");
    noStroke(); fill(0, 110); rect(px - 6, py - 6, w - 8, 366, 8);
    fill(30, 35, 40); stroke(80, 96, 100); strokeWeight(1); rect(px - 10, py - 10, w - 8, 366, 8); noStroke();
    fill(236, 234, 224); textSize(13); text(L(pickBg ? "Background colour" : "Fabric colour"), px, py + 8);
    // common fabrics
    textSize(10);
    String hover = null;
    for (int i = 0; i < pal.length; i++) {
      final int c = pal[i];
      float sx = px + (i % 9) * 52, sy = py + 22 + (i / 9) * 46;
      boolean cur = (pickerColour() & 0xffffff) == c;
      if (cur) { fill(255, 170, 80); rect(sx - 3, sy - 3, 46, 32, 4); }
      fill(0xff000000 | c); stroke(90); rect(sx, sy, 40, 26, 3); noStroke();
      if (mouseX >= sx && mouseX < sx + 40 && mouseY >= sy && mouseY < sy + 26) hover = names[i];
      hits.add(new Hit(sx, sy, 40, 26, () -> { pickerSet(c); setPickerFrom(0xff000000 | c); }));
      tag("fabric:" + i);
    }
    fill(171, 183, 181); textSize(11);
    text(hover != null ? L(hover) : L(pickBg ? "Common backgrounds. Or pick any colour below:" : "Common fabrics. Or pick any colour below:"), px, py + 126);
    // saturation / brightness square and hue strip
    float qx = px, qy = py + 136;
    for (int i = 0; i < SQ; i += 4) for (int j = 0; j < SQ; j += 4) {
      colorMode(HSB, 1); fill(fabH, i / SQ, 1 - j / SQ); colorMode(RGB, 255);
      rect(qx + i, qy + j, 4, 4);
    }
    float hx = qx + SQ + 14;
    for (int j = 0; j < SQ; j += 2) { colorMode(HSB, 1); fill(j / SQ, 0.8f, 0.9f); colorMode(RGB, 255); rect(hx, qy + j, STRIP, 2); }
    noFill(); stroke(255); strokeWeight(2);
    ellipse(qx + fabS * SQ, qy + (1 - fabB) * SQ, 10, 10);
    rect(hx - 2, qy + fabH * SQ - 2, STRIP + 4, 4);
    noStroke();
    hits.add(new Hit(qx, qy, SQ, SQ, () -> pickAt()));
    tag("fabricsquare");
    hits.add(new Hit(hx, qy, STRIP, SQ, () -> pickAt()));
    tag("fabrichue");
    // the result
    int c = pickerColour();
    float rx = hx + STRIP + 20;
    fill(c); stroke(120); rect(rx, qy, 120, 60, 4); noStroke();
    fill(236, 234, 224); textSize(12); text("#" + hex(c, 6), rx, qy + 80);
    button(rx, qy + SQ - 26, 120, 24, "DONE", true, () -> pickerDone());
    tag("fabricdone");
  }

  // a click or drag on the square or the strip
  void pickAt() {
    float qx = pickX(), qy = pickY() + 136, hx = qx + SQ + 14;
    if (mouseX >= hx - 4) fabH = constrain((mouseY - qy) / SQ, 0, 1);
    else { fabS = constrain((mouseX - qx) / SQ, 0, 1); fabB = constrain(1 - (mouseY - qy) / SQ, 0, 1); }
    colorMode(HSB, 1); int c = color(fabH, fabS, fabB); colorMode(RGB, 255);
    pickerSet(c);
  }
  boolean fabricDragging() {
    if (!fabricOpen || !mousePressed) return false;
    float qx = pickX(), qy = pickY() + 136;
    return mouseX >= qx && mouseX < qx + SQ + 14 + STRIP && mouseY >= qy && mouseY < qy + SQ;
  }

  void changed(Param p) {
    if(p.id.equals("gen.type") || p.id.equals("img.mode")) sharedFillGenerator=-1;
    if (p.group.equals("VIEW")) { preview.invalidate(); if(p.id.startsWith("view.fabric") && !selftesting) pushState(); }
    else needRebuild = true;
  }
}

// The fabric's colour (preview, PNG): a preset, or the colour picked.
int fabricColour() {
  int[] presets = {0xffe9e4d6, 0xff17181a, 0xfff7f7f4, 0xff1c2740};
  int k = P.i("view.fabric");
  return k < 4 ? presets[k] : 0xff000000 | (round(P.f("view.fabricrgb")) & 0xffffff);
}
