// ---- Hatched fills ----------------------------------------------------------
// Open line work instead of a solid fill: running-stitch lines far enough apart
// that the fabric shows between them, like pen hatching on a plotter.
//
// FILL > Fill type:
//   3 Hatch: parallel     straight (or wavy, zigzag, scalloped, looped) lines
//   4 Hatch: cross-hatch  two or three sets of parallel lines
//   5 Hatch: concentric   rings following the outline
//   6 Hatch: spiral       one spiral from a centre you place
//   7 Hatch: flow field   evenly spaced lines that follow a noise field
//   8 Hatch: scribble     one wandering line, like a random walk
//   9 Meander (stipple)  one closed meandering line that never crosses itself
//  10 Space-filling curve a Hilbert curve
//
// Shading: when the fill is a blend (an SVG gradient, or a generator's blend),
// the hatch becomes two line sets, thread A and thread B, crossing at
// HATCH > "Cross angle", each keeping its lines only where its density
// (BLEND > density at start / end) is above the line's threshold. Darker or
// denser where the density is higher: an engraving-style gradient.

class HatchStyle {
  int mode = P.i("fill.mode");
  float spacing = max(0.3f, P.f("hatch.spacing") / densityFactor()) * simplifySpacing(0.6f);
  float len = min(max(P.f("hatch.len"), 6), P.f("hatch.len") * simplifySpacing(0.4f));
  int passes = 2 * P.i("hatch.passes") - 1;           // 1, 3 or 5 (bean)
  float patSize = P.f("pat.size");                     // pattern fills (Patterns.pde)
  int patRings = P.i("pat.rings");
  float angle = radians(P.f("fill.angle"));
  float cross = radians(P.f("hatch.cross"));
  float sweep=P.f("fan.sweep"),core=P.f("fan.core"),pitch=P.f("tile.pitch"),shift=P.f("tile.shift")/100;
  int repeat=P.i("tile.unit");
  boolean mirror=P.b("tile.mirror");
  float[] guide=guideValues();
  int layers = P.i("hatch.layers");
  int wave = P.i("hatch.wave");
  float amp = P.f("hatch.amp"), wl = max(0.5f, P.f("hatch.wl")), jitter = P.f("hatch.jitter");
  float noiseScale = max(1, P.f("hatch.noise")), turb = P.f("hatch.turb");
  float cx = P.f("hatch.cx") / 100, cy = P.f("hatch.cy") / 100;
  float connect = P.f("hatch.connect"), inset = P.f("hatch.inset"), minLen = P.f("hatch.minlen");
  float edgeTravel = P.f("hatch.edgetravel");
  float aStart = P.f("blend.astart") / 100, aEnd = P.f("blend.aend") / 100, bStart = P.f("blend.bstart") / 100, bEnd = P.f("blend.bend") / 100;
  boolean fadeToFabric = P.b("blend.fabric");
  int pattern = P.i("blend.pattern"), period = P.i("blend.period");
  long seed = P.i("gen.seed") * 7919L + (hatchCounter++);
  ScalarField direction;     // flow field: an angle field to follow instead of noise
  float scMin = P.f("scatter.minlen"), scMax = P.f("scatter.maxlen"), scLenRand = P.f("scatter.lenrand") / 100;
  float scAngleRand = radians(P.f("scatter.anglerand")), scDensity = P.f("scatter.density"), scFollow = P.f("scatter.follow") / 100;
  float scGamma = P.f("scatter.gamma"), scSpill = P.f("scatter.spill");
  boolean scInvert = P.b("scatter.invert");
  float furLen = P.f("fur.len"), furRand = P.f("fur.rand") / 100, furStep = max(0.1f, P.f("fur.step") / densityFactor() * weightFactor()) * simplifySpacing(0.6f);
  boolean furBase = P.b("fur.base");
  float lsSpacing = max(0.15f, P.f("fill.spacing") / densityFactor() * weightFactor()) * simplifySpacing(0.6f);
  float lsLen = P.f("ls.len"), lsLongShort = P.f("ls.longshort") / 100, lsRand = P.f("ls.rand"), lsShapeRand = P.f("ls.shaperand") / 100;
  int lsLight = P.i("ls.light");
  float furBaseGap = max(0.3f, P.f("fur.basegap") / densityFactor()) * simplifySpacing(0.6f);
  float furSpread = radians(P.f("fur.spread")), furOverlap = P.f("fur.overlap") / 100;
  int furStyle = P.i("fur.style");                  // 0 flowing hairs, 1 rows (ragged edge)
  float furSpill = P.f("fur.spill"), furCurl = radians(P.f("fur.curl"));
}
int hatchCounter = 0;

class HatchObject extends EmbObject {
  ArrayList<ArrayList<PVector>> rings, clip;
  HatchStyle st;
  int threadB = -1;
  int[] tones;
  PVector lightDir;
  ScalarField field;
  Random rng;
  // brightness (0 dark .. 1 light) at the two ends of the blend, for scattered strokes
  float toneA = 1, toneB = 0;

  HatchObject(ArrayList<ArrayList<PVector>> rings, int thread, HatchStyle st) { this.rings = rings; this.thread = thread; this.st = st; }

  ArrayList<StitchBlock> stitch() {
    rng = new Random(st.seed);
    clip = st.inset > 0.01f ? offsetRings(rings, -st.inset) : rings;
    if (clip.isEmpty()) clip = rings;
    ArrayList<StitchBlock> out = new ArrayList<StitchBlock>();
    if (st.mode == 14) { motifs(out); return out; }
    if (st.mode == 15) { floral(out); return out; }
    if (st.mode == 16) { fur(out); return out; }
    if (st.mode == 17) { longShort(out); return out; }
    if (st.mode >= 21 && st.mode <= 24) {           // pebbles, sashiko, scales, Truchet
      float keepLen = st.len;
      if (st.mode != 22) st.len = min(st.len, 1.2f);   // round shapes stay round (sashiko's straight dashes keep the set length)
      try { sew(out, patternLines(this), thread); } finally { st.len = keepLen; }
      return out;
    }
    if (st.mode == 11 || st.mode == 12) { scatter(out); return out; }
    if (field == null || threadB < 0) {
      sew(out, lines(st.angle, 0), thread);
      return out;
    }
    // shading: A at the hatch angle, B crossing it (or between A's lines at 0)
    boolean interleave = st.cross < radians(1);
    ArrayList<HLine> a = shade(lines(st.angle, 0), true, interleave);
    sew(out, a, thread);
    if (!st.fadeToFabric) sew(out, shade(lines(st.angle + (interleave ? 0 : st.cross), interleave ? 0.5f : 0.25f), false, interleave), threadB);
    return out;
  }

  // brightness 0..1 at a point (after the tone curve, inverted if asked)
  float tone(float x, float y) {
    float t = field == null ? toneA : lerp(toneA, toneB, constrain(field.at(x, y), 0, 1));
    t = pow(constrain(t, 0, 1), st.scGamma);
    return st.scInvert ? 1 - t : t;
  }
  float strokeLen(float t) {
    float L = lerp(st.scMin, st.scMax, t) * (1 + st.scLenRand * (rng.nextFloat() * 2 - 1));
    return constrain(L, 0.5f, 12);
  }
  float strokeAngle() { return st.angle + st.scAngleRand * (rng.nextFloat() * 2 - 1); }
  float densityAt(float t) { return lerp(1, t, st.scFollow); }

