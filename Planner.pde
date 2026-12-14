// ---- Planner: StitchBlocks -> StitchPlan --------------------------------------
// The StitchPlan is the machine-level truth: a flat list of commands in mm.
// Preview, validation and every exporter read only this list.

final int C_STITCH = 0, C_JUMP = 1, C_TRIM = 2, C_COLOR = 3, C_END = 4;

class Cmd {
  int type, thread, kind;
  float x, y;
  float weight = 0.38f;     // thread thickness (mm) of this stitch
  int obj = -1;             // the design object it sews (the view can hide it)
  Cmd(int type, float x, float y, int thread, int kind) { this.type = type; this.x = x; this.y = y; this.thread = thread; this.kind = kind; }
}

class StitchPlan {
  ArrayList<Cmd> cmds = new ArrayList<Cmd>();
  ArrayList<EmbThread> threads;
  IntList spools = new IntList();     // thread index of each colour block, in sewing order
  ArrayList<IntList> spoolObjs = new ArrayList<IntList>();   // the design objects sewn in each colour block
  ArrayList<String> problems = new ArrayList<String>();   // anything here blocks export
  int travelsHidden;       // cuts avoided by hidden travel (MACHINE > Fewer thread cuts)
  StitchPlan(Design d) { threads = d.threads; }
}

class Planner {
  float connect = P.f("m.connect"), trimLen = P.f("m.trim"), lockLen = P.f("m.locklen");
  float maxStitch = P.f("m.maxstitch"), minStitch = P.f("m.minstitch");
  boolean lock = P.b("m.lock");
  ArrayList<Cmd> raw = new ArrayList<Cmd>();
  PVector last = new PVector(0, 0), prev = null;   // last and second-to-last needle points
  int thread = -1;
  boolean sewing = false;

  void noteObj(StitchPlan pl, int obj) {
    if (pl.spoolObjs.isEmpty()) return;
    IntList l = pl.spoolObjs.get(pl.spoolObjs.size() - 1);
    if (!l.hasValue(obj)) l.append(obj);
  }

