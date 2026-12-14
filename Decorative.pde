// ---- Decorative line styles (RUN > Line style) ------------------------------------
// Hand-embroidery looks built on a line. Each one returns the needle points in
// order; they are sewn as they are (no further splitting into running stitch).
//   1 Backstitch      forward two stitch lengths, back one: every hole is shared,
//                      a firm hand-sewn line
//   2 Stem stitch     slanted stitches that overlap by half, like a twisted rope
//   3 Chain stitch    a chain of small closed loops
//   4 French knots    a small knot (a star of short stitches over one spot) every
//                      "Space between knots", joined by a running stitch
//   5 Hairy line      short hairs of random length on both sides of the line
// "Style width" is the rope / chain / knot / hair size; the stitch length is the
// running stitch length of the RUN page.

ArrayList<PVector> decoLine(ArrayList<PVector> path, RunStyle st) { return decoLine(path, st.deco, st.len, st.decoSize, st.knotGap, st.seed); }
ArrayList<PVector> decoLine(ArrayList<PVector> path, int deco, float len, float w, float knotGap, long seed) {
  float L = max(1, len);
  Random r = new Random(seed);
  ArrayList<PVector> out = new ArrayList<PVector>();
  switch (deco) {
    case 1: {   // backstitch: 0 -> 2 -> 1 -> 3 -> 2 -> 4 ...
      ArrayList<PVector> p = runStitch(path, L);
      out.add(p.get(0));
      if (p.size() == 2) { out.add(p.get(1)); break; }
      for (int i = 2; i < p.size(); i++) { out.add(p.get(i)); out.add(p.get(i - 1)); }
      out.add(p.get(p.size() - 1));
      break;
    }
    case 2: {   // stem: from the left of the line forward to its right, back half a stitch
      float total = polyLen(path), step = L * 0.5f;
      for (float d = 0; d + L <= total + 0.01f; d += step) {
        out.add(sideAt(path, d, -w * 0.25f));
        out.add(sideAt(path, min(total, d + L), w * 0.25f));
      }
      if (out.isEmpty()) { out.add(path.get(0)); out.add(path.get(path.size() - 1)); }
      break;
    }
    case 3: {   // chain: each link out on one side to its tip, back on the other side, then on inside the loop
      float total = polyLen(path), link = max(1.5f, L);
      out.add(sideAt(path, 0, 0));
      for (float d = 0; d + link <= total + 0.01f; d += link) {
        out.add(sideAt(path, d + link * 0.5f, w * 0.5f));
        out.add(sideAt(path, d + link, 0));
        out.add(sideAt(path, d + link * 0.5f, -w * 0.5f));
        out.add(sideAt(path, d + link * 0.12f, 0));
        out.add(sideAt(path, d + link, 0));
      }
      break;
    }
    case 4: {   // French knots on a running line
      float total = polyLen(path), gap = max(knotGap, w + 0.5f), rad = max(0.5f, w * 0.4f);
      out.add(sideAt(path, 0, 0));
      for (float d = 0; d <= total + 0.01f; d += gap) {
        PVector c = sideAt(path, min(d, total), 0);
        if (d > 0) {     // the running stitch to this knot
          float from = d - gap;
          for (float e = from + L; e < d - 0.3f; e += L) out.add(sideAt(path, e, 0));
          out.add(c);
        }
        float a0 = r.nextFloat() * PI;
        for (int k = 0; k < 6; k++) {          // a star of 6 crossing stitches over the spot
          float a = a0 + k * PI / 6;
          out.add(new PVector(c.x + rad * cos(a), c.y + rad * sin(a)));
          out.add(new PVector(c.x - rad * cos(a), c.y - rad * sin(a)));
        }
        out.add(c);
      }
      break;
    }
    case 5: {   // hairy: base on the line, a hair to one side, next base, a hair to the other side
      float total = polyLen(path), step = max(0.4f, L * 0.25f);
      int side = 1;
      for (float d = 0; d <= total + 0.01f; d += step, side = -side) {
        out.add(sideAt(path, d, 0));
        float hl = w * (0.35f + 0.65f * r.nextFloat());
        float lean = (r.nextFloat() * 2 - 1) * hl * 0.6f;
        out.add(sideAt(path, constrain(d + lean, 0, total), side * hl));
      }
      out.add(sideAt(path, total, 0));
      break;
    }
    case 6: case 7: {
      float total=polyLen(path); int n=max(1,round(total/L));
      out.add(path.get(0));
      for(int i=0;i<n;i++) {
        float d=total*i/n,step=total/n,side=(i%2==0?1:-1)*w*.5f;
        out.add(sideAt(path,d+step,side));
        out.add(sideAt(path,d+step*.52f,deco==6?side:0));
      }
      out.add(path.get(path.size()-1)); break;
    }
    case 8: {
      out=runStitch(path,L);
      for(int i=out.size()-2;i>=0;i--) out.add(out.get(i).copy());
      break;
    }
    default: out = runStitch(path, L);
  }
  return out;
}

// The point at distance d along the path, moved sideways by off (left is +).
PVector sideAt(ArrayList<PVector> path, float d, float off) {
  float acc = 0;
  for (int i = 1; i < path.size(); i++) {
    PVector a = path.get(i - 1), b = path.get(i);
    float seg = PVector.dist(a, b);
    if (seg < 1e-6f) continue;
    if (acc + seg >= d || i == path.size() - 1) {
      float t = constrain((d - acc) / seg, 0, 1);
      float nx = -(b.y - a.y) / seg, ny = (b.x - a.x) / seg;
      return new PVector(lerp(a.x, b.x, t) + nx * off, lerp(a.y, b.y, t) + ny * off);
    }
    acc += seg;
  }
  return path.get(0).copy();
}
