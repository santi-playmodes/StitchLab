// ---- Composition: the generation stage -----------------------------------------
// Builds real geometry (layers of shapes with fills, gradients and outlines) in
// the same form as an imported SVG, so everything made for SVGs applies to it:
// clicking shapes, per-layer and per-shape settings, the GRADIENTS tab, thread
// choices, the stacking order. EXPORT SHAPES SVG writes the geometry out for
// further work in Inkscape (and it can be opened again as an SVG).
//
// A recipe decides the shapes and gives each layer (or shape) a starting
// stitch style. Recipes, inspired by pattern collage in textile and woodblock
// traditions (and by artists such as Emily Xie):
//   Pattern landscape  layered hills, sky, sun, clouds and waves, each band
//                      sewn in a different pattern
//   Collage            overlapping organic forms, each filled with its own pattern
//   Medallion          concentric rings of patterns and petals, like a textile roundel
//
// To add a recipe: write a method like landscape() below and add its name to
// "comp.recipe" in Params.

SvgDoc fileDoc = null, compDoc = null;    // the opened SVG, and the generated composition
final int COMP_GEN = 11;

int[][] COMP_PALETTES = {
  {0xfff1e7d0, 0xff2c4a6e, 0xffc8473a, 0xffd9a441, 0xff5d8a7a, 0xff1d2230},   // woodblock: paper, indigo, vermilion, ochre, celadon, ink
  {0xffefe3cc, 0xffb5654a, 0xff7d8f69, 0xffe0b77a, 0xff4f5d75, 0xff8c5a7a},   // faded textile
  {0xff1c2333, 0xff3d6b8a, 0xffe8c06a, 0xffd36f6f, 0xff9ac1b0, 0xfff2ead8},   // night garden
  {0xfff5f0e6, 0xff1a1a1a, 0xffc9a227, 0xff8b2e2e, 0xff6b6b6b, 0xffd8cbb0}    // ink and gold
};

class CompositionGen extends Generator {
  String name() { return "Composition"; }
  String[] sweepGroups() { return new String[] {"DESIGN"}; }
  String signature = "";

  Design curDesign;
  void build(Design d) {
    curDesign = d;
    String sig = d.hoop.name + "/" + P.i("comp.recipe") + "/" + P.i("gen.seed") + "/" + P.f("gen.scale") + "/" + P.i("gen.count") + "/" + P.f("gen.wild") + "/" + P.i("comp.palette") + "/" + P.f("comp.ratio");
    if (compDoc == null || !sig.equals(signature)) {
      SvgDoc old = compDoc;
      compDoc = makeDoc();
      // layer settings and thread choices survive a new seed (layers keep their names)
      if (old != null) {
        compDoc.threadOf.putAll(old.threadOf);
        compDoc.weightOf.putAll(old.weightOf);
        for (SvgLayer l : compDoc.layers) for (SvgLayer o : old.layers) if (o.name.equals(l.name)) { l.on = o.on; l.over.putAll(o.over); }
      }
      signature = sig;
      gui.sel.clear();
    }
    svgDoc = compDoc;
    generators[SVG_GEN].build(d);
  }

  SvgDoc makeDoc() {
    SvgDoc doc = new SvgDoc();
    Random rng = new Random(P.i("gen.seed") * 31L + 7);
    switch (P.i("comp.recipe")) {
      case 1: collage(doc, rng); break;
      case 2: medallion(doc, rng); break;
      default: landscape(doc, rng);
    }
    for (int i = doc.layers.size() - 1; i >= 0; i--) if (doc.layers.get(i).items.isEmpty()) doc.layers.remove(i);
    doc.refreshColours();
    return doc;
  }

  int[] pal() { return COMP_PALETTES[P.i("comp.palette")]; }

