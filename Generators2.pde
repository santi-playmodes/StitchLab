// ---- More generators ----------------------------------------------------------
// Hatch study, Tartan, Automata sampler, Curves, Lace, Image. Each lists the
// panel groups its settings live in (sweepGroups), which the self-test uses.

// One shape per hatch type, and a two-thread shaded hatch: a sampler to sew on
// your fabric before choosing spacing and stitch length.
class HatchStudyGen extends Generator {
  String name() { return "Hatch study"; }
  String[] sweepGroups() { return new String[] {"DESIGN", "HATCH"}; }
  void build(Design d) {
    int[] th = threads(d);
    String[] names = {"parallel", "cross", "concentric", "spiral", "flow", "scribble", "meander", "curve"};
    float cell = 54, r = 22;
    for (int k = 0; k < 9; k++) {
      float cx = (k % 3 - 1) * cell, cy = (k / 3 - 1) * cell;
      ArrayList<PVector> shape = new ArrayList<PVector>();
      int n = 120;
      for (int i = 0; i <= n; i++) {
        float a = TWO_PI * (i % n) / n, rr = r * (1 + 0.12f * sin(3 * a + k));
        shape.add(new PVector(cx + cos(a) * rr, cy + sin(a) * rr));
      }
      FillStyle fs = new FillStyle(k < 8 ? 3 + k : 3);
      FillObject f = new FillObject(oneRing(shape), th[k % 2], fs);
      if (k == 8) {          // shaded: A fades out, B crosses it fading in
        final float x0 = cx - r, w = 2 * r;
        f.blend(th[1 - k % 2], (x, y) -> (x - x0) / w);
      }
      d.add(f, 0);
    }
  }
}

// ---- Image source (used by the Image generator) --------------------------------
String imagePath = null;
PImage sourceImage = null;
int IMAGE_GEN = -1;          // set in setup() once the Image generator is in the list

void loadImageSource(String path) {
  PImage img = loadImage(path);
  if (img == null || img.width < 2) { status = L("Cannot read the image ") + new File(path).getName(); return; }
  img.loadPixels();
  sourceImage = img;
  imagePath = path;
  if (IMAGE_GEN >= 0) P.set("gen.type", IMAGE_GEN);
  rebuild();
  preview.fit();
  status = L("Loaded image ") + new File(path).getName() + " (" + img.width + " x " + img.height + ")";
}

// ---- Tartan --------------------------------------------------------------------
// A sett (the stripe sequence) is laid twice, across and down, as running-stitch
// lines; the second pass shifts its stitch ends diagonally from line to line
// for a twill look.
class TartanGen extends Generator {
  String name() { return "Tartan"; }
  String[] sweepGroups() { return new String[] {"DESIGN"}; }
  int[][] SETTS = {
    {0xffb22222, 12, 0xff101820, 4, 0xff1a5e3a, 6, 0xff101820, 2, 0xffe8d27a, 1, 0xff101820, 2, 0xff1a5e3a, 6},   // red classic
    {0xff12244a, 10, 0xff101010, 6, 0xff1f4d32, 10, 0xff101010, 2, 0xff12244a, 2},                                 // green and navy
    {0xfff3eee3, 6, 0xff3060a8, 6},                                                                                // gingham
    {0xffe8a020, 5, 0xffd03a6a, 3, 0xff2fa3a0, 4, 0xfff3eee3, 1, 0xff6a3a8a, 3, 0xffe85a20, 2}                     // bright madras
  };
  void build(Design d) {
    int[] sett = SETTS[P.i("tartan.sett")];
    float unit = P.f("tartan.scale"), size = sizeFor(d, 1) * 0.9f, half = size / 2, sp = P.f("tartan.spacing");
    HashMap<Integer, Integer> th = new HashMap<Integer, Integer>();
    for (int i = 0; i < sett.length; i += 2) if (!th.containsKey(sett[i])) th.put(sett[i], d.thread(sett[i], "#" + hex(sett[i], 6)));
    for (int pass = 0; pass < 2; pass++) {
      float pos = -half;
      int k = 0;
      // the sett is mirrored at its ends, as in woven tartan
      int n = sett.length / 2;
      while (pos < half) {
        int idx = k % (2 * n - 2 <= 0 ? 1 : 2 * n - 2);
        int si = idx < n ? idx : 2 * n - 2 - idx;
        int col = sett[si * 2];
        float wdt = sett[si * 2 + 1] * unit;
        for (float t = pos + sp / 2; t < min(half, pos + wdt); t += sp) {
          ArrayList<PVector> line = new ArrayList<PVector>();
          line.add(pass == 0 ? new PVector(-half, t) : new PVector(t, -half));
          line.add(pass == 0 ? new PVector(half, t) : new PVector(t, half));
          RunStyle rs = new RunStyle();
          rs.len = P.f("run.len");
          d.add(new RunObject(line, th.get(col), rs), pass);
        }
        pos += wdt; k++;
      }
    }
  }
}

