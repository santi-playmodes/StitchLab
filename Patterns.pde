// ---- Pattern fills: pebbles, sashiko, scales, Truchet (FILL > Fill type 21-24) ---------
// Four line patterns from quilting, Japanese embroidery and generative art. Each one
// gives lines inside the shape; they are sewn like a hatch (HATCH > stitch length and
// passes: triple passes give the bold, hand-sewn look; hatch connect and edge travel
// join them). "Pattern size" sets the scale of all four.
//
//   21 Pebbles      circles of three sizes packed into the shape (as in free-motion
//                   quilting), each sewn once round and on to the side facing the next,
//                   then a short step across to it: chains of pebbles in one thread
//   22 Sashiko      hitomezashi: on a square grid, every row and every column is a
//                   dashed line starting on cell 0 or 1 at random; the dashes meet into
//                   closed "stair" outlines, traced as continuous lines
//   23 Scales       clamshell / seigaiha: rows of half circles, each row shifted by a
//                   radius, with rings nested inside each scale (Rings in each scale)
//   24 Truchet      a grid of tiles, each with two quarter circles joining the middles
//                   of neighbouring sides, turned at random: they join into closed curves
//
// The grids follow the stitch angle and are seeded per shape, so a pattern is the same
// every time the design is built.

ArrayList<HLine> patternLines(HatchObject h) {
  switch (h.st.mode) {
    case 21: return pebbles(h);
    case 22: return sashiko(h);
    case 23: return scales(h);
    default: return truchet(h);
  }
}

// grid coordinates (u along the stitch angle, v across) <-> design mm
PVector patPoint(float u, float v, float c, float s) { return new PVector(u * c - v * s, u * s + v * c); }

// pieces of the polylines inside the shape (clipToShape keeps the parts inside)
ArrayList<HLine> patClip(HatchObject h, ArrayList<ArrayList<PVector>> polys) {
  ArrayList<HLine> out = new ArrayList<HLine>();
  int k = 0;
  for (ArrayList<PVector> p : polys) {
    for (ArrayList<PVector> piece : h.clipToShape(p)) if (polyLen(piece) >= 0.8f) out.add(new HLine(piece, k));
    k++;
  }
  return out;
}

// Join segments that share end points into the longest continuous paths (a path
// keeps going through a shared point while it can).
ArrayList<ArrayList<PVector>> traceSegments(ArrayList<ArrayList<PVector>> segs) {
  java.util.HashMap<Long, ArrayList<Integer>> at = new java.util.HashMap<Long, ArrayList<Integer>>();
  for (int i = 0; i < segs.size(); i++) for (int e = 0; e < 2; e++) {
    PVector p = e == 0 ? segs.get(i).get(0) : segs.get(i).get(segs.get(i).size() - 1);
    long key = (long) round(p.x * 50) * 1000003L + round(p.y * 50);
    if (!at.containsKey(key)) at.put(key, new ArrayList<Integer>());
    at.get(key).add(i);
  }
  boolean[] used = new boolean[segs.size()];
  ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
  for (int i = 0; i < segs.size(); i++) {
    if (used[i]) continue;
    used[i] = true;
    ArrayList<PVector> path = new ArrayList<PVector>(segs.get(i));
    for (int dir = 0; dir < 2; dir++) {
      boolean grown = true;
      while (grown) {
        grown = false;
        PVector end = path.get(path.size() - 1);
        ArrayList<Integer> cand = at.get((long) round(end.x * 50) * 1000003L + round(end.y * 50));
        if (cand != null) for (int j : cand) if (!used[j]) {
          ArrayList<PVector> sg = segs.get(j);
          boolean fromStart = PVector.dist(sg.get(0), end) < 0.05f;
          for (int k = 1; k < sg.size(); k++) path.add(fromStart ? sg.get(k) : sg.get(sg.size() - 1 - k));
          used[j] = true; grown = true; break;
        }
      }
      java.util.Collections.reverse(path);       // then grow the other end
    }
    out.add(path);
  }
  return out;
}

