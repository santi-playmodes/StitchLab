// ---- Satin column ------------------------------------------------------------
// A satin column is defined by two matched rails. Stitches zigzag between them,
// so they always lie across the column, perpendicular to its path.
//
// Build one from a centre line plus a width profile (rails are derived from the
// path normals), or pass two rails directly.
//
// Sewing order: centre-walk underlay, edge-walk underlay, zigzag underlay,
// lengthwise cords, padding layers from narrow to wide, then the top layer.
// The stack of narrow layers under the top one is what raises the column.

class SatinObject extends EmbObject {
  float weight() { return st.weight; }
  ArrayList<PVector> L = new ArrayList<PVector>(), R = new ArrayList<PVector>();
  SatinStyle st;

  SatinObject(ArrayList<PVector> centre, Profile width, boolean closed, int thread, SatinStyle st) {
    this.thread = thread; this.st = st;
    ArrayList<PVector> c = resample(centre, 0.25f);
    int n = c.size();
    for (int i = 0; i < n; i++) {
      PVector a = c.get(closed ? (i - 1 + n - 1) % (n - 1) : max(i - 1, 0));
      PVector b = c.get(closed ? (i + 1) % (n - 1) : min(i + 1, n - 1));
      PVector t = PVector.sub(b, a);
      if (t.magSq() < 1e-9f) t.set(1, 0);
      t.normalize();
      float wv = width.at(n < 2 ? 0 : i / (float) (n - 1));
      float hw = (Float.isNaN(wv) ? 0.3f : max(0.3f, wv)) * 0.5f;
      PVector p = c.get(i);
      L.add(new PVector(p.x - t.y * hw, p.y + t.x * hw));
      R.add(new PVector(p.x + t.y * hw, p.y - t.x * hw));
    }
  }

  SatinObject(ArrayList<PVector> railA, ArrayList<PVector> railB, int thread, SatinStyle st) {
    this.thread = thread; this.st = st;
    // Match the rails by proportional arc length.
    int n = max(2, ceil(max(polyLen(railA), polyLen(railB)) / 0.25f) + 1);
    L = resampleCount(railA, n);
    R = resampleCount(railB, n);
  }

  // Rails already matched point for point (stitch i runs from l[i] to r[i]).
  SatinObject(ArrayList<PVector> l, ArrayList<PVector> r, int thread, SatinStyle st, boolean matched) {
    this.thread = thread; this.st = st;
    L = l; R = r;
  }

  ArrayList<PVector> resampleCount(ArrayList<PVector> p, int n) {
    ArrayList<PVector> r = resample(p, polyLen(p) / (n - 1));
    while (r.size() > n) r.remove(r.size() - 2);
    while (r.size() < n) r.add(r.get(r.size() - 1).copy());
    return r;
  }

  float meanWidth() {
    float s = 0;
    for (int i = 0; i < L.size(); i++) s += PVector.dist(L.get(i), R.get(i));
    return s / max(1, L.size());
  }

  // One rail, moved towards the centre line: half width becomes hw*scale + extra.
  // side = +1 for L, -1 for R; `lateral` (-1..1) instead returns a line across the width.
  float narrow = Float.NaN;
  float narrowCap() { if (Float.isNaN(narrow)) { float m = meanWidth(); narrow = m < 1 ? m * 0.25f : -1; } return narrow; }
  ArrayList<PVector> rail(int side, float scale, float extra) {
    ArrayList<PVector> out = new ArrayList<PVector>();
    for (int i = 0; i < L.size(); i++) {
      PVector l = L.get(i), r = R.get(i), mid = PVector.lerp(l, r, 0.5f);
      PVector d = PVector.sub(l, r);
      float hw = d.mag() * 0.5f;
      if (hw < 1e-5f) { out.add(mid); continue; }
      d.normalize();
      // pull compensation on fine columns (under 1 mm wide on average) is held
      // to a quarter of the width per side, so fine satin lines stay fine
      float e = extra > 0 && narrowCap() >= 0 ? min(extra, narrowCap()) : extra;
      float h = max(0.1f, hw * scale + e) * side;
      out.add(new PVector(mid.x + d.x * h, mid.y + d.y * h));
    }
    return out;
  }
  ArrayList<PVector> across(float lateral) {
    ArrayList<PVector> out = new ArrayList<PVector>();
    for (int i = 0; i < L.size(); i++) out.add(PVector.lerp(R.get(i), L.get(i), 0.5f + 0.5f * lateral));
    return out;
  }