// ---- Automata sampler: rule-based patterns in cross stitch ------------------------
class AutomataGen extends Generator {
  String name() { return "Automata sampler"; }
  String[] sweepGroups() { return new String[] {"DESIGN"}; }
  void build(Design d) {
    int[] th = threads(d);
    float cell = P.f("ca.cell");
    int n = max(4, floor(sizeFor(d, 1) / cell)), kind = P.i("ca.kind"), rule = P.i("ca.rule");
    boolean[][] on = new boolean[n][n];
    Random rng = new Random(P.i("gen.seed"));
    if (kind == 0) {            // elementary cellular automaton: each row from the row above
      on[n / 2][0] = true;
      if (P.f("gen.wild") > 0.5f) for (int i = 0; i < n; i++) on[i][0] = rng.nextFloat() < 0.5f;
      for (int j = 1; j < n; j++) for (int i = 0; i < n; i++) {
        int l = on[(i - 1 + n) % n][j - 1] ? 4 : 0, c = on[i][j - 1] ? 2 : 0, r = on[(i + 1) % n][j - 1] ? 1 : 0;
        on[i][j] = ((rule >> (l | c | r)) & 1) == 1;
      }
    } else if (kind == 1) {     // XOR / modular patterns
      int m = 2 + rule % 7;
      for (int i = 0; i < n; i++) for (int j = 0; j < n; j++) on[i][j] = ((i ^ j) % m) == 0;
    } else {                     // Game of Life after some generations
      for (int i = 0; i < n; i++) for (int j = 0; j < n; j++) on[i][j] = rng.nextFloat() < 0.35f;
      for (int g = 0; g < P.i("gen.count") * 4; g++) {
        boolean[][] nx = new boolean[n][n];
        for (int i = 0; i < n; i++) for (int j = 0; j < n; j++) {
          int c = 0;
          for (int a = -1; a <= 1; a++) for (int b = -1; b <= 1; b++) if ((a != 0 || b != 0) && on[(i + a + n) % n][(j + b + n) % n]) c++;
          nx[i][j] = on[i][j] ? (c == 2 || c == 3) : c == 3;
        }
        on = nx;
      }
    }
    // cells of each colour as one cross-stitch area; the grid lines up with the stitch grid
    float x0 = -floor(n / 2.0f) * cell;
    for (int colour = 0; colour < 2; colour++) {
      Path2D.Float path = new Path2D.Float();
      int count = 0;
      for (int i = 0; i < n; i++) for (int j = 0; j < n; j++) {
        boolean c = on[i][j] && (colour == 0 ? (i + j) % 7 != 0 : (i + j) % 7 == 0);
        if (c) { path.append(new Rectangle2D.Float(x0 + i * cell, x0 + j * cell, cell, cell), false); count++; }
      }
      if (count == 0) continue;
      FillStyle fs = new FillStyle(2);
      if(fs.mode==2) { fs.crossSize=cell; fs.angle=0; }
      d.add(new FillObject(ringsOfArea(new Area(path)), th[colour], fs), 0);
    }
  }
}

