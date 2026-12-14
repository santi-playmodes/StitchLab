// ---- Area fill ---------------------------------------------------------------
// Tatami: parallel rows of staggered stitches, sewn back and forth.
// Contour: concentric rings following the outline.
// Blend:   a tatami shared by two threads. A ScalarField says how much of
//          thread B belongs at each point (0 = all A, 1 = all B).
//
// Rows sit on a global lattice (row index = floor(y / spacing) in the rotated
// frame), so two threads sharing a shape use exactly the same rows.

class Seg {              // one stretch of one row, in the rotated frame
  int row;
  float x0, x1, y;
  boolean cut0, cut1;    // true if that end is a colour seam, not the outline
  boolean used;
  boolean half;          // overlay rows: stitch ends shifted half a stitch from the layer below
  Seg(int row, float x0, float x1, float y) { this.row = row; this.x0 = x0; this.x1 = x1; this.y = y; }
}

class FillObject extends EmbObject {
  float weight() { return st.weight; }
  ArrayList<ArrayList<PVector>> rings;
  FillStyle st;
  int threadB = -1;
  int[] tones;           // long & short shading: the shades, lightest first (null: just this thread)
  PVector lightDir;      // long & short: towards the lightest end of the shape (null: measure it there)
  ScalarField field;
  float toneA = 1, toneB = 0;   // brightness at the blend's two ends (scattered strokes)
  PVector cursor;        // where the previous part of this object ended
  HashMap<Integer, ArrayList<float[]>> stitched = new HashMap<Integer, ArrayList<float[]>>();   // sewn row stretches
  boolean keepStitched, strictTravel;   // set for a blend's second thread
  boolean crossOwn;                     // 2D dither: travel may use rows of its own thread (see Routing)
  float seamLimit;                      // longest row-to-row connector at a colour seam

  FillObject(ArrayList<ArrayList<PVector>> rings, int thread, FillStyle st) {
    this.rings = rings; this.thread = thread; this.st = st;
  }
  // Two-thread gradient: field gives the share of threadB.
  FillObject blend(int threadB, ScalarField field) { this.threadB = threadB; this.field = field; return this; }

  // FILL > Row shape: the rows follow an arc or a wave. The shape (and the
  // gradient field) is warped so the curves become straight rows, filled as
  // usual, and every needle point is warped back. The warp only slides points
  // across the rows, so it is exact both ways.
  boolean warping;
  ArrayList<StitchBlock> stitch() {
    if (!warping && st.mode == 0 && st.bend > 0 && (st.bend==3 || abs(st.bendAmt) > 0.05f)) {
      final RowWarp wp = new RowWarp(rings, st);
      ArrayList<ArrayList<PVector>> keepRings = rings;
      final ScalarField keepField = field;
      rings = wp.forward(densify(rings, 1));
      if (keepField != null) field = (x, y) -> { PVector q = wp.back(new PVector(x, y)); return keepField.at(q.x, q.y); };
      warping = true;
      ArrayList<StitchBlock> out;
      try { out = stitch(); } finally { warping = false; rings = keepRings; field = keepField; }
      for (StitchBlock b : out) for (int i = 0; i < b.pts.size(); i++) b.pts.set(i, wp.back(b.pts.get(i)));
      return out;
    }
    if (st.mode >= 3) {             // hatched fills: ObjectHatch
      HatchObject h = new HatchObject(rings, thread, st.hatch);
      h.st.angle = st.angle;        // gradients and generators may have set it
      h.threadB = threadB; h.field = field; h.toneA = toneA; h.toneB = toneB; h.tones = tones; h.lightDir = lightDir;
      ArrayList<StitchBlock> hb = h.stitch();
      if (st.echo > 0) echoOutlines(hb, rings, st.echo, st.echoGap, thread, st.len);
      return hb;
    }
    ArrayList<StitchBlock> out = new ArrayList<StitchBlock>();
    cursor = null;
    stitched = new HashMap<Integer, ArrayList<float[]>>();
    // Row blending is a tatami technique. Explicit contour and cross fills
    // use the primary thread even on the shaded sampler patches.
    boolean blend = st.mode == 0 && threadB >= 0 && field != null;   // a blend sews tatami rows; another fill type chosen for the object sews as itself
    // The 2D dither sews thread B first (see blendFill), so B also takes the underlay.
    int underThread = blend && st.blendMode == 3 ? threadB : thread;
    // Cross stitch and a fade to bare fabric are open: underlay would show through.
    if (st.underlay && (blend ? !st.fadeToFabric : st.mode != 2)) {
      ArrayList<ArrayList<PVector>> in = offsetRings(rings, -st.underInset);
      if (st.edgeWalk) {
        TravelGraph tg = in.size() > 1 && st.travelInside ? new TravelGraph(in, st.angle + HALF_PI, st.underSpacing, stitched) : null;
        for (ArrayList<PVector> r : in) {
          ArrayList<PVector> loop = closedCopy(r);
          if (cursor != null) loop = startNear(loop, cursor);
          StitchBlock b = new StitchBlock(underThread, K_UNDERLAY, runStitch(loop, st.underLen));
          // Several outlines (a hole, or separate islands): walk from one to the next.
          if (cursor != null && tg != null) b.join = travelTo(out, tg, cursor, loop.get(0), underThread);
          out.add(b);
          cursor = loop.get(0);
        }
      }
      rows(out, in, scan(in, st.angle + HALF_PI, st.underSpacing), underThread, K_UNDERLAY, st.underLen, 0, st.travelInside, st.angle + HALF_PI);
    }
    if (blend) blendFill(out);
    else if (st.mode == 1) contour(out);
    else if (st.mode == 2) crossStitch(out);
    else rows(out, rings, scan(rings, st.angle, st.spacing), thread, K_TOP, st.len, st.pull, st.travelInside, st.angle);
    if (st.echo > 0) echoOutlines(out, rings, st.echo, st.echoGap, thread, st.len);
    return out;
  }

