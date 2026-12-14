// ---- Designs larger than the hoop: several hoopings ---------------------------------
// See Tapestry.pde: the design is cut into hoop-sized parts with registration
// crosses. These are the old entry points, kept for the panel and the tests.

ArrayList<Rectangle2D> hoopTiles() {
  ArrayList<Rectangle2D> out = new ArrayList<Rectangle2D>();
  TapGrid g = currentGrid();
  if (g == null) return out;
  for (int k = 0; k < g.parts(); k++) out.add(g.tile(k));
  return out;
}

boolean tooBigForHoop() {
  if (report == null || report.stitches == 0) return false;
  Hoop h = hoops[P.i("m.hoop")];
  return report.minX < -h.w / 2 - 0.05f || report.maxX > h.w / 2 + 0.05f || report.minY < -h.h / 2 - 0.05f || report.maxY > h.h / 2 + 0.05f;
}

void splitHoopings() {
  if (hoopTiles().size() < 2) { status = L("The design fits the hoop: no need to split it."); return; }
  tapestryExport();
}

// ---- Print & stitch: the artwork as a picture to print on fabric -------------------
// Printed at real size (300 pixels per inch), with the hoop centre marked, then
// hooped centred on that mark and embroidered on top. The PNG comes with an SVG
// of the same picture sized in mm, which prints at exactly the right size.
void printBackground() {
  if (report == null || report.stitches == 0) return;
  float ppm = 300 / 25.4f, margin = 15;
  float x0 = report.minX - margin, y0 = report.minY - margin, w = report.maxX - report.minX + 2 * margin, hh = report.maxY - report.minY + 2 * margin;
  int W = round(w * ppm), H = round(hh * ppm);
  java.awt.image.BufferedImage im = new java.awt.image.BufferedImage(W, H, java.awt.image.BufferedImage.TYPE_INT_RGB);
  java.awt.Graphics2D g = im.createGraphics();
  g.setRenderingHint(java.awt.RenderingHints.KEY_ANTIALIASING, java.awt.RenderingHints.VALUE_ANTIALIAS_ON);
  g.setColor(java.awt.Color.WHITE); g.fillRect(0, 0, W, H);
  AffineTransform view = new AffineTransform();
  view.scale(ppm, ppm); view.translate(-x0, -y0);
  if (svgActive()) {
    for (SvgLayer l : svgDoc.layers) if (l.on) for (SvgItem it : l.items) {
      if (it.removed) continue;
      AffineTransform t = new AffineTransform(view); t.concatenate(itemXf(it));
      java.awt.Shape s = t.createTransformedShape(it.path);
      if (it.fill != NO_PAINT || it.gradient) {
        g.setPaint(it.gradient ? gradientPaint(it, view) : awt(it.fill));
        if (it.gradient || it.fill != FABRIC) g.fill(s);
      }
      if (it.stroke != NO_PAINT && it.stroke != FABRIC) {
        g.setPaint(awt(it.stroke));
        g.setStroke(new java.awt.BasicStroke((float) (it.strokeW * Math.sqrt(Math.abs(t.getDeterminant()))), java.awt.BasicStroke.CAP_ROUND, java.awt.BasicStroke.JOIN_ROUND));
        g.draw(s);
      }
    }
  } else if (P.i("gen.type") == IMAGE_GEN) {
    ImageGen ig = (ImageGen) generators[IMAGE_GEN];
    PImage src = sourceImage != null ? sourceImage : ig.testImage();
    double[] p = {-ig.wmm / 2, -ig.hmm / 2};
    view.transform(p, 0, p, 0, 1);
    src.loadPixels();
    java.awt.image.BufferedImage pic = new java.awt.image.BufferedImage(src.width, src.height, java.awt.image.BufferedImage.TYPE_INT_ARGB);
    pic.setRGB(0, 0, src.width, src.height, src.pixels, 0, src.width);
    g.drawImage(pic, (int) p[0], (int) p[1], round(ig.wmm * ppm), round(ig.hmm * ppm), null);
  } else {
    // a pattern maker: its stitches as lines
    g.setStroke(new java.awt.BasicStroke(0.4f * ppm));
    float px = 0, py = 0; boolean down = false;
    for (Cmd c : plan.cmds) {
      if (c.type == C_STITCH) {
        if (down) { g.setColor(awt(plan.threads.get(c.thread).rgb)); double[] a = {px, py, c.x, c.y}; view.transform(a, 0, a, 0, 2); g.draw(new java.awt.geom.Line2D.Double(a[0], a[1], a[2], a[3])); }
        down = true;
      } else down = false;
      if (c.type == C_STITCH || c.type == C_JUMP) { px = c.x; py = c.y; }
    }
  }
  // the hoop centre: hoop the fabric with its centre on this cross
  g.setColor(new java.awt.Color(40, 40, 40)); g.setStroke(new java.awt.BasicStroke(0.25f * ppm));
  double[] c0 = {0, 0}; view.transform(c0, 0, c0, 0, 1);
  float arm = 6 * ppm;
  g.draw(new java.awt.geom.Line2D.Double(c0[0] - arm, c0[1], c0[0] + arm, c0[1]));
  g.draw(new java.awt.geom.Line2D.Double(c0[0], c0[1] - arm, c0[0], c0[1] + arm));
  g.draw(new java.awt.geom.Ellipse2D.Double(c0[0] - 2 * ppm, c0[1] - 2 * ppm, 4 * ppm, 4 * ppm));
  g.dispose();
  new File(sketchPath("exports")).mkdirs();
  String stem = P.i("gen.type") == SVG_GEN && svgDoc != null ? svgDoc.name.replaceAll("(?i)\\.svg$", "") : generators[P.i("gen.type")].name() + "_s" + P.i("gen.seed");
  String base = sketchPath("exports/" + stem.toLowerCase().replace(' ', '_') + "_print");
  try { javax.imageio.ImageIO.write(im, "png", new File(base + ".png")); } catch (Exception e) { status = e.getMessage(); return; }
  String name = new File(base + ".png").getName();
  saveStrings(base + ".svg", new String[] {
    "<svg xmlns=\"http://www.w3.org/2000/svg\" xmlns:xlink=\"http://www.w3.org/1999/xlink\" width=\"" + nfp(w) + "mm\" height=\"" + nfp(hh) + "mm\" viewBox=\"0 0 " + nfp(w) + " " + nfp(hh) + "\">",
    "<image x=\"0\" y=\"0\" width=\"" + nfp(w) + "\" height=\"" + nfp(hh) + "\" xlink:href=\"" + name + "\" href=\"" + name + "\"/>",
    "</svg>"});
  status = L("Background to print: ") + name + L(" and .svg (real size) in the exports folder. Print it on fabric at 100 %, hoop it centred on the cross, then embroider.");
}

