// ---- Generators --------------------------------------------------------------
// A generator only describes shapes and intent: "a satin column along this
// curve, this wide", "fill this outline, blending thread A into B". It never
// places a needle. These four are deliberately simple starting points.
//
// To add one: extend Generator, add it to the list in setup(), and add its name
// to the "gen.type" choice in Params.

abstract class Generator {
  abstract String name();
  String[] sweepGroups() { return null; }    // null: every group
  abstract void build(Design d);

  int[] threads(Design d) {
    int[] pal = PALETTES[P.i("gen.palette")];
    return new int[] {d.thread(pal[0], "A"), d.thread(pal[1], "B"), d.thread(pal[2], "C")};
  }
  float fieldRadius(Design d) { return min(P.f("gen.scale"), min(d.hoop.w, d.hoop.h) - 16) / 2; }
  // Size (width) of a design of this height/width, never larger than the hoop allows.
  float sizeFor(Design d, float aspect) { return min(P.f("gen.scale"), min(d.hoop.w - 8, (d.hoop.h - 8) / max(aspect, 0.01f))); }
}

// A test card: stitch it once on your fabric and stabiliser to calibrate
// spacing, pull compensation and padding before committing to a real piece.
class SamplerGen extends Generator {
  String name() { return "Sampler"; }
  void build(Design d) {
    int[] th = threads(d);
    final float w = P.f("gen.width");
    // Nothing overlaps, so everything shares one layer: three colour blocks.
    d.add(new RunObject(rectPath(-60, -62, 60, 62), th[2], new RunStyle()), 0);

    // Five straight columns with 0..4 padding layers: compare the height.
    for (int i = 0; i < 5; i++) {
      SatinStyle s = new SatinStyle();
      s.padLayers = i;
      ArrayList<PVector> c = new ArrayList<PVector>();
      c.add(new PVector(-44 + i * 22, -54)); c.add(new PVector(-44 + i * 22, -26));
      d.add(new SatinObject(c, t -> w, false, th[i % 2], s), 0);
    }
    // A tapered S-curve: stitches turn with the path, short stitches in the bends.
    ArrayList<PVector> wave = new ArrayList<PVector>();
    for (int i = 0; i <= 80; i++) wave.add(new PVector(lerp(-50, 50, i / 80.0f), -6 + sin(i / 80.0f * TWO_PI) * 9));
    d.add(new SatinObject(wave, t -> 1.2f + w * 1.4f * sin(PI * t), false, th[0], new SatinStyle()), 0);

    // Two-thread gradient.
    FillStyle bs = new FillStyle(0);
    bs.angle = blendAngle(0, true);      // the gradient runs left to right
    final float bw = P.f("blend.width") * 52;
    d.add(new FillObject(oneRing(rectPath(-54, 14, -2, 54)), th[0], bs).blend(th[1], (x, y) -> 0.5f + (x + 28) / bw), bs.blendMode == 3 ? -1 : 0);   // the dither sews B, A, B: its own layer keeps that order from spreading

    // A plain fill, using the FILL panel as it is (try both fill types).
    d.add(new FillObject(oneRing(circlePath(30, 34, 19, 96)), th[1], new FillStyle()), 0);
  }
}