  StitchPlan plan(Design d) {
    ArrayList<StitchBlock> blocks = new ArrayList<StitchBlock>();
    for (int i = 0; i < d.objects.size(); i++) {
      EmbObject o = d.objects.get(i);
      if (o.off) continue;
      long ts0 = System.nanoTime();
      ArrayList<StitchBlock> sb = o.stitch();
      float dt = (System.nanoTime() - ts0) / 1e6f;
      timeStitch += dt;
      String kind = o.getClass().getSimpleName() + (o instanceof FillObject ? " mode " + ((FillObject) o).st.mode + (((FillObject) o).threadB >= 0 ? " blend" : "") : "");
      timeByKind.put(kind, (timeByKind.containsKey(kind) ? timeByKind.get(kind) : 0) + dt);
      for (StitchBlock b : sb) {
        if (b.pts.size() < 2) continue;
        b.obj = i; b.layer = o.layer; b.weight = o.weight();
        blocks.add(b);
      }
    }
    StitchPlan pl = new StitchPlan(d);
    // A NaN or infinite coordinate would otherwise turn into a stitch to the hoop centre.
    int bad = 0;
    for (int i = blocks.size() - 1; i >= 0; i--) {
      boolean ok = true;
      for (PVector p : blocks.get(i).pts) if (!Float.isFinite(p.x) || !Float.isFinite(p.y)) ok = false;
      if (!ok) { blocks.remove(i); bad++; }
    }
    if (bad > 0) pl.problems.add(bad + L(" stitch block(s) had invalid coordinates and were left out"));
    blocks = order(blocks);
    // MACHINE > Fewer thread cuts: what is still to be sewn, to hide travel under it
    CoverGrid cover = P.b("m.fewtrims") && !blocks.isEmpty() ? new CoverGrid(blocks, d.threads) : null;
    int lastObj = -1;
    for (StitchBlock b : blocks) {
      // (this block still counts as cover until it is sewn: it covers a travel that ends at its start)

      curWeight = b.weight;
      PVector s = b.pts.get(0);
      // a stop asked for before this object: a colour change to the same thread
      boolean stopHere = sewing && b.obj != lastObj && d.objects.get(b.obj).stopBefore;
      lastObj = b.obj;
      curObj = b.obj;
      boolean newThread = b.thread != thread || stopHere;
      float gap = PVector.dist(last, s);
      if (sewing && !newThread && (b.join || gap <= connect)) {
        for (PVector p : b.pts) sew(p, b.thread, b.kind);
        noteObj(pl, b.obj);
        if (cover != null) cover.mark(b, -1);
        continue;
      }
      // a cut (or a loose jump) avoided: travel hidden under what is still to be sewn
      if (cover != null && sewing && !newThread && gap > connect) {
        ArrayList<PVector> route = cover.route(last, s, thread);
        if (route != null) {
          for (PVector p : runStitch(route, min(2.5f, maxStitch))) sew(p, thread, K_TRAVEL);
          for (PVector p : b.pts) sew(p, b.thread, b.kind);
          noteObj(pl, b.obj);
          pl.travelsHidden++;
          cover.mark(b, -1);
          continue;
        }
      }
      // Knots only where the thread is cut (a colour change or a trim); over a
      // short jump the thread stays attached and needs none.
      boolean cut = !sewing || newThread || gap > trimLen;
      if (sewing) {
        if (cut) tieOff();
        if (newThread) raw.add(new Cmd(C_COLOR, last.x, last.y, b.thread, 0));
        else if (gap > trimLen) raw.add(new Cmd(C_TRIM, last.x, last.y, thread, 0));
      }
      if (newThread) { pl.spools.append(b.thread); pl.spoolObjs.add(new IntList()); }
      noteObj(pl, b.obj);
      thread = b.thread;
      raw.add(new Cmd(C_JUMP, s.x, s.y, thread, 0));
      last = s.copy(); prev = null; sewing = true;
      // Tie-in: a tiny forward-and-back stitch so the thread end cannot pull out.
      if (lock && cut) {
        PVector q = towards(s, b.pts.get(1));
        sew(s, thread, K_LOCK); sew(q, thread, K_LOCK); sew(s, thread, K_LOCK);
      }
      for (PVector p : b.pts) sew(p, thread, b.kind);
      if (cover != null) cover.mark(b, -1);
    }
    if (sewing) tieOff();
    // MACHINE > Finish at the centre: the hoop goes back to the middle (ready for the next piece)
    if (P.b("m.endcentre") && last != null && last.mag() > 0.5f) { raw.add(new Cmd(C_JUMP, 0, 0, max(thread, 0), 0)); last = new PVector(0, 0); }
    raw.add(new Cmd(C_END, last.x, last.y, max(thread, 0), 0));
    pl.cmds = clean(raw);
    return pl;
  }

  PVector towards(PVector a, PVector b) {
    float d = PVector.dist(a, b);
    return d < 1e-4f ? a.copy() : PVector.lerp(a, b, min(lockLen, d * 0.9f) / d);
  }

  float curWeight = 0.38f;
  int curObj = -1;
  void sew(PVector p, int th, int kind) {
    Cmd c = new Cmd(C_STITCH, p.x, p.y, th, kind);
    c.weight = curWeight;
    c.obj = curObj;
    raw.add(c);
    if (PVector.dist(p, last) > 1e-3f) prev = last;
    last = p.copy();
  }

  void tieOff() {
    if (!lock || prev == null) return;
    PVector end = last.copy(), q = towards(end, prev);
    sew(q, thread, K_LOCK);
    sew(end, thread, K_LOCK);
  }

