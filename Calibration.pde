// ---- Calibration sample (1 DESIGN > Generator: Calibration sample) --------------------
// A small test to sew on your own cloth with your own thread, with the settings as they
// are now, before a real piece. About 120 x 120 mm, so it fits every hoop.
//
//   top      density ladder: five tatami squares at 80, 90, 100, 110 and 120 % of the
//            density set now, numbered 1 to 5 by small bars under each one
//   middle   satin columns 1, 2, 3, 4 and 6 mm wide, 40 mm long
//   bottom   left: a 40 x 40 mm tatami square (rows across) with two 40 mm running-
//            stitch rulers beside it, to measure how much the cloth pulls in;
//            right: a tatami square with a satin border, to see gaps between them
//
// Then measure it and type the numbers on the DESIGN page: it suggests the settings
// (density, fill and satin pull compensation, tapestry shrink) and applies them.

final int CAL_GEN = 15;
final float[] CAL_DENSITY = {0.8f, 0.9f, 1.0f, 1.1f, 1.2f};
final float[] CAL_SATIN = {1, 2, 3, 4, 6};

class CalibrationGen extends Generator {
  String name() { return "Calibration sample"; }
  String[] sweepGroups() { return new String[] {"DESIGN"}; }
  void build(Design d) {
    int[] th = threads(d);
    // density ladder
    for (int k = 0; k < 5; k++) {
      float cx = -48 + k * 24, cy = -42;
      FillStyle fs = calFill();
      fs.angle = radians(45);
      fs.spacing /= CAL_DENSITY[k];
      d.add(new FillObject(oneRing(rectPath(cx - 9, cy - 9, cx + 9, cy + 9)), th[0], fs), 0);
      for (int b = 0; b <= k; b++) {           // the number: k + 1 small bars under the square
        float bx = cx - k * 1.25f + b * 2.5f;
        ArrayList<PVector> bar = new ArrayList<PVector>();
        bar.add(new PVector(bx, cy + 12)); bar.add(new PVector(bx, cy + 15));
        d.add(new RunObject(bar, th[0], new RunStyle()), 0);
      }
    }
    // satin columns
    for (int k = 0; k < 5; k++) {
      float cx = -48 + k * 24, w = CAL_SATIN[k];
      ArrayList<PVector> l = new ArrayList<PVector>(), r = new ArrayList<PVector>();
      for (float y = -20; y <= 20.001f; y += 1) { l.add(new PVector(cx - w / 2, y)); r.add(new PVector(cx + w / 2, y)); }
      d.add(new SatinObject(l, r, th[1], new SatinStyle(), true), 1);
    }
    // shrink square with rulers
    FillStyle sq = calFill();
    sq.angle = 0;                                  // rows across: the width is along the stitches
    d.add(new FillObject(oneRing(rectPath(-50, 28, -10, 68)), th[0], sq), 2);
    ArrayList<PVector> rulerX = new ArrayList<PVector>(), rulerY = new ArrayList<PVector>();
    rulerX.add(new PVector(-50, 73)); rulerX.add(new PVector(-10, 73));
    rulerY.add(new PVector(-55, 28)); rulerY.add(new PVector(-55, 68));
    d.add(new RunObject(rulerX, th[2], new RunStyle()), 2);
    d.add(new RunObject(rulerY, th[2], new RunStyle()), 2);
    for (float t : new float[] {-50, -10}) { ArrayList<PVector> tick = new ArrayList<PVector>(); tick.add(new PVector(t, 71)); tick.add(new PVector(t, 75)); d.add(new RunObject(tick, th[2], new RunStyle()), 2); }
    for (float t : new float[] {28, 68}) { ArrayList<PVector> tick = new ArrayList<PVector>(); tick.add(new PVector(-57, t)); tick.add(new PVector(-53, t)); d.add(new RunObject(tick, th[2], new RunStyle()), 2); }
    // fill with a satin border
    FillStyle bf = calFill();
    d.add(new FillObject(oneRing(rectPath(14, 32, 46, 64)), th[0], bf), 2);
    float bw = 2.5f;
    float[][] sides = {{14, 32, 46, 32}, {46, 32, 46, 64}, {46, 64, 14, 64}, {14, 64, 14, 32}};
    for (float[] sd : sides) {
      PVector a = new PVector(sd[0], sd[1]), b = new PVector(sd[2], sd[3]);
      PVector n = new PVector(-(b.y - a.y), b.x - a.x); n.normalize(); n.mult(bw / 2);
      PVector dir = PVector.sub(b, a); dir.normalize(); dir.mult(bw / 2);       // the columns reach past the corners
      ArrayList<PVector> l = new ArrayList<PVector>(), r = new ArrayList<PVector>();
      int steps = ceil(PVector.dist(a, b) + bw);
      for (int i = 0; i <= steps; i++) {
        PVector p = PVector.lerp(PVector.sub(a, dir), PVector.add(b, dir), i / (float) steps);
        l.add(PVector.add(p, n)); r.add(PVector.sub(p, n));
      }
      d.add(new SatinObject(l, r, th[1], new SatinStyle(), true), 3);
    }
  }
}