// ---- Curves: L-systems and space-filling curves -----------------------------------
class CurvesGen extends Generator {
  String name() { return "Curves"; }
  String[] sweepGroups() { return new String[] {"DESIGN", "RUN"}; }
  void build(Design d) {
    int[] th = threads(d);
    int kind = P.i("curve.kind"), depth = P.i("curve.depth");
    String axiom, rules[][];
    float angle;
    switch (kind) {
      case 1: axiom = "F--F--F"; rules = new String[][] {{"F", "F+F--F+F"}}; angle = 60; break;          // Koch snowflake
      case 2: axiom = "FX"; rules = new String[][] {{"X", "X+YF+"}, {"Y", "-FX-Y"}}; angle = 90; break;     // dragon
      case 3: axiom = "A"; rules = new String[][] {{"A", "A-B--B+A++AA+B-"}, {"B", "+A-BB--B-A++A+B"}}; angle = 60; break;   // Gosper
      case 4: axiom = "A"; rules = new String[][] {{"A", "B-A-B"}, {"B", "A+B+A"}}; angle = 60; break;      // Sierpinski arrowhead
      case 5: axiom = "X"; rules = new String[][] {{"X", "F+[[X]-X]-F[-FX]+X"}, {"F", "FF"}}; angle = 25; break;   // plant
      default: axiom = "A"; rules = new String[][] {{"A", "+BF-AFA-FB+"}, {"B", "-AF+BFB+FA-"}}; angle = 90;  // Hilbert
    }
    String s = axiom;
    int maxDepth = kind == 3 ? min(depth, 4) : kind == 5 ? min(depth, 6) : depth;
    for (int i = 0; i < maxDepth && s.length() < 400000; i++) {
      StringBuilder b = new StringBuilder();
      for (char c : s.toCharArray()) {
        String r = null;
        for (String[] rr : rules) if (rr[0].charAt(0) == c) r = rr[1];
        b.append(r == null ? String.valueOf(c) : r);
      }
      s = b.toString();
    }
    // walk the turtle
    ArrayList<ArrayList<PVector>> paths = new ArrayList<ArrayList<PVector>>();
    ArrayList<PVector> cur = new ArrayList<PVector>();
    ArrayDeque<float[]> stack = new ArrayDeque<float[]>();
    float x = 0, y = 0, a = kind == 5 ? -90 : 0;
    cur.add(new PVector(x, y));
    for (char c : s.toCharArray()) {
      if (c == 'F' || ((kind == 3 || kind == 4) && (c == 'A' || c == 'B'))) { x += cos(radians(a)); y += sin(radians(a)); cur.add(new PVector(x, y)); }
      else if (c == '+') a += angle;
      else if (c == '-') a -= angle;
      else if (c == '[') stack.push(new float[] {x, y, a});
      else if (c == ']') { paths.add(cur); float[] t = stack.pop(); x = t[0]; y = t[1]; a = t[2]; cur = new ArrayList<PVector>(); cur.add(new PVector(x, y)); }
    }
    paths.add(cur);
    // fit to the size
    float x0 = Float.MAX_VALUE, y0 = Float.MAX_VALUE, x1 = -Float.MAX_VALUE, y1 = -Float.MAX_VALUE;
    for (ArrayList<PVector> p : paths) for (PVector v : p) { x0 = min(x0, v.x); x1 = max(x1, v.x); y0 = min(y0, v.y); y1 = max(y1, v.y); }
    float k = sizeFor(d, 1) * 0.9f / max(1e-6f, max(x1 - x0, y1 - y0));
    int as = P.i("curve.as");
    for (ArrayList<PVector> p : paths) {
      if (p.size() < 2) continue;
      ArrayList<PVector> q = new ArrayList<PVector>();
      for (PVector v : p) q.add(new PVector((v.x - (x0 + x1) / 2) * k, (v.y - (y0 + y1) / 2) * k));
      if (as == 2) { final float w = P.f("gen.width") * 0.4f; d.add(new SatinObject(q, t -> w, false, th[0], new SatinStyle()), 0); }
      else { RunStyle rs = new RunStyle(); rs.passes = as == 1 ? 3 : 1; d.add(new RunObject(q, th[0], rs), 0); }
    }
  }
}