  // ---- Pattern landscape --------------------------------------------------------
  void landscape(SvgDoc doc, Random rng) {
    int[] c = pal();
    float W = sizeFor(curDesign, P.f("comp.ratio")), H = W * P.f("comp.ratio"), x0 = -W / 2, y0 = -H / 2, wild = P.f("gen.wild");
    float off = rng.nextFloat() * 100;
    // sky: a vertical gradient, sewn as shaded horizontal hatching
    SvgLayer sky = doc.layer("sky");
    SvgItem s = doc.addShape(sky, rect(x0, y0, W, H * 0.62f), c[0], NO_PAINT, 0, "sky");
    doc.addGradient(s, c[0], c[1], 0, y0 + H * 0.62f, 0, y0);
    sky.over.put("fill.mode", 3f); sky.over.put("fill.angle", 0f); sky.over.put("hatch.spacing", 1.2f);
    sky.over.put("blend.astart", 0f); sky.over.put("blend.aend", 40f); sky.over.put("blend.bstart", 20f); sky.over.put("blend.bend", 100f);
    sky.over.put("hatch.cross", 0f); sky.over.put("blend.dir", 2f);   // horizontal lines across the vertical gradient
    // sun, as concentric rings
    SvgLayer sun = doc.layer("sun");
    float sx = x0 + W * (0.25f + 0.5f * rng.nextFloat()), sy = y0 + H * (0.15f + 0.15f * rng.nextFloat()), sr = W * (0.07f + 0.04f * rng.nextFloat());
    doc.addShape(sun, circle(sx, sy, sr), c[2], NO_PAINT, 0, "sun");
    sun.over.put("fill.mode", 5f); sun.over.put("hatch.spacing", 0.9f); sun.over.put("hatch.passes", 2f);
    // hills, back to front, each band a different pattern
    String[] names = {"far hills", "middle hills", "near hills"};
    float[][] modes = {{3, 4}, {7, 3}, {0, 3}};     // fill type, wave (for parallel)
    int count = max(2, min(3, P.i("gen.count") / 3 + 1));
    for (int k = 0; k < count; k++) {
      SvgLayer hl = doc.layer(names[k]);
      float base = y0 + H * (0.38f + 0.14f * k), amp = H * (0.10f + 0.06f * wild) * (1 - 0.25f * k);
      Path2D.Float p = new Path2D.Float();
      p.moveTo(x0, y0 + H);
      for (float x = x0; x <= x0 + W + 0.1f; x += 1) {
        float n = noise(x * 0.018f + off + k * 13, k * 7.3f);
        p.lineTo(x, base - amp * (n - 0.3f) * 2 - amp * 0.6f * sin((x - x0) / W * PI * (1 + k)));
      }
      p.lineTo(x0 + W, y0 + H);
      p.closePath();
      int top = c[3 + (k % 3)], low = c[1 + k % 2];
      SvgItem it = doc.addShape(hl, p, top, NO_PAINT, 0, names[k]);
      doc.addGradient(it, top, low, 0, base - amp, 0, base + amp * 1.5f);
      hl.over.put("fill.mode", modes[k][0]);
      if (modes[k][0] == 3) { hl.over.put("hatch.wave", modes[k][1]); hl.over.put("hatch.amp", 0.8f); hl.over.put("hatch.wl", 5f); hl.over.put("fill.angle", 0f); }
      if (modes[k][0] == 7) hl.over.put("hatch.noise", 30f);
      if (modes[k][0] == 0) { hl.over.put("blend.mode", 4f); hl.over.put("fill.angle", 90f); }
    }
    // clouds: curling scrolls, as running lines
    SvgLayer cl = doc.layer("clouds");
    for (int i = 0; i < 2 + P.i("gen.count") / 4; i++) {
      float cx = x0 + W * (0.1f + 0.8f * rng.nextFloat()), cy = y0 + H * (0.08f + 0.25f * rng.nextFloat()), r = W * (0.03f + 0.03f * rng.nextFloat());
      doc.addShape(cl, cloud(cx, cy, r, rng), NO_PAINT, c[0] == 0xfff1e7d0 ? c[5] : c[5], 0.4f, "cloud " + (i + 1));
    }
    cl.over.put("run.bean", 1f);
    // waves: rows of overlapping arcs (seigaiha), as running lines over a band
    SvgLayer wv = doc.layer("waves");
    float band = H * 0.16f, by = y0 + H - band, rr = band / 3;
    for (int row = 0; row < 4; row++) for (float x = x0 + (row % 2) * rr; x < x0 + W + rr; x += 2 * rr) {
      float cy = by + row * rr * 0.75f + rr;
      for (int ring = 1; ring <= 3; ring++) {
        Path2D.Float arc = new Path2D.Float();
        float r = rr * ring / 3;
        boolean first = true;
        for (float a = PI; a <= TWO_PI + 0.01f; a += 0.1f) {
          float px = constrain(x + cos(a) * r, x0, x0 + W), py = min(cy + sin(a) * r, y0 + H);
          if (first) arc.moveTo(px, py); else arc.lineTo(px, py);
          first = false;
        }
        doc.addShape(wv, arc, NO_PAINT, c[1], 0.5f, "wave arc");
      }
    }
    wv.over.put("svg.join", 0.6f);
    // frame
    SvgLayer fr = doc.layer("frame");
    doc.addShape(fr, rect(x0, y0, W, H), NO_PAINT, c[5], 3, "frame");
    fr.over.put("svg.strokeas", 2f);
  }

