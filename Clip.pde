// ---- Clipper2: a faster polygon library for offsets and cut-aways -----------------
// code/Clipper2-java-2.0.1.jar (Java port of Angus Johnson's Clipper2, BSL-1.0, from
// github.com/micycle1/Clipper2-java). Used when MACHINE > Geometry engine is
// Clipper2; Java's own java.awt.geom.Area is the default.

import com.github.micycle1.clipper2.Clipper;
import com.github.micycle1.clipper2.core.PathD;
import com.github.micycle1.clipper2.core.PathsD;
import com.github.micycle1.clipper2.core.PointD;
import com.github.micycle1.clipper2.core.FillRule;
import com.github.micycle1.clipper2.offset.JoinType;
import com.github.micycle1.clipper2.offset.EndType;

boolean useClipper() { return !exactGeometry && P.i("m.geoengine") == 1; }

PathsD toPaths(ArrayList<ArrayList<PVector>> rings) {
  PathsD ps = new PathsD();
  for (ArrayList<PVector> r : rings) {
    if (r.size() < 3) continue;
    PathD p = new PathD(r.size());
    for (PVector v : r) p.add(new PointD(v.x, v.y));
    ps.add(p);
  }
  return ps;
}

ArrayList<ArrayList<PVector>> toRings(PathsD ps) {
  ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
  for (PathD p : ps) {
    if (p.size() < 3) continue;
    // as Java's Area gives them: the other way round, starting at the top (then leftmost) point
    ArrayList<PVector> r = new ArrayList<PVector>(p.size());
    for (int i = p.size() - 1; i >= 0; i--) r.add(new PVector((float) p.get(i).x, (float) p.get(i).y));
    int s0 = 0;
    for (int i = 1; i < r.size(); i++) if (r.get(i).y < r.get(s0).y || (r.get(i).y == r.get(s0).y && r.get(i).x < r.get(s0).x)) s0 = i;
    Collections.rotate(r, -s0);
    out.add(r);
  }
  return out;
}

// the same as offsetRings (even-odd shapes, round corners), with Clipper2
ArrayList<ArrayList<PVector>> clipOffset(ArrayList<ArrayList<PVector>> rings, float d) {
  PathsD norm = Clipper.union(toPaths(rings), FillRule.EvenOdd);      // holes oriented as holes
  if (abs(d) <= 1e-4f) return toRings(norm);
  // 4 decimals (0.1 micrometre), curves within 0.005 mm
  PathsD out = Clipper.inflatePaths(norm, d, JoinType.Round, EndType.Polygon, 2.0, 0.005, 4);
  return toRings(out);
}

// a shape's rings minus everything in the cut-out rings
ArrayList<ArrayList<PVector>> clipDifference(ArrayList<ArrayList<PVector>> rings, ArrayList<ArrayList<PVector>> cut) {
  return toRings(Clipper.difference(toPaths(rings), toPaths(cut), FillRule.EvenOdd, 4));
}
// the union of many shapes (each its own rings) as one set of rings
ArrayList<ArrayList<PVector>> clipUnion(ArrayList<ArrayList<ArrayList<PVector>>> shapes) {
  PathsD all = new PathsD();
  for (ArrayList<ArrayList<PVector>> s : shapes) all.addAll(Clipper.union(toPaths(s), FillRule.EvenOdd));
  return toRings(Clipper.union(all, FillRule.NonZero));
}
