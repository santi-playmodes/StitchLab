// ---- Travel routing inside a fill ---------------------------------------------
// When a fill has to move from one stretch of rows to another, it should not
// jump (trim, tie off, tie in) and should not leave a visible stitch on top.
// Following Ink/Stitch's approach, travel goes through a graph laid inside the
// shape and is sewn as a running stitch BEFORE the rows that will cover it.
//
//   Nodes   a lattice of points inside the shape, aligned with the fill rows.
//   Edges   across the rows and on both diagonals, never along the rows: a
//           stitch lying along the row direction would sink between two rows
//           and show, while one crossing the rows is held down by every row.
//   Edge band   nodes next to the outline also connect along the rows, at three
//           times the cost: a fallback route round the edge of the shape.
//   Covered ground   an edge that touches rows already sewn is closed, except
//           in the edge band (where it is the only way round). In strict mode,
//           used for the second thread of a blend, it is closed everywhere.
//
// Dijkstra from the current needle position gives the cheapest hidden route to
// every remaining stretch of rows.

class TravelGraph {
  ArrayList<ArrayList<PVector>> shape;
  HashMap<Integer, ArrayList<float[]>> stitched;
  float c, s, h, x0, y0, rowSpacing;
  int nx, ny;
  boolean[] in, band;
  float[] dist;
  int thread;            // the thread doing the travelling
  boolean crossOwn;      // 2D dither: may slip along (cheap) or across (dear) rows of its own thread
  int hopMode;           // hops on and off the lattice: 0 free, 1 avoid all sewn rows, 2 avoid other threads' rows
  int[] prev;
  final int[][] DIRS = {{0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}, {1, 0}, {-1, 0}};

