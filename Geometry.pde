// ---- Geometry helpers --------------------------------------------------------
// Paths are ArrayList<PVector> in millimetres. A closed path repeats its first
// point at the end. A shape is a list of rings filled with the even-odd rule,
// so holes are simply extra rings.

float polyLen(ArrayList<PVector> p) {
  float s = 0;
  for (int i = 1; i < p.size(); i++) s += PVector.dist(p.get(i - 1), p.get(i));
  return s;
}

// Even arc-length resampling. No step is longer than `step`; ends are kept.
ArrayList<PVector> resample(ArrayList<PVector> p, float step) {
  ArrayList<PVector> out = new ArrayList<PVector>();
  if (p.size() == 0) return out;
  float total = polyLen(p);
  out.add(p.get(0).copy());
  if (p.size() < 2 || total < 1e-4f) return out;
  int n = max(1, ceil(total / step - 1e-3f));
  float d = total / n, acc = 0;
  int seg = 1;
  for (int k = 1; k < n; k++) {
    float target = k * d;
    while (seg < p.size() - 1 && acc + PVector.dist(p.get(seg - 1), p.get(seg)) < target) {
      acc += PVector.dist(p.get(seg - 1), p.get(seg));
      seg++;
    }
    float sl = PVector.dist(p.get(seg - 1), p.get(seg));
    float t = sl < 1e-6f ? 0 : (target - acc) / sl;
    out.add(PVector.lerp(p.get(seg - 1), p.get(seg), constrain(t, 0, 1)));
  }
  out.add(p.get(p.size() - 1).copy());
  return out;
}

// Running stitch along a path: even stitches, but sharp corners keep a needle point.
ArrayList<PVector> runStitch(ArrayList<PVector> path, float len) {
  ArrayList<PVector> out = new ArrayList<PVector>();
  if (path.size() < 2) { for (PVector v : path) out.add(v.copy()); return out; }
  out.add(path.get(0).copy());
  int start = 0;
  for (int i = 1; i < path.size(); i++) {
    boolean last = i == path.size() - 1;
    boolean corner = !last && turnAngle(path.get(i - 1), path.get(i), path.get(i + 1)) > radians(40);
    if (last || corner) {
      ArrayList<PVector> r = resample(new ArrayList<PVector>(path.subList(start, i + 1)), len);
      for (int k = 1; k < r.size(); k++) out.add(r.get(k));
      start = i;
    }
  }
  return out;
}

float turnAngle(PVector a, PVector b, PVector c) {
  PVector u = PVector.sub(b, a), v = PVector.sub(c, b);
  if (u.magSq() < 1e-9f || v.magSq() < 1e-9f) return 0;
  return abs(PVector.angleBetween(u, v));
}

// Points from a (excluded) to b (included), no step longer than maxLen.
void appendLine(ArrayList<PVector> out, PVector a, PVector b, float maxLen) {
  int n = max(1, ceil(PVector.dist(a, b) / maxLen - 1e-3f));
  for (int i = 1; i <= n; i++) out.add(PVector.lerp(a, b, i / (float) n));
}

ArrayList<PVector> reversed(ArrayList<PVector> p) {
  ArrayList<PVector> r = new ArrayList<PVector>(p);
  Collections.reverse(r);
  return r;
}

// Corner-cutting smoothing.
ArrayList<PVector> chaikin(ArrayList<PVector> p, int iterations, boolean closed) {
  ArrayList<PVector> cur = p;
  for (int it = 0; it < iterations; it++) {
    ArrayList<PVector> nx = new ArrayList<PVector>();
    int n = cur.size();
    if (!closed) nx.add(cur.get(0).copy());
    for (int i = 0; i < n - 1; i++) {
      nx.add(PVector.lerp(cur.get(i), cur.get(i + 1), 0.25f));
      nx.add(PVector.lerp(cur.get(i), cur.get(i + 1), 0.75f));
    }
    if (!closed) nx.add(cur.get(n - 1).copy());
    else nx.add(nx.get(0).copy());
    cur = nx;
  }
  return cur;
}

ArrayList<PVector> circlePath(float cx, float cy, float r, int n) {
  ArrayList<PVector> p = new ArrayList<PVector>();
  for (int i = 0; i <= n; i++) {
    float a = TWO_PI * (i % n) / n;
    p.add(new PVector(cx + cos(a) * r, cy + sin(a) * r));
  }
  return p;
}