// ---- Lace: a net of triple-stitched lines inside a satin ring -------------------------
// Free-standing lace is sewn on water-soluble stabiliser, which is washed away:
// every line must connect to the net, and the lines are triple-sewn so it holds.
class LaceGen extends Generator {
  String name() { return "Lace"; }
  String[] sweepGroups() { return new String[] {"DESIGN"}; }
  void build(Design d) {
    int[] th = threads(d);
    float R = sizeFor(d, 1) * 0.45f;
    int n = P.i("lace.cells");
    Random rng = new Random(P.i("gen.seed"));
    ArrayList<PVector> sites = new ArrayList<PVector>();
    if (P.i("lace.net") == 1) {                 // hexagons
      float s = R * 2 / sqrt(n);
      for (float yy = -R * 1.2f; yy <= R * 1.2f; yy += s * 0.866f) for (float xx = -R * 1.2f; xx <= R * 1.2f; xx += s)
        sites.add(new PVector(xx + (round(yy / (s * 0.866f)) % 2 == 0 ? 0 : s / 2), yy));
    } else for (int i = 0; i < n; i++) {         // Voronoi of random points
      float a = rng.nextFloat() * TWO_PI, r = sqrt(rng.nextFloat()) * R * 1.1f;
      sites.add(new PVector(cos(a) * r, sin(a) * r));
    }
    // each Voronoi cell: a big square cut by the bisector with every other site
    HashSet<String> seen = new HashSet<String>();
    ArrayList<PVector[]> edges = new ArrayList<PVector[]>();
    for (PVector sI : sites) {
      ArrayList<PVector> poly = rectPath(-R * 2, -R * 2, R * 2, R * 2);
      poly.remove(poly.size() - 1);
      for (PVector sJ : sites) if (sJ != sI) poly = clipHalf(poly, sI, sJ);
      for (int k = 0; k < poly.size(); k++) {
        PVector a = poly.get(k), b = poly.get((k + 1) % poly.size());
        if (a.mag() > R && b.mag() > R) continue;
        String key = keyOf(a, b);
        if (seen.add(key)) edges.add(new PVector[] {a, b});
      }
    }
    // clip edges to the disc and sew them triple
    for (PVector[] e : edges) {
      ArrayList<PVector> l = new ArrayList<PVector>();
      for (int i = 0; i <= 20; i++) { PVector p = PVector.lerp(e[0], e[1], i / 20.0f); if (p.mag() <= R) l.add(p); }
      if (l.size() < 2 || polyLen(l) < 0.8f) continue;
      RunStyle rs = new RunStyle(); rs.passes = 3; rs.len = 1.8f;
      d.add(new RunObject(l, th[0], rs), 0);
    }
    final float w = P.f("gen.width");
    d.add(new SatinObject(circlePath(0, 0, R, 180), t -> w, true, th[1], new SatinStyle()), 1);
  }
  ArrayList<PVector> clipHalf(ArrayList<PVector> poly, PVector a, PVector b) {
    PVector m = PVector.lerp(a, b, 0.5f), nrm = PVector.sub(b, a);
    ArrayList<PVector> out = new ArrayList<PVector>();
    for (int i = 0; i < poly.size(); i++) {
      PVector p = poly.get(i), q = poly.get((i + 1) % poly.size());
      float dp = PVector.sub(p, m).dot(nrm), dq = PVector.sub(q, m).dot(nrm);
      if (dp <= 0) out.add(p);
      if ((dp < 0) != (dq < 0) && abs(dp - dq) > 1e-9f) out.add(PVector.lerp(p, q, dp / (dp - dq)));
    }
    return out;
  }
  String keyOf(PVector a, PVector b) {
    String s1 = round(a.x * 20) + "," + round(a.y * 20), s2 = round(b.x * 20) + "," + round(b.y * 20);
    return s1.compareTo(s2) < 0 ? s1 + "|" + s2 : s2 + "|" + s1;
  }
}