  TravelGraph(ArrayList<ArrayList<PVector>> shape, float ang, float rowSpacing, HashMap<Integer, ArrayList<float[]>> stitched) {
    this.shape = shape; this.stitched = stitched; this.rowSpacing = rowSpacing;
    c = cos(ang); s = sin(ang);
    float minX = Float.MAX_VALUE, minY = Float.MAX_VALUE, maxX = -Float.MAX_VALUE, maxY = -Float.MAX_VALUE;
    for (ArrayList<PVector> r : shape) for (PVector p : r) {
      float x = p.x * c + p.y * s, y = -p.x * s + p.y * c;
      minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y);
    }
    h = min(maxX - minX, maxY - minY) < 15 ? 0.75f : 1.5f;      // finer lattice for small shapes
    nx = max(1, floor((maxX - minX) / h)); ny = max(1, floor((maxY - minY) / h));
    x0 = (minX + maxX) / 2 - (nx - 1) * h / 2; y0 = (minY + maxY) / 2 - (ny - 1) * h / 2;
    in = new boolean[nx * ny]; band = new boolean[nx * ny];
    for (int id = 0; id < nx * ny; id++) { PVector w = world(id); in[id] = insideRings(shape, w.x, w.y); }
    for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) {
      if (!in[i + j * nx]) continue;
      for (int[] d : DIRS) if (!inside(i + d[0], j + d[1])) band[i + j * nx] = true;
    }
    dist = new float[nx * ny]; prev = new int[nx * ny];
  }

  boolean inside(int i, int j) { return i >= 0 && j >= 0 && i < nx && j < ny && in[i + j * nx]; }
  PVector world(int id) {
    float x = x0 + (id % nx) * h, y = y0 + (id / nx) * h;
    return new PVector(x * c - y * s, x * s + y * c);
  }

  // Which thread has already sewn a row over this point? -1 if none. (world coordinates)
  int coveredBy(PVector p) {
    float x = p.x * c + p.y * s, y = -p.x * s + p.y * c;
    ArrayList<float[]> spans = stitched.get(floor(y / rowSpacing));
    if (spans != null) for (float[] sp : spans) if (x >= sp[0] && x <= sp[1]) return (int) sp[2];
    return -1;
  }
  boolean covered(PVector p) { return coveredBy(p) >= 0; }

  // Is the part of the line a..b between fractions t0 and t1 inside the shape
  // (and, in strict mode, clear of sewn rows)? The ends of a row sit on or just
  // outside the outline, so the test leaves them out.
  boolean clearLine(PVector a, PVector b, float t0, float t1, int mode) {
    int n = max(2, ceil(PVector.dist(a, b) / 0.4f));
    for (int i = 0; i <= n; i++) {
      PVector p = PVector.lerp(a, b, lerp(t0, t1, i / (float) n));
      if (!insideRings(shape, p.x, p.y)) return false;
      int by = mode == 0 ? -1 : coveredBy(p);
      if (by >= 0 && (mode == 1 || by != thread)) return false;
    }
    return true;
  }

  // Lattice nodes that a point (usually a row end) can reach directly.
  IntList attach(PVector p) {
    IntList out = new IntList();
    float x = p.x * c + p.y * s, y = -p.x * s + p.y * c;
    int ci = round((x - x0) / h), cj = round((y - y0) / h);
    for (int j = cj - 2; j <= cj + 2; j++) for (int i = ci - 2; i <= ci + 2; i++) {
      if (!inside(i, j)) continue;
      PVector w = world(i + j * nx);
      if (PVector.dist(p, w) <= 2.6f * h && clearLine(p, w, 0.35f, 1, hopMode)) out.append(i + j * nx);
    }
    return out;
  }

  // Cost of one lattice edge, or -1 if it may not be used.
  float edgeCost(int a, int b, int di, int dj, boolean strict) {
    boolean edgeBand = band[a] && band[b];
    if (di != 0 && dj != 0 && !inside(a % nx + di, a / nx) && !inside(a % nx, a / nx + dj)) return -1;   // diagonal through a corner
    PVector pa = world(a), pb = world(b);
    boolean cov = false, other = false, allOwn = true;
    for (int k = 0; k <= 4; k++) {
      int by = coveredBy(PVector.lerp(pa, pb, k / 4.0f));
      if (by >= 0) cov = true;
      if (by >= 0 && by != thread) other = true;
      if (by != thread) allOwn = false;
    }
    float len = h * sqrt(di * di + dj * dj);
    // 2D dither: a stitch lying along rows of its own thread sinks in between
    // them; one across them shows a little, so it is a last resort.
    if (crossOwn && cov && !other && !edgeBand) return dj == 0 ? (allOwn ? len * 1.5f : -1) : len * 6;
    if (dj == 0 && !edgeBand) return -1;                                      // along the rows: edge band only
    if (cov && (strict || !edgeBand)) return -1;
    return len * (edgeBand ? (cov ? 5 : 3) : 1);
  }

  // Dijkstra from a point; afterwards dist[] and prev[] describe every route.
  void searchFrom(PVector from, boolean strict) {
    hopMode = crossOwn ? 2 : (strict ? 1 : 0);
    Arrays.fill(dist, Float.MAX_VALUE);
    Arrays.fill(prev, -1);
    PriorityQueue<float[]> pq = new PriorityQueue<float[]>((u, v) -> Float.compare(u[0], v[0]));
    for (int id : attach(from)) {
      dist[id] = PVector.dist(from, world(id));
      pq.add(new float[] {dist[id], id});
    }
    while (!pq.isEmpty()) {
      float[] top = pq.poll();
      int a = (int) top[1];
      if (top[0] > dist[a]) continue;
      for (int[] d : DIRS) {
        int i = a % nx + d[0], j = a / nx + d[1];
        if (!inside(i, j)) continue;
        int b = i + j * nx;
        float w = edgeCost(a, b, d[0], d[1], strict);
        if (w < 0 || dist[a] + w >= dist[b]) continue;
        dist[b] = dist[a] + w;
        prev[b] = a;
        pq.add(new float[] {dist[b], b});
      }
    }
  }

  // Append the route to node `id`. Where the route runs through the edge band
  // over rows that are already sewn, it is moved onto the outline itself and
  // follows it exactly, so the stitch sits on the very edge of the fill (among
  // the row ends) instead of lying across the surface.
  void appendPath(ArrayList<PVector> out, int id) {
    IntList ids = new IntList();
    for (int k = id; k >= 0; k = prev[k]) ids.append(k);
    ids.reverse();
    float[] last = null;
    for (int k : ids) {
      PVector w = world(k);
      if (band[k] && covered(w)) {
        float[] sn = nearestOnOutline(w);
        if (last != null && last[0] == sn[0]) followOutline(out, shape.get((int) sn[0]), last, sn);
        else out.add(new PVector(sn[3], sn[4]));
        last = sn;
      } else {
        out.add(w);
        last = null;
      }
    }
  }

  // Closest point of the outline: {ring, segment, position along segment, x, y}.
  float[] nearestOnOutline(PVector p) {
    float[] best = null;
    float bd = Float.MAX_VALUE;
    for (int r = 0; r < shape.size(); r++) {
      ArrayList<PVector> ring = shape.get(r);
      for (int i = 0; i < ring.size(); i++) {
        PVector a = ring.get(i), b = ring.get((i + 1) % ring.size());
        float l2 = PVector.sub(b, a).magSq();
        float t = l2 < 1e-9f ? 0 : constrain(PVector.sub(p, a).dot(PVector.sub(b, a)) / l2, 0, 1);
        PVector q = PVector.lerp(a, b, t);
        float d = PVector.dist(p, q);
        if (d < bd) { bd = d; best = new float[] {r, i, t, q.x, q.y}; }
      }
    }
    return best;
  }

  // Walk along one ring from outline position a to b, the shorter way round.
  void followOutline(ArrayList<PVector> out, ArrayList<PVector> ring, float[] a, float[] b) {
    int n = ring.size(), ia = (int) a[1], ib = (int) b[1];
    PVector end = new PVector(b[3], b[4]);
    ArrayList<PVector> fwd = new ArrayList<PVector>(), back = new ArrayList<PVector>();
    if (!(ia == ib && b[2] >= a[2])) for (int i = ia; i != ib; i = (i + 1) % n) fwd.add(ring.get((i + 1) % n));
    if (!(ia == ib && b[2] <= a[2])) for (int i = ia; i != ib; i = (i - 1 + n) % n) back.add(ring.get(i));
    fwd.add(end); back.add(end);
    PVector start = new PVector(a[3], a[4]);
    fwd.add(0, start); back.add(0, start);
    ArrayList<PVector> pick = polyLen(fwd) <= polyLen(back) ? fwd : back;
    for (int i = 1; i < pick.size(); i++) out.add(pick.get(i));
  }
}