ArrayList<PVector> rectPath(float x0, float y0, float x1, float y1) {
  ArrayList<PVector> p = new ArrayList<PVector>();
  p.add(new PVector(x0, y0)); p.add(new PVector(x1, y0));
  p.add(new PVector(x1, y1)); p.add(new PVector(x0, y1));
  p.add(new PVector(x0, y0));
  return p;
}

ArrayList<ArrayList<PVector>> oneRing(ArrayList<PVector> ring) {
  ArrayList<ArrayList<PVector>> r = new ArrayList<ArrayList<PVector>>();
  r.add(ring);
  return r;
}

// Even-odd point-in-shape test. Shapes with many edges (hundreds of holes) use an
// index of horizontal bands: the same test on the same edges, only skipping the
// edges that cannot cross the point's height, so the answer is identical.
boolean insideRings(ArrayList<ArrayList<PVector>> rings, float x, float y) {
  if (!exactGeometry && geoIndex) {
    RingIndex ix = ringIndex(rings);
    if (ix != null) return ix.inside(x, y);
  }
  boolean in = false;
  for (ArrayList<PVector> r : rings) {
    int n = r.size();
    for (int i = 0, j = n - 1; i < n; j = i++) {
      PVector a = r.get(i), b = r.get(j);
      if ((a.y > y) != (b.y > y) && x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x) in = !in;
    }
  }
  return in;
}

boolean lineInside(ArrayList<ArrayList<PVector>> rings, PVector a, PVector b) {
  int n = max(2, ceil(PVector.dist(a, b) / 0.5f));
  for (int i = 1; i < n; i++) {
    PVector p = PVector.lerp(a, b, i / (float) n);
    if (!insideRings(rings, p.x, p.y)) return false;
  }
  return true;
}

// Grow (d > 0) or shrink (d < 0) a shape. Uses java.awt.geom.Area, so shapes may
// split apart or lose holes correctly when shrunk.
ArrayList<ArrayList<PVector>> offsetRings(ArrayList<ArrayList<PVector>> rings, float d) {
  if (useClipper()) return clipOffset(rings, d);
  Path2D.Float path = new Path2D.Float(Path2D.WIND_EVEN_ODD);
  for (ArrayList<PVector> r0 : rings) {
    // dense outlines (drawn by hand, traced) are thinned first, within 0.05 mm (half the
    // machine's 0.1 mm step, so no stitch can move): the offset is far faster
    ArrayList<PVector> r = r0.size() > 40 && !exactGeometry && geoSimplify ? simplifyRing(r0, 0.05f) : r0;
    if (r.size() < 3) continue;
    path.moveTo(r.get(0).x, r.get(0).y);
    for (int i = 1; i < r.size(); i++) path.lineTo(r.get(i).x, r.get(i).y);
    path.closePath();
  }
  Area a = new Area(path);
  if (abs(d) > 1e-4f) {
    BasicStroke bs = new BasicStroke(abs(d) * 2, BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND);
    // the band's round corners flattened to 0.01 mm first: area operations on curves are
    // many times slower than on straight segments, and the result is flattened anyway
    Path2D.Float band = new Path2D.Float(Path2D.WIND_NON_ZERO);
    band.append(bs.createStrokedShape(path).getPathIterator(null, 0.01f), false);
    Area s = exactGeometry || !geoFlatten ? new Area(bs.createStrokedShape(path)) : new Area(band);
    if (d > 0) a.add(s); else a.subtract(s);
  }
  return ringsOfArea(a);
}

// The outlines of an Area (outer edges and holes) as closed rings, curves flattened to 0.05 mm.
ArrayList<ArrayList<PVector>> ringsOfArea(Area a) {
  ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
  ArrayList<PVector> cur = null;
  float[] c = new float[6];
  for (PathIterator it = a.getPathIterator(null, 0.05f); !it.isDone(); it.next()) {
    int t = it.currentSegment(c);
    if (t == PathIterator.SEG_MOVETO) {
      cur = new ArrayList<PVector>();
      out.add(cur);
      cur.add(new PVector(c[0], c[1]));
    } else if (t == PathIterator.SEG_LINETO && cur != null) {
      if (PVector.dist(cur.get(cur.size() - 1), new PVector(c[0], c[1])) > 0.08f) cur.add(new PVector(c[0], c[1]));
    }
  }
  for (int i = out.size() - 1; i >= 0; i--) if (out.get(i).size() < 3) out.remove(i);
  return out;
}