  // ---- Collage ----------------------------------------------------------------------
  void collage(SvgDoc doc, Random rng) {
    int[] c = pal();
    float W = sizeFor(curDesign, P.f("comp.ratio")), H = W * P.f("comp.ratio"), wild = P.f("gen.wild");
    int n = 4 + P.i("gen.count");
    float[][] fills = {{3, 0}, {3, 1}, {3, 5}, {4, 0}, {5, 0}, {6, 0}, {7, 0}, {9, 0}, {0, 0}};
    SvgLayer back = doc.layer("background forms"), front = doc.layer("forms"), dots = doc.layer("accents");
    for (int i = 0; i < n; i++) {
      boolean big = i < n / 2;
      SvgLayer l = big ? back : front;
      float r = W * (big ? 0.14f + 0.1f * rng.nextFloat() : 0.07f + 0.07f * rng.nextFloat());
      float cx = (rng.nextFloat() - 0.5f) * (W - 2 * r), cy = (rng.nextFloat() - 0.5f) * (H - 2 * r);
      int col = c[1 + rng.nextInt(5)];
      SvgItem it = doc.addShape(l, blob(cx, cy, r, 3 + rng.nextInt(4), 0.15f + 0.35f * wild, rng), col, rng.nextFloat() < 0.4f ? c[5] : NO_PAINT, 1.6f, "form " + (i + 1));
      if (rng.nextFloat() < 0.3f) { int col2 = c[1 + rng.nextInt(5)]; if (col2 != col) doc.addGradient(it, col, col2, cx - r, cy, cx + r, cy); }
      float[] f = fills[rng.nextInt(fills.length)];
      it.over.put("fill.mode", f[0]);
      it.over.put("fill.angle", (float) (round(rng.nextFloat() * 12) * 15 - 90));
      if (f[1] > 0) { it.over.put("hatch.wave", f[1]); it.over.put("hatch.amp", 0.8f); }
      it.over.put("hatch.spacing", 1.0f + rng.nextFloat() * 1.2f);
    }
    for (int i = 0; i < n * 2; i++) {
      float r = W * (0.01f + 0.012f * rng.nextFloat());
      doc.addShape(dots, circle((rng.nextFloat() - 0.5f) * W * 0.9f, (rng.nextFloat() - 0.5f) * H * 0.9f, r), c[rng.nextBoolean() ? 2 : 3], NO_PAINT, 0, "dot " + (i + 1));
    }
    dots.over.put("fill.mode", 0f);
  }