  void scatter(ArrayList<StitchBlock> out) {
    ArrayList<ArrayList<PVector>> dom = st.scSpill > 0.01f ? offsetRings(rings, st.scSpill) : clip;
    if (dom.isEmpty()) return;
    // the thread: the light end's (or the dark end's when inverted)
    int th = threadB >= 0 && field != null && ((toneB > toneA) != st.scInvert) ? threadB : thread;
    // how many strokes: area x density, weighted by the light over the shape
    float[] b = rotatedBounds(0);
    float sum = 0; int inside = 0;
    for (int k = 0; k < 600; k++) {
      float x = lerp(b[0], b[2], rng.nextFloat()), y = lerp(b[1], b[3], rng.nextFloat());
      if (insideRings(dom, x, y)) { sum += densityAt(tone(x, y)); inside++; }
    }
    if (inside == 0) return;
    int n = max(1, round(areaOf(dom) / 100 * st.scDensity * sum / inside));
    if (st.mode == 12) { separate(out, dom, n, th); return; }
    // continuous: stroke positions are placed as for separate strokes, ordered
    // nearest first, and one thread runs through them: each stitch is a stroke
    // with its own random angle, drifting towards the next position, so the
    // strokes spread like the separate ones but need no jump.
    ArrayList<PVector> targets = new ArrayList<PVector>();
    for (int tries = 0; targets.size() < n / 2 + 1 && tries < n * 40; tries++) {
      float x = lerp(b[0], b[2], rng.nextFloat()), y = lerp(b[1], b[3], rng.nextFloat());
      if (insideRings(dom, x, y) && rng.nextFloat() < densityAt(tone(x, y))) targets.add(new PVector(x, y));
    }
    if (targets.isEmpty()) return;
    ArrayList<PVector> pts = new ArrayList<PVector>();
    PVector p = targets.remove(0);
    pts.add(p);
    while (!targets.isEmpty()) {
      int bi = 0; float bd = Float.MAX_VALUE;
      for (int i = 0; i < targets.size(); i++) { float dd = PVector.dist(p, targets.get(i)); if (dd < bd) { bd = dd; bi = i; } }
      PVector t = targets.remove(bi);
      for (int step = 0; step < 6; step++) {
        float L = strokeLen(tone(p.x, p.y));
        PVector to = PVector.sub(t, p);
        if (to.mag() < L * 0.6f && step > 0) break;
        float a = strokeAngle();
        // the random direction, pulled towards the next position
        PVector dir = new PVector(cos(a), sin(a));
        if (to.magSq() > 1e-6f) dir.add(to.normalize().mult(0.9f));
        if (dir.magSq() < 1e-6f) dir.set(cos(a), sin(a));
        dir.setMag(L);
        PVector q = PVector.add(p, dir);
        if (!insideRings(dom, q.x, q.y)) { q = PVector.add(p, PVector.sub(t, p).limit(L)); if (!insideRings(dom, q.x, q.y)) break; }
        pts.add(q); p = q;
      }
    }
    StitchBlock blk = new StitchBlock(th, K_TOP, pts);
    blk.reversible = true;
    out.add(blk);
  }

  // separate strokes: placed where the density says, sewn nearest first
  void separate(ArrayList<StitchBlock> out, ArrayList<ArrayList<PVector>> dom, int n, int th) {
    float[] b = rotatedBounds(0);
    ArrayList<PVector[]> strokes = new ArrayList<PVector[]>();
    for (int tries = 0; strokes.size() < n && tries < n * 40; tries++) {
      float x = lerp(b[0], b[2], rng.nextFloat()), y = lerp(b[1], b[3], rng.nextFloat());
      if (!insideRings(dom, x, y)) continue;
      float t = tone(x, y);
      if (rng.nextFloat() > densityAt(t)) continue;
      float L = strokeLen(t), a = strokeAngle();
      PVector p = new PVector(x - L / 2 * cos(a), y - L / 2 * sin(a)), q = new PVector(x + L / 2 * cos(a), y + L / 2 * sin(a));
      strokes.add(new PVector[] {p, q});
    }
    PVector at = new PVector(b[0], b[1]);
    while (!strokes.isEmpty()) {
      int bi = 0; boolean flip = false; float bd = Float.MAX_VALUE;
      for (int i = 0; i < strokes.size(); i++) {
        float d0 = PVector.dist(at, strokes.get(i)[0]), d1 = PVector.dist(at, strokes.get(i)[1]);
        if (d0 < bd) { bd = d0; bi = i; flip = false; }
        if (d1 < bd) { bd = d1; bi = i; flip = true; }
      }
      PVector[] s = strokes.remove(bi);
      ArrayList<PVector> pts = new ArrayList<PVector>();
      pts.add(flip ? s[1] : s[0]); pts.add(flip ? s[0] : s[1]);
      out.add(new StitchBlock(th, K_TOP, pts));
      at = pts.get(1);
    }
  }

  // ---- shading: keep each line where its thread's density beats its threshold
  ArrayList<HLine> shade(ArrayList<HLine> in, boolean isA, boolean complementary) {
    ArrayList<HLine> out = new ArrayList<HLine>();
    for (HLine l : in) {
      float uA = threshold(l.idx), u = isA ? uA : (complementary ? 1 - uA : threshold(l.idx + 7919));
      ArrayList<PVector> d = resample(l.pts, 0.5f), cur = null;
      for (PVector p : d) {
        float s = constrain(field.at(p.x, p.y), 0, 1);
        float dens = isA ? lerp(st.aStart, st.aEnd, s) : lerp(st.bStart, st.bEnd, s);
        if (dens > u) { if (cur == null) cur = new ArrayList<PVector>(); cur.add(p); }
        else if (cur != null) { out.add(new HLine(cur, l.idx)); cur = null; }
      }
      if (cur != null) out.add(new HLine(cur, l.idx));
    }
    return out;
  }
  float threshold(int i) {
    int per = max(2, st.period);
    switch (st.pattern) {
      case 1: return frac(sin(i * 12.9898f + 78.233f) * 43758.5453f);
      case 2: return (Integer.reverse(Math.floorMod(i, 256)) >>> 24) / 256.0f + 1 / 512.0f;
      case 3: return (Math.floorMod(i, per) + 0.5f) / per;
      case 4: return 0.5f + 0.48f * sin(TWO_PI * i / per);
      default: return frac(0.5f + i * 0.618034f);
    }
  }

  // ---- the line generators (phase shifts a second set between the first's lines)
  ArrayList<HLine> lines(float ang, float phase) {
    ArrayList<HLine> raw = new ArrayList<HLine>();
    switch (st.mode) {
      case 4:
        for (int k = 0; k < max(2, st.layers); k++) for (HLine l : parallel(ang + k * st.cross, phase)) { l.idx += k * 100000; raw.add(l); }
        break;
      case 5: raw = concentric(phase); break;
      case 6: raw = spiral(phase); break;
      case 7: raw = flow(ang, phase); break;
      case 8: raw = chunks(scribble(), 25); break;
      case 9: raw = chunks(meander(), 25); break;
      case 18: raw=fan(ang,phase); break;
      case 19: raw=repeats(ang,phase); break;
      case 10: raw = chunks(hilbert(phase), 25); break;
      default: raw = parallel(ang, phase);
    }
    ArrayList<HLine> out = new ArrayList<HLine>();
    for (HLine l : raw) for (ArrayList<PVector> piece : clipToShape(l.pts)) if (polyLen(piece) >= max(0.6f, st.minLen)) out.add(new HLine(piece, l.idx));
    return out;
  }