// Tatami with the panel's settings (even when the panel's fill type is something else).
FillStyle calFill() {
  FillStyle fs = new FillStyle(0);
  if (fs.satin) { fs.satin = false; fs.spacing = max(0.15f, P.f("fill.spacing") / densityFactor() * weightFactor() * fabricSpacing()) * simplifySpacing(0.6f); fs.len = P.f("fill.len"); fs.pull = P.f("fill.pull") + fabricPull(); }
  return fs;
}

// ---- What the measurements say -----------------------------------------------------
// Each suggestion is null when its measurement has not been typed (0).
String[] calSuggestions() {
  ArrayList<String> out = new ArrayList<String>();
  float w = P.f("cal.sqw"), h = P.f("cal.sqh"), s3 = P.f("cal.sat3");
  int best = P.i("cal.best");
  if (best > 0) out.add(L("Density: square ") + best + " -> " + L("row spacing ") + nf(calSpacing(), 1, 2) + " mm (" + L("now ") + nf(P.f("fill.spacing"), 1, 2) + ")");
  if (w > 0) out.add(L("Fill pull compensation: ") + nf(calFillPull(), 1, 2) + " mm (" + L("now ") + nf(P.f("fill.pull"), 1, 2) + L("); the square came out ") + nf(w, 1, 1) + L(" mm wide along the stitches"));
  if (s3 > 0) out.add(L("Satin pull compensation: ") + nf(calSatinPull(), 1, 2) + " mm (" + L("now ") + nf(P.f("satin.pull"), 1, 2) + L("); the 3 mm column came out ") + nf(s3, 1, 1) + " mm");
  if (h > 0) out.add(L("Shrinking across the rows: ") + nf(calShrink(), 1, 1) + " %" + L(" (for tapestries: 7 TAPESTRY > Compensate shrinking)"));
  return out.toArray(new String[0]);
}
float calSpacing() { return P.f("fill.spacing") / CAL_DENSITY[constrain(P.i("cal.best"), 1, 5) - 1]; }
float calFillPull() { return constrain(P.f("fill.pull") + (40 - P.f("cal.sqw")) / 2, 0, P.get("fill.pull").hi); }
float calSatinPull() { return constrain(P.f("satin.pull") + (3 - P.f("cal.sat3")) / 2, 0, P.get("satin.pull").hi); }
float calShrink() { return constrain((40 - P.f("cal.sqh")) / 40 * 100, 0, 3); }

// Apply what the measurements say, as one undo step; the measurements are cleared.
void calApply() {
  if (P.i("cal.best") > 0) P.set("fill.spacing", calSpacing());
  if (P.f("cal.sqw") > 0) P.set("fill.pull", calFillPull());
  if (P.f("cal.sat3") > 0) P.set("satin.pull", calSatinPull());
  if (P.f("cal.sqh") > 0) P.set("tap.shrink", calShrink());
  for (String id : new String[] {"cal.best", "cal.sqw", "cal.sqh", "cal.sat3"}) P.set(id, 0);
  needRebuild = true;
  status = L("Settings from the calibration applied. Sew the sample again to check.");
}