  // Sewing order. Layers always go bottom to top. Inside a layer, blocks are
  // grouped by thread to save spool changes, and whole objects may be reordered
  // to shorten the travel between them.
  int seqBucket(int key) { return key < -100000 ? 0 : key >= 900000 ? 3 : key >= 400000 ? 2 : 1; }
  ArrayList<StitchBlock> order(ArrayList<StitchBlock> blocks) {
    if (!P.b("m.group")) {
      // no grouping: drawing order, except "sew it first", "sew it last" and 3D puff (stable)
      ArrayList<StitchBlock> s = new ArrayList<StitchBlock>(blocks);
      Collections.sort(s, (x, y) -> Integer.compare(seqBucket(x.layer), seqBucket(y.layer)));
      return s;
    }
    boolean optimize = P.b("m.optimize");
    TreeMap<Integer, ArrayList<StitchBlock>> byLayer = new TreeMap<Integer, ArrayList<StitchBlock>>();
    for (StitchBlock b : blocks) {
      if (!byLayer.containsKey(b.layer)) byLayer.put(b.layer, new ArrayList<StitchBlock>());
      byLayer.get(b.layer).add(b);
    }
    ArrayList<StitchBlock> out = new ArrayList<StitchBlock>();
    int lastThread = -1;
    PVector at = new PVector(0, 0);
    for (ArrayList<StitchBlock> layer : byLayer.values()) {
      IntList threadOrder = new IntList();
      for (StitchBlock b : layer) if (!threadOrder.hasValue(b.thread)) threadOrder.append(b.thread);
      // An object that uses two threads (a blend) fixes their order: its first
      // thread must be sewn before its second.
      boolean multi = false;
      for (int i = 1; i < layer.size(); i++) if (layer.get(i).obj == layer.get(i - 1).obj && layer.get(i).thread != layer.get(i - 1).thread) multi = true;
      if (!multi && threadOrder.hasValue(lastThread)) {      // keep sewing with the spool already on the machine
        threadOrder.removeValue(lastThread);
        threadOrder.insert(0, lastThread);
      }
      boolean consistent = true;
      for (int i = 1; i < layer.size(); i++) {
        StitchBlock p = layer.get(i - 1), q = layer.get(i);
        if (p.obj == q.obj && threadOrder.index(q.thread) < threadOrder.index(p.thread)) consistent = false;
      }
      if (!consistent) {       // two blends disagree: sew this layer object by object
        out.addAll(layer);
        ArrayList<PVector> lp = layer.get(layer.size() - 1).pts;
        at = lp.get(lp.size() - 1);
        lastThread = layer.get(layer.size() - 1).thread;
        continue;
      }
      for (int th : threadOrder) {
        ArrayList<ArrayList<StitchBlock>> groups = new ArrayList<ArrayList<StitchBlock>>();
        int lastObj = -1;
        for (StitchBlock b : layer) {
          if (b.thread != th) continue;
          if (b.obj != lastObj) groups.add(new ArrayList<StitchBlock>());
          groups.get(groups.size() - 1).add(b);
          lastObj = b.obj;
        }
        while (!groups.isEmpty()) {
          int bi = 0;
          float bd = Float.MAX_VALUE;
          boolean flip = false;
          if (optimize) for (int i = 0; i < groups.size(); i++) {
            ArrayList<StitchBlock> gi = groups.get(i);
            float dd = PVector.dist(at, gi.get(0).pts.get(0));
            if (dd < bd) { bd = dd; bi = i; flip = false; }
            // a lone running line may be sewn from its other end
            if (gi.size() == 1 && gi.get(0).reversible) {
              ArrayList<PVector> pp = gi.get(0).pts;
              float de = PVector.dist(at, pp.get(pp.size() - 1));
              if (de < bd) { bd = de; bi = i; flip = true; }
            }
          }
          ArrayList<StitchBlock> g = groups.remove(bi);
          if (flip) Collections.reverse(g.get(0).pts);
          out.addAll(g);
          ArrayList<PVector> lp = g.get(g.size() - 1).pts;
          at = lp.get(lp.size() - 1);
        }
        lastThread = th;
      }
    }
    return out;
  }