// ---- Image ---------------------------------------------------------------------------
// From a picture (Open an image; without one, a built-in test picture):
//   Engraving lines   parallel hatch lines, more of them where the image is dark
//   Flow lines        lines that follow the image's contours, denser where dark
//   Colour regions    the picture reduced to a few threads, each area a fill
//                     whose rows follow the image's local direction
//   String art        one thread stretched between pins on a circle, rebuilding
//                     the picture by crossing lines (ThreadTone-style)
class ImageGen extends Generator {
  String name() { return "Image"; }
  String[] sweepGroups() { return new String[] {"DESIGN"}; }
  PImage img;
  float wmm, hmm;

  void build(Design d) {
    img = sourceImage != null ? sourceImage : testImage();
    // Size is the longer side, kept inside the hoop.
    float aspect = img.height / (float) img.width;
    if (aspect <= 1) { wmm = sizeFor(d, aspect); hmm = wmm * aspect; }
    else { hmm = min(P.f("gen.scale"), min(d.hoop.h - 8, (d.hoop.w - 8) * aspect)); wmm = hmm / aspect; }
    int mode = P.i("img.mode");
    if (mode == 2) { regions(d); return; }
    if (mode == 5 || mode == 6) { satinBars(d, mode == 6); return; }
    int ink = d.thread(P.b("img.invert") ? 0xfff3eee3 : 0xff202326, P.b("img.invert") ? "light" : "dark");
    if (mode == 3) { stringArt(d, ink); return; }
    FillStyle fs = new FillStyle(mode == 1 ? 7 : mode == 4 ? 11 : 3);
    fs.hatch.aStart = 0; fs.hatch.aEnd = 1; fs.hatch.fadeToFabric = true;
    fs.hatch.spacing *= 0.6f;          // a picture needs finer lines than a plain hatch
    if (mode == 1) fs.hatch.direction = (x, y) -> contourAngle(x, y);
    FillObject f = new FillObject(pictureArea(), ink, fs);
    f.blend(ink, (x, y) -> darkness(x, y));
    f.toneA = 1; f.toneB = 0;        // darkness 0 is light
    if (mode == 4 && !P.b("img.invert")) { f.toneA = 0; f.toneB = 1; }   // light thread strokes where the picture is light: dark fabric
    d.add(f, 0);
  }