  // Zigzag between two rails. Spacing is measured on the outer (longer) rail,
  // so stitches fan out on curves instead of bunching on the outside.
  ArrayList<PVector> zigzag(ArrayList<PVector> A, ArrayList<PVector> B, float spacing, boolean backwards, boolean shortSt) {
    return zigzag(A, B, spacing, backwards, shortSt, null, false);
  }
  // With rng: random satin. Each stitch may land a little early or late along
  // the column, reach a little wider or narrower, and split in a random place.
  ArrayList<PVector> zigzag(ArrayList<PVector> A, ArrayList<PVector> B, float spacing, boolean backwards, boolean shortSt, Random rng, boolean top) {
    int n = A.size();
    float[] cum = new float[n];
    PVector keptA = null, keptB = null;
    for (int i = 1; i < n; i++) {
      float da = PVector.dist(A.get(i - 1), A.get(i)), db = PVector.dist(B.get(i - 1), B.get(i));
      cum[i] = cum[i - 1] + max(max(da, db), 1e-4f);
    }
    float total = cum[n - 1];
    int m = max(2, round(total / (spacing * 0.5f)));
    ArrayList<PVector> out = new ArrayList<PVector>();
    int seg = 1;
    for (int k = 0; k <= m; k++) {
      float s = total * k / m;
      if (rng != null && k > 0 && k < m) s += (rng.nextFloat() - 0.5f) * st.randSpacing * total / m;
      while (seg < n - 1 && cum[seg] < s) seg++;
      float t = constrain((s - cum[seg - 1]) / max(1e-6f, cum[seg] - cum[seg - 1]), 0, 1);
      PVector a = PVector.lerp(A.get(seg - 1), A.get(seg), t), b = PVector.lerp(B.get(seg - 1), B.get(seg), t);
      boolean onA = k % 2 == 0;
      PVector p = onA ? a : b, q = onA ? b : a;
      if (rng != null && st.randWidth > 0) {
        // Random width: on both sides, one side only, or both mirrored (the same
        // amount on each side of a stitch pair, so the column swells and narrows)
        float r = rng.nextFloat() * 2 - 1;
        if (st.randSide == 3) r = (float) (new Random(st.seed * 31L + k / 2).nextFloat() * 2 - 1);
        boolean thisSide = st.randSide == 0 || st.randSide == 3 || (st.randSide == 1 && onA) || (st.randSide == 2 && !onA);
        PVector mid = PVector.lerp(a, b, 0.5f);
        if (thisSide) p = PVector.lerp(mid, p, 1 + r * st.randWidth);
      }
      // Short stitches (the rule Ink/Stitch uses): on the inside of a tight curve
      // the needle points crowd together. A point that lands too close to the
      // last full-length point on its own rail is pulled in towards the other
      // rail; otherwise it becomes the new reference point.
      PVector ref = onA ? keptA : keptB;
      float wd = PVector.dist(p, q);
      if (shortSt && ref != null && wd > 1e-3f && PVector.dist(p, ref) < st.shortDist)
        p = PVector.lerp(p, q, min(st.shortInset * wd, st.maxLen / 3) / wd);
      else if (onA) keptA = p; else keptB = p;
      out.add(p);
    }
    if (top && st.style >= 2) out = carve(out, total / m);
    if (backwards) Collections.reverse(out);
    return splitLong(out, st.maxLen, rng);
  }

  // Carved satin: every stitch gets one extra needle point, placed by a pattern
  // along the column, so the splits line up into grooves: diagonal lines,
  // chevrons or waves embossed into the satin.
  ArrayList<PVector> carve(ArrayList<PVector> pts, float step) {
    ArrayList<PVector> out = new ArrayList<PVector>();
    out.add(pts.get(0));
    for (int i = 1; i < pts.size(); i++) {
      float u = i * step / st.carve, f;
      if (st.style == 2) f = 0.12f + 0.76f * frac(u);
      else if (st.style == 3) f = 0.12f + 0.76f * abs(2 * frac(u) - 1);
      else f = 0.5f + 0.36f * sin(TWO_PI * u);
      if ((i - 1) % 2 == 1) f = 1 - f;            // measure from the same edge both ways
      out.add(PVector.lerp(pts.get(i - 1), pts.get(i), f));
      out.add(pts.get(i));
    }
    return out;
  }

  // E-stitch (blanket stitch): a running line along one edge with a spike
  // across the column every "Pattern spacing".
  ArrayList<PVector> blanket(ArrayList<PVector> A, ArrayList<PVector> B, boolean backwards) {
    ArrayList<PVector> out = new ArrayList<PVector>();
    float acc = 0, next = 0;
    for (int i = 0; i < A.size(); i++) {
      if (i > 0) acc += PVector.dist(A.get(i - 1), A.get(i));
      if (acc >= next) { out.add(A.get(i)); out.add(B.get(i)); out.add(A.get(i)); next += st.carve; }
      else if (i == A.size() - 1 || i % 8 == 0) out.add(A.get(i));
    }
    if (backwards) Collections.reverse(out);
    return splitLong(out, st.maxLen, null);
  }

  boolean closedColumn() { return L.size() > 2 && PVector.dist(L.get(0), L.get(L.size() - 1)) < 0.05f; }