  // Sew a hidden running stitch from one point to another. False if there is no route.
  boolean travelTo(ArrayList<StitchBlock> out, TravelGraph tg, PVector from, PVector to, int th) {
    tg.thread = th;
    tg.searchFrom(from, false);
    int node = -1;
    float best = Float.MAX_VALUE;
    for (int id : tg.attach(to)) {
      float cost = tg.dist[id] + PVector.dist(tg.world(id), to);
      if (cost < best) { best = cost; node = id; }
    }
    if (node < 0) return false;
    ArrayList<PVector> path = new ArrayList<PVector>();
    path.add(from);
    tg.appendPath(path, node);
    path.add(to);
    StitchBlock tb = new StitchBlock(th, K_TRAVEL, runStitch(path, P.f("run.len")));
    tb.join = !out.isEmpty();
    out.add(tb);
    return true;
  }

  // Intersect the shape with the row lattice.
  ArrayList<Seg> scan(ArrayList<ArrayList<PVector>> rs, float ang, float spacing) {
    float c = cos(ang), s = sin(ang), ymin = Float.MAX_VALUE, ymax = -Float.MAX_VALUE;
    ArrayList<float[][]> rot = new ArrayList<float[][]>();
    for (ArrayList<PVector> r : rs) {
      float[][] q = new float[r.size()][2];
      for (int i = 0; i < r.size(); i++) {
        q[i][0] = r.get(i).x * c + r.get(i).y * s;
        q[i][1] = -r.get(i).x * s + r.get(i).y * c;
        ymin = min(ymin, q[i][1]); ymax = max(ymax, q[i][1]);
      }
      rot.add(q);
    }
    ArrayList<Seg> segs = new ArrayList<Seg>();
    if (rot.isEmpty()) return segs;
    for (int row = floor(ymin / spacing); row <= floor(ymax / spacing); row++) {
      float y = (row + 0.5f) * spacing;
      FloatList xs = new FloatList();
      for (float[][] q : rot) for (int i = 0; i < q.length; i++) {
        float[] a = q[i], b = q[(i + 1) % q.length];
        if ((a[1] <= y) != (b[1] <= y)) xs.append(a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0]));
      }
      xs.sort();
      for (int k = 0; k + 1 < xs.size(); k += 2)
        if (xs.get(k + 1) - xs.get(k) > 0.3f) segs.add(new Seg(row, xs.get(k), xs.get(k + 1), y));
    }
    return segs;
  }

  // Needle positions along one row. Stitch ends are shifted from row to row
  // (the stagger cycle) so they never line up into ridges.
  FloatList rowPoints(Seg sg, int dir, float len, float pull) {
    float a = sg.x0 - (sg.cut0 ? 0 : pull), b = sg.x1 + (sg.cut1 ? 0 : pull);
    float off = Math.floorMod(sg.row, st.stagger) / (float) st.stagger * len, margin = min(len * 0.35f, 1);
    if(topRows && !st.satin && st.texture>0) {
      int cycle=st.stagger, r=Math.floorMod(sg.row,cycle*2);
      if(st.texture==1) off=len*min(r,2*cycle-r)/cycle;
      if(st.texture==2) off=(r/cycle)*len*.5f;
      if(st.texture==3) off=len*Math.floorMod(r<cycle?r:2*cycle-r-1+cycle/2,cycle)/cycle;
    }
    if (sg.half) off = (off + len * 0.5f) % len;
    if (topRows) {
      // Jagged edge: each row stops a random distance short of the outline, which
      // softens the edge (fur, feathers, shapes that melt into each other).
      float room = max(0, b - a - 0.8f);
      if (!sg.cut0) a += min(room * 0.5f, hash(sg.row, 1) * st.jagged);
      if (!sg.cut1) b -= min(room * 0.5f, hash(sg.row, 2) * st.jagged);
      // Random offset: breaks up the regular lines that stitch ends form.
      off = lerp(off, hash(sg.row, 3) * len, st.randOffset);
    }
    FloatList xs = new FloatList();
    xs.append(a);
    if (st.satin && st.satinStyle >= 2) {
      // carved satin: needle points on lines that run across the rows (diagonal,
      // chevron or waves, SATIN > Satin style), every "Pattern spacing" mm; the
      // light falls differently on each side, so the pattern shows in the satin.
      float c = max(0.8f, st.carve), v = sg.row * st.spacing, ph;
      if (st.satinStyle == 2) ph = v % c;                                   // diagonal lines
      else if (st.satinStyle == 3) ph = abs((v % (2 * c)) - c);             // chevrons
      else ph = c / 2 + c / 2 * sin(TWO_PI * v / (4 * c));                  // waves
      FloatList cuts = new FloatList();
      for (float x = ceil((a + 0.6f - ph) / c) * c + ph; x < b - 0.6f; x += c) cuts.append(x);
      // and still no stitch longer than the longest allowed
      FloatList all = new FloatList();
      float prev = a;
      cuts.append(b);
      for (int i = 0; i < cuts.size(); i++) {
        float next = cuts.get(i);
        int n = max(1, ceil((next - prev) / len));
        for (int k = 1; k < n; k++) all.append(prev + (next - prev) * k / n);
        if (i < cuts.size() - 1) all.append(next);
        prev = next;
      }
      for (int i = 0; i < all.size(); i++) xs.append(all.get(i));
    } else if (st.satin) {
      // satin: one stitch across, or a few equal ones when too long
      int n = max(1, ceil((b - a) / len));
      for (int i = 1; i < n; i++) xs.append(a + (b - a) * i / n);
    } else for (float x = ceil((a + margin - off) / len) * len + off; x < b - margin; x += len) xs.append(x);
    xs.append(b);
    if (dir < 0) xs.reverse();
    return xs;
  }

  float hash(int i, int salt) { return frac(sin(i * 127.1f + salt * 311.7f) * 43758.5453f); }
  boolean topRows;       // rows being laid are top stitching (not underlay)

  // Turn row segments into serpentine chains, then sew the chains one after
  // another, moving between them through the TravelGraph (tab Routing): the
  // cheapest hidden path decides which chain comes next. A chain follows the
  // shape from one row to the next and stops where the next row would need a
  // long connector.
  void rows(ArrayList<StitchBlock> out, ArrayList<ArrayList<PVector>> shape, ArrayList<Seg> segs,
            int th, int kind, float len, float pull, boolean travel, float ang) {
    rows(out, shape, segs, th, kind, len, pull, travel, ang, 1);
  }
  // maxSkip > 1 lets a chain step over rows that belong to the other thread,
  // with a short stitch along the edge of the shape.
  void rows(ArrayList<StitchBlock> out, ArrayList<ArrayList<PVector>> shape, ArrayList<Seg> segs,
            int th, int kind, float len, float pull, boolean travel, float ang, int maxSkip) {
    HashMap<Integer, ArrayList<Seg>> byRow = new HashMap<Integer, ArrayList<Seg>>();
    for (Seg s : segs) {
      if (!byRow.containsKey(s.row)) byRow.put(s.row, new ArrayList<Seg>());
      byRow.get(s.row).add(s);
    }
    float c = cos(ang), sn = sin(ang);
    topRows = kind == K_TOP;
    ArrayList<ArrayList<PVector>> chains = new ArrayList<ArrayList<PVector>>();
    ArrayList<ArrayList<Seg>> chainSegs = new ArrayList<ArrayList<Seg>>();
    for (Seg first : segs) {
      if (first.used) continue;
      // Rows are sewn in pairs that share a seam position: an even row runs
      // towards the seam, the odd row above it runs back from the seam.
      boolean even = Math.floorMod(first.row, 2) == 0;
      int dir = 1;
      if (first.cut1 && !first.cut0) dir = even ? 1 : -1;
      else if (first.cut0 && !first.cut1) dir = even ? -1 : 1;
      ArrayList<PVector> pts = new ArrayList<PVector>();
      ArrayList<Seg> cs = new ArrayList<Seg>();
      Seg cur = first;
      while (cur != null) {
        cur.used = true;
        cs.add(cur);
        FloatList xs = rowPoints(cur, dir, len, pull);
        for (int i = 0; i < xs.size(); i++) {
          PVector p = new PVector(xs.get(i) * c - cur.y * sn, xs.get(i) * sn + cur.y * c);
          if (i == 0 && !pts.isEmpty()) appendLine(pts, pts.get(pts.size() - 1), p, len);
          else pts.add(p);
        }
        float endX = dir > 0 ? cur.x1 : cur.x0;
        boolean endCut = dir > 0 ? cur.cut1 : cur.cut0;
        Seg next = null;
        float best = Float.MAX_VALUE;
        for (int skip = 1; skip <= maxSkip && next == null; skip++) {
          ArrayList<Seg> cand = byRow.get(cur.row + skip);
          if (cand != null) for (Seg s : cand) {
            if (s.used || s.x0 > cur.x1 || s.x1 < cur.x0) continue;
            float d = abs((dir > 0 ? s.x1 : s.x0) - endX);
            boolean seam = endCut || (dir > 0 ? s.cut1 : s.cut0);
            if (d <= (seam ? seamLimit : len * 3) && d < best) { best = d; next = s; }
          }
        }
        cur = next;
        dir = -dir;
      }
      if (pts.size() > 1) { chains.add(pts); chainSegs.add(cs); }
    }
    if (!keepStitched) stitched = new HashMap<Integer, ArrayList<float[]>>();
    TravelGraph tg = null;
    if (travel && !segs.isEmpty() && chains.size() + (cursor == null ? 0 : 1) > 1)
      tg = new TravelGraph(shape, ang, segs.get(0).y / (segs.get(0).row + 0.5f), stitched);
    PVector at = cursor;
    while (!chains.isEmpty()) {
      int bi = -1, node = -1;
      boolean flip = false, direct = false;
      float best = Float.MAX_VALUE;
      if (at != null && tg != null) {
        tg.crossOwn = crossOwn;
        tg.thread = th;
        tg.searchFrom(at, strictTravel);
        for (int i = 0; i < chains.size(); i++) for (int e = 0; e < 2; e++) {
          ArrayList<PVector> ch = chains.get(i);
          PVector end = ch.get(e == 0 ? 0 : ch.size() - 1);
          float d = PVector.dist(at, end);
          // A very short hop is sewn straight across.
          if (d <= 2 && d < best && tg.clearLine(at, end, 0.2f, 0.8f, crossOwn ? 2 : (strictTravel ? 1 : 0))) { best = d; bi = i; flip = e == 1; direct = true; }
          for (int id : tg.attach(end)) {
            float cost = tg.dist[id] + PVector.dist(tg.world(id), end);
            if (cost < best) { best = cost; bi = i; flip = e == 1; direct = false; node = id; }
          }
        }
      }
      boolean routed = bi >= 0;
      if (!routed) {       // no hidden path (or travel is off): nearest chain, the planner will jump
        bi = 0;
        float bd = Float.MAX_VALUE;
        if (at != null) for (int i = 0; i < chains.size(); i++) {
          ArrayList<PVector> ch = chains.get(i);
          float d0 = PVector.dist(at, ch.get(0)), d1 = PVector.dist(at, ch.get(ch.size() - 1));
          if (d0 < bd) { bd = d0; bi = i; flip = false; }
          if (d1 < bd) { bd = d1; bi = i; flip = true; }
        }
      }
      ArrayList<PVector> ch = chains.remove(bi);
      ArrayList<Seg> cs = chainSegs.remove(bi);
      if (flip) Collections.reverse(ch);
      if (routed && PVector.dist(at, ch.get(0)) > 0.5f) {
        ArrayList<PVector> path = new ArrayList<PVector>();
        path.add(at);
        if (!direct) tg.appendPath(path, node);
        path.add(ch.get(0));
        StitchBlock tb = new StitchBlock(th, K_TRAVEL, runStitch(path, P.f("run.len")));
        tb.join = true;
        out.add(tb);
        StitchBlock b = new StitchBlock(th, kind, ch);
        b.join = true;
        out.add(b);
      } else out.add(new StitchBlock(th, kind, ch));
      // Remember what is now covered: travel may no longer cross it.
      for (Seg sg : cs) {
        if (!stitched.containsKey(sg.row)) stitched.put(sg.row, new ArrayList<float[]>());
        stitched.get(sg.row).add(new float[] {sg.x0, sg.x1, th});
      }
      at = ch.get(ch.size() - 1);
    }
    cursor = at;
  }

  void contour(ArrayList<StitchBlock> out) {
    PVector at = cursor;
    for (int k = 0; k < 600; k++) {
      ArrayList<ArrayList<PVector>> rs = offsetRings(rings, -(k + 0.5f) * st.spacing);
      if (rs.isEmpty()) break;
      for (ArrayList<PVector> r : rs) {
        ArrayList<PVector> loop = closedCopy(r);
        if (polyLen(loop) < 1.5f) continue;
        if (at != null) loop = startNear(loop, at);
        ArrayList<PVector> pts = runStitch(loop, st.len);
        out.add(new StitchBlock(thread, K_TOP, pts));
        at = pts.get(pts.size() - 1);
      }
    }
  }

  // ---- Two-thread gradient ---------------------------------------------------
  // Three ways to mix thread A into thread B over the same rows:
  //
  // ALONG the rows (mode 0). Rows run in the gradient direction and each one
  //   changes thread part-way. Each pair of rows gets its own threshold, spread
  //   evenly over 0..1 by the golden ratio, and B is used wherever the field is
  //   above it. Neighbouring pairs change at very different places, so the seam
  //   becomes interlocking fingers (long-and-short feathering).
  //
  // ACROSS the rows (mode 1). Rows lie across the gradient and whole rows go to
  //   one thread or the other; the mix changes from row to row. Rows are dealt
  //   out by error diffusion, which spaces them as evenly as possible. The
  //   finest step is a single row, and the fill direction stays unbroken.
  //
  // OVERLAY (mode 2). The digitizers' layered blend: A covers the whole shape at
  //   full density, then B is laid over it in whole rows that thin out, at the
  //   same angle so the two sink into each other. Soft, but the thickest.
  //
  // Any of them can FADE TO FABRIC instead of to a second thread: B is simply
  //   not sewn, so A thins out and the cloth shows (an accordion fill).
  //
  // 2D DITHER (mode 3). The shape is cut into cells (a few rows high, a few mm
  //   long) and each cell goes to one thread, decided by a classic image
  //   dithering kernel: Floyd-Steinberg, Atkinson, Jarvis-Judice-Ninke, Stucki
  //   or an ordered Bayer matrix. The mix varies in both directions at once.
  void blendFill(ArrayList<StitchBlock> out) {
    if (st.blendMode == 4) { densityLayers(out); return; }
    ArrayList<Seg> a = new ArrayList<Seg>(), b = new ArrayList<Seg>();
    float c = cos(st.angle), sn = sin(st.angle), stepLen = 0.5f, err = 0;
    ArrayList<Seg> all = scan(rings, st.angle, st.spacing);
    Dither2D dither = st.blendMode == 3 ? new Dither2D(all, c, sn) : null;
    // A connector between two rows at a seam lies along the longer of the two
    // rows, so it is the right colour; the limit only keeps the doubling small.
    // The dither needs it as long as a cell, or every cell would be its own chain.
    seamLimit = st.blendMode == 3 ? max(st.blendConn, st.ditherCell * 1.5f) : st.blendConn;
    for (int s0 = 0; s0 < all.size(); ) {
      // all segments of one row
      int s1 = s0;
      while (s1 < all.size() && all.get(s1).row == all.get(s0).row) s1++;
      int row = all.get(s0).row;
      float u = threshold(Math.floorDiv(row, 2));
      boolean across = st.blendMode == 1 || st.blendMode == 2, rowB = false;
      float mean = 0;
      if (across) {
        float sum = 0; int cnt = 0;
        for (int k = s0; k < s1; k++) {
          Seg sg = all.get(k);
          int n = max(1, ceil((sg.x1 - sg.x0) / stepLen));
          for (int i = 0; i < n; i++) { sum += share(lerp(sg.x0, sg.x1, (i + 0.5f) / n), sg.y, c, sn); cnt++; }
        }
        mean = sum / max(1, cnt);
        // Overlay: B lies on top of a full layer of A, so it is kept lighter
        // (at most 1/1.3 of a normal fill, i.e. 0.45 mm over 0.35 mm) and stops
        // altogether once its rows would be further apart than the open limit.
        float dens = mean;
        if (st.blendMode == 2) { dens = mean / 1.3f; if (dens < st.spacing / st.openSpacing) dens = 0; }
        if (st.blendPattern == 0) {          // error diffusion: the most even spread of rows
          err += dens;
          if (err >= 0.5f) { rowB = true; err -= 1; }
        } else rowB = dens > threshold(row);
        // The row follows its diffusion result, except where the field is far
        // from the row average (curved or noisy gradients).
        u = rowB ? mean - 0.5f : mean + 0.5f;
      }
      for (int k = s0; k < s1; k++) {
        Seg sg = all.get(k);
        int n = max(1, ceil((sg.x1 - sg.x0) / stepLen));
        boolean[] isB = new boolean[n];
        for (int i = 0; i < n; i++) {
          float x = lerp(sg.x0, sg.x1, (i + 0.5f) / n);
          isB[i] = dither != null ? dither.isB(sg.row, x) : share(x, sg.y, c, sn) > u;
        }
        // (in the 2D dither a run may be as short as one cell)
        float minRun = dither != null ? min(st.blendMinRun, st.ditherCell * 0.9f) : st.blendMinRun;
        absorbShortRuns(isB, max(1, round(minRun / ((sg.x1 - sg.x0) / n))));
        for (int i = 0; i < n; ) {
          int j = i;
          while (j < n && isB[j] == isB[i]) j++;
          Seg run = new Seg(sg.row, lerp(sg.x0, sg.x1, i / (float) n), lerp(sg.x0, sg.x1, j / (float) n), sg.y);
          run.cut0 = i > 0; run.cut1 = j < n;
          if (run.cut0) run.x0 -= st.blendOverlap * 0.5f;
          if (run.cut1) run.x1 += st.blendOverlap * 0.5f;
          // Overlay: B sits between A's rows and between A's needle points,
          // not in the same holes.
          if (st.blendMode == 2 && isB[i]) { run.y += st.spacing * 0.5f; run.half = true; }
          (isB[i] ? b : a).add(run);
          i = j;
        }
      }
      s0 = s1;
    }
    // In the across mode a chain may step over up to 4 mm of the other thread's rows.
    if (st.fadeToFabric) {
      // Thread B is the bare fabric: only A is sewn, thinning out to nothing.
      // No travel through the open part (it would show); rows are linked along the edge.
      rows(out, rings, a, thread, K_TOP, st.len, st.pull, false, st.angle, across() ? max(1, floor(12 / st.spacing)) : 1);
      return;
    }
    if (st.blendMode == 3) {
      // A 2D dither scatters small patches of each thread inside the other. Sewn
      // "A then B", every B patch inside A would need its own jump. Instead:
      //   1. B patches where A dominates, sewn first on open ground, linked by
      //      travel that A's rows will cover;
      //   2. all of A, which goes round those patches;
      //   3. the rest of B, travelling only through its own rows still to come.
      // That costs one extra thread change (B, A, B) and removes most jumps.
      ArrayList<Seg> early = new ArrayList<Seg>(), late = new ArrayList<Seg>();
      for (Seg sg : b) (share((sg.x0 + sg.x1) / 2, sg.y, c, sn) < 0.5f ? early : late).add(sg);
      crossOwn = true;
      rows(out, rings, early, threadB, K_TOP, st.len, st.pull, st.travelInside, st.angle);
      cursor = null;
      keepStitched = true;
      rows(out, rings, a, thread, K_TOP, st.len, st.pull, st.travelInside, st.angle);
      cursor = null;
      strictTravel = true;
      rows(out, rings, late, threadB, K_TOP, st.len, st.pull, st.travelInside, st.angle);
      keepStitched = strictTravel = crossOwn = false;
      return;
    }
    int skip = across() ? max(1, floor(4 / st.spacing)) : 1;
    if (st.blendMode == 2) rows(out, rings, scan(rings, st.angle, st.spacing), thread, K_TOP, st.len, st.pull, st.travelInside, st.angle);
    else rows(out, rings, a, thread, K_TOP, st.len, st.pull, st.travelInside, st.angle, skip);
    // B is sewn second: it may travel only where neither thread has been sewn
    // yet (its own rows to come), never across finished stitches.
    cursor = null;
    keepStitched = strictTravel = true;
    if (st.blendMode == 2) rows(out, rings, b, threadB, K_TOP, st.len, st.pull, false, st.angle, skip);
    else rows(out, rings, b, threadB, K_TOP, st.len, st.pull, st.travelInside, st.angle, skip);
    keepStitched = strictTravel = false;
  }

  // Mixing pattern: the threshold (0..1) for row, or row pair, number i. Thread B
  // is used where its share is above the threshold, so the sequence of
  // thresholds decides the texture of the transition.
  //   Even     golden-ratio sequence: no two neighbours alike, no visible rhythm
  //            (across the rows, error diffusion is used instead)
  //   Random   independent values: grainy, some clumping
  //   Ordered  bit-reversed counter, like an ordered dither: regular, fine
  //   Stripes  a ramp repeated every `period` rows: bands that widen and narrow
  //   Wave     a sine every `period` rows: along the rows the seam becomes a wave
  float threshold(int i) {
    int per = max(2, st.blendPeriod);
    switch (st.blendPattern) {
      case 1: return frac(sin(i * 12.9898f + 78.233f) * 43758.5453f);
      case 2: return (Integer.reverse(Math.floorMod(i, 256)) >>> 24) / 256.0f + 1 / 512.0f;
      case 3: return (Math.floorMod(i, per) + 0.5f) / per;
      case 4: return 0.5f + 0.48f * sin(TWO_PI * i / per);
      default: return frac(0.5f + i * 0.618034f);
    }
  }

  // Share of thread B at a point given in the rotated row frame. The S-curve puts
  // most of the change near the middle of the transition.
  float share(float x, float y, float c, float sn) {
    float g = constrain(field.at(x * c - y * sn, x * sn + y * c), 0, 1);
    switch (st.blendProfile) {            // the shape of the transition (Wilcom's accordion profiles)
      case 1: break;                                        // linear
      case 2: g = (exp(3 * g) - 1) / (exp(3) - 1); break;   // exponential: slow start, fast finish
      case 3: g = g * g; break;                             // concave
      case 4: g = 1 - sq(1 - g); break;                     // convex
      default: g = g * g * (3 - 2 * g);                     // S-curve: most of the change in the middle
    }
    // Fading to fabric: never open the rows further than the open limit.
    if (st.fadeToFabric && across()) g = min(g, 1 - st.spacing / st.openSpacing);
    return g;
  }
  boolean across() { return st.blendMode == 1 || st.blendMode == 2; }

  // DENSITY LAYERS (mode 4). Each thread is its own layer, with its own density
  // from the start of the gradient to its end (Thread A/B density at start/end).
  // Density is made by dropping rows: a row is present wherever its thread's
  // density there is above the row's threshold (the mixing pattern), so where
  // the density is 30 %, 30 % of the rows are sewn.
  //   Rows parallel to the gradient: rows stop and start along their length,
  //     so each colour thins out gradually in the direction of the gradient.
  //   Rows perpendicular: whole rows are dropped, so the gaps between rows
  //     widen (an accordion fill, one per thread).
  // B's rows lie half a row between A's, so where both are present they
  // interleave; B uses the opposite thresholds to A, so with densities that
  // add up to 100 % each place gets exactly one of the two. Densities that add up to more than 100 % stack thread
  // (watch the Density view); less than 100 % shows the fabric.
  void densityLayers(ArrayList<StitchBlock> out) {
    ArrayList<Seg> a = new ArrayList<Seg>(), b = new ArrayList<Seg>();
    float c = cos(st.angle), sn = sin(st.angle);
    seamLimit = st.blendConn;
    for (Seg sg : scan(rings, st.angle, st.spacing)) {
      int n = max(1, ceil((sg.x1 - sg.x0) / 0.5f));
      float[] s = new float[n];
      for (int i = 0; i < n; i++) s[i] = share(lerp(sg.x0, sg.x1, (i + 0.5f) / n), sg.y, c, sn);
      for (int layer = 0; layer < 2; layer++) {
        if (layer == 1 && st.fadeToFabric) continue;
        float d0 = layer == 0 ? st.aStart : st.bStart, d1 = layer == 0 ? st.aEnd : st.bEnd;
        // Rows go in pairs with one threshold, so a pair runs out to its tip and
        // back. B takes the opposite threshold: where densities add up to 100 %
        // B fills exactly the rows A leaves, with no gaps and no doubling.
        float uA = threshold(Math.floorDiv(sg.row, 2)), u = layer == 0 ? uA : 1 - uA;
        boolean[] on = new boolean[n];
        boolean any = false;
        for (int i = 0; i < n; i++) { on[i] = lerp(d0, d1, s[i]) > u; any |= on[i]; }
        if (!any) continue;
        absorbShortRuns(on, max(1, round(st.blendMinRun / ((sg.x1 - sg.x0) / n))));
        for (int i = 0; i < n; ) {
          int j = i;
          while (j < n && on[j] == on[i]) j++;
          if (on[i]) {
            Seg run = new Seg(sg.row, lerp(sg.x0, sg.x1, i / (float) n), lerp(sg.x0, sg.x1, j / (float) n), sg.y);
            run.cut0 = i > 0; run.cut1 = j < n;
            if (layer == 1) { run.y += st.spacing * 0.5f; run.half = true; }
            (layer == 0 ? a : b).add(run);
          }
          i = j;
        }
      }
    }
    // Rows of one layer may skip rows the density dropped (up to 4 mm), linked
    // by a stitch along the edge, as in the line mix.
    int skip = max(1, floor(4 / st.spacing));
    rows(out, rings, a, thread, K_TOP, st.len, st.pull, st.travelInside && !st.fadeToFabric, st.angle, skip);
    // B lies between A's rows everywhere, so if its travel could not cross A it
    // would jump between almost every piece. As in Ink/Stitch's layered blends,
    // B's travel only avoids B's own finished rows and runs where B's later rows
    // cross over it; where B is sparse, a short B-coloured travel stitch can show
    // on top of A.
    cursor = null;
    rows(out, rings, b, threadB, K_TOP, st.len, st.pull, st.travelInside, st.angle, skip);
  }

  // Flip colour runs shorter than minSamples into their neighbours.
  void absorbShortRuns(boolean[] v, int minSamples) {
    for (int guard = 0; guard < v.length; guard++) {
      int bestI = -1, bestLen = minSamples;
      for (int i = 0; i < v.length; ) {
        int j = i;
        while (j < v.length && v[j] == v[i]) j++;
        if (j - i < bestLen && !(i == 0 && j == v.length)) { bestLen = j - i; bestI = i; }
        i = j;
      }
      if (bestI < 0) return;
      boolean val = v[bestI];
      for (int i = bestI; i < v.length && v[i] == val; i++) v[i] = !val;
    }
  }

  // ---- 2D dither ---------------------------------------------------------------
  class Dither2D {
    int rows = max(1, st.ditherRows), g0, c0, w, h;
    float cell = st.ditherCell;
    boolean[][] b;

    Dither2D(ArrayList<Seg> segs, float c, float sn) {
      if (segs.isEmpty()) { b = new boolean[1][1]; w = h = 1; return; }
      int gmin = Integer.MAX_VALUE, gmax = Integer.MIN_VALUE, cmin = Integer.MAX_VALUE, cmax = Integer.MIN_VALUE;
      for (Seg s : segs) {
        gmin = min(gmin, Math.floorDiv(s.row, rows)); gmax = max(gmax, Math.floorDiv(s.row, rows));
        cmin = min(cmin, floor(s.x0 / cell)); cmax = max(cmax, floor(s.x1 / cell));
      }
      g0 = gmin; c0 = cmin; h = gmax - gmin + 1; w = cmax - cmin + 1;
      float[][] v = new float[h][w];
      for (int j = 0; j < h; j++) for (int i = 0; i < w; i++)
        v[j][i] = share((c0 + i + 0.5f) * cell, ((g0 + j) * rows + rows * 0.5f) * st.spacing, c, sn);
      b = new boolean[h][w];
      // kernels: {dx, dy, weight}, weights sum to the divisor in the last entry
      float[][][] kernels = {
        {{1, 0, 7}, {-1, 1, 3}, {0, 1, 5}, {1, 1, 1}, {16}},                                                  // Floyd-Steinberg
        {{1, 0, 1}, {2, 0, 1}, {-1, 1, 1}, {0, 1, 1}, {1, 1, 1}, {0, 2, 1}, {8}},                             // Atkinson
        {{1, 0, 7}, {2, 0, 5}, {-2, 1, 3}, {-1, 1, 5}, {0, 1, 7}, {1, 1, 5}, {2, 1, 3}, {-2, 2, 1}, {-1, 2, 3}, {0, 2, 5}, {1, 2, 3}, {2, 2, 1}, {48}},   // Jarvis-Judice-Ninke
        {{1, 0, 8}, {2, 0, 4}, {-2, 1, 2}, {-1, 1, 4}, {0, 1, 8}, {1, 1, 4}, {2, 1, 2}, {-2, 2, 1}, {-1, 2, 2}, {0, 2, 4}, {1, 2, 2}, {2, 2, 1}, {42}}    // Stucki
      };
      int[][] bayer = {{0, 8, 2, 10}, {12, 4, 14, 6}, {3, 11, 1, 9}, {15, 7, 13, 5}};
      for (int j = 0; j < h; j++) {
        boolean ltr = j % 2 == 0;                    // serpentine scan avoids directional streaks
        for (int n = 0; n < w; n++) {
          int i = ltr ? n : w - 1 - n;
          if (st.ditherKernel >= kernels.length) {   // ordered: no error is passed on
            b[j][i] = v[j][i] > (bayer[Math.floorMod(g0 + j, 4)][Math.floorMod(c0 + i, 4)] + 0.5f) / 16;
            continue;
          }
          b[j][i] = v[j][i] > 0.5f;
          float err = v[j][i] - (b[j][i] ? 1 : 0);
          float[][] k = kernels[st.ditherKernel];
          for (int e = 0; e < k.length - 1; e++) {
            int x = i + (int) k[e][0] * (ltr ? 1 : -1), y = j + (int) k[e][1];
            if (x >= 0 && x < w && y < h) v[y][x] += err * k[e][2] / k[k.length - 1][0];
          }
        }
      }
    }

    boolean isB(int row, float x) {
      int j = constrain(Math.floorDiv(row, rows) - g0, 0, h - 1), i = constrain(floor(x / cell) - c0, 0, w - 1);
      return b[j][i];
    }
  }

  // ---- Cross stitch ------------------------------------------------------------
  // A grid of X's aligned with the fill angle; only whole cells inside the shape.
  // Each run of cells is sewn as one zigzag out (/ \ / \ ...) and the opposite
  // zigzag back, which completes every X with no wasted stitch and ends where it
  // began, one cell-height up: exactly where the next row of cells starts.
  // (So which leg lies on top alternates from cell to cell, unlike hand work.)
  void crossStitch(ArrayList<StitchBlock> out) {
    float sz = st.crossSize, c = cos(st.angle), sn = sin(st.angle);
    float minX = Float.MAX_VALUE, minY = Float.MAX_VALUE, maxX = -Float.MAX_VALUE, maxY = -Float.MAX_VALUE;
    for (ArrayList<PVector> r : rings) for (PVector p : r) {
      float x = p.x * c + p.y * sn, y = -p.x * sn + p.y * c;
      minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y);
    }
    // Runs of whole cells, row by row from the bottom up.
    ArrayList<int[]> runs = new ArrayList<int[]>();      // {row, first cell, last cell, used}
    for (int j = floor(maxY / sz); j >= floor(minY / sz); j--)
      for (int i = floor(minX / sz); i <= floor(maxX / sz); i++) {
        if (!cellInside(i, j, sz, c, sn)) continue;
        int i1 = i;
        while (cellInside(i1 + 1, j, sz, c, sn)) i1++;
        runs.add(new int[] {j, i, i1, 0});
        i = i1;
      }
    // Sew column by column: after a run, carry on with the run directly above
    // it, so an arm of the shape is finished before moving to the next one.
    for (int[] first : runs) {
      int[] run = first;
      boolean joined = false;
      while (run != null && run[3] == 0) {
        run[3] = 1;
        int j = run[0], i = run[1], n = run[2] - run[1] + 1;
        float yb = (j + 1) * sz, yt = j * sz;
        ArrayList<PVector> pts = new ArrayList<PVector>();
        for (int pass = 0; pass < st.crossPasses; pass++) {
          for (int k = 0; k <= n; k++) pts.add(new PVector((i + k) * sz, k % 2 == 0 ? yb : yt));
          for (int k = n; k >= 0; k--) pts.add(new PVector((i + k) * sz, k % 2 == 0 ? yt : yb));
        }
        for (PVector p : pts) p.set(p.x * c - p.y * sn, p.x * sn + p.y * c);
        StitchBlock blk = new StitchBlock(thread, K_TOP, pts);
        blk.join = joined;                                // a short step along the grid line
        out.add(blk);
        int[] next = null;
        for (int[] r : runs) if (r[3] == 0 && r[0] == j - 1 && abs(r[1] - i) <= 2 && (next == null || abs(r[1] - i) < abs(next[1] - i))) next = r;
        run = next;
        joined = true;
      }
    }
  }

  boolean cellInside(int i, int j, float sz, float c, float sn) {
    float[][] probe = {{0.5f, 0.5f}, {0.03f, 0.03f}, {0.97f, 0.03f}, {0.03f, 0.97f}, {0.97f, 0.97f}};
    for (float[] q : probe) {
      float x = (i + q[0]) * sz, y = (j + q[1]) * sz;
      if (!insideRings(rings, x * c - y * sn, x * sn + y * c)) return false;
    }
    return true;
  }
}