// ---- 21 Pebbles ------------------------------------------------------------------------
ArrayList<HLine> pebbles(HatchObject h) {
  float big = max(1.2f, h.st.patSize * 0.5f), gap = 0.35f;
  float[] radii = {big, big * 0.65f, big * 0.42f};
  ArrayList<float[]> circ = new ArrayList<float[]>();       // x, y, r
  float[] b = h.rotatedBounds(0);
  float area = areaOf(h.clip);
  for (float r : radii) {
    int attempts = round(area / (r * r) * 6) + 50;
    for (int t = 0; t < attempts && circ.size() < 6000; t++) {
      float x = lerp(b[0], b[2], h.rng.nextFloat()), y = lerp(b[1], b[3], h.rng.nextFloat());
      boolean ok = insideRings(h.clip, x, y);
      for (int k = 0; k < 10 && ok; k++) { float a = TWO_PI * k / 10; ok = insideRings(h.clip, x + r * cos(a), y + r * sin(a)); }
      for (int i = 0; i < circ.size() && ok; i++) { float[] o = circ.get(i); if (dist(x, y, o[0], o[1]) < r + o[2] + gap) ok = false; }
      if (ok) circ.add(new float[] {x, y, r});
    }
  }
  ArrayList<HLine> out = new ArrayList<HLine>();
  if (circ.isEmpty()) return out;
  // chains: nearest pebble next; once round each, then on to the side facing the next
  boolean[] done = new boolean[circ.size()];
  int cur = 0; done[0] = true;
  ArrayList<PVector> path = new ArrayList<PVector>();
  PVector from = null;
  int idx = 0;
  for (int n = 0; n < circ.size(); n++) {
    float[] c0 = circ.get(cur);
    int next = -1; float bd = Float.MAX_VALUE;
    for (int i = 0; i < circ.size(); i++) if (!done[i]) { float d = dist(c0[0], c0[1], circ.get(i)[0], circ.get(i)[1]) - circ.get(i)[2]; if (d < bd) { bd = d; next = i; } }
    float aStart = from == null ? 0 : atan2(from.y - c0[1], from.x - c0[0]);
    float aEnd = next < 0 ? aStart + TWO_PI : atan2(circ.get(next)[1] - c0[1], circ.get(next)[0] - c0[0]);
    while (aEnd <= aStart + TWO_PI * 0.999f) aEnd += TWO_PI;        // once round, then on to the exit side
    int steps = max(12, ceil((aEnd - aStart) * c0[2] / 0.6f));
    for (int k = 0; k <= steps; k++) { float a = lerp(aStart, aEnd, k / (float) steps); path.add(new PVector(c0[0] + c0[2] * cos(a), c0[1] + c0[2] * sin(a))); }
    if (next < 0) break;
    float[] c1 = circ.get(next);
    float dc = dist(c0[0], c0[1], c1[0], c1[1]) - c0[2] - c1[2];
    if (dc > big * 1.2f) { out.add(new HLine(path, idx++)); path = new ArrayList<PVector>(); }   // too far: a new chain
    PVector last = path.isEmpty() ? new PVector(c0[0] + c0[2] * cos(aEnd), c0[1] + c0[2] * sin(aEnd)) : path.get(path.size() - 1);
    from = last;
    done[next] = true; cur = next;
  }
  if (path.size() > 1) out.add(new HLine(path, idx));
  return out;
}

// ---- 22 Sashiko (hitomezashi) ----------------------------------------------------------
ArrayList<HLine> sashiko(HatchObject h) {
  float p = max(2, h.st.patSize), c = cos(h.st.angle), s = sin(h.st.angle);
  float[] b = h.rotatedBounds(h.st.angle);
  int i0 = floor(b[0] / p) - 1, i1 = ceil(b[2] / p) + 1, j0 = floor(b[1] / p) - 1, j1 = ceil(b[3] / p) + 1;
  ArrayList<ArrayList<PVector>> segs = new ArrayList<ArrayList<PVector>>();
  for (int j = j0; j <= j1; j++) {           // rows: dashes along u
    int bit = h.rng.nextInt(2);
    for (int i = i0; i < i1; i++) if (Math.floorMod(i + bit, 2) == 0) {
      PVector a = patPoint(i * p, j * p, c, s), e = patPoint((i + 1) * p, j * p, c, s);
      PVector m = PVector.lerp(a, e, 0.5f);
      if (insideRings(h.clip, m.x, m.y)) { ArrayList<PVector> sg = new ArrayList<PVector>(); sg.add(a); sg.add(e); segs.add(sg); }
    }
  }
  for (int i = i0; i <= i1; i++) {           // columns: dashes along v
    int bit = h.rng.nextInt(2);
    for (int j = j0; j < j1; j++) if (Math.floorMod(j + bit, 2) == 0) {
      PVector a = patPoint(i * p, j * p, c, s), e = patPoint(i * p, (j + 1) * p, c, s);
      PVector m = PVector.lerp(a, e, 0.5f);
      if (insideRings(h.clip, m.x, m.y)) { ArrayList<PVector> sg = new ArrayList<PVector>(); sg.add(a); sg.add(e); segs.add(sg); }
    }
  }
  return patClip(h, traceSegments(segs));
}