  // ---- Medallion -----------------------------------------------------------------------
  void medallion(SvgDoc doc, Random rng) {
    int[] c = pal();
    float R = sizeFor(curDesign, 1) * 0.48f;
    int rings = max(3, min(7, P.i("gen.count") / 2 + 2));
    float[][] fills = {{5, 0}, {3, 2}, {7, 0}, {3, 4}, {9, 0}, {4, 0}, {6, 0}};
    for (int k = 0; k < rings; k++) {
      SvgLayer l = doc.layer("ring " + (k + 1));
      float r1 = R * (k + 1) / rings, r0 = R * k / rings;
      Path2D.Float p = new Path2D.Float(Path2D.WIND_EVEN_ODD);
      p.append(new Ellipse2D.Float(-r1, -r1, 2 * r1, 2 * r1), false);
      if (k > 0) p.append(new Ellipse2D.Float(-r0 + 0.6f, -r0 + 0.6f, 2 * (r0 - 0.6f), 2 * (r0 - 0.6f)), false);
      SvgItem it = doc.addShape(l, p, c[1 + (k % 5)], NO_PAINT, 0, "ring " + (k + 1));
      if (k % 3 == 1) doc.addGradient(it, c[1 + (k % 5)], c[1 + ((k + 2) % 5)], 0, 0, r1, 0);
      float[] f = fills[k % fills.length];
      l.over.put("fill.mode", f[0]);
      if (f[1] > 0) { l.over.put("hatch.wave", f[1]); l.over.put("hatch.amp", 0.7f); }
      l.over.put("fill.angle", (float) (k * 37 % 180 - 90));
    }
    // petals over the rings, raised satin outlines
    SvgLayer pet = doc.layer("petals");
    int np = 6 + 2 * rng.nextInt(4);
    for (int i = 0; i < np; i++) {
      float a = TWO_PI * i / np, rm = R * (0.55f + 0.2f * P.f("gen.wild"));
      Path2D.Float p = new Path2D.Float();
      for (int s = 0; s <= 40; s++) {
        float t = s / 40.0f, along = rm * (0.25f + 0.75f * t), half = R * 0.09f * sin(PI * t);
        float px = cos(a) * along - sin(a) * half, py = sin(a) * along + cos(a) * half;
        if (s == 0) p.moveTo(px, py); else p.lineTo(px, py);
      }
      for (int s = 40; s >= 0; s--) {
        float t = s / 40.0f, along = rm * (0.25f + 0.75f * t), half = -R * 0.09f * sin(PI * t);
        p.lineTo(cos(a) * along - sin(a) * half, sin(a) * along + cos(a) * half);
      }
      p.closePath();
      doc.addShape(pet, p, c[2], c[5], 1.2f, "petal " + (i + 1));
    }
    pet.over.put("fill.mode", 0f); pet.over.put("svg.strokeas", 2f); pet.over.put("svg.strokew", 1.6f);
    SvgLayer rim = doc.layer("rim");
    doc.addShape(rim, circle(0, 0, R + 1.5f), NO_PAINT, c[5], 3.5f, "rim");
    rim.over.put("svg.strokeas", 2f); rim.over.put("pad.layers", 2f);
  }

  // ---- shape helpers (mm) --------------------------------------------------------------
  Path2D.Float rect(float x, float y, float w, float h) { Path2D.Float p = new Path2D.Float(); p.append(new Rectangle2D.Float(x, y, w, h), false); return p; }
  Path2D.Float circle(float x, float y, float r) { Path2D.Float p = new Path2D.Float(); p.append(new Ellipse2D.Float(x - r, y - r, 2 * r, 2 * r), false); return p; }
  Path2D.Float blob(float cx, float cy, float r, int lobes, float depth, Random rng) {
    Path2D.Float p = new Path2D.Float();
    float ph = rng.nextFloat() * TWO_PI, ph2 = rng.nextFloat() * TWO_PI;
    for (int i = 0; i <= 120; i++) {
      float a = TWO_PI * i / 120, rr = r * (1 + depth * sin(lobes * a + ph) * 0.6f + depth * 0.4f * sin((lobes + 2) * a + ph2) * 0.5f);
      if (i == 0) p.moveTo(cx + cos(a) * rr, cy + sin(a) * rr); else p.lineTo(cx + cos(a) * rr, cy + sin(a) * rr);
    }
    p.closePath();
    return p;
  }
  // an auspicious-cloud scroll: a spiral that unrolls into a tail
  Path2D.Float cloud(float cx, float cy, float r, Random rng) {
    Path2D.Float p = new Path2D.Float();
    float dir = rng.nextBoolean() ? 1 : -1;
    boolean first = true;
    for (float t = 0; t < 3.2f * PI; t += 0.08f) {
      float rr = r * t / (3.2f * PI);
      float x = cx + dir * cos(t) * rr, y = cy + sin(t) * rr;
      if (first) p.moveTo(x, y); else p.lineTo(x, y);
      first = false;
    }
    for (float t = 0; t < 1; t += 0.05f) p.lineTo(cx + dir * (-r + t * r * 3), cy + r * 0.05f + sin(t * PI) * r * 0.25f);
    return p;
  }
}