// Curved rows: in the frame of the rows (u along them, v across), v shifts by f(u).
class RowWarp {
  float cx, cy, ca, sa, u0, u1, amt, wl;
  int kind;
  float[] guide;
  RowWarp(ArrayList<ArrayList<PVector>> rings, FillStyle st) {
    ca = cos(st.angle); sa = sin(st.angle);
    float sx = 0, sy = 0; int n = 0;
    for (ArrayList<PVector> r : rings) for (PVector p : r) { sx += p.x; sy += p.y; n++; }
    cx = sx / max(1, n); cy = sy / max(1, n);
    u0 = Float.MAX_VALUE; u1 = -Float.MAX_VALUE;
    for (ArrayList<PVector> r : rings) for (PVector p : r) { float u = (p.x - cx) * ca + (p.y - cy) * sa; u0 = min(u0, u); u1 = max(u1, u); }
    guide=st.guide; kind = st.bend; amt = st.bendAmt; wl = max(1, st.bendWl);
  }
  float f(float u) {
    if(kind==3) return guideAt((u-u0)/max(.001f,u1-u0),guide);
    if (kind == 1) { float t = (u - (u0 + u1) / 2) / max(1e-3f, (u1 - u0) / 2); return amt * (1 - t * t); }   // arc: deepest in the middle
    return amt / 2 * sin(TWO_PI * (u - u0) / wl);                                                             // wave
  }
  PVector move(PVector p, float sign) {
    float dx = p.x - cx, dy = p.y - cy;
    float u = dx * ca + dy * sa, v = -dx * sa + dy * ca;
    v += sign * f(u);
    return new PVector(cx + u * ca - v * sa, cy + u * sa + v * ca, p.z);
  }
  PVector back(PVector p) { return move(p, 1); }
  ArrayList<ArrayList<PVector>> forward(ArrayList<ArrayList<PVector>> rings) {
    ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
    for (ArrayList<PVector> r : rings) { ArrayList<PVector> o = new ArrayList<PVector>(); for (PVector p : r) o.add(move(p, -1)); out.add(o); }
    return out;
  }
}

// Points no further apart than step along each ring (so a warp bends straight edges smoothly).
ArrayList<ArrayList<PVector>> densify(ArrayList<ArrayList<PVector>> rings, float step) {
  ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
  for (ArrayList<PVector> r : rings) {
    ArrayList<PVector> o = new ArrayList<PVector>();
    for (int i = 0; i < r.size(); i++) {
      PVector a = r.get(i), b = r.get((i + 1) % r.size());
      int n = max(1, ceil(PVector.dist(a, b) / step));
      for (int k = 0; k < n; k++) o.add(PVector.lerp(a, b, k / (float) n));
    }
    out.add(o);
  }
  return out;
}