// ---- Fewer thread cuts (MACHINE > Fewer thread cuts) ------------------------------
// Between two pieces of the same thread the machine normally cuts the thread (a trim
// and two knots) when the gap is longer than "Trim jumps longer than". Here the
// needle travels instead, in running stitch, along a route that stays entirely on
// ground that will still be sewn over by later stitches, so the travel is covered.
//
//   Cover grid   0.5 mm cells (coarser on very large designs). Each cell counts, per
//                thread, the stitches still to come that pass through it.
//   Hidden       a cell is hidden for a travelling thread when stitches still to
//                come cross it in a thread no lighter than the travelling one (a
//                dark travel under a light fill could show through).
//   Route        A* over hidden cells, at most 3 times the straight distance (and a
//                limited search), then straightened where the straight line stays hidden.
// The pieces themselves are sewn exactly as before: only cuts become travel.

class CoverGrid {
  float x0, y0, cell;
  int nx, ny;
  short[][] count;                  // [thread][cell]
  float[] lum;                      // brightness of each thread
  CoverGrid(ArrayList<StitchBlock> blocks, ArrayList<EmbThread> threads) {
    float a = Float.MAX_VALUE, b = Float.MAX_VALUE, c = -Float.MAX_VALUE, e = -Float.MAX_VALUE;
    for (StitchBlock bl : blocks) for (PVector p : bl.pts) { a = min(a, p.x); b = min(b, p.y); c = max(c, p.x); e = max(e, p.y); }
    cell = max(0.5f, max(c - a, e - b) / 700);
    x0 = a - 2; y0 = b - 2;
    nx = max(1, ceil((c - a + 4) / cell)); ny = max(1, ceil((e - b + 4) / cell));
    count = new short[threads.size()][];
    lum = new float[threads.size()];
    for (int t = 0; t < threads.size(); t++) {
      int rgb = threads.get(t).rgb;
      lum[t] = (0.2126f * (rgb >> 16 & 255) + 0.7152f * (rgb >> 8 & 255) + 0.0722f * (rgb & 255)) / 255;
    }
    for (StitchBlock bl : blocks) mark(bl, 1);
  }
  int idx(float x, float y) {
    int i = floor((x - x0) / cell), j = floor((y - y0) / cell);
    return i < 0 || j < 0 || i >= nx || j >= ny ? -1 : j * nx + i;
  }
  // add (+1) or take away (-1) a block's stitches: every cell its stitches pass through
  void mark(StitchBlock bl, int d) {
    if (bl.kind == K_TRAVEL || bl.kind == K_LOCK || bl.thread < 0 || bl.thread >= count.length) return;
    if (count[bl.thread] == null) count[bl.thread] = new short[nx * ny];
    short[] cnt = count[bl.thread];
    int lastCell = -1;
    for (int k = 1; k < bl.pts.size(); k++) {
      PVector p = bl.pts.get(k - 1), q = bl.pts.get(k);
      int n = max(1, ceil(PVector.dist(p, q) / (cell * 0.5f)));
      for (int i = 0; i <= n; i++) {
        int ci = idx(lerp(p.x, q.x, i / (float) n), lerp(p.y, q.y, i / (float) n));
        if (ci < 0 || ci == lastCell) continue;
        lastCell = ci;
        cnt[ci] = (short) constrain(cnt[ci] + d, 0, Short.MAX_VALUE);
      }
    }
  }
  boolean hidden(int ci, int th) {
    if (ci < 0) return false;
    float l = lum[th] + 0.08f;
    for (int t = 0; t < count.length; t++) if (count[t] != null && count[t][ci] > 0 && lum[t] <= l) return true;
    return false;
  }
  boolean lineHidden(PVector a, PVector b, int th) {
    int n = max(1, ceil(PVector.dist(a, b) / (cell * 0.5f)));
    for (int i = 0; i <= n; i++) if (!hidden(idx(lerp(a.x, b.x, i / (float) n), lerp(a.y, b.y, i / (float) n)), th)) return false;
    return true;
  }
  // a hidden route from a to b for thread th, or null
  ArrayList<PVector> route(PVector a, PVector b, int th) {
    if (lineHidden(a, b, th)) { ArrayList<PVector> r = new ArrayList<PVector>(); r.add(a.copy()); r.add(b.copy()); return r; }
    int s = idx(a.x, a.y), t = idx(b.x, b.y);
    if (s < 0 || t < 0 || !hidden(s, th) || !hidden(t, th)) return null;
    float limit = 3 * PVector.dist(a, b) / cell + 4;
    java.util.HashMap<Integer, Float> g = new java.util.HashMap<Integer, Float>();
    java.util.HashMap<Integer, Integer> from = new java.util.HashMap<Integer, Integer>();
    java.util.PriorityQueue<float[]> open = new java.util.PriorityQueue<float[]>((u, v) -> Float.compare(u[0], v[0]));
    int tx = t % nx, ty = t / nx;
    g.put(s, 0f);
    open.add(new float[] {dist(s % nx, s / nx, tx, ty), s});
    int expanded = 0;
    while (!open.isEmpty() && expanded < 40000) {
      float[] cur = open.poll();
      int c = (int) cur[1];
      if (c == t) break;
      expanded++;
      int cx = c % nx, cy = c / nx;
      float gc = g.get(c);
      for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        int x = cx + dx, y = cy + dy;
        if (x < 0 || y < 0 || x >= nx || y >= ny) continue;
        int ni = y * nx + x;
        if (!hidden(ni, th)) continue;
        float ng = gc + (dx != 0 && dy != 0 ? 1.4142f : 1);
        if (ng > limit) continue;
        Float old = g.get(ni);
        if (old != null && old <= ng) continue;
        g.put(ni, ng); from.put(ni, c);
        open.add(new float[] {ng + dist(x, y, tx, ty), ni});
      }
    }
    if (!from.containsKey(t)) return null;
    ArrayList<PVector> cells = new ArrayList<PVector>();
    for (Integer c = t; c != null; c = from.get(c)) cells.add(0, new PVector(x0 + (c % nx + 0.5f) * cell, y0 + (c / nx + 0.5f) * cell));
    cells.set(0, a.copy()); cells.set(cells.size() - 1, b.copy());
    // straighten: skip ahead as far as the straight line stays hidden
    ArrayList<PVector> out = new ArrayList<PVector>();
    int i = 0;
    out.add(cells.get(0));
    while (i < cells.size() - 1) {
      int j = cells.size() - 1;
      while (j > i + 1 && !lineHidden(cells.get(i), cells.get(j), th)) j--;
      out.add(cells.get(j));
      i = j;
    }
    return out;
  }
}