  float[] rotatedBounds(float ang) {
    float c = cos(ang), s = sin(ang), x0 = Float.MAX_VALUE, y0 = Float.MAX_VALUE, x1 = -Float.MAX_VALUE, y1 = -Float.MAX_VALUE;
    for (ArrayList<PVector> r : clip) for (PVector p : r) {
      float x = p.x * c + p.y * s, y = -p.x * s + p.y * c;
      x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y);
    }
    return new float[] {x0, y0, x1, y1};
  }

  // Nested sets of rays begin at increasing radii. Keep the centre clear.
  ArrayList<HLine> fan(float ang, float phase) {
    ArrayList<HLine> out=new ArrayList<HLine>();
    PVector origin=centre();
    float radius=0;
    for(ArrayList<PVector> ring:clip) for(PVector p:ring) radius=max(radius,PVector.dist(origin,p));
    float sweep=radians(st.sweep);
    int n=1;
    while(n<4096 && n*1.5f<radius*sweep/st.spacing) n*=2;
    for(int k=0;k<n;k++) {
      int level=k==0?1:n/Integer.lowestOneBit(k);
      float start=max(st.core,level*st.spacing*0.56f/sweep);
      if(start>=radius) continue;
      float a=ang-sweep/2+(k+phase)*sweep/n;
      ArrayList<PVector> ray=new ArrayList<PVector>();
      ray.add(new PVector(origin.x+start*cos(a),origin.y+start*sin(a)));
      ray.add(new PVector(origin.x+radius*cos(a),origin.y+radius*sin(a)));
      out.add(new HLine(ray,k));
    }
    return out;
  }

  // A repeat uses hoop coordinates so adjacent shapes share the same grid.
  ArrayList<HLine> repeats(float ang,float phase) {
    ArrayList<HLine> out=new ArrayList<HLine>();
    float[] b=rotatedBounds(ang);
    float c=cos(ang),s=sin(ang), pitch=st.pitch, dy=pitch+st.spacing;
    ArrayList<ArrayList<PVector>> unit=repeatUnit(st.repeat);
    int row0=floor(b[1]/dy)-1,row1=ceil(b[3]/dy)+1;
    for(int row=row0;row<=row1;row++) {
      float shift=(row&1)*st.shift+phase;
      int lo=floor(b[0]/pitch-shift)-1,hi=ceil(b[2]/pitch-shift)+1;
      for(int index=lo;index<=hi;index++) {
        int col=(row&1)==0?index:hi-(index-lo);
        float x=(col+shift)*pitch,y=(row+phase)*dy;
        if(x+pitch<b[0] || x>b[2] || y+pitch<b[1] || y>b[3]) continue;
        for(ArrayList<PVector> path:unit) {
          ArrayList<PVector> pts=new ArrayList<PVector>();
          for(PVector p:path) {
            float u=x+pitch*(st.mirror && (col&1)==1?1-p.x:p.x),v=y+pitch*p.y;
            pts.add(new PVector(c*u-s*v,s*u+c*v));
          }
          out.add(new HLine(pts,row*7919+col));
        }
      }
    }
    return out;
  }

  // Straight or shaped lines. Rows sit on a global lattice (like tatami) so that
  // neighbouring shapes line up.
  ArrayList<HLine> parallel(float ang, float phase) {
    ArrayList<HLine> out = new ArrayList<HLine>();
    float[] b = rotatedBounds(ang);
    float c = cos(ang), s = sin(ang), m = st.mode==20?28:st.amp + 1;
    for (int k = floor((b[1] - m) / st.spacing) - 1; k <= ceil((b[3] + m) / st.spacing) + 1; k++) {
      float y = (k + 0.5f + phase) * st.spacing + (st.jitter > 0 ? (rng.nextFloat() - 0.5f) * st.spacing * st.jitter : 0);
      ArrayList<PVector> pts = new ArrayList<PVector>();
      for (float x = b[0] - m; x <= b[2] + m; x += 0.3f) {
        float u = x / st.wl, px = x, py = y;
        if(st.mode==20) py+=guideAt((x-b[0])/max(.001f,b[2]-b[0]),st.guide);
        else switch (st.wave) {
          case 1: py += st.amp * sin(TWO_PI * u); break;                          // sine
          case 2: py += st.amp * (2 * abs(2 * frac(u) - 1) - 1); break;           // zigzag
          case 3: py += st.amp * (frac(u) < 0.5f ? 1 : -1); break;                // square
          case 4: py += st.amp * (1 - 2 * abs(sin(PI * u))); break;               // scallops
          case 5: px += st.amp * sin(TWO_PI * u); py += st.amp * cos(TWO_PI * u); break;   // loops
        }
        pts.add(new PVector(px * c - py * s, px * s + py * c));
      }
      out.add(new HLine(pts, k));
    }
    return out;
  }

  ArrayList<HLine> concentric(float phase) {
    ArrayList<HLine> out = new ArrayList<HLine>();
    for (int k = 0; k < 2000; k++) {
      ArrayList<ArrayList<PVector>> rs = offsetRings(clip, -(k + 0.5f + phase) * st.spacing);
      if (rs.isEmpty()) break;
      for (ArrayList<PVector> r : rs) out.add(new HLine(closedCopy(r), k));
    }
    return out;
  }

  PVector centre() {
    float x0 = Float.MAX_VALUE, y0 = Float.MAX_VALUE, x1 = -Float.MAX_VALUE, y1 = -Float.MAX_VALUE;
    for (ArrayList<PVector> r : clip) for (PVector p : r) { x0 = min(x0, p.x); x1 = max(x1, p.x); y0 = min(y0, p.y); y1 = max(y1, p.y); }
    return new PVector((x0 + x1) / 2 + st.cx * (x1 - x0) / 2, (y0 + y1) / 2 + st.cy * (y1 - y0) / 2);
  }

  // Archimedean spiral; each turn is one "line" for shading.
  ArrayList<HLine> spiral(float phase) {
    ArrayList<HLine> out = new ArrayList<HLine>();
    PVector c = centre();
    float rMax = 0;
    for (ArrayList<PVector> r : clip) for (PVector p : r) rMax = max(rMax, PVector.dist(p, c));
    ArrayList<PVector> cur = new ArrayList<PVector>();
    int turn = 0;
    for (float phi = 0; st.spacing * phi / TWO_PI < rMax + st.spacing; ) {
      float r = st.spacing * (phi / TWO_PI + phase);
      cur.add(new PVector(c.x + r * cos(phi), c.y + r * sin(phi)));
      phi += 0.4f / max(r, 0.4f);
      if (floor(phi / TWO_PI) > turn) { out.add(new HLine(cur, turn)); cur = new ArrayList<PVector>(); cur.add(out.get(out.size() - 1).pts.get(out.get(out.size() - 1).pts.size() - 1)); turn++; }
    }
    if (cur.size() > 1) out.add(new HLine(cur, turn));
    return out;
  }

  // Evenly spaced streamlines of a noise direction field (after Jobard & Lefer):
  // each new line starts from a seed and grows both ways until it leaves the
  // shape or comes closer than half the spacing to a line already drawn.
  ArrayList<HLine> flow(float ang, float phase) {
    ArrayList<HLine> out = new ArrayList<HLine>();
    float[] b = rotatedBounds(0);
    float cell = st.spacing, sep = st.spacing, test = st.spacing * 0.55f, step = 0.4f;
    HashMap<Long, ArrayList<PVector>> grid = new HashMap<Long, ArrayList<PVector>>();
    ArrayList<PVector> seeds = new ArrayList<PVector>();
    for (float y = b[1] + sep * (0.5f + phase); y < b[3]; y += sep) for (float x = b[0] + sep * 0.5f; x < b[2]; x += sep) seeds.add(new PVector(x, y));
    Collections.shuffle(seeds, rng);
    float off = st.seed % 1000;
    int idx = 0;
    for (PVector sd : seeds) {
      if (!insideRings(clip, sd.x, sd.y) || near(grid, sd, sep * 0.9f, cell)) continue;
      ArrayList<PVector> fwd = trace(sd, ang, off, step, test, grid, cell, 1), back = trace(sd, ang, off, step, test, grid, cell, -1);
      Collections.reverse(back);
      back.addAll(fwd.subList(1, fwd.size()));
      if (polyLen(back) < sep * 2) continue;
      for (PVector p : back) {
        long key = ((long) floor(p.x / cell) << 32) ^ (floor(p.y / cell) & 0xffffffffL);
        if (!grid.containsKey(key)) grid.put(key, new ArrayList<PVector>());
        grid.get(key).add(p);
      }
      out.add(new HLine(back, idx++));
    }
    return out;
  }
  float flowAngle(float x, float y, float ang, float off) {
    if (st.direction != null) return st.direction.at(x, y);       // e.g. along the contours of an image
    return ang + (noise(x / st.noiseScale + off, y / st.noiseScale + off * 0.7f) - 0.5f) * TWO_PI * st.turb;
  }
  ArrayList<PVector> trace(PVector start, float ang, float off, float step, float test, HashMap<Long, ArrayList<PVector>> grid, float cell, int dir) {
    ArrayList<PVector> pts = new ArrayList<PVector>();
    PVector p = start.copy();
    pts.add(p.copy());
    for (int i = 0; i < 4000; i++) {
      float a = flowAngle(p.x, p.y, ang, off);
      PVector q = new PVector(p.x + dir * step * cos(a), p.y + dir * step * sin(a));
      if (!insideRings(clip, q.x, q.y) || near(grid, q, test, cell)) break;
      pts.add(q);
      p = q;
    }
    return pts;
  }
  boolean near(HashMap<Long, ArrayList<PVector>> grid, PVector p, float r, float cell) {
    int gx = floor(p.x / cell), gy = floor(p.y / cell), n = ceil(r / cell);
    for (int i = gx - n; i <= gx + n; i++) for (int j = gy - n; j <= gy + n; j++) {
      ArrayList<PVector> l = grid.get(((long) i << 32) ^ (j & 0xffffffffL));
      if (l != null) for (PVector q : l) if (PVector.dist(p, q) < r) return true;
    }
    return false;
  }

  // One continuous wandering line about as long as area / spacing.
  ArrayList<PVector> scribble() {
    ArrayList<PVector> pts = new ArrayList<PVector>();
    PVector c = centre();
    if (!insideRings(clip, c.x, c.y)) c = clip.get(0).get(0).copy();
    float total = areaOf(clip) / st.spacing, h = rng.nextFloat() * TWO_PI, step = 0.5f, done = 0;
    PVector p = c.copy();
    pts.add(p.copy());
    while (done < total) {
      h += (float) rng.nextGaussian() * (0.15f + st.turb * 0.5f);
      PVector q = null;
      for (int t = 0; t < 24; t++) {
        PVector cand = new PVector(p.x + step * cos(h), p.y + step * sin(h));
        if (insideRings(clip, cand.x, cand.y)) { q = cand; break; }
        h += PI / 6 + rng.nextFloat() * 0.3f;
      }
      if (q == null) break;
      pts.add(q); p = q; done += step;
    }
    return pts;
  }

  // Meander: a random spanning tree on a grid of cells inside the shape; the
  // line runs round the tree at half a cell, so it is one closed loop that
  // visits every cell and never crosses itself.
  ArrayList<PVector> meander() {
    float s = st.spacing;                     // distance between neighbouring passes
    float[] b = rotatedBounds(0);
    int nx = max(1, floor((b[2] - b[0]) / (2 * s))), ny = max(1, floor((b[3] - b[1]) / (2 * s)));
    float x0 = b[0], y0 = b[1];
    boolean[][] in = new boolean[nx][ny];
    for (int i = 0; i < nx; i++) for (int j = 0; j < ny; j++) {
      boolean ok = true;
      for (int a = 0; a < 2 && ok; a++) for (int c = 0; c < 2 && ok; c++) ok = insideRings(clip, x0 + (2 * i + a + 0.5f) * s, y0 + (2 * j + c + 0.5f) * s);
      in[i][j] = ok;
    }
    // random depth-first spanning forest
    boolean[][] seen = new boolean[nx][ny];
    HashSet<Long> tree = new HashSet<Long>();
    int[][] dirs = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};
    ArrayList<ArrayList<PVector>> loops = new ArrayList<ArrayList<PVector>>();
    for (int si = 0; si < nx; si++) for (int sj = 0; sj < ny; sj++) {
      if (!in[si][sj] || seen[si][sj]) continue;
      ArrayList<int[]> comp = new ArrayList<int[]>();
      ArrayDeque<int[]> stack = new ArrayDeque<int[]>();
      stack.push(new int[] {si, sj});
      seen[si][sj] = true;
      comp.add(new int[] {si, sj});
      while (!stack.isEmpty()) {
        int[] c = stack.peek();
        ArrayList<int[]> free = new ArrayList<int[]>();
        for (int[] d : dirs) {
          int a = c[0] + d[0], e = c[1] + d[1];
          if (a >= 0 && e >= 0 && a < nx && e < ny && in[a][e] && !seen[a][e]) free.add(new int[] {a, e});
        }
        if (free.isEmpty()) { stack.pop(); continue; }
        int[] n = free.get(rng.nextInt(free.size()));
        seen[n[0]][n[1]] = true;
        tree.add(edgeKey(c[0], c[1], n[0], n[1]));
        tree.add(edgeKey(n[0], n[1], c[0], c[1]));
        comp.add(n);
        stack.push(n);
      }
      // the outline of this tree on the doubled grid
      HashMap<Long, ArrayList<Long>> adj = new HashMap<Long, ArrayList<Long>>();
      for (int[] c : comp) {
        int i = c[0], j = c[1];
        long tl = node(2 * i, 2 * j), tr = node(2 * i + 1, 2 * j), bl = node(2 * i, 2 * j + 1), br = node(2 * i + 1, 2 * j + 1);
        boolean right = tree.contains(edgeKey(i, j, i + 1, j)), left = tree.contains(edgeKey(i - 1, j, i, j));
        boolean down = tree.contains(edgeKey(i, j, i, j + 1)), up = tree.contains(edgeKey(i, j - 1, i, j));
        if (!up) link(adj, tl, tr);
        if (!down) link(adj, bl, br);
        if (!left) link(adj, tl, bl);
        if (!right) link(adj, tr, br);
        if (right) { link(adj, tr, node(2 * i + 2, 2 * j)); link(adj, br, node(2 * i + 2, 2 * j + 1)); }
        if (down) { link(adj, bl, node(2 * i, 2 * j + 2)); link(adj, br, node(2 * i + 1, 2 * j + 2)); }
      }
      long start = node(2 * si, 2 * sj), prev = -1, cur = start;
      ArrayList<PVector> loop = new ArrayList<PVector>();
      for (int guard = 0; guard < adj.size() + 2; guard++) {
        int a = (int) (cur >> 32), e = (int) cur;
        float jx = st.jitter > 0 ? (rng.nextFloat() - 0.5f) * s * st.jitter * 0.8f : 0, jy = st.jitter > 0 ? (rng.nextFloat() - 0.5f) * s * st.jitter * 0.8f : 0;
        loop.add(new PVector(x0 + (a + 0.5f) * s + jx, y0 + (e + 0.5f) * s + jy));
        ArrayList<Long> nb = adj.get(cur);
        if (nb == null) break;
        long next = nb.get(0) == prev && nb.size() > 1 ? nb.get(1) : nb.get(0);
        prev = cur; cur = next;
        if (cur == start) break;
      }
      loop.add(loop.get(0).copy());
      loops.add(chaikin(loop, 2, true));
    }
    ArrayList<PVector> all = new ArrayList<PVector>();
    for (ArrayList<PVector> l : loops) all.addAll(l);
    return loops.size() == 1 ? loops.get(0) : all;
  }
  long node(int a, int b) { return ((long) a << 32) | (b & 0xffffffffL); }
  long edgeKey(int a, int b, int c, int d) { return node(a, b) * 31 + node(c, d); }
  void link(HashMap<Long, ArrayList<Long>> adj, long a, long b) {
    if (!adj.containsKey(a)) adj.put(a, new ArrayList<Long>());
    if (!adj.containsKey(b)) adj.put(b, new ArrayList<Long>());
    adj.get(a).add(b); adj.get(b).add(a);
  }

  // Hilbert curve over the shape's bounds.
  ArrayList<PVector> hilbert(float phase) {
    float[] b = rotatedBounds(0);
    int order = 1;
    while ((1 << order) * st.spacing < max(b[2] - b[0], b[3] - b[1]) && order < 9) order++;
    int n = 1 << order;
    float ox = (b[0] + b[2]) / 2 - n * st.spacing / 2 + phase * st.spacing, oy = (b[1] + b[3]) / 2 - n * st.spacing / 2 + phase * st.spacing;
    ArrayList<PVector> pts = new ArrayList<PVector>();
    for (int d = 0; d < n * n; d++) {
      int t = d, x = 0, y = 0;
      for (int s = 1; s < n; s *= 2) {
        int rx = 1 & (t / 2), ry = 1 & (t ^ rx);
        if (ry == 0) { if (rx == 1) { x = s - 1 - x; y = s - 1 - y; } int tmp = x; x = y; y = tmp; }
        x += s * rx; y += s * ry; t /= 4;
      }
      pts.add(new PVector(ox + (x + 0.5f) * st.spacing, oy + (y + 0.5f) * st.spacing));
    }
    return pts;
  }

  // ---- shared helpers
  ArrayList<HLine> chunks(ArrayList<PVector> line, float len) {
    ArrayList<HLine> out = new ArrayList<HLine>();
    ArrayList<PVector> cur = new ArrayList<PVector>();
    float acc = 0;
    int idx = 0;
    for (int i = 0; i < line.size(); i++) {
      if (i > 0) acc += PVector.dist(line.get(i - 1), line.get(i));
      cur.add(line.get(i));
      if (acc >= len) { out.add(new HLine(cur, idx++)); cur = new ArrayList<PVector>(); cur.add(line.get(i)); acc = 0; }
    }
    if (cur.size() > 1) out.add(new HLine(cur, idx));
    return out;
  }

  // The parts of a line inside the shape.
  ArrayList<ArrayList<PVector>> clipToShape(ArrayList<PVector> line) {
    ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
    ArrayList<PVector> cur = null;
    ArrayList<PVector> d = new ArrayList<PVector>();
    for (int i = 0; i < line.size(); i++) {
      if (i > 0) { ArrayList<PVector> seg = new ArrayList<PVector>(); seg.add(line.get(i - 1)); appendLine(seg, line.get(i - 1), line.get(i), 0.5f); seg.remove(0); d.addAll(seg); }
      else d.add(line.get(0));
    }
    for (PVector p : d) {
      if (insideRings(clip, p.x, p.y)) { if (cur == null) { cur = new ArrayList<PVector>(); out.add(cur); } cur.add(p); }
      else cur = null;
    }
    for (int i = out.size() - 1; i >= 0; i--) if (out.get(i).size() < 2) out.remove(i);
    return out;
  }

  // Order lines nearest-first (either way round) and link each to the next with
  // a straight stitch when it is short and stays inside the shape; otherwise a
  // new block starts and the planner jumps.
  void sew(ArrayList<StitchBlock> out, ArrayList<HLine> ls, int th) {
    ArrayList<ArrayList<PVector>> pool = new ArrayList<ArrayList<PVector>>();
    for (HLine l : ls) pool.add(l.pts);
    PVector at = null;
    ArrayList<PVector> cur = null;
    while (!pool.isEmpty()) {
      int bi = 0; boolean flip = false; float bd = Float.MAX_VALUE;
      if (at != null) for (int i = 0; i < (st.mode==19?min(pool.size(),128):pool.size()); i++) {
        ArrayList<PVector> l = pool.get(i);
        float d0 = PVector.dist(at, l.get(0)), d1 = PVector.dist(at, l.get(l.size() - 1));
        if (d0 < bd) { bd = d0; bi = i; flip = false; }
        if (d1 < bd) { bd = d1; bi = i; flip = true; }
      }
      ArrayList<PVector> l = new ArrayList<PVector>(pool.remove(bi));
      if (flip) Collections.reverse(l);
      ArrayList<PVector> route = null;
      if (cur != null && bd <= st.connect && lineInside(clip, at, l.get(0))) cur.addAll(l);
      // Too far to sew straight across: travel along the shape's edge instead of
      // a jump (no trim, no loose ends; the edge stitches read as an outline).
      else if (cur != null && st.edgeTravel > 0 && (route = edgeRoute(clip, at, l.get(0), st.edgeTravel)) != null) { cur.addAll(route); cur.addAll(l); }
      else {
        if (cur != null) addBlock(out, cur, th);
        cur = l;
      }
      at = l.get(l.size() - 1);
    }
    if (cur != null) addBlock(out, cur, th);
  }

  // ---- Motif fill (FILL > Fill type: Motifs): small shapes scattered inside ------------
  // Sizes between the smallest and largest motif, never closer than the gap,
  // each turned at random. With a gradient, the thread of each motif follows
  // the gradient at its centre (or, fading to fabric, motifs thin out).
  void motifs(ArrayList<StitchBlock> out) {
    float rMin = max(0.5f, P.f("motif.min") / 2), rMax = max(rMin, P.f("motif.max") / 2), gap = P.f("motif.gap");
    float turn = radians(P.f("motif.rot"));
    int kind = P.i("motif.shape");
    float[] b = rotatedBounds(0);
    ArrayList<PVector> placed = new ArrayList<PVector>();     // x, y, radius in z
    float area = abs(areaOf(rings));
    int tries = constrain(round(area / (rMin * rMin) * 12), 200, 30000);
    for (int t = 0; t < tries; t++) {
      float x = lerp(b[0], b[2], rng.nextFloat()), y = lerp(b[1], b[3], rng.nextFloat());
      float r = lerp(rMax, rMin, (float) Math.sqrt(t / (float) tries));     // big ones first, then fill in
      if (!insideRings(clip, x, y) || distToRings(clip, x, y) < r * 0.85f) continue;
      boolean free = true;
      for (PVector q : placed) if (dist(x, y, q.x, q.y) < r + q.z + gap) { free = false; break; }
      if (free) placed.add(new PVector(x, y, r));
    }
    // each motif to a thread (a gradient picks it by its share at the centre),
    // then all of one thread, then all of the other: one colour change, not one per motif
    ArrayList<HLine> forA = new ArrayList<HLine>(), forB = new ArrayList<HLine>();
    for (PVector m : placed) {
      boolean b2 = false;
      if (field != null && threadB >= 0) {
        float share = constrain(field.at(m.x, m.y), 0, 1);
        if (st.fadeToFabric) { if (rng.nextFloat() < share) continue; }
        else b2 = rng.nextFloat() < share;
      }
      int k = kind == 7 ? rng.nextInt(7) : kind;
      (b2 ? forB : forA).add(new HLine(motifPath(k, m.x, m.y, m.z, (rng.nextFloat() * 2 - 1) * turn), 0));
    }
    // sew() chains them nearest-first, straight on when close, along the edge, or by a jump
    sew(out, forA, thread);
    if (!forB.isEmpty()) sew(out, forB, threadB);
  }

  // ---- Floral vine (FILL > Fill type: Floral vine) ---------------------------------
  // Wavy stems run across the shape at the fill angle; leaves grow from them on
  // alternating sides, and some branches end in a flower. Stems and leaves in
  // the main thread; flowers in the gradient's second thread when there is one.
  void floral(ArrayList<StitchBlock> out) {
    float leaf = P.f("floral.leaf"), gap = P.f("floral.gap"), wave = P.f("floral.wave");
    float flowers = P.f("floral.flowers") / 100;
    float ca = cos(st.angle), sa = sin(st.angle);
    float[] b = rotatedBounds(st.angle);         // u along the stems, v across, in the rotated frame
    float rowGap = max(leaf * 2.6f, wave * 2 + leaf * 1.6f);
    ArrayList<HLine> green = new ArrayList<HLine>(), bloom = new ArrayList<HLine>();
    int rowN = 0;
    for (float v = b[1] + rowGap / 2; v < b[3]; v += rowGap, rowN++) {
      float phase = rng.nextFloat() * TWO_PI, wl = max(20, leaf * 6);
      ArrayList<PVector> stem = new ArrayList<PVector>();
      int side = rowN % 2 == 0 ? 1 : -1;
      float nextLeaf = gap * rng.nextFloat();
      for (float u = b[0]; u <= b[2]; u += 0.8f) {
        float vv = v + wave * sin(TWO_PI * u / wl + phase);
        float x = u * ca - vv * sa, y = u * sa + vv * ca;
        boolean in = insideRings(clip, x, y) && distToRings(clip, x, y) > 0.8f;
        if (in) stem.add(new PVector(x, y));
        if (!in || u + 0.8f > b[2]) {
          if (stem.size() > 4) green.add(new HLine(stem, 0));
          stem = new ArrayList<PVector>();
          continue;
        }
        if (u >= nextLeaf + b[0]) {
          nextLeaf += gap * (0.8f + 0.4f * rng.nextFloat());
          // branch direction: away from the stem, leaning forward
          float slope = TWO_PI / wl * wave * cos(TWO_PI * u / wl + phase);
          float tang = atan2(slope, 1) + st.angle;
          float dir = tang + side * radians(55 + rng.nextFloat() * 25);
          side = -side;
          boolean flower = rng.nextFloat() < flowers;
          float len = flower ? leaf * 0.9f : leaf;
          float ex = x + cos(dir) * len, ey = y + sin(dir) * len;
          if (!insideRings(clip, ex, ey) || distToRings(clip, ex, ey) < (flower ? leaf * 0.45f : 0.6f)) continue;
          if (flower) {
            // a stalk, then a flower at its tip
            ArrayList<PVector> stalk = new ArrayList<PVector>();
            stalk.add(new PVector(x, y)); stalk.add(new PVector(ex, ey));
            green.add(new HLine(stalk, 0));
            bloom.add(new HLine(motifPath(2, ex, ey, leaf * 0.4f, rng.nextFloat() * TWO_PI), 0));
          } else {
            // a leaf from the stem outwards, its point at the far end
            ArrayList<PVector> lf = motifPath(3, (x + ex) / 2, (y + ey) / 2, len / 2, dir);
            green.add(new HLine(lf, 0));
          }
        }
      }
    }
    boolean two = field != null && threadB >= 0 && !st.fadeToFabric;
    if (two) sew(out, green, thread);
    else { green.addAll(bloom); bloom.clear(); sew(out, green, thread); }
    if (!bloom.isEmpty()) sew(out, bloom, threadB);
  }

  float distToRings(ArrayList<ArrayList<PVector>> rs, float x, float y) {
    float best = Float.MAX_VALUE;
    for (ArrayList<PVector> r : rs) for (int i = 0; i < r.size(); i++) {
      PVector a = r.get(i), c = r.get((i + 1) % r.size());
      float dx = c.x - a.x, dy = c.y - a.y, l2 = dx * dx + dy * dy;
      float t = l2 < 1e-9f ? 0 : constrain(((x - a.x) * dx + (y - a.y) * dy) / l2, 0, 1);
      best = min(best, dist(x, y, a.x + t * dx, a.y + t * dy));
    }
    return best;
  }

  // One motif as a needle path (closed shapes end where they start).
  ArrayList<PVector> motifPath(int kind, float cx, float cy, float r, float rot) {
    ArrayList<PVector> p = new ArrayList<PVector>();
    int n = 72;
    for (int i = 0; i <= n; i++) {
      float t = TWO_PI * i / n, rr = r;
      float px, py;
      if (kind == 1) rr = r * (i % 2 == 0 ? 1 : 0.45f);                       // star (n points alternate)
      else if (kind == 2) rr = r * (0.55f + 0.45f * abs(cos(2.5f * t)));      // flower, five petals
      if (kind == 1) { int k = i % 10; t = TWO_PI * k / 10; if (i > 10) break; }
      if (kind == 3) { px = r * cos(t); py = r * 0.45f * sin(t) * abs(sin(t)); }      // leaf
      else if (kind == 4) {                                                            // heart
        float s = r / 17;
        px = s * 16 * pow(sin(t), 3); py = -s * (13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t));
      } else if (kind == 5) { int k = min(i, 3) % 3; t = TWO_PI * k / 3 - HALF_PI; px = r * cos(t); py = r * sin(t); if (i > 3) break; }   // triangle
      else if (kind == 6) { float a = TWO_PI * 2.5f * i / n; float rs = r * i / n; px = rs * cos(a); py = rs * sin(a); }       // spiral (open)
      else { px = rr * cos(t); py = rr * sin(t); }
      p.add(new PVector(cx + px * cos(rot) - py * sin(rot), cy + px * sin(rot) + py * cos(rot)));
    }
    return p;
  }

  // The shorter way round one ring of the outline from near a to near b, if both
  // ends sit on the same ring and the way is not longer than limit; else null.
  ArrayList<PVector> edgeRoute(ArrayList<ArrayList<PVector>> rs, PVector a, PVector b, float limit) {
    float near = st.inset + 1.2f;
    for (ArrayList<PVector> r : rs) {
      int n = r.size();
      if (n < 3) continue;
      int ia = -1, ib = -1; float da = near, db = near;
      for (int i = 0; i < n; i++) {
        float d0 = PVector.dist(r.get(i), a), d1 = PVector.dist(r.get(i), b);
        if (d0 < da) { da = d0; ia = i; }
        if (d1 < db) { db = d1; ib = i; }
      }
      if (ia < 0 || ib < 0) continue;
      for (int dir = 1; dir >= -1; dir -= 2) {
        ArrayList<PVector> path = new ArrayList<PVector>();
        float len = 0;
        int i = ia;
        PVector prev = a;
        while (true) {
          PVector p = r.get(i);
          len += PVector.dist(prev, p);
          if (len > limit) { path = null; break; }
          path.add(p.copy()); prev = p;
          if (i == ib) break;
          i = Math.floorMod(i + dir, n);
        }
        if (path != null) {
          float other = 0;            // is the other way round shorter? try it before taking this one
          if (dir == 1) {
            int j = ia; PVector q = a;
            while (true) { PVector p = r.get(j); other += PVector.dist(q, p); q = p; if (j == ib || other > len) break; j = Math.floorMod(j - 1, n); }
            if (other < len) continue;
          }
          return path;
        }
      }
    }
    return null;
  }

  // ---- Long & short shading (FILL > Fill type: Long & short) ------------------------------
  // Like thread painting: rows of stitches run along the shape (see Stitch direction);
  // the shape is split along its length into bands, one per shade, lightest first.
  // Where two bands meet, the boundary moves by half a stitch from row to row (long,
  // short, long...) and a little at random, so the shades interlock instead of
  // meeting on a line. On an SVG gradient the two threads of the gradient are the
  // shades and the gradient says where each one goes.
  void longShort(ArrayList<StitchBlock> out) {
    boolean grad = field != null && threadB >= 0;
    int[] th = grad ? new int[] {thread, threadB} : tones != null && tones.length > 0 ? tones : new int[] {thread};
    int n = th.length;
    float c = cos(st.angle), s = sin(st.angle);
    float[] b = rotatedBounds(st.angle);
    float a0 = b[0], span = max(1, b[2] - b[0]);
    // which end is lightest (not on a gradient: there the gradient decides)
    boolean flip = false;
    if (!grad) {
      float w0 = 0, w1 = 0; float lo0 = 1e9f, hi0 = -1e9f, lo1 = 1e9f, hi1 = -1e9f;
      float my0 = 0, my1 = 0; int n0 = 0, n1 = 0;
      for (ArrayList<PVector> r : clip) for (PVector p : resample(r, 0.2f)) {
        float a = p.x * c + p.y * s, v = -p.x * s + p.y * c, t = (a - a0) / span;
        if (t < 0.08f) { lo0 = min(lo0, v); hi0 = max(hi0, v); my0 += p.y; n0++; }
        if (t > 0.92f) { lo1 = min(lo1, v); hi1 = max(hi1, v); my1 += p.y; n1++; }
      }
      w0 = hi0 - lo0; w1 = hi1 - lo1;
      my0 = n0 > 0 ? my0 / n0 : 0; my1 = n1 > 0 ? my1 / n1 : 0;
      switch (st.lsLight) {
        case 0: flip = w1 < w0; break;           // pointed end
        case 1: flip = w1 > w0; break;           // wide end
        case 2: flip = my1 < my0; break;         // top (y grows downwards)
        default: flip = my1 > my0;               // bottom
      }
      if (lightDir != null) flip = lightDir.x * c + lightDir.y * s > 0;     // measured on the shape's own outline (see lightEndSign)
    }
    // each shape moves its band edges a little, so neighbouring shapes of the same size
    // (petals) do not line their edges up into rings
    float[] shift = new float[n + 1];
    for (int k = 1; k < n; k++) shift[k] = (rng.nextFloat() * 2 - 1) * st.lsShapeRand * 0.5f / n;
    ArrayList<ArrayList<ArrayList<PVector>>> bands = new ArrayList<ArrayList<ArrayList<PVector>>>();
    for (int k = 0; k < n; k++) bands.add(new ArrayList<ArrayList<PVector>>());
    int row = 0;
    for (float v = b[1] + st.lsSpacing / 2; v < b[3]; v += st.lsSpacing, row++) {
      ArrayList<PVector> line = new ArrayList<PVector>();
      line.add(new PVector((b[0] - 1) * c - v * s, (b[0] - 1) * s + v * c));
      line.add(new PVector((b[2] + 1) * c - v * s, (b[2] + 1) * s + v * c));
      if (row % 2 == 1) Collections.reverse(line);
      // this row's band edges: long, short, long... and a little random
      float[] cut = new float[n + 1];
      cut[0] = -1e9f; cut[n] = 1e9f;
      for (int k = 1; k < n; k++) {
        // long, short, long... and a random depth (Random penetration, in mm) for every row
        float jit = (row % 2 == 0 ? 0.5f : -0.5f) * st.lsLongShort * st.lsLen + (rng.nextFloat() * 2 - 1) * st.lsRand * 0.5f;
        cut[k] = k / (float) n + shift[k] + jit / span;
      }
      for (int k = 2; k < n; k++) cut[k] = max(cut[k], cut[k - 1]);       // edges stay in order
      for (ArrayList<PVector> piece : clipToShape(line)) {
        ArrayList<PVector> cur = null; int curK = -1;
        for (int i = 0; i < piece.size(); i++) {
          PVector p = piece.get(i);
          float t = grad ? constrain(field.at(p.x, p.y), 0, 1) : ((p.x * c + p.y * s) - a0) / span;
          if (flip) t = 1 - t;
          int k = 0;
          while (k < n - 1 && t > cut[k + 1]) k++;
          if (k != curK) {
            if (cur != null) { cur.add(p.copy()); if (cur.size() >= 2) bands.get(curK).add(cur); }   // one point more: the bands overlap a little
            cur = new ArrayList<PVector>();
            if (i > 0) cur.add(piece.get(i - 1).copy());
            curK = k;
          }
          cur.add(p);
        }
        if (cur != null && cur.size() >= 2) bands.get(curK).add(cur);
      }
    }
    // each shade: its row pieces one after the other, sewn across short gaps
    for (int k = 0; k < n; k++) {
      ArrayList<PVector> run = null;
      for (ArrayList<PVector> seg : bands.get(k)) {
        if (run != null && PVector.dist(run.get(run.size() - 1), seg.get(0)) <= max(2 * st.lsSpacing, st.lsLen) && lineInside(clip, run.get(run.size() - 1), seg.get(0))) run.addAll(seg);
        else { if (run != null) out.add(new StitchBlock(th[k], K_TOP, runStitch(run, st.lsLen))); run = new ArrayList<PVector>(seg); }
      }
      if (run != null) out.add(new StitchBlock(th[k], K_TOP, runStitch(run, st.lsLen)));
    }
  }

  // ---- Fur (FILL > Fill type: Fur) ---------------------------------------------------------
  // Rows of hairs across the stitch angle. Along each row the needle goes from a
  // base point on the row to the tip of a hair, then to the next base: a satin
  // whose far edge is ragged. Each hair has its own length (Hair length less up to
  // the randomness) and its own lean; rows overlap so the tips mix with the next
  // row's bases, like fur. Hairs that would leave the shape are shortened.
  // Flowing hairs: roots scattered at random inside the shape (as many as the rows
  // style would have), each hair leaning the way of a direction that turns slowly
  // across the shape (Flow of the hair) plus its own random lean, of its own length.
  // The thread goes root, tip, next root, tip..., the roots taken in strips across
  // the hair direction so the needle moves steadily over the shape. Tips may reach
  // past the outline by "Hairs past the outline"; roots stay inside.
  void furFlow(ArrayList<StitchBlock> out, float c, float s, float[] b) {
    float rowGap = max(0.5f, st.furLen * (1 - st.furOverlap));
    float area = areaOf(clip);
    int n = constrain(round(area / max(0.05f, st.furStep * rowGap)), 1, 60000);
    ArrayList<ArrayList<PVector>> reach = st.furSpill > 0.05f ? offsetRings(clip, st.furSpill) : clip;
    if (reach.isEmpty()) reach = clip;
    // the flow: a slow turn of the direction across the shape, with its own random phases
    float f1 = TWO_PI / max(8, st.furLen * 6), f2 = f1 * 0.73f;
    float ph1 = rng.nextFloat() * TWO_PI, ph2 = rng.nextFloat() * TWO_PI, ph3 = rng.nextFloat() * TWO_PI;
    ArrayList<float[]> roots = new ArrayList<float[]>();        // u (along the hair), v (across), x, y
    int tries = 0;
    while (roots.size() < n && tries < n * 30) {
      tries++;
      float u = lerp(b[0], b[2], rng.nextFloat()), v = lerp(b[1], b[3], rng.nextFloat());
      float x = u * c - v * s, y = u * s + v * c;
      if (insideRings(clip, x, y)) roots.add(new float[] {u, v, x, y});
    }
    float bandW = max(1, rowGap);
    java.util.Collections.sort(roots, (p, q) -> {
      int bp = floor((p[0] - b[0]) / bandW), bq = floor((q[0] - b[0]) / bandW);
      if (bp != bq) return Integer.compare(bp, bq);
      return bp % 2 == 0 ? Float.compare(p[1], q[1]) : Float.compare(q[1], p[1]);
    });
    ArrayList<PVector> cur = null;
    PVector at = null;
    for (float[] r : roots) {
      PVector p = new PVector(r[2], r[3]);
      float flow = st.furCurl * (0.6f * sin(r[2] * f1 + ph1) * cos(r[3] * f2 + ph2) + 0.4f * sin((r[2] + r[3]) * f2 * 0.6f + ph3));
      float a = st.angle + flow + st.furSpread * (rng.nextFloat() * 2 - 1);
      float L = st.furLen * (1 - st.furRand * rng.nextFloat());
      PVector tip = null;
      for (int k = 0; k < 4 && tip == null; k++, L *= 0.6f) {
        PVector q = new PVector(p.x + L * cos(a), p.y + L * sin(a));
        if (L > 0.5f && insideRings(reach, q.x, q.y)) tip = q;
      }
      if (cur != null && (PVector.dist(at, p) > max(3 * bandW, st.furLen * 1.5f) || !lineInside(reach, at, p))) { furBlock(out, cur); cur = null; }
      if (cur == null) cur = new ArrayList<PVector>();
      cur.add(p);
      if (tip != null) cur.add(tip);
      at = cur.get(cur.size() - 1);
    }
    if (cur != null && cur.size() >= 2) furBlock(out, cur);
  }

  void fur(ArrayList<StitchBlock> out) {
    float c = cos(st.angle), s = sin(st.angle);
    float[] b = rotatedBounds(st.angle);
    if (st.furBase) furBase(out, c, s, b);
    if (st.furStyle == 0) { furFlow(out, c, s, b); return; }
    float rowGap = max(0.5f, st.furLen * (1 - st.furOverlap));
    ArrayList<PVector> cur = null;
    PVector at = null;
    int row = 0;
    for (float t = b[0] + 0.2f; t < b[2]; t += rowGap, row++) {
      ArrayList<PVector> across = new ArrayList<PVector>();
      across.add(new PVector(t * c - (b[1] - 1) * s, t * s + (b[1] - 1) * c));
      across.add(new PVector(t * c - (b[3] + 1) * s, t * s + (b[3] + 1) * c));
      if (row % 2 == 1) Collections.reverse(across);      // serpentine: every other row runs back
      for (ArrayList<PVector> piece : clipToShape(across)) {
        ArrayList<PVector> bases = resample(piece, st.furStep), pts = new ArrayList<PVector>();
        for (PVector p : bases) {
          pts.add(p);
          float L = st.furLen * (1 - st.furRand * rng.nextFloat());
          float a = st.angle + st.furSpread * (rng.nextFloat() * 2 - 1);
          PVector tip = null;
          for (int k = 0; k < 4 && tip == null; k++, L *= 0.6f) {
            PVector q = new PVector(p.x + L * cos(a), p.y + L * sin(a));
            if (L > 0.5f && insideRings(clip, q.x, q.y)) tip = q;
          }
          if (tip != null) { pts.add(tip); }
        }
        if (pts.size() < 2) continue;
        if (cur != null && PVector.dist(at, pts.get(0)) <= max(st.connect, 2.5f) && lineInside(clip, at, pts.get(0))) cur.addAll(pts);
        else { if (cur != null) furBlock(out, cur); cur = pts; }
        at = cur.get(cur.size() - 1);
      }
    }
    if (cur != null) furBlock(out, cur);
  }
  // The base: an open fill of rows running the way the hairs lie (so the hairs hide
  // it), in the same thread, sewn first, so no cloth shows between the hairs.
  void furBase(ArrayList<StitchBlock> out, float c, float s, float[] b) {
    ArrayList<PVector> cur = null;
    PVector at = null;
    int row = 0;
    for (float v = b[1] + st.furBaseGap / 2; v < b[3]; v += st.furBaseGap, row++) {
      ArrayList<PVector> along = new ArrayList<PVector>();
      along.add(new PVector((b[0] - 1) * c - v * s, (b[0] - 1) * s + v * c));
      along.add(new PVector((b[2] + 1) * c - v * s, (b[2] + 1) * s + v * c));
      if (row % 2 == 1) Collections.reverse(along);
      for (ArrayList<PVector> piece : clipToShape(along)) {
        ArrayList<PVector> pts = new ArrayList<PVector>();
        pts.add(piece.get(0)); pts.add(piece.get(piece.size() - 1));
        if (cur != null && PVector.dist(at, pts.get(0)) <= st.furBaseGap * 3 && lineInside(clip, at, pts.get(0))) cur.addAll(pts);
        else { if (cur != null) out.add(new StitchBlock(thread, K_UNDERLAY, runStitch(cur, 3))); cur = pts; }
        at = cur.get(cur.size() - 1);
      }
    }
    if (cur != null) out.add(new StitchBlock(thread, K_UNDERLAY, runStitch(cur, 3)));
  }

  void furBlock(ArrayList<StitchBlock> out, ArrayList<PVector> pts) {
    StitchBlock b = new StitchBlock(thread, K_TOP, pts);
    b.reversible = true;
    out.add(b);
  }

  void addBlock(ArrayList<StitchBlock> out, ArrayList<PVector> path, int th) {
    ArrayList<PVector> one = runStitch(path, st.len), pts = one;
    if (st.passes > 1) {
      pts = new ArrayList<PVector>();
      pts.add(one.get(0));
      for (int i = 1; i < one.size(); i++) for (int k = 0; k < st.passes; k++) pts.add(k % 2 == 0 ? one.get(i) : one.get(i - 1));
    }
    StitchBlock b = new StitchBlock(th, K_TOP, pts);
    b.reversible = true;
    out.add(b);
  }
}