// ---- 23 Scales (clamshell, seigaiha) -----------------------------------------------------
ArrayList<HLine> scales(HatchObject h) {
  float R = max(2, h.st.patSize), c = cos(h.st.angle), s = sin(h.st.angle);
  int rings = h.st.patRings;
  float g = R / (rings + 1.5f);
  float[] b = h.rotatedBounds(h.st.angle);
  ArrayList<ArrayList<PVector>> polys = new ArrayList<ArrayList<PVector>>();
  int row = 0;
  for (float v = b[1]; v <= b[3] + R; v += R, row++) {
    float off = row % 2 == 0 ? 0 : R;
    // the outline of the row: one wavy line of half circles
    ArrayList<PVector> wave = new ArrayList<PVector>();
    for (float u0 = floor((b[0] - 2 * R) / (2 * R)) * 2 * R + off; u0 <= b[2] + 2 * R; u0 += 2 * R)
      for (int k = 0; k <= 16; k++) { float a = PI + PI * k / 16; wave.add(patPoint(u0 + R * cos(a), v + R * sin(a), c, s)); }
    if (row % 2 == 1) java.util.Collections.reverse(wave);
    polys.add(wave);
    // rings inside each scale, sewn there and back (outer to inner), each scale on its own
    if (rings > 0) for (float u0 = floor((b[0] - 2 * R) / (2 * R)) * 2 * R + off; u0 <= b[2] + 2 * R; u0 += 2 * R) {
      ArrayList<PVector> fan = new ArrayList<PVector>();
      for (int q = 1; q <= rings; q++) {
        float r = R - q * g;
        boolean back = q % 2 == 0;
        for (int k = 0; k <= 12; k++) { float t = back ? 1 - k / 12.0f : k / 12.0f; float a = PI + PI * t; fan.add(patPoint(u0 + r * cos(a), v + r * sin(a), c, s)); }
      }
      polys.add(fan);
    }
  }
  return patClip(h, polys);
}

// ---- 24 Truchet --------------------------------------------------------------------------
ArrayList<HLine> truchet(HatchObject h) {
  float t = max(2, h.st.patSize), c = cos(h.st.angle), s = sin(h.st.angle);
  float[] b = h.rotatedBounds(h.st.angle);
  int i0 = floor(b[0] / t) - 1, i1 = ceil(b[2] / t) + 1, j0 = floor(b[1] / t) - 1, j1 = ceil(b[3] / t) + 1;
  ArrayList<ArrayList<PVector>> segs = new ArrayList<ArrayList<PVector>>();
  for (int j = j0; j < j1; j++) for (int i = i0; i < i1; i++) {
    boolean turn = h.rng.nextBoolean();
    float x = i * t, y = j * t, r = t / 2;
    // two quarter circles, centred on opposite corners
    float[][] corners = turn ? new float[][] {{x, y, 0}, {x + t, y + t, PI}} : new float[][] {{x + t, y, HALF_PI}, {x, y + t, -HALF_PI}};
    for (float[] cn : corners) {
      ArrayList<PVector> arc = new ArrayList<PVector>();
      for (int k = 0; k <= 8; k++) { float a = cn[2] + HALF_PI * k / 8; arc.add(patPoint(cn[0] + r * cos(a), cn[1] + r * sin(a), c, s)); }
      PVector m = arc.get(4);
      if (insideRings(h.clip, m.x, m.y)) segs.add(arc);
    }
  }
  return patClip(h, traceSegments(segs));
}