  // ---- Photo in satin bars (like Artistic Digitizer's Photo-stitch) --------------
  // Rows of satin columns across the picture, each as wide as the picture is
  // dark there: wide bars in the shadows, thin threads (or nothing) in the light.
  // CMYK: four layers in cyan, magenta, yellow and black thread, each at its own
  // angle (as in printing screens), light colours first.
  void satinBars(Design d, boolean cmyk) {
    float pitch = P.f("img.bar"), base = radians(P.f("img.barangle"));
    if (!cmyk) {
      int ink = d.thread(P.b("img.invert") ? 0xfff3eee3 : 0xff202326, P.b("img.invert") ? "light" : "dark");
      bars(d, ink, base, pitch, (x, y) -> darkness(x, y), 0);
      return;
    }
    int[] rgb = {0xffffe000, 0xffe0007a, 0xff00a0e0, 0xff202326};
    String[] nm = {"yellow", "magenta", "cyan", "black"};
    float[] ang = {0, 75, 15, 45};
    for (int ch = 0; ch < 4; ch++) {
      final int c = ch;
      int th = d.thread(rgb[ch], nm[ch]);
      bars(d, th, base + radians(ang[ch]), pitch, (x, y) -> cmykAt(x, y, c), ch);
    }
  }
  // C, M, Y, K amount (0..1) of the picture at a point (0 = yellow, 1 = magenta, 2 = cyan, 3 = black)
  float cmykAt(float x, float y, int ch) {
    int px = pixelAt(x, y);
    if (!opaque(px)) return 0;
    float C = 1 - red(px) / 255, M = 1 - green(px) / 255, Y = 1 - blue(px) / 255, K = min(C, min(M, Y));
    float v = ch == 3 ? K : ((ch == 0 ? Y : ch == 1 ? M : C) - K) / max(1e-3f, 1 - K);
    return constrain(pow(constrain(v, 0, 1), 1 / P.f("img.contrast")), 0, 1);
  }
  void bars(Design d, int th, float ang, float pitch, ScalarField amount, int layer) {
    float ca = cos(ang), sa = sin(ang);
    // the picture's rectangle in the frame of the bars
    float[][] corners = {{-wmm / 2, -hmm / 2}, {wmm / 2, -hmm / 2}, {wmm / 2, hmm / 2}, {-wmm / 2, hmm / 2}};
    float u0 = 1e9f, u1 = -1e9f, v0 = 1e9f, v1 = -1e9f;
    for (float[] p : corners) { float u = p[0] * ca + p[1] * sa, v = -p[0] * sa + p[1] * ca; u0 = min(u0, u); u1 = max(u1, u); v0 = min(v0, v); v1 = max(v1, v); }
    float step = 0.5f, minW = 0.3f;
    int row = 0;
    for (float v = v0 + pitch / 2; v < v1; v += pitch, row++) {
      ArrayList<PVector> A = new ArrayList<PVector>(), B = new ArrayList<PVector>();
      for (float u = u0; u <= u1 + step; u += step) {
        float x = u * ca - v * sa, y = u * sa + v * ca;
        boolean in = abs(x) <= wmm / 2 && abs(y) <= hmm / 2;
        float w = in ? amount.at(x, y) * pitch * 0.95f : 0;
        if (w >= minW) {
          float hw = w / 2;
          A.add(new PVector(x - sa * hw, y + ca * hw));
          B.add(new PVector(x + sa * hw, y - ca * hw));
        } else if (A.size() > 1) { addBar(d, A, B, th, row, layer); A = new ArrayList<PVector>(); B = new ArrayList<PVector>(); }
        else { A.clear(); B.clear(); }
      }
      if (A.size() > 1) addBar(d, A, B, th, row, layer);
    }
  }
  void addBar(Design d, ArrayList<PVector> A, ArrayList<PVector> B, int th, int row, int layer) {
    if (row % 2 == 1) { Collections.reverse(A); Collections.reverse(B); }      // back and forth, row after row
    SatinStyle st = new SatinStyle();
    st.underCenter = st.underEdge = st.underZigzag = false;     // a bar is too thin for underlay
    st.pull = 0; st.shortStitches = false;
    st.spacing = max(st.spacing, 0.4f);
    d.add(new SatinObject(A, B, th, st, true), layer);
  }

  // 0 = white, 1 = black, after contrast (and inverted for light thread on dark cloth)
  int pixelAt(float x, float y) {
    int px = constrain(floor((x / wmm + 0.5f) * img.width), 0, img.width - 1), py = constrain(floor((y / hmm + 0.5f) * img.height), 0, img.height - 1);
    return img.pixels[py * img.width + px];
  }
  // A transparent pixel (PNG) is not part of the picture: nothing is sewn there.
  boolean opaque(int c) { return (c >>> 24) >= 128; }
  float darkness(float x, float y) {
    int c = pixelAt(x, y);
    if (!opaque(c)) return 0;
    float v = 1 - brightness(c) / 255.0f;
    if (P.b("img.invert")) v = 1 - v;
    return constrain(pow(v, 1 / P.f("img.contrast")), 0, 1);
  }
  // The picture's outline: the whole rectangle, or for a PNG with transparency
  // only its opaque part (traced at about 0.7 mm).
  ArrayList<ArrayList<PVector>> pictureArea() {
    boolean any = false;
    for (int i = 0; i < img.pixels.length && !any; i += 7) any = !opaque(img.pixels[i]);
    if (!any) return oneRing(rectPath(-wmm / 2, -hmm / 2, wmm / 2, hmm / 2));
    float cell = 0.7f;
    int nx = max(2, round(wmm / cell)), ny = max(2, round(hmm / cell));
    Path2D.Float path = new Path2D.Float();
    for (int j = 0; j < ny; j++) {
      float y = -hmm / 2 + j * hmm / ny;
      int i = 0;
      while (i < nx) {
        while (i < nx && !opaque(pixelAt(-wmm / 2 + (i + 0.5f) * wmm / nx, y + 0.5f * hmm / ny))) i++;
        int i0 = i;
        while (i < nx && opaque(pixelAt(-wmm / 2 + (i + 0.5f) * wmm / nx, y + 0.5f * hmm / ny))) i++;
        if (i > i0) path.append(new Rectangle2D.Float(-wmm / 2 + i0 * wmm / nx, y, (i - i0) * wmm / nx, hmm / ny + 0.01f), false);
      }
    }
    ArrayList<ArrayList<PVector>> r = ringsOfArea(new Area(path));
    return r.isEmpty() ? oneRing(rectPath(-wmm / 2, -hmm / 2, wmm / 2, hmm / 2)) : r;
  }