// ---- Scattered strokes (FILL > Fill type: Scatter strokes) ------------------------
// Like a pen-plotter drawing of short random strokes: each stitch is a stroke,
// its length set by the brightness under it (light: long, dark: short) and its
// angle random. Brightness comes from the gradient's two colours, from a
// picture, or from a solid fill's own colour.
//   continuous  one thread wanders through the shape; every stitch is a stroke.
//               It stays in light parts more often (density follows light), so
//               no jumps are needed. Strokes join end to end.
//   separate    every stroke on its own, as on paper: the machine jumps (and
//               usually trims) between strokes, which takes much longer.
class HLine {
  ArrayList<PVector> pts;
  int idx;
  HLine(ArrayList<PVector> pts, int idx) { this.pts = pts; this.idx = idx; }
}

float areaOf(ArrayList<ArrayList<PVector>> rings) {
  float total = 0;
  for (ArrayList<PVector> r : rings) {
    float a = 0;
    for (int i = 0; i < r.size(); i++) { PVector p = r.get(i), q = r.get((i + 1) % r.size()); a += p.x * q.y - q.x * p.y; }
    total += a / 2;
  }
  return abs(total);
}

// Running-stitch outlines around a shape at growing distances (trapunto, echo
// quilting): FILL > Echo outlines.
void echoOutlines(ArrayList<StitchBlock> out, ArrayList<ArrayList<PVector>> rings, int n, float gap, int thread, float len) {
  for (int k = 1; k <= n; k++) for (ArrayList<PVector> r : offsetRings(rings, k * gap)) {
    StitchBlock b = new StitchBlock(thread, K_TOP, runStitch(closedCopy(r), len));
    b.reversible = true;
    out.add(b);
  }
}