java.awt.Color awt(int c) { return new java.awt.Color((c >> 16) & 255, (c >> 8) & 255, c & 255); }

// The SVG gradient of a shape as a Java paint (in the print's pixels).
java.awt.Paint gradientPaint(SvgItem it, AffineTransform view) {
  GradInfo gi = it.grad;
  int n = gi.n();
  float[] fr = new float[n];
  java.awt.Color[] cs = new java.awt.Color[n];
  for (int i = 0; i < n; i++) {
    fr[i] = constrain(gi.offs.get(i), 0, 1);
    if (i > 0 && fr[i] <= fr[i - 1]) fr[i] = min(1, fr[i - 1] + 1e-4f);
    int c = gi.cols.get(i);
    cs[i] = c == FABRIC ? new java.awt.Color(255, 255, 255) : awt(c);
  }
  if (n < 2 || fr[n - 1] <= fr[0]) return cs[0];
  AffineTransform t = new AffineTransform(view); t.concatenate(itemXf(it)); t.concatenate(it.gradToRoot);
  if (it.radial) {
    double[] p = {it.gx1, it.gy1, it.gx1 + it.gr, it.gy1};
    t.transform(p, 0, p, 0, 2);
    float r = (float) Math.max(1, Math.hypot(p[2] - p[0], p[3] - p[1]));
    return new java.awt.RadialGradientPaint((float) p[0], (float) p[1], r, fr, cs);
  }
  double[] p = {it.gx1, it.gy1, it.gx2, it.gy2};
  t.transform(p, 0, p, 0, 2);
  if (Math.hypot(p[2] - p[0], p[3] - p[1]) < 1e-3) return cs[0];
  return new java.awt.LinearGradientPaint((float) p[0], (float) p[1], (float) p[2], (float) p[3], fr, cs);
}