  float contourAngle(float x, float y) {
    float e = 1.0f, gx = darkness(x + e, y) - darkness(x - e, y), gy = darkness(x, y + e) - darkness(x, y - e);
    if (abs(gx) + abs(gy) < 1e-4f) return radians(P.f("fill.angle"));
    return atan2(gy, gx) + HALF_PI;
  }

  void regions(Design d) {
    int k = P.i("img.colours");
    float cell = max(0.8f, P.f("img.cell"));
    int nx = max(4, round(wmm / cell)), ny = max(4, round(hmm / cell));
    int[] px = new int[nx * ny];
    for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++)
      px[j * nx + i] = img.pixels[constrain(floor((j + 0.5f) / ny * img.height), 0, img.height - 1) * img.width + constrain(floor((i + 0.5f) / nx * img.width), 0, img.width - 1)];
    // k-means on colour
    Random rng = new Random(P.i("gen.seed"));
    float[][] c = new float[k][3];
    IntList solid = new IntList();
    for (int q = 0; q < px.length; q++) if (opaque(px[q])) solid.append(q);
    if (solid.size() == 0) return;
    for (int a = 0; a < k; a++) { int p = px[solid.get(rng.nextInt(solid.size()))]; c[a] = new float[] {red(p), green(p), blue(p)}; }
    int[] lab = new int[px.length];
    for (int it = 0; it < 12; it++) {
      float[][] sum = new float[k][4];
      for (int q = 0; q < px.length; q++) {
        if (!opaque(px[q])) { lab[q] = -1; continue; }
        int best = 0; float bd = Float.MAX_VALUE;
        for (int a = 0; a < k; a++) { float dd = sq(red(px[q]) - c[a][0]) + sq(green(px[q]) - c[a][1]) + sq(blue(px[q]) - c[a][2]); if (dd < bd) { bd = dd; best = a; } }
        lab[q] = best;
        sum[best][0] += red(px[q]); sum[best][1] += green(px[q]); sum[best][2] += blue(px[q]); sum[best][3]++;
      }
      for (int a = 0; a < k; a++) if (sum[a][3] > 0) c[a] = new float[] {sum[a][0] / sum[a][3], sum[a][1] / sum[a][3], sum[a][2] / sum[a][3]};
    }
    // lightest first, darker colours sewn on top
    Integer[] order = new Integer[k];
    for (int a = 0; a < k; a++) order[a] = a;
    final float[][] cc = c;
    java.util.Arrays.sort(order, (u, v) -> Float.compare(cc[v][0] + cc[v][1] + cc[v][2], cc[u][0] + cc[u][1] + cc[u][2]));
    for (int o = 0; o < k; o++) {
      int a = order[o];
      Path2D.Float path = new Path2D.Float();
      float sx = 0, sy = 0, sxy = 0; int count = 0;
      for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) if (lab[j * nx + i] == a) {
        float x = -wmm / 2 + i * wmm / nx, y = -hmm / 2 + j * hmm / ny;
        path.append(new Rectangle2D.Float(x, y, wmm / nx + 0.01f, hmm / ny + 0.01f), false);
        // structure tensor of the local brightness, for the stitch direction
        float gx = darkness(x + 1, y) - darkness(x - 1, y), gy = darkness(x, y + 1) - darkness(x, y - 1);
        sx += gx * gx; sy += gy * gy; sxy += gx * gy; count++;
      }
      if (count < 3) continue;
      int rgb = color(c[a][0], c[a][1], c[a][2]);
      FillStyle fs = new FillStyle();
      if (fs.mode != 0 && fs.mode < 3) fs.mode = 0;      // colour regions: contour and cross stitch sew as tatami (as before)
      fs.angle = (sx + sy) > 1e-6f ? 0.5f * atan2(2 * sxy, sx - sy) + HALF_PI : radians(P.f("fill.angle"));
      d.add(new FillObject(ringsOfArea(new Area(path)), d.thread(rgb, "#" + hex(rgb, 6)), fs), o);
    }
  }

  void stringArt(Design d, int ink) {
    int pins = P.i("img.pins"), chords = P.i("img.chords"), g = 160;
    float R = min(wmm, hmm) / 2;
    float[][] dark = new float[g][g];
    for (int j = 0; j < g; j++) for (int i = 0; i < g; i++) dark[i][j] = darkness((i + 0.5f) / g * 2 * R - R, (j + 0.5f) / g * 2 * R - R);
    PVector[] pin = new PVector[pins];
    for (int i = 0; i < pins; i++) pin[i] = new PVector(cos(TWO_PI * i / pins) * R, sin(TWO_PI * i / pins) * R);
    ArrayList<PVector> path = new ArrayList<PVector>();
    int cur = 0;
    path.add(pin[0]);
    int skip = max(2, pins / 20);
    for (int c = 0; c < chords; c++) {
      int best = -1; float bs = -1;
      for (int q = 0; q < pins; q++) {
        int dpin = abs(q - cur); dpin = min(dpin, pins - dpin);
        if (dpin < skip) continue;
        float s = lineScore(dark, pin[cur], pin[q], R, g, false);
        if (s > bs) { bs = s; best = q; }
      }
      if (best < 0 || bs < 0.02f) break;
      lineScore(dark, pin[cur], pin[best], R, g, true);       // lighten what this chord covers
      path.add(pin[best]);
      cur = best;
    }
    RunStyle rs = new RunStyle();
    rs.len = 6;
    d.add(new RunObject(path, ink, rs), 0);
  }
  float lineScore(float[][] dark, PVector a, PVector b, float R, int g, boolean subtract) {
    int n = max(2, round(PVector.dist(a, b) / (2 * R) * g));
    float s = 0;
    for (int k = 0; k <= n; k++) {
      PVector p = PVector.lerp(a, b, k / (float) n);
      int i = constrain(floor((p.x + R) / (2 * R) * g), 0, g - 1), j = constrain(floor((p.y + R) / (2 * R) * g), 0, g - 1);
      if (subtract) dark[i][j] = max(0, dark[i][j] - P.f("img.fade")); else s += dark[i][j];
    }
    return s / (n + 1);
  }

  // A test picture when none is loaded: a lit sphere and soft rings.
  PImage testImage() {
    PImage t = createImage(240, 240, RGB);
    t.loadPixels();
    for (int j = 0; j < 240; j++) for (int i = 0; i < 240; i++) {
      float x = (i - 120) / 120.0f, y = (j - 120) / 120.0f, r = sqrt(x * x + y * y);
      float v = r < 0.75f ? 0.25f + 0.75f * constrain(1 - dist(x, y, -0.3f, -0.3f) / 1.1f, 0, 1) : 0.55f + 0.35f * sin(r * 28);
      t.pixels[j * 240 + i] = color(255 * v, 230 * v, 200 * v);
    }
    t.updatePixels();
    return t;
  }
}