// ---- the shapes of a composition as an SVG, for Inkscape ---------------------------------
void exportShapesSvg() {
  if (svgDoc == null) { status = L("Nothing to export: choose the Composition generator (or open an SVG)"); return; }
  String base = sketchPath("exports/shapes_" + generators[P.i("gen.type")].name().toLowerCase().replace(' ', '_') + "_s" + P.i("gen.seed") + ".svg");
  float W = 200, H = 200;
  ArrayList<String> out = new ArrayList<String>();
  out.add("<svg xmlns=\"http://www.w3.org/2000/svg\" xmlns:inkscape=\"http://www.inkscape.org/namespaces/inkscape\" width=\"" + W + "mm\" height=\"" + H + "mm\" viewBox=\"" + (-W / 2) + " " + (-H / 2) + " " + W + " " + H + "\">");
  out.add("<defs>");
  for (GradInfo g : svgDoc.gradientList()) {
    SvgItem it = g.items.get(0);
    double[] v = {it.gx1, it.gy1, it.gx2, it.gy2};
    AffineTransform t = new AffineTransform(itemXf(it)); t.concatenate(it.gradToRoot); t.transform(v, 0, v, 0, 2);
    out.add("<linearGradient id=\"" + g.id + "\" gradientUnits=\"userSpaceOnUse\" x1=\"" + nfp(v[0]) + "\" y1=\"" + nfp(v[1]) + "\" x2=\"" + nfp(v[2]) + "\" y2=\"" + nfp(v[3]) + "\">");
    for (int i = 0; i < g.n(); i++) out.add("<stop offset=\"" + nfp(g.offs.get(i)) + "\" stop-color=\"#" + hex(g.cols.get(i), 6) + (g.cols.get(i) == FABRIC ? "\" stop-opacity=\"0" : "") + "\"/>");
    out.add("</linearGradient>");
  }
  out.add("</defs>");

  for (SvgLayer l : svgDoc.layers) {
    out.add("<g inkscape:groupmode=\"layer\" inkscape:label=\"" + l.name + "\">");
    for (SvgItem it : l.items) {
      if (it.removed) continue;
      StringBuilder d = new StringBuilder();
      double[] c = new double[6];
      for (PathIterator pi = new Path2D.Double(it.path, itemXf(it)).getPathIterator(null, 0.05); !pi.isDone(); pi.next()) {
        int t = pi.currentSegment(c);
        if (t == PathIterator.SEG_MOVETO) d.append("M").append(nfp(c[0])).append(",").append(nfp(c[1])).append(" ");
        else if (t == PathIterator.SEG_LINETO) d.append("L").append(nfp(c[0])).append(",").append(nfp(c[1])).append(" ");
        else if (t == PathIterator.SEG_CLOSE) d.append("Z ");
      }
      String fill = it.gradient ? "url(#" + it.grad.id + ")" : it.fill == NO_PAINT ? "none" : "#" + hex(it.fill, 6);
      String stroke = it.stroke == NO_PAINT ? "none" : "#" + hex(it.stroke, 6);
      out.add("<path id=\"" + it.name.replace(' ', '_') + "\" d=\"" + d.toString().trim() + "\" style=\"fill:" + fill + ";fill-rule:" + (it.evenOdd ? "evenodd" : "nonzero") + ";stroke:" + stroke + ";stroke-width:" + nfp(it.strokeW * Math.sqrt(Math.abs(itemXf(it).getDeterminant()))) + "\"/>");
    }
    out.add("</g>");
  }
  out.add("</svg>");
  saveStrings(base, out.toArray(new String[0]));
  status = L("Wrote ") + new File(base).getName() + L(" to the exports folder: open it in Inkscape, or here with OPEN");
}
String nfp(double v) { return String.format(java.util.Locale.ROOT, "%.3f", v); }