ArrayList<PVector> closedCopy(ArrayList<PVector> ring) {
  ArrayList<PVector> r = new ArrayList<PVector>(ring);
  if (r.size() > 1 && PVector.dist(r.get(0), r.get(r.size() - 1)) > 1e-3f) r.add(r.get(0).copy());
  return r;
}

// Rotate a closed path so that it starts at the vertex nearest to `near`.
ArrayList<PVector> startNear(ArrayList<PVector> closedPath, PVector near) {
  int n = closedPath.size() - 1, best = 0;
  float bd = Float.MAX_VALUE;
  for (int i = 0; i < n; i++) {
    float d = PVector.dist(closedPath.get(i), near);
    if (d < bd) { bd = d; best = i; }
  }
  ArrayList<PVector> out = new ArrayList<PVector>();
  for (int i = 0; i <= n; i++) out.add(closedPath.get((best + i) % n));
  return out;
}

float frac(float v) { return v - floor(v); }

// ---- TRANSFORM tab -------------------------------------------------------------
// A level's transform (whole design, layer, shape) from its own values, about a
// centre: scale and stretch, mirror, rotate, then move. Levels compose: a shape's
// transform is applied first, then its layer's, then the whole design's.
final String[] XF_IDS = {"xf.scale", "xf.sx", "xf.sy", "xf.rot", "xf.mx", "xf.my", "xf.mirror"};

float xfValue(HashMap<String, Float> m, String id) {
  if (m == null) return P.get(id).v;                    // null: the whole design's values
  Float v = m.get(id);
  return v == null ? P.get(id).def : v;
}

AffineTransform xfFrom(HashMap<String, Float> m, double cx, double cy) {
  float sc = xfValue(m, "xf.scale") / 100, sx = xfValue(m, "xf.sx") / 100, sy = xfValue(m, "xf.sy") / 100;
  float rot = xfValue(m, "xf.rot"), mx = xfValue(m, "xf.mx"), my = xfValue(m, "xf.my");
  int mir = round(xfValue(m, "xf.mirror"));
  AffineTransform t = new AffineTransform();
  if (sc == 1 && sx == 1 && sy == 1 && rot == 0 && mx == 0 && my == 0 && mir == 0) return t;
  t.translate(mx + cx, my + cy);
  t.rotate(radians(rot));
  t.scale(sc * sx * (mir == 1 ? -1 : 1), sc * sy * (mir == 2 ? -1 : 1));
  t.translate(-cx, -cy);
  return t;
}

// Apply a transform to a pattern maker's object, its stitch angle and its gradient.
void transformObject(EmbObject o, final AffineTransform t) {
  if (t.isIdentity()) return;
  float rot = atan2((float) t.getShearY(), (float) t.getScaleX());
  if (o instanceof FillObject) {
    FillObject f = (FillObject) o;
    for (ArrayList<PVector> r : f.rings) mapPoints(r, t);
    f.st.angle += rot;
    if (f.field != null) {
      final ScalarField old = f.field;
      AffineTransform inv;
      try { inv = t.createInverse(); } catch (Exception e) { return; }
      final AffineTransform back = inv;
      f.field = (x, y) -> { double[] q = {x, y}; back.transform(q, 0, q, 0, 1); return old.at((float) q[0], (float) q[1]); };
    }
  } else if (o instanceof SatinObject) { mapPoints(((SatinObject) o).L, t); mapPoints(((SatinObject) o).R, t); }
  else if (o instanceof RunObject) mapPoints(((RunObject) o).path, t);
}
void mapPoints(ArrayList<PVector> pts, AffineTransform t) {
  double[] q = new double[2];
  for (PVector v : pts) { q[0] = v.x; q[1] = v.y; t.transform(q, 0, q, 0, 1); v.x = (float) q[0]; v.y = (float) q[1]; }
}