  // Snap to the machine grid (0.1 mm), drop stitches too short to form, split
  // stitches too long to sew. Tie stitches are never dropped.
  ArrayList<Cmd> clean(ArrayList<Cmd> in) {
    ArrayList<Cmd> out = new ArrayList<Cmd>();
    float cx = 0, cy = 0;
    for (int i = 0; i < in.size(); i++) {
      Cmd c = in.get(i);
      float x = round(c.x * 10) / 10.0f, y = round(c.y * 10) / 10.0f;
      if (c.type != C_STITCH) {
        out.add(new Cmd(c.type, x, y, c.thread, c.kind));
        if (c.type == C_JUMP) { cx = x; cy = y; }
        continue;
      }
      float d = dist(cx, cy, x, y);
      boolean prevStitch = !out.isEmpty() && out.get(out.size() - 1).type == C_STITCH;
      boolean nextStitch = i + 1 < in.size() && in.get(i + 1).type == C_STITCH;
      if (prevStitch && d < 0.05f) continue;
      if (prevStitch && nextStitch && d < minStitch && c.kind != K_LOCK && in.get(i + 1).kind != K_LOCK) continue;
      int n = max(1, ceil(d / maxStitch - 1e-3f));
      for (int k = 1; k <= n; k++) {
        float px = round(lerp(cx, x, k / (float) n) * 10) / 10.0f, py = round(lerp(cy, y, k / (float) n) * 10) / 10.0f;
        Cmd nc = new Cmd(C_STITCH, px, py, c.thread, c.kind);
        nc.weight = c.weight;
        nc.obj = c.obj;
        out.add(nc);
      }
      cx = x; cy = y;
    }
    return out;
  }
}

// ---- Validator ---------------------------------------------------------------
class Report {
  boolean outsideHoop;
  ArrayList<String> lines = new ArrayList<String>(), warnings = new ArrayList<String>();
  int[][] heat;        // needle penetrations per 1 mm cell
  float[][] stack;     // thread length per area (mm/mm2) in 0.5 mm cells, blurred
  int hw, hh;          // half hoop size in mm (or half the design, when it is larger: a tapestry)
  float cs = 2;        // stack cells per mm (fewer on a very large design)
  int stitches, jumps, trims, colours, hotCells;
  float seconds;     // estimated time to embroider
  float minX, minY, maxX, maxY, longest;

  float stackAt(float x, float y) {
    int i = constrain(floor((x + hw) * cs), 0, stack.length - 1), j = constrain(floor((y + hh) * cs), 0, stack[0].length - 1);
    return stack[i][j];
  }
}