// Satin ribbons following a noise flow field, wide in the middle, tapered ends.
// A ribbon stops before it would run into one that is already placed, so the
// columns never stack on top of each other.
class RibbonsGen extends Generator {
  String name() { return "Ribbons"; }
  void build(Design d) {
    int[] th = threads(d);
    float R = fieldRadius(d), wild = P.f("gen.wild"), f = 0.006f + wild * 0.014f, turn = random(TWO_PI);
    final float w = P.f("gen.width");
    ArrayList<PVector> taken = new ArrayList<PVector>();
    int made = 0, count = P.i("gen.count");
    for (int tries = 0; tries < count * 40 && made < count; tries++) {
      float a0 = random(TWO_PI), r0 = sqrt(random(1)) * R * 0.9f;
      PVector p = new PVector(cos(a0) * r0, sin(a0) * r0);
      ArrayList<PVector> path = new ArrayList<PVector>();
      for (int k = 0; k < R && p.mag() < R && !near(taken, p, w * 1.25f); k++) {
        path.add(p.copy());
        float a = turn + noise(p.x * f + 100, p.y * f + 100) * TWO_PI * 1.5f;
        p.add(cos(a) * 1.5f, sin(a) * 1.5f);
      }
      if (path.size() < 14) continue;
      taken.addAll(path);
      final float ph = random(100), var = wild;
      Profile width = t -> w * (0.2f + 0.8f * pow(max(0, sin(PI * t)), 0.7f)) * (1 - var * 0.4f + var * 0.8f * noise(ph + t * 4));
      // One layer per thread: three colour blocks, however many ribbons.
      d.add(new SatinObject(chaikin(path, 2, false), width, false, th[made % 3], new SatinStyle()), made % 3);
      made++;
    }
  }
  boolean near(ArrayList<PVector> pts, PVector p, float r) {
    for (PVector q : pts) if (PVector.dist(p, q) < r) return true;
    return false;
  }
}

// An organic blob filled with a two-thread gradient, bound by a raised satin edge.
class BlendFieldGen extends Generator {
  String name() { return "Blend field"; }
  void build(Design d) {
    int[] th = threads(d);
    final float R = fieldRadius(d) - P.f("gen.width") / 2;
    float wild = P.f("gen.wild");
    ArrayList<PVector> blob = new ArrayList<PVector>();
    int n = 240;
    for (int i = 0; i <= n; i++) {
      float a = TWO_PI * (i % n) / n;
      float r = R * (1 - wild * 0.45f * noise(cos(a) * 1.2f + 5, sin(a) * 1.2f + 5));
      blob.add(new PVector(cos(a) * r, sin(a) * r));
    }
    final float ang = random(TWO_PI), bw = P.f("blend.width"), ca = cos(ang), sa = sin(ang);
    int shape = P.i("blend.field");
    ScalarField field;
    if (shape == 0) field = (x, y) -> 0.5f + (x * ca + y * sa) / (2 * R * bw);
    else if (shape == 1) field = (x, y) -> 0.5f + (dist(0, 0, x, y) - R * 0.5f) / (R * bw);
    else field = (x, y) -> 0.5f + (noise(x * 0.03f + 50, y * 0.03f + 50) - 0.5f) / (0.6f * bw);
    FillStyle fs = new FillStyle();
    if (fs.mode < 3) fs.mode = 0;      // contour / cross stitch blend as tatami; hatches shade
    // Linear gradient: rows along it, or across it in the line-mix mode.
    fs.angle = blendAngle(ang, shape == 0);
    d.add(new FillObject(oneRing(blob), th[0], fs).blend(th[1], field), 0);

    final float w = P.f("gen.width");
    d.add(new SatinObject(blob, t -> w, true, th[2], new SatinStyle()), 1);
  }
}

// Concentric raised rings whose width swells and thins around the circle.
class RingsGen extends Generator {
  String name() { return "Rings"; }
  void build(Design d) {
    int[] th = threads(d);
    int count = P.i("gen.count");
    float R = fieldRadius(d), pitch = R / (count + 0.5f), wild = P.f("gen.wild");
    final float w = min(P.f("gen.width"), pitch * 0.85f);
    if (pitch * 0.45f > 2) {
      FillStyle fs = new FillStyle(1);
      d.add(new FillObject(oneRing(circlePath(0, 0, pitch * 0.45f, 64)), th[2], fs), 0);
    }
    for (int i = 0; i < count; i++) {
      final int lobes = (int) random(1, 6);
      final float ph = random(TWO_PI), depth = wild * 0.7f;
      Profile width = t -> w * (1 - depth * (0.5f + 0.5f * sin(lobes * TWO_PI * t + ph)));
      d.add(new SatinObject(circlePath(0, 0, pitch * (i + 1), 180), width, true, th[i % 2], new SatinStyle()), 1 + i % 2);
    }
  }
}