// Douglas-Peucker on a closed ring: drop points that stay within tol of the outline.
ArrayList<PVector> simplifyRing(ArrayList<PVector> r, float tol) {
  if (r.size() < 8) return r;
  boolean[] keep = new boolean[r.size()];
  keep[0] = true; keep[r.size() / 2] = true;
  dp(r, 0, r.size() / 2, tol, keep);
  dp(r, r.size() / 2, r.size() - 1, tol, keep);
  keep[r.size() - 1] = true;
  ArrayList<PVector> out = new ArrayList<PVector>();
  for (int i = 0; i < r.size(); i++) if (keep[i]) out.add(r.get(i));
  return out.size() >= 3 ? out : r;
}
void dp(ArrayList<PVector> r, int a, int b, float tol, boolean[] keep) {
  if (b <= a + 1) return;
  PVector p = r.get(a), q = r.get(b);
  float best = -1; int bi = -1;
  float dx = q.x - p.x, dy = q.y - p.y, l2 = dx * dx + dy * dy;
  for (int i = a + 1; i < b; i++) {
    PVector v = r.get(i);
    float t = l2 < 1e-12f ? 0 : constrain(((v.x - p.x) * dx + (v.y - p.y) * dy) / l2, 0, 1);
    float d = dist(v.x, v.y, p.x + t * dx, p.y + t * dy);
    if (d > best) { best = d; bi = i; }
  }
  if (best > tol) { keep[bi] = true; dp(r, a, bi, tol, keep); dp(r, bi, b, tol, keep); }
}