class Validator {
  boolean large = tapOn();      // a tapestry: the whole design may be larger than the hoop (each part is checked on its own)
  Report check(StitchPlan pl, Hoop hoop) {
    Report r = new Report();
    r.hw = ceil(hoop.w / 2); r.hh = ceil(hoop.h / 2);
    // a design larger than the hoop (a tapestry): the maps cover all of it
    for (Cmd c : pl.cmds) if (c.type == C_STITCH && Float.isFinite(c.x) && Float.isFinite(c.y)) { r.hw = max(r.hw, ceil(abs(c.x)) + 1); r.hh = max(r.hh, ceil(abs(c.y)) + 1); }
    r.cs = min(2, 1200.0f / max(r.hw, r.hh));
    r.heat = new int[r.hw * 2][r.hh * 2];
    float[][] st = new float[max(1, ceil(r.hw * 2 * r.cs))][max(1, ceil(r.hh * 2 * r.cs))];
    r.minX = r.minY = Float.MAX_VALUE; r.maxX = r.maxY = -Float.MAX_VALUE;
    float[] threadLen = new float[pl.threads.size()];
    int[] kinds = new int[5];
    float px = 0, py = 0;
    boolean down = false;
    for (Cmd c : pl.cmds) {
      if (c.type == C_JUMP) { r.jumps++; down = false; }
      else if (c.type == C_TRIM) r.trims++;
      else if (c.type == C_COLOR) r.colours++;
      else if (c.type == C_STITCH) {
        r.stitches++; kinds[c.kind]++;
        r.minX = min(r.minX, c.x); r.maxX = max(r.maxX, c.x);
        r.minY = min(r.minY, c.y); r.maxY = max(r.maxY, c.y);
        int hi = floor(c.x + r.hw), hj = floor(c.y + r.hh);
        if (hi >= 0 && hj >= 0 && hi < r.heat.length && hj < r.heat[0].length) r.heat[hi][hj]++;
        if (down) {
          float d = dist(px, py, c.x, c.y);
          r.longest = max(r.longest, d);
          threadLen[c.thread] += d;
          int n = max(1, ceil(d / 0.25f));
          for (int k = 0; k < n; k++) {
            float t = (k + 0.5f) / n;
            int i = floor((lerp(px, c.x, t) + r.hw) * r.cs), j = floor((lerp(py, c.y, t) + r.hh) * r.cs);
            // Underlay is thin and mostly buried, so it counts for less height.
            if (i >= 0 && j >= 0 && i < st.length && j < st[0].length) st[i][j] += (c.kind == K_UNDERLAY ? 0.4f : 1) * d / n * r.cs * r.cs;
          }
        }
        down = true;
      }
      px = c.x; py = c.y;
    }
    r.stack = blur(blur(blur(blur(st))));
    r.colours++;
    int hot = P.i("m.hot");
    for (int[] col : r.heat) for (int v : col) if (v > hot) r.hotCells++;

    float total = 0;
    for (float v : threadLen) total += v;
    r.lines.add(nfc(r.stitches) + L(" stitches   ") + pl.spools.size() + L(" colour blocks   ") + r.trims + L(" trims   ") + r.jumps + L(" jumps"));
    r.lines.add(L("underlay ") + nfc(kinds[K_UNDERLAY]) + L("   padding ") + nfc(kinds[K_PAD]) + L("   top ") + nfc(kinds[K_TOP]) + L("   ties ") + nfc(kinds[K_LOCK]));
    if (r.stitches > 0) r.lines.add(L("size ") + nf(r.maxX - r.minX, 1, 1) + " x " + nf(r.maxY - r.minY, 1, 1) + L(" mm   longest stitch ") + nf(r.longest, 1, 1) + L(" mm   thread used ") + nf(total / 1000, 1, 1) + " m");
    String tl = L("thread");
    for (int s = 0; s < pl.spools.size(); s++) {
      // A spool can appear in several blocks; its total is shown each time.
      tl += "   " + (s + 1) + ": " + pl.threads.get(pl.spools.get(s)).name + " " + nf(threadLen[pl.spools.get(s)] / 1000, 1, 1) + " m";
    }
    r.lines.add(tl);
    r.lines.add(timeEstimate(pl, r));
    if (pl.travelsHidden > 0) r.lines.add(pl.travelsHidden + L(" thread cuts avoided: the needle travels hidden under stitches sewn later"));
    boolean[] usedW = new boolean[4];
    for (Cmd c : pl.cmds) if (c.type == C_STITCH) usedW[weightIndex(c.weight)] = true;
    String wl = "";
    for (int i = 0; i < 4; i++) if (usedW[i]) wl += (wl.length() > 0 ? ",  " : "") + L("%s thread: needle ").replace("%s", WEIGHT_NAME[i]) + NEEDLE[i];
    if (wl.length() > 0) r.lines.add(wl);
    if (fabricType() > 0) r.lines.add(L("fabric: ") + L(P.get("fabric.type").opts[fabricType()]) + "   ·   " + L("backing: ") + L(FAB_BACKING[fabricType()]));

    float m = 0.05f;
    if (r.stitches > 0 && !large && (r.minX < -hoop.w / 2 - m || r.maxX > hoop.w / 2 + m || r.minY < -hoop.h / 2 - m || r.maxY > hoop.h / 2 + m))
      r.outsideHoop = true;
    if (r.outsideHoop) r.warnings.add(L("Design leaves the %s sewing field").replace("%s", hoop.name));
    for (String p : pl.problems) r.warnings.add(p);
    if (r.hotCells > 0) r.warnings.add(r.hotCells + L(" mm2 above ") + hot + L(" needle points/mm2 (see Density view)"));
    if (r.stitches > 150000 && !large) r.warnings.add(L("Very high stitch count"));
    if (hoop.h > 200) r.lines.add(L("RE36b: .jef hoop field ") + (P.i("m.jefhoop") == 0 ? "65535" : "4") + L(" (untested); .dst is the fallback"));
    if (hoop.w == 140 && hoop.h == 140) r.lines.add(L("Frame SQ14b: the .jef says 140 x 200 (no code for 140 x 140 is documented); the .dst has none"));
    if (pl.spools.size() > 78) r.warnings.add(L("More colour blocks than a JEF palette can describe"));
    return r;
  }