  // Puff caps: a short satin across each open end, stitched along the column,
  // so the foam is cut off and held down at the ends.
  StitchBlock cap(boolean atEnd) {
    int n = L.size(), i0 = atEnd ? n - 1 : 0, i1 = atEnd ? max(0, n - 6) : min(n - 1, 5);
    PVector m0 = PVector.lerp(L.get(i0), R.get(i0), 0.5f), m1 = PVector.lerp(L.get(i1), R.get(i1), 0.5f);
    PVector out = PVector.sub(m0, m1);
    if (out.magSq() < 1e-6f) return null;
    out.setMag(1.0f);
    ArrayList<PVector> a = new ArrayList<PVector>(), b = new ArrayList<PVector>();
    int k = max(2, ceil(PVector.dist(L.get(i0), R.get(i0)) / 0.25f));
    for (int j = 0; j <= k; j++) {
      PVector p = PVector.lerp(L.get(i0), R.get(i0), j / (float) k);
      a.add(PVector.sub(p, PVector.mult(out, 0.8f)));
      b.add(PVector.add(p, out));
    }
    return new StitchBlock(thread, K_TOP, zigzag(a, b, st.spacing, false, false));
  }

  // Wide columns: add needle points inside long stitches, staggered row to row
  // so the splits do not line up into a visible groove.
  ArrayList<PVector> splitLong(ArrayList<PVector> pts, float maxLen, Random rng) {
    float[] shift = {0, 0.4f, -0.4f, 0.2f, -0.2f};
    ArrayList<PVector> out = new ArrayList<PVector>();
    out.add(pts.get(0));
    for (int i = 1; i < pts.size(); i++) {
      PVector a = pts.get(i - 1), b = pts.get(i);
      float d = PVector.dist(a, b);
      if (d > maxLen) {
        int n = ceil(d / (maxLen * 0.8f));
        for (int j = 1; j < n; j++) {
          float sh = rng != null && st.randSplit > 0 ? (rng.nextFloat() - 0.5f) * 0.8f * st.randSplit : shift[i % 5] * 0.5f;
          out.add(PVector.lerp(a, b, (j + sh) / n));
        }
      }
      out.add(b);
    }
    return out;
  }

  ArrayList<StitchBlock> stitch() {
    ArrayList<StitchBlock> out = new ArrayList<StitchBlock>();
    float w = meanWidth();
    boolean atStart = true;   // every part begins where the previous one ended

    if (st.underCenter) {
      ArrayList<PVector> c = runStitch(across(0), st.underLen), pts = new ArrayList<PVector>(c);
      for (int i = c.size() - 2; i >= 0; i--) pts.add(c.get(i));
      out.add(new StitchBlock(thread, K_UNDERLAY, pts));
    }
    if (st.underEdge && w > 1.5f) {
      ArrayList<PVector> pts = runStitch(rail(1, 1, -st.underInset), st.underLen);
      pts.addAll(runStitch(reversed(rail(-1, 1, -st.underInset)), st.underLen));
      out.add(new StitchBlock(thread, K_UNDERLAY, pts));
    }
    if (st.underZigzag && w > 2.5f) {
      ArrayList<PVector> a = rail(1, 1, -st.underInset), b = rail(-1, 1, -st.underInset);
      ArrayList<PVector> pts = zigzag(a, b, st.underZigzagSpacing, false, false);
      pts.addAll(zigzag(b, a, st.underZigzagSpacing, true, false));
      out.add(new StitchBlock(thread, K_UNDERLAY, pts));
    }
    // Cords: running stitches along the column, a firm core for the padding.
    for (int i = 0; i < st.padCords && w > 2; i++) {
      float lateral = st.padCords == 1 ? 0 : map(i, 0, st.padCords - 1, -0.5f, 0.5f) * st.padMax;
      ArrayList<PVector> c = across(lateral);
      out.add(new StitchBlock(thread, K_PAD, runStitch(atStart ? c : reversed(c), st.underLen)));
      atStart = !atStart;
    }
    // Padding: open satin layers, each wider than the one below.
    for (int i = 0; i < st.padLayers && w > 1.5f; i++) {
      float scale = st.padLayers == 1 ? st.padMax : lerp(st.padMin, st.padMax, i / (float) (st.padLayers - 1));
      out.add(new StitchBlock(thread, K_PAD, zigzag(rail(1, scale, 0), rail(-1, scale, 0), st.padSpacing, !atStart, false)));
      atStart = !atStart;
    }
    if (st.style == 1) out.add(new StitchBlock(thread, K_TOP, blanket(rail(1, 1, st.pull), rail(-1, 1, st.pull), !atStart)));
    else out.add(new StitchBlock(thread, K_TOP,
      zigzag(rail(1, 1, st.pull), rail(-1, 1, st.pull), st.spacing, !atStart, st.shortStitches,
        st.randWidth + st.randSpacing + st.randSplit > 0 ? new Random(st.seed * 7919L + L.size()) : null, true)));
    if (st.puff && !closedColumn()) for (boolean e : new boolean[] {false, true}) { StitchBlock c = cap(e); if (c != null) out.add(c); }
    // The short hops between parts cross the column and end up under the top layer.
    for (int i = 1; i < out.size(); i++) out.get(i).join = true;
    return out;
  }
}