class RingIndex {
  ArrayList<ArrayList<PVector>> rings;
  int ringCount;
  float y0, h; int nb;
  float[][] edges;          // per band: ax, ay, bx, by, ...
  RingIndex(ArrayList<ArrayList<PVector>> rings, int edgeCount) {
    this.rings = rings; ringCount = rings.size();
    float lo = Float.MAX_VALUE, hi = -Float.MAX_VALUE;
    for (ArrayList<PVector> r : rings) for (PVector p : r) { lo = min(lo, p.y); hi = max(hi, p.y); }
    y0 = lo; nb = constrain(edgeCount / 16, 1, 4096); h = max((hi - lo) / nb, 1e-4f);
    FloatList[] tmp = new FloatList[nb];
    for (int k = 0; k < nb; k++) tmp[k] = new FloatList();
    for (ArrayList<PVector> r : rings) {
      int n = r.size();
      for (int i = 0, j = n - 1; i < n; j = i++) {
        PVector a = r.get(i), b = r.get(j);
        int k0 = constrain(floor((min(a.y, b.y) - y0) / h), 0, nb - 1), k1 = constrain(floor((max(a.y, b.y) - y0) / h), 0, nb - 1);
        for (int k = k0; k <= k1; k++) { tmp[k].append(a.x); tmp[k].append(a.y); tmp[k].append(b.x); tmp[k].append(b.y); }
      }
    }
    edges = new float[nb][];
    for (int k = 0; k < nb; k++) edges[k] = tmp[k].array();
  }
  RingIndex(ArrayList<ArrayList<PVector>> rings) { this.rings = rings; ringCount = rings.size(); }   // a small shape: no index
  boolean inside(float x, float y) {
    int k = floor((y - y0) / h);
    if (k < 0 || k >= nb) return false;      // above or below every edge: no crossing at all
    float[] e = edges[k];
    boolean in = false;
    for (int i = 0; i < e.length; i += 4) {
      float ax = e[i], ay = e[i + 1], bx = e[i + 2], by = e[i + 3];
      if ((ay > y) != (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax) in = !in;
    }
    return in;
  }
}
RingIndex[] ringIndexCache = new RingIndex[8];
int ringIndexNext = 0;
// Shapes are found again by identity and ring count (a shape's rings are not edited
// while it is being stitched; every build makes new ones). Small shapes get a marker
// with no index, so they are not counted again on every test.
RingIndex ringIndex(ArrayList<ArrayList<PVector>> rings) {
  for (RingIndex ix : ringIndexCache) if (ix != null && ix.rings == rings && ix.ringCount == rings.size()) return ix.edges == null ? null : ix;
  int edgesN = 0;
  for (ArrayList<PVector> r : rings) edgesN += r.size();
  RingIndex ix = edgesN < 400 ? new RingIndex(rings) : new RingIndex(rings, edgesN);
  ringIndexCache[ringIndexNext] = ix;
  ringIndexNext = (ringIndexNext + 1) % ringIndexCache.length;
  return ix.edges == null ? null : ix;
}


// The direction of a shape's length (radians): the main axis of its outline
// (the outline resampled evenly, then the direction of greatest spread).
float shapeAxis(ArrayList<ArrayList<PVector>> rings) {
  float mx = 0, my = 0; int n = 0;
  ArrayList<PVector> pts = new ArrayList<PVector>();
  for (ArrayList<PVector> r : rings) for (PVector p : resample(r, 0.5f)) { pts.add(p); mx += p.x; my += p.y; n++; }
  if (n < 3) return 0;
  mx /= n; my /= n;
  float sxx = 0, syy = 0, sxy = 0;
  for (PVector p : pts) { float dx = p.x - mx, dy = p.y - my; sxx += dx * dx; syy += dy * dy; sxy += dx * dy; }
  return 0.5f * atan2(2 * sxy, sxx - syy);
}

// Shades of a thread for long & short shading, lightest first; the middle one is
// the thread itself. A shade already in the design (same colour) is reused.
int[] toneThreads(Design d, int th, int n, float contrast) {
  EmbThread base = d.threads.get(th);
  int[] out = new int[n];
  for (int i = 0; i < n; i++) {
    float amt = n == 1 ? 0 : contrast * (1 - 2 * i / (float) (n - 1));      // +contrast (lighter) .. -contrast (darker)
    int r = base.rgb >> 16 & 255, g = base.rgb >> 8 & 255, b = base.rgb & 255;
    int to = amt >= 0 ? 255 : 0;
    float a = abs(amt);
    int rgb = 0xff000000 | round(r + (to - r) * a) << 16 | round(g + (to - g) * a) << 8 | round(b + (to - b) * a);
    if (abs(amt) < 1e-4f) { out[i] = th; continue; }
    int found = -1;
    for (int t = 0; t < d.threads.size(); t++) if ((d.threads.get(t).rgb & 0xffffff) == (rgb & 0xffffff)) { found = t; break; }
    out[i] = found >= 0 ? found : d.thread(rgb, base.name + (amt > 0 ? " light " : " dark ") + round(a * 100) + "%");
  }
  return out;
}

// Long & short: which end of a shape gets the lightest shade, as +1 (the end where
// the outline's projection on the angle is largest) or -1. Measured on the
// shape's own outline (before shapes above cut it), at the last 8 % of each end.
// mode: 0 pointed end, 1 wide end, 2 top, 3 bottom.
int lightEndSign(ArrayList<ArrayList<PVector>> orig, float angle, int mode) {
  float c = cos(angle), s = sin(angle), a0 = Float.MAX_VALUE, a1 = -Float.MAX_VALUE;
  ArrayList<PVector> pts = new ArrayList<PVector>();
  for (ArrayList<PVector> r : orig) for (PVector p : resample(r, 0.2f)) { pts.add(p); float a = p.x * c + p.y * s; a0 = min(a0, a); a1 = max(a1, a); }
  float span = max(1e-3f, a1 - a0);
  float lo0 = 1e9f, hi0 = -1e9f, lo1 = 1e9f, hi1 = -1e9f, y0 = 0, y1 = 0; int n0 = 0, n1 = 0;
  for (PVector p : pts) {
    float t = (p.x * c + p.y * s - a0) / span, v = -p.x * s + p.y * c;
    if (t < 0.08f) { lo0 = min(lo0, v); hi0 = max(hi0, v); y0 += p.y; n0++; }
    if (t > 0.92f) { lo1 = min(lo1, v); hi1 = max(hi1, v); y1 += p.y; n1++; }
  }
  float w0 = hi0 - lo0, w1 = hi1 - lo1;
  y0 = n0 > 0 ? y0 / n0 : 0; y1 = n1 > 0 ? y1 / n1 : 0;
  boolean atMax;
  switch (mode) {
    case 0: atMax = w1 < w0; break;
    case 1: atMax = w1 > w0; break;
    case 2: atMax = y1 < y0; break;
    default: atMax = y1 > y0;
  }
  return atMax ? 1 : -1;
}