  float[][] blur(float[][] a) {
    int w = a.length, h = a[0].length;
    float[][] b = new float[w][h];
    for (int i = 0; i < w; i++) for (int j = 0; j < h; j++) {
      float s = 0; int n = 0;
      for (int di = -1; di <= 1; di++) for (int dj = -1; dj <= 1; dj++) {
        int x = i + di, y = j + dj;
        if (x >= 0 && y >= 0 && x < w && y < h) { s += a[x][y]; n++; }
      }
      b[i][j] = s / n;
    }
    return b;
  }
}

// ---- How long it takes ------------------------------------------------------------
// Sewing: each stitch at the machine's speed, long stitches slower (the needle
// bar waits for the hoop to travel). A jump: the hoop moves without sewing.
// A thread cut: the machine stops, trims and starts again. A thread change and
// laying foam: your own time, set in MACHINE. A rough guide: check the time
// your 550E shows and adjust the speed setting to match.
float[] sewingTime(StitchPlan pl) {
  float spm = P.f("m.spm"), sew = 0, jump = 0;
  float px = 0, py = 0;
  int jumps = 0, cuts = 0, changes = 0, foam = 0;
  for (Cmd c : pl.cmds) {
    float d = dist(px, py, c.x, c.y);
    if (c.type == C_STITCH) sew += 60 / spm * (1 + max(0, d - 4) / 8);
    else if (c.type == C_JUMP) { jumps++; jump += 0.25f + d / 120; }
    else if (c.type == C_TRIM) cuts++;
    else if (c.type == C_COLOR) { changes++; if (pl.threads.get(c.thread).name.endsWith("(lay foam)")) foam++; }
    if (c.type == C_STITCH || c.type == C_JUMP) { px = c.x; py = c.y; }
  }
  float cut = cuts * P.f("m.trimsec"), change = changes * P.f("m.colorsec") + foam * 90;
  return new float[] {sew + jump + cut + change, sew, jump, cut, change, jumps, cuts, changes, foam};
}

String minutes(float s) {
  int m = round(s / 60);
  return m >= 60 ? (m / 60) + " h " + nf(m % 60, 2) + " min" : max(m, s > 0 ? 1 : 0) + " min";
}

String timeEstimate(StitchPlan pl, Report r) {
  float[] t = sewingTime(pl);
  r.seconds = t[0];
  String s = L("time about ") + minutes(t[0]) + L(" at ") + P.i("m.spm") + L(" spm:  sewing ") + minutes(t[1]);
  if (t[6] > 0) s += ", " + round(t[6]) + L(" cuts ") + minutes(t[3]);
  if (t[5] > 0) s += ", " + round(t[5]) + L(" jumps ") + minutes(t[2]);
  if (t[7] > 0) s += ", " + round(t[7]) + L(t[7] > 1 ? " thread changes " : " thread change ") + minutes(t[4]) + (t[8] > 0 ? L(" (incl. laying foam)") : "");
  return s;
}
