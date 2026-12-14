// ---- SVG import ---------------------------------------------------------------
// Reads an SVG into layers of items (geometry + fill + stroke), then the SVG
// generator turns each item into stitch objects:
//
//   solid fill      -> FillObject (tatami / contour / cross stitch, per layer)
//   gradient fill   -> two-thread blend: the gradient's first and last stop are
//                      the two threads, its geometry drives the mix
//   stroke          -> running stitch, or a satin column when it is wide enough
//
// Layers are Inkscape layers, or else the top-level groups (Illustrator's
// layers). Each layer can override any stitch setting (see Params.ctx and the
// panel). Every colour found in the file maps to a thread you can change.
//
// Supported: path (all commands), rect, circle, ellipse, line, polyline,
// polygon, g, use, transforms, style attributes, CSS classes, linear and radial
// gradients (href chains, gradientUnits, gradientTransform), real-world units.
// Ignored: text, images, clip paths, masks, patterns, filters, opacity, dashes.

final int NO_PAINT = 0;       // alpha 0 = nothing to sew
// "Fabric": a colour sewn as nothing, so a gradient towards it fades into the
// bare cloth with one thread. Transparent gradient stops read as fabric, and any
// SVG colour can be set to it in the thread picker.
final int FABRIC = 0x00FFFFFE;
boolean isFabric(SvgDoc doc, int svgColour) { return svgThreadRgb(doc, svgColour) == FABRIC; }
// thread colours in project files: "fabric" or 6 hex digits
String threadKey(int c) { return c == FABRIC ? "fabric" : hex(c, 6); }
int threadFromKey(String k) { return k.equals("fabric") ? FABRIC : 0xff000000 | unhex(k); }
ThreadLocal<SvgItem> buildingItemTL = new ThreadLocal<SvgItem>();     // the shape being built (per thread): its own thread choices win
// Two SVG colours mapped to the same thread colour share one thread.
int svgThreadRgb(SvgDoc doc, int svgColour) {
  SvgItem buildingItem = buildingItemTL.get();
  if (buildingItem != null && buildingItem.threadOf.containsKey(svgColour)) return buildingItem.threadOf.get(svgColour);
  return doc.threadOf.containsKey(svgColour) ? doc.threadOf.get(svgColour) : svgColour;
}

// The 148 CSS colour names (Illustrator writes names where they are shorter).
final String CSS_COLOURS =
  "aliceblue:f0f8ff antiquewhite:faebd7 aqua:00ffff aquamarine:7fffd4 azure:f0ffff beige:f5f5dc bisque:ffe4c4 " +
  "black:000000 blanchedalmond:ffebcd blue:0000ff blueviolet:8a2be2 brown:a52a2a burlywood:deb887 " +
  "cadetblue:5f9ea0 chartreuse:7fff00 chocolate:d2691e coral:ff7f50 cornflowerblue:6495ed cornsilk:fff8dc " +
  "crimson:dc143c cyan:00ffff darkblue:00008b darkcyan:008b8b darkgoldenrod:b8860b darkgray:a9a9a9 " +
  "darkgreen:006400 darkgrey:a9a9a9 darkkhaki:bdb76b darkmagenta:8b008b darkolivegreen:556b2f darkorange:ff8c00 " +
  "darkorchid:9932cc darkred:8b0000 darksalmon:e9967a darkseagreen:8fbc8f darkslateblue:483d8b " +
  "darkslategray:2f4f4f darkslategrey:2f4f4f darkturquoise:00ced1 darkviolet:9400d3 deeppink:ff1493 " +
  "deepskyblue:00bfff dimgray:696969 dimgrey:696969 dodgerblue:1e90ff firebrick:b22222 floralwhite:fffaf0 " +
  "forestgreen:228b22 fuchsia:ff00ff gainsboro:dcdcdc ghostwhite:f8f8ff gold:ffd700 goldenrod:daa520 gray:808080 " +
  "green:008000 greenyellow:adff2f grey:808080 honeydew:f0fff0 hotpink:ff69b4 indianred:cd5c5c indigo:4b0082 " +
  "ivory:fffff0 khaki:f0e68c lavender:e6e6fa lavenderblush:fff0f5 lawngreen:7cfc00 lemonchiffon:fffacd " +
  "lightblue:add8e6 lightcoral:f08080 lightcyan:e0ffff lightgoldenrodyellow:fafad2 lightgray:d3d3d3 " +
  "lightgreen:90ee90 lightgrey:d3d3d3 lightpink:ffb6c1 lightsalmon:ffa07a lightseagreen:20b2aa " +
  "lightskyblue:87cefa lightslategray:778899 lightslategrey:778899 lightsteelblue:b0c4de lightyellow:ffffe0 " +
  "lime:00ff00 limegreen:32cd32 linen:faf0e6 magenta:ff00ff maroon:800000 mediumaquamarine:66cdaa " +
  "mediumblue:0000cd mediumorchid:ba55d3 mediumpurple:9370db mediumseagreen:3cb371 mediumslateblue:7b68ee " +
  "mediumspringgreen:00fa9a mediumturquoise:48d1cc mediumvioletred:c71585 midnightblue:191970 mintcream:f5fffa " +
  "mistyrose:ffe4e1 moccasin:ffe4b5 navajowhite:ffdead navy:000080 oldlace:fdf5e6 olive:808000 olivedrab:6b8e23 " +
  "orange:ffa500 orangered:ff4500 orchid:da70d6 palegoldenrod:eee8aa palegreen:98fb98 paleturquoise:afeeee " +
  "palevioletred:db7093 papayawhip:ffefd5 peachpuff:ffdab9 peru:cd853f pink:ffc0cb plum:dda0dd powderblue:b0e0e6 " +
  "purple:800080 rebeccapurple:663399 red:ff0000 rosybrown:bc8f8f royalblue:4169e1 saddlebrown:8b4513 " +
  "salmon:fa8072 sandybrown:f4a460 seagreen:2e8b57 seashell:fff5ee sienna:a0522d silver:c0c0c0 skyblue:87ceeb " +
  "slateblue:6a5acd slategray:708090 slategrey:708090 snow:fffafa springgreen:00ff7f steelblue:4682b4 tan:d2b48c " +
  "teal:008080 thistle:d8bfd8 tomato:ff6347 turquoise:40e0d0 violet:ee82ee wheat:f5deb3 white:ffffff " +
  "whitesmoke:f5f5f5 yellow:ffff00 yellowgreen:9acd32 ";

class SvgGradient {
  String href;
  boolean radial;
  Float x1, y1, x2, y2, cx, cy, r;
  Boolean userSpace;
  AffineTransform gt;
  FloatList offsets = new FloatList();
  IntList colours = new IntList();
}

class SvgItem {
  Path2D.Double path;            // in the file's root coordinates
  Rectangle2D bounds;            // what is actually drawn, stroke included (root units)
  String name;                   // its id in the file, or its kind and number
  AffineTransform xf;            // root units -> hoop mm, with the TRANSFORM of design, layer and shape
  HashMap<String, Float> over = new HashMap<String, Float>();   // this shape's own settings
  HashMap<Integer, Integer> threadOf = new HashMap<Integer, Integer>();   // this shape's own thread choices
  boolean removed;               // deleted in the app (Backspace): not sewn, not selectable; undo or the menu bring it back
  boolean viewHidden;            // hidden from the preview only (still sewn): VIEW, H / I keys
  boolean evenOdd;
  int fill = NO_PAINT, stroke = NO_PAINT;
  float strokeW;                 // root units
  // gradient fill
  boolean gradient, radial;
  GradInfo grad;                 // the gradient, shared by every shape that uses it
  float gx1, gy1, gx2, gy2, gr;  // its geometry, in gradient space
  AffineTransform gradToRoot;    // gradient space -> root units, for this shape
}

// One gradient of the file and how it is to be sewn (GRADIENTS tab).
class GradInfo {
  String id;
  boolean radial;
  FloatList offs;
  IntList cols;
  ArrayList<SvgItem> items = new ArrayList<SvgItem>();
  HashMap<String, Float> over = new HashMap<String, Float>();   // its own blend settings
  int stops = 0;                 // 0 first and last stop, 1 bands at every stop, 2 two chosen stops
  int stopA = 0, stopB = -1;     // for 2; -1 = the last stop
  boolean swap;                  // sew the end colour first

  int n() { return cols.size(); }
  int a() { return stops == 2 ? constrain(stopA, 0, n() - 1) : 0; }
  int b() { return stops == 2 ? (stopB < 0 ? n() - 1 : constrain(stopB, 0, n() - 1)) : n() - 1; }
  // The stop pairs sewn, each as one two-thread blend.
  ArrayList<int[]> pairs() {
    ArrayList<int[]> out = new ArrayList<int[]>();
    if (stops == 1) { for (int i = 0; i + 1 < n(); i++) if (offs.get(i + 1) - offs.get(i) > 1e-4f) out.add(new int[] {i, i + 1}); }
    else if (a() != b() && abs(offs.get(b()) - offs.get(a())) > 1e-4f) out.add(new int[] {a(), b()});
    return out;
  }
  IntList usedColours() {
    IntList c = new IntList();
    ArrayList<int[]> ps = pairs();
    if (ps.isEmpty()) c.append(cols.get(a()));
    for (int[] p : ps) for (int k : p) if (!c.hasValue(cols.get(k))) c.append(cols.get(k));
    return c;
  }
  void reset() { over.clear(); stops = 0; stopA = 0; stopB = -1; swap = false; }
  // Colour of the gradient itself at t (0..1), for the swatch bar.
  int colourAt(float t) {
    if (t <= offs.get(0)) return cols.get(0);
    for (int i = 0; i + 1 < n(); i++) if (t <= offs.get(i + 1)) {
      float span = offs.get(i + 1) - offs.get(i);
      return lerpColor(cols.get(i), cols.get(i + 1), span < 1e-6f ? 1 : (t - offs.get(i)) / span);
    }
    return cols.get(n() - 1);
  }
}

class SvgLayer {
  String name;
  boolean on = true;
  boolean viewHidden;            // hidden from the preview only (still sewn)
  ArrayList<SvgItem> items = new ArrayList<SvgItem>();
  HashMap<String, Float> over = new HashMap<String, Float>();   // this layer's own stitch settings
  SvgLayer(String name) { this.name = name; }
}

class SvgDoc {
  String path, name, error;
  ArrayList<SvgLayer> layers = new ArrayList<SvgLayer>();
  IntList colours = new IntList();                                // every colour used, in order of appearance
  HashMap<Integer, Integer> threadOf = new HashMap<Integer, Integer>();   // SVG colour -> thread colour
  HashMap<Integer, Integer> weightOf = new HashMap<Integer, Integer>();   // SVG colour -> thread weight (0 = 12 wt ... 3 = 60 wt)
  int unsupported = 0, invisible = 0, unknownColours = 0, gradientStrokes = 0;
  LinkedHashMap<String, GradInfo> grads = new LinkedHashMap<String, GradInfo>();
  boolean illustrator;           // written by Adobe Illustrator: its units are points (72 per inch)
  float absMmPerUnit = Float.NaN; // set when the file states its width in real units
  float pxPerUnit = 1;            // otherwise: CSS px (or Illustrator points) per user unit
  HashMap<String, XML> byId = new HashMap<String, XML>();
  HashMap<String, SvgGradient> gradients = new HashMap<String, SvgGradient>();
  HashMap<String, HashMap<String, String>> css = new HashMap<String, HashMap<String, String>>();
  final String[] INHERITED = {"fill", "stroke", "stroke-width", "fill-rule", "fill-opacity", "stroke-opacity", "visibility"};
  final String[] STYLED = {"fill", "stroke", "stroke-width", "fill-rule", "fill-opacity", "stroke-opacity", "visibility", "display"};

  // An empty document, for generated compositions (units are millimetres).
  SvgDoc() { path = "composition"; name = "Composition"; absMmPerUnit = 1; }

  SvgLayer layer(String n) {
    for (SvgLayer l : layers) if (l.name.equals(n)) return l;
    SvgLayer l = new SvgLayer(n);
    layers.add(l);
    return l;
  }
  SvgItem addShape(SvgLayer l, java.awt.Shape p, int fill, int stroke, float strokeW, String n) {
    SvgItem it = new SvgItem();
    it.path = new Path2D.Double(p);
    it.evenOdd = it.path.getWindingRule() == Path2D.WIND_EVEN_ODD;
    it.fill = fill; it.stroke = stroke; it.strokeW = strokeW;
    it.name = n;
    it.bounds = tightBounds(it.path);
    if (stroke != NO_PAINT) it.bounds.setRect(it.bounds.getX() - strokeW / 2, it.bounds.getY() - strokeW / 2, it.bounds.getWidth() + strokeW, it.bounds.getHeight() + strokeW);
    l.items.add(it);
    return it;
  }
  // A two-colour linear gradient across a shape, in millimetres.
  void addGradient(SvgItem it, int c0, int c1, float x1, float y1, float x2, float y2) {
    GradInfo gi = new GradInfo();
    gi.id = "gradient " + (grads.size() + 1);
    gi.offs = new FloatList(0, 1); gi.cols = new IntList(c0, c1);
    grads.put(gi.id, gi);
    it.gradient = true; it.radial = false; it.grad = gi;
    it.gx1 = x1; it.gy1 = y1; it.gx2 = x2; it.gy2 = y2;
    it.gradToRoot = new AffineTransform();
    it.fill = c0;
    gi.items.add(it);
  }

  SvgDoc(String path) {
    this.path = path;
    name = new File(path).getName();
    try {
      XML root = loadXML(path);
      if (root == null || !tag(root).equals("svg")) { error = "not an SVG file"; return; }
      index(root);
      // Real size. A width in mm, cm, in or pt fixes it. A width in px, or none,
      // leaves the units per inch to the SVG tab (96 for CSS / Inkscape, 72 for
      // Illustrator, which writes points but calls them px).
      String head = join(loadStrings(path), "\n");
      illustrator = head.substring(0, min(head.length(), 2000)).contains("Adobe Illustrator");
      float[] vb = numbers(root.getString("viewBox"));
      String w = root.getString("width");
      if (w != null) w = w.trim();
      if (vb.length == 4 && vb[2] > 0 && w != null && !w.endsWith("%") && w.length() > 0) {
        boolean absolute = w.endsWith("mm") || w.endsWith("cm") || w.endsWith("in") || w.endsWith("pt") || w.endsWith("pc");
        if (absolute) absMmPerUnit = len(w) / vb[2] * 25.4f / 96;
        else pxPerUnit = len(w) / vb[2];
      }
      // Layers: Inkscape layers if there are any, else the top-level groups.
      boolean inkscape = false;
      for (XML e : root.getChildren()) if ("layer".equals(e.getString("inkscape:groupmode"))) inkscape = true;
      SvgLayer loose = null;
      int n = 0;
      for (XML e : root.getChildren()) {
        String t = tag(e);
        if (t.startsWith("#") || skipped(t)) continue;
        boolean isLayer = t.equals("g") && (inkscape ? "layer".equals(e.getString("inkscape:groupmode")) : true);
        SvgLayer layer;
        if (isLayer) {
          String label = e.getString("inkscape:label");
          if (label == null) label = e.getString("id");
          layer = new SvgLayer(label == null ? "Group " + (++n) : label);
          layers.add(layer);
          loose = null;
        } else {
          if (loose == null) { loose = new SvgLayer(layers.isEmpty() ? "Drawing" : "Loose shapes " + (++n)); layers.add(loose); }
          layer = loose;
        }
        walk(e, new AffineTransform(), new HashMap<String, String>(), layer, 0);
      }
      for (int i = layers.size() - 1; i >= 0; i--) if (layers.get(i).items.isEmpty()) layers.remove(i);
      if (layers.isEmpty()) error = "no shapes found";
      refreshColours();
    } catch (Exception e) {
      e.printStackTrace();
      error = "could not read it (" + e + ")";
    }
  }

  int itemCount() { int n = 0; for (SvgLayer l : layers) n += l.items.size(); return n; }

  String tag(XML e) {
    String t = e.getName();
    return t == null ? "#" : (t.startsWith("svg:") ? t.substring(4) : t);
  }
  boolean skipped(String t) {
    return t.equals("defs") || t.equals("style") || t.equals("metadata") || t.equals("title") || t.equals("desc") || t.equals("symbol")
      || t.equals("clipPath") || t.equals("mask") || t.equals("pattern") || t.equals("marker") || t.equals("filter")
      || t.equals("linearGradient") || t.equals("radialGradient") || t.indexOf(':') >= 0;
  }

  // First pass: ids, gradients and CSS rules, wherever they are in the file.
  void index(XML e) {
    String t = tag(e);
    if (t.startsWith("#")) return;
    String id = e.getString("id");
    if (id != null) byId.put(id, e);
    if (t.equals("style")) parseCss(e.getContent());
    if (t.equals("linearGradient") || t.equals("radialGradient")) {
      SvgGradient g = new SvgGradient();
      g.radial = t.equals("radialGradient");
      g.href = e.getString("xlink:href") != null ? e.getString("xlink:href") : e.getString("href");
      String u = e.getString("gradientUnits");
      if (u != null) g.userSpace = u.equals("userSpaceOnUse");
      if (e.getString("gradientTransform") != null) g.gt = transform(e.getString("gradientTransform"));
      g.x1 = coord(e, "x1"); g.y1 = coord(e, "y1"); g.x2 = coord(e, "x2"); g.y2 = coord(e, "y2");
      g.cx = coord(e, "cx"); g.cy = coord(e, "cy"); g.r = coord(e, "r");
      for (XML s : e.getChildren()) if (tag(s).equals("stop")) {
        HashMap<String, String> st = new HashMap<String, String>();
        if (s.getString("stop-color") != null) st.put("stop-color", s.getString("stop-color"));
        if (s.getString("stop-opacity") != null) st.put("stop-opacity", s.getString("stop-opacity"));
        applyClasses(s, st);
        applyDeclarations(s.getString("style"), st);
        String off = s.getString("offset");
        float o = off == null ? 0 : (off.trim().endsWith("%") ? float(off.trim().replace("%", "")) / 100 : float(off.trim()));
        String sc = st.get("stop-color") == null ? "black" : st.get("stop-color").trim().toLowerCase();
        int col = paint(sc);
        // a see-through stop (stop-opacity under 50 %, "transparent", rgba alpha 0) is the bare fabric
        float op = st.get("stop-opacity") == null ? 1 : float(st.get("stop-opacity").trim().replace("%", "")) / (st.get("stop-opacity").contains("%") ? 100 : 1);
        if (sc.startsWith("rgba") || sc.startsWith("hsla")) {
          String[] parts = sc.substring(sc.indexOf('(') + 1, sc.indexOf(')') > 0 ? sc.indexOf(')') : sc.length()).split("[,\\s/]+");
          if (parts.length > 3) op *= parts[3].endsWith("%") ? float(parts[3].replace("%", "")) / 100 : float(parts[3]);
        }
        boolean clear = sc.equals("transparent") || sc.equals("none") || (!Float.isNaN(op) && op < 0.5f);
        g.offsets.append(Float.isNaN(o) ? 0 : constrain(o, 0, 1));
        g.colours.append(clear ? FABRIC : col == NO_PAINT ? 0xff000000 : col);
      }
      if (id != null) gradients.put(id, g);
    }
    for (XML c : e.getChildren()) index(c);
  }

  Float coord(XML e, String a) {
    String s = e.getString(a);
    if (s == null) return null;
    s = s.trim();
    return s.endsWith("%") ? float(s.replace("%", "")) / 100 : len(s);
  }

  // A gradient may borrow its stops and geometry from another one (href).
  SvgGradient resolve(String id) {
    SvgGradient out = new SvgGradient();
    SvgGradient g = gradients.get(id);
    if (g == null) return null;
    out.radial = g.radial;
    for (int hop = 0; g != null && hop < 10; hop++) {
      if (out.x1 == null) out.x1 = g.x1; if (out.y1 == null) out.y1 = g.y1;
      if (out.x2 == null) out.x2 = g.x2; if (out.y2 == null) out.y2 = g.y2;
      if (out.cx == null) out.cx = g.cx; if (out.cy == null) out.cy = g.cy; if (out.r == null) out.r = g.r;
      if (out.userSpace == null) out.userSpace = g.userSpace;
      if (out.gt == null) out.gt = g.gt;
      if (out.offsets.size() == 0) { out.offsets = g.offsets; out.colours = g.colours; }
      g = g.href != null && g.href.startsWith("#") ? gradients.get(g.href.substring(1)) : null;
    }
    return out.offsets.size() == 0 ? null : out;
  }

  // ---- styles ------------------------------------------------------------------
  void parseCss(String text) {
    if (text == null) return;
    text = text.replaceAll("(?s)/\\*.*?\\*/", "");
    java.util.regex.Matcher m = java.util.regex.Pattern.compile("([^{}]+)\\{([^}]*)\\}").matcher(text);
    while (m.find()) for (String sel : m.group(1).split(",")) {
      sel = sel.trim();
      if (!css.containsKey(sel)) css.put(sel, new HashMap<String, String>());
      applyDeclarations(m.group(2), css.get(sel));
    }
  }
  void applyDeclarations(String text, HashMap<String, String> into) {
    if (text == null) return;
    for (String d : text.split(";")) {
      int c = d.indexOf(':');
      if (c > 0) into.put(d.substring(0, c).trim(), d.substring(c + 1).trim());
    }
  }
  void applyClasses(XML e, HashMap<String, String> into) {
    HashMap<String, String> byTag = css.get(tag(e));
    if (byTag != null) into.putAll(byTag);
    String cls = e.getString("class");
    if (cls != null) for (String c : cls.trim().split("\\s+")) if (css.containsKey("." + c)) into.putAll(css.get("." + c));
    String id = e.getString("id");
    if (id != null && css.containsKey("#" + id)) into.putAll(css.get("#" + id));
  }
  // Inherited values, then attributes, then CSS rules, then the style attribute.
  HashMap<String, String> style(XML e, HashMap<String, String> parent) {
    HashMap<String, String> s = new HashMap<String, String>();
    for (String k : INHERITED) if (parent.containsKey(k)) s.put(k, parent.get(k));
    for (String k : STYLED) if (e.getString(k) != null) s.put(k, e.getString(k));
    applyClasses(e, s);
    applyDeclarations(e.getString("style"), s);
    return s;
  }

  // ---- tree walk ---------------------------------------------------------------
  void walk(XML e, AffineTransform parent, HashMap<String, String> parentStyle, SvgLayer layer, int depth) {
    String t = tag(e);
    if (t.startsWith("#") || skipped(t) || depth > 40) return;
    HashMap<String, String> st = style(e, parentStyle);
    if ("none".equals(st.get("display")) || "hidden".equals(st.get("visibility"))) return;
    AffineTransform ctm = new AffineTransform(parent);
    if (e.getString("transform") != null) ctm.concatenate(transform(e.getString("transform")));
    if (t.equals("g") || t.equals("a") || t.equals("switch") || t.equals("svg")) {
      for (XML c : e.getChildren()) walk(c, ctm, st, layer, depth + 1);
      return;
    }
    if (t.equals("use")) {
      String h = e.getString("xlink:href") != null ? e.getString("xlink:href") : e.getString("href");
      XML target = h != null && h.startsWith("#") ? byId.get(h.substring(1)) : null;
      if (target == null) return;
      ctm.translate(num(e, "x"), num(e, "y"));
      if (tag(target).equals("symbol")) { for (XML c : target.getChildren()) walk(c, ctm, st, layer, depth + 1); }
      else walk(target, ctm, st, layer, depth + 1);
      return;
    }
    Path2D.Double local = geometry(e, t);
    if (local == null) {
      if (t.equals("text") || t.equals("image") || t.equals("foreignObject")) unsupported++;
      return;
    }
    SvgItem it = new SvgItem();
    it.name = e.getString("id") != null ? e.getString("id") : t + " " + (layer.items.size() + 1);
    it.path = new Path2D.Double(local, ctm);
    it.evenOdd = "evenodd".equals(st.get("fill-rule"));
    it.path.setWindingRule(it.evenOdd ? Path2D.WIND_EVEN_ODD : Path2D.WIND_NON_ZERO);
    String fill = st.containsKey("fill") ? st.get("fill") : "black";
    if (!zero(st.get("fill-opacity"))) {
      if (fill.startsWith("url(")) {
        String id = fill.substring(fill.indexOf('#') + 1, fill.indexOf(')')).trim().replace("\"", "").replace("'", "");
        SvgGradient g = resolve(id);
        if (g == null) unsupported++;         // a pattern, or a missing gradient
        else setGradient(it, g, id, local, ctm);
      } else it.fill = paint(fill);
    }
    if (st.containsKey("stroke") && !zero(st.get("stroke-opacity"))) {
      String s = st.get("stroke");
      it.stroke = s.startsWith("url(") ? 0xff000000 : paint(s);
      if (s.startsWith("url(")) gradientStrokes++;
    }
    float sw = st.containsKey("stroke-width") ? len(st.get("stroke-width")) : 1;
    it.strokeW = sw * (float) Math.sqrt(Math.abs(ctm.getDeterminant()));
    if (it.fill == NO_PAINT && it.stroke == NO_PAINT) return;
    // A fill with no area (a line, an open straight path) draws nothing; SVG's
    // default black fill on such shapes is not a colour of the design.
    if (it.fill != NO_PAINT && new Area(it.path).isEmpty()) {
      it.fill = NO_PAINT; it.gradient = false;
      if (it.stroke == NO_PAINT) { invisible++; return; }
    }
    it.bounds = tightBounds(it.path);
    if (it.stroke != NO_PAINT) { double m = it.strokeW / 2; it.bounds.setRect(it.bounds.getX() - m, it.bounds.getY() - m, it.bounds.getWidth() + 2 * m, it.bounds.getHeight() + 2 * m); }
    if (it.grad != null) it.grad.items.add(it);
    layer.items.add(it);
  }

  boolean zero(String s) { return s != null && float(s.trim()) == 0; }
  // Colours the design uses with the current gradient choices, in order of appearance.
  void refreshColours() {
    IntList c = new IntList();
    for (SvgLayer l : layers) for (SvgItem it : l.items) {
      if (it.gradient) { for (int k : it.grad.usedColours()) if (!c.hasValue(k)) c.append(k); }
      else if (it.fill != NO_PAINT && !c.hasValue(it.fill)) c.append(it.fill);
      if (it.stroke != NO_PAINT && !c.hasValue(it.stroke)) c.append(it.stroke);
    }
    colours = c;
  }

  ArrayList<GradInfo> gradientList() {
    ArrayList<GradInfo> out = new ArrayList<GradInfo>();
    for (GradInfo g : grads.values()) if (!g.items.isEmpty()) out.add(g);
    return out;
  }

  // Every stop is kept; the GRADIENTS tab decides which ones are sewn.
  void setGradient(SvgItem it, SvgGradient g, String id, Path2D.Double local, AffineTransform ctm) {
    it.fill = g.colours.get(0);
    boolean varies = false;
    for (int i = 1; i < g.colours.size(); i++) if (g.colours.get(i) != g.colours.get(0)) varies = true;
    if (!varies || g.offsets.get(g.offsets.size() - 1) - g.offsets.get(0) < 1e-4f) return;   // one colour: a plain fill
    GradInfo gi = grads.get(id);
    if (gi == null) {
      gi = new GradInfo();
      gi.id = id; gi.radial = g.radial; gi.offs = g.offsets; gi.cols = g.colours;
      grads.put(id, gi);
    }
    boolean user = g.userSpace != null && g.userSpace;
    it.gradient = true; it.radial = g.radial; it.grad = gi;
    it.gx1 = g.x1 == null ? 0 : g.x1; it.gy1 = g.y1 == null ? 0 : g.y1;
    it.gx2 = g.x2 == null ? (user ? it.gx1 + 1 : 1) : g.x2; it.gy2 = g.y2 == null ? it.gy1 : g.y2;
    if (g.radial) { it.gx1 = g.cx == null ? 0.5f : g.cx; it.gy1 = g.cy == null ? 0.5f : g.cy; it.gr = g.r == null ? 0.5f : g.r; }
    it.gradToRoot = new AffineTransform(ctm);
    if (!user) {       // coordinates are fractions of the shape's bounding box
      Rectangle2D b = local.getBounds2D();
      it.gradToRoot.concatenate(new AffineTransform(b.getWidth(), 0, 0, b.getHeight(), b.getX(), b.getY()));
    }
    if (g.gt != null) it.gradToRoot.concatenate(g.gt);
  }

  // ---- geometry ------------------------------------------------------------------
  float num(XML e, String a) { return e.getString(a) == null ? 0 : len(e.getString(a)); }

  Path2D.Double geometry(XML e, String t) {
    Path2D.Double p = new Path2D.Double();
    if (t.equals("path")) { if (e.getString("d") == null) return null; pathData(p, e.getString("d")); }
    else if (t.equals("rect")) {
      float w = num(e, "width"), h = num(e, "height"), rx = num(e, "rx"), ry = num(e, "ry");
      if (w <= 0 || h <= 0) return null;
      if (rx > 0 && ry == 0) ry = rx; if (ry > 0 && rx == 0) rx = ry;
      if (rx > 0) p.append(new RoundRectangle2D.Double(num(e, "x"), num(e, "y"), w, h, min(rx, w / 2) * 2, min(ry, h / 2) * 2), false);
      else p.append(new Rectangle2D.Double(num(e, "x"), num(e, "y"), w, h), false);
    }
    else if (t.equals("circle")) { float r = num(e, "r"); if (r <= 0) return null; p.append(new Ellipse2D.Double(num(e, "cx") - r, num(e, "cy") - r, 2 * r, 2 * r), false); }
    else if (t.equals("ellipse")) { float rx = num(e, "rx"), ry = num(e, "ry"); if (rx <= 0 || ry <= 0) return null; p.append(new Ellipse2D.Double(num(e, "cx") - rx, num(e, "cy") - ry, 2 * rx, 2 * ry), false); }
    else if (t.equals("line")) { p.moveTo(num(e, "x1"), num(e, "y1")); p.lineTo(num(e, "x2"), num(e, "y2")); }
    else if (t.equals("polyline") || t.equals("polygon")) {
      float[] v = numbers(e.getString("points"));
      if (v.length < 4) return null;
      p.moveTo(v[0], v[1]);
      for (int i = 2; i + 1 < v.length; i += 2) p.lineTo(v[i], v[i + 1]);
      if (t.equals("polygon")) p.closePath();
    }
    else return null;
    return p;
  }

  // Path data. Numbers may run together ("1.5.3", "0-1") and arc flags may be glued.
  void pathData(Path2D.Double p, String d) {
    int[] pos = {0};
    char cmd = 0;
    double x = 0, y = 0, sx = 0, sy = 0, px = 0, py = 0;    // current point, subpath start, last control point
    char last = 0;
    while (true) {
      skipSep(d, pos);
      if (pos[0] >= d.length()) break;
      char ch = d.charAt(pos[0]);
      if (Character.isLetter(ch) && ch != 'e' && ch != 'E') { cmd = ch; pos[0]++; }
      else if (cmd == 0) break;
      else if (cmd == 'M') cmd = 'L'; else if (cmd == 'm') cmd = 'l';     // extra pairs after a move are lines
      boolean rel = Character.isLowerCase(cmd);
      double ox = rel ? x : 0, oy = rel ? y : 0;
      switch (Character.toUpperCase(cmd)) {
        case 'M': x = ox + nextNum(d, pos); y = oy + nextNum(d, pos); p.moveTo(x, y); sx = x; sy = y; break;
        case 'L': x = ox + nextNum(d, pos); y = oy + nextNum(d, pos); p.lineTo(x, y); break;
        case 'H': x = ox + nextNum(d, pos); p.lineTo(x, y); break;
        case 'V': y = oy + nextNum(d, pos); p.lineTo(x, y); break;
        case 'C': {
          double x1 = ox + nextNum(d, pos), y1 = oy + nextNum(d, pos); px = ox + nextNum(d, pos); py = oy + nextNum(d, pos);
          x = ox + nextNum(d, pos); y = oy + nextNum(d, pos); p.curveTo(x1, y1, px, py, x, y); break;
        }
        case 'S': {
          double x1 = last == 'C' || last == 'S' ? 2 * x - px : x, y1 = last == 'C' || last == 'S' ? 2 * y - py : y;
          px = ox + nextNum(d, pos); py = oy + nextNum(d, pos);
          x = ox + nextNum(d, pos); y = oy + nextNum(d, pos); p.curveTo(x1, y1, px, py, x, y); break;
        }
        case 'Q': px = ox + nextNum(d, pos); py = oy + nextNum(d, pos); x = ox + nextNum(d, pos); y = oy + nextNum(d, pos); p.quadTo(px, py, x, y); break;
        case 'T': {
          px = last == 'Q' || last == 'T' ? 2 * x - px : x; py = last == 'Q' || last == 'T' ? 2 * y - py : y;
          x = ox + nextNum(d, pos); y = oy + nextNum(d, pos); p.quadTo(px, py, x, y); break;
        }
        case 'A': {
          double rx = nextNum(d, pos), ry = nextNum(d, pos), rot = nextNum(d, pos);
          boolean large = nextFlag(d, pos), sweep = nextFlag(d, pos);
          double ex = ox + nextNum(d, pos), ey = oy + nextNum(d, pos);
          arcTo(p, x, y, rx, ry, rot, large, sweep, ex, ey);
          x = ex; y = ey; break;
        }
        case 'Z': p.closePath(); x = sx; y = sy; break;
        default: return;
      }
      last = Character.toUpperCase(cmd);
      if (last == 'Z') cmd = 0;
    }
  }
  void skipSep(String d, int[] pos) {
    while (pos[0] < d.length() && (Character.isWhitespace(d.charAt(pos[0])) || d.charAt(pos[0]) == ',')) pos[0]++;
  }
  double nextNum(String d, int[] pos) {
    skipSep(d, pos);
    int s = pos[0], n = d.length();
    if (pos[0] < n && (d.charAt(pos[0]) == '-' || d.charAt(pos[0]) == '+')) pos[0]++;
    boolean dot = false;
    while (pos[0] < n) {
      char ch = d.charAt(pos[0]);
      if (Character.isDigit(ch)) pos[0]++;
      else if (ch == '.' && !dot) { dot = true; pos[0]++; }
      else if ((ch == 'e' || ch == 'E') && pos[0] + 1 < n && (Character.isDigit(d.charAt(pos[0] + 1)) || d.charAt(pos[0] + 1) == '-' || d.charAt(pos[0] + 1) == '+')) { pos[0] += 2; dot = true; }
      else break;
    }
    if (pos[0] == s) { pos[0] = n; return 0; }           // malformed: stop quietly
    try { return Double.parseDouble(d.substring(s, pos[0])); } catch (Exception e) { return 0; }
  }
  boolean nextFlag(String d, int[] pos) {
    skipSep(d, pos);
    if (pos[0] >= d.length()) return false;
    return d.charAt(pos[0]++) == '1';
  }

  // Elliptical arc, endpoint form to centre form (the standard SVG conversion).
  void arcTo(Path2D.Double p, double x0, double y0, double rx, double ry, double angle, boolean large, boolean sweep, double x, double y) {
    if (rx == 0 || ry == 0) { p.lineTo(x, y); return; }
    if (x0 == x && y0 == y) return;
    double dx2 = (x0 - x) / 2, dy2 = (y0 - y) / 2, a = Math.toRadians(angle % 360), ca = Math.cos(a), sa = Math.sin(a);
    double x1 = ca * dx2 + sa * dy2, y1 = -sa * dx2 + ca * dy2;
    rx = Math.abs(rx); ry = Math.abs(ry);
    double chk = x1 * x1 / (rx * rx) + y1 * y1 / (ry * ry);
    if (chk > 1) { rx *= Math.sqrt(chk); ry *= Math.sqrt(chk); }
    double prx = rx * rx, pry = ry * ry, px1 = x1 * x1, py1 = y1 * y1;
    double sq = Math.max(0, (prx * pry - prx * py1 - pry * px1) / (prx * py1 + pry * px1));
    double coef = (large == sweep ? -1 : 1) * Math.sqrt(sq);
    double cx1 = coef * (rx * y1 / ry), cy1 = coef * -(ry * x1 / rx);
    double cx = (x0 + x) / 2 + (ca * cx1 - sa * cy1), cy = (y0 + y) / 2 + (sa * cx1 + ca * cy1);
    double ux = (x1 - cx1) / rx, uy = (y1 - cy1) / ry, vx = (-x1 - cx1) / rx, vy = (-y1 - cy1) / ry;
    double start = Math.toDegrees((uy < 0 ? -1 : 1) * Math.acos(Math.max(-1, Math.min(1, ux / Math.sqrt(ux * ux + uy * uy)))));
    double nn = Math.sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy));
    double extent = Math.toDegrees((ux * vy - uy * vx < 0 ? -1 : 1) * Math.acos(Math.max(-1, Math.min(1, (ux * vx + uy * vy) / nn))));
    if (!sweep && extent > 0) extent -= 360; else if (sweep && extent < 0) extent += 360;
    Arc2D.Double arc = new Arc2D.Double(cx - rx, cy - ry, rx * 2, ry * 2, -start, -extent, Arc2D.OPEN);
    p.append(AffineTransform.getRotateInstance(a, cx, cy).createTransformedShape(arc), true);
  }

  AffineTransform transform(String s) {
    AffineTransform t = new AffineTransform();
    java.util.regex.Matcher m = java.util.regex.Pattern.compile("(\\w+)\\s*\\(([^)]*)\\)").matcher(s);
    while (m.find()) {
      float[] v = numbers(m.group(2));
      String op = m.group(1);
      if (op.equals("matrix") && v.length == 6) t.concatenate(new AffineTransform(v[0], v[1], v[2], v[3], v[4], v[5]));
      else if (op.equals("translate") && v.length >= 1) t.translate(v[0], v.length > 1 ? v[1] : 0);
      else if (op.equals("scale") && v.length >= 1) t.scale(v[0], v.length > 1 ? v[1] : v[0]);
      else if (op.equals("rotate") && v.length >= 1) { if (v.length >= 3) t.rotate(Math.toRadians(v[0]), v[1], v[2]); else t.rotate(Math.toRadians(v[0])); }
      else if (op.equals("skewX") && v.length >= 1) t.shear(Math.tan(Math.toRadians(v[0])), 0);
      else if (op.equals("skewY") && v.length >= 1) t.shear(0, Math.tan(Math.toRadians(v[0])));
    }
    return t;
  }

  float[] numbers(String s) {
    if (s == null) return new float[0];
    FloatList out = new FloatList();
    int[] pos = {0};
    while (true) {
      skipSep(s, pos);
      if (pos[0] >= s.length()) break;
      int before = pos[0];
      out.append((float) nextNum(s, pos));
      if (pos[0] == before) break;
    }
    return out.array();
  }

  // A length in SVG user units (1 unit = 1 px = 1/96 inch unless a viewBox rescales it).
  float len(String s) {
    s = s.trim();
    float k = 1;
    String[] units = {"mm", "cm", "in", "pt", "pc", "px"};
    float[] factor = {96 / 25.4f, 960 / 25.4f, 96, 96 / 72.0f, 16, 1};
    for (int i = 0; i < units.length; i++) if (s.endsWith(units[i])) { k = factor[i]; s = s.substring(0, s.length() - 2).trim(); break; }
    float v = float(s);
    return Float.isNaN(v) ? 0 : v * k;
  }

  // A colour as 0xffRRGGBB, or NO_PAINT.
  int paint(String s) {
    s = s.trim().toLowerCase();
    if (s.equals("none") || s.equals("transparent") || s.length() == 0) return NO_PAINT;
    try {
      if (s.startsWith("#")) {
        String h = s.substring(1);
        if (h.length() == 3) h = "" + h.charAt(0) + h.charAt(0) + h.charAt(1) + h.charAt(1) + h.charAt(2) + h.charAt(2);
        return 0xff000000 | Integer.parseInt(h.substring(0, 6), 16);
      }
      if (s.startsWith("rgb")) {
        String[] parts = s.substring(s.indexOf('(') + 1, s.indexOf(')')).split("[,\\s/]+");
        int[] c = new int[3];
        for (int i = 0; i < 3; i++) c[i] = constrain(round(parts[i].endsWith("%") ? float(parts[i].replace("%", "")) * 2.55f : float(parts[i])), 0, 255);
        return 0xff000000 | c[0] << 16 | c[1] << 8 | c[2];
      }
    } catch (Exception e) { return 0xff000000; }
    if (s.equals("currentcolor")) return 0xff000000;
    int k = (" " + CSS_COLOURS).indexOf(" " + s + ":");
    if (k >= 0) return 0xff000000 | unhex(CSS_COLOURS.substring(k + s.length() + 1, k + s.length() + 7));
    unknownColours++;
    return 0xff000000;       // currentColor and anything unknown: black
  }
}

// Bounds of what a shape really covers. (Java's own bounds include Bezier
// control points, which lie outside the curve.)
Rectangle2D tightBounds(java.awt.Shape sh) {
  double x0 = Double.MAX_VALUE, y0 = Double.MAX_VALUE, x1 = -Double.MAX_VALUE, y1 = -Double.MAX_VALUE;
  double[] c = new double[6];
  for (PathIterator pi = sh.getPathIterator(null, 0.02); !pi.isDone(); pi.next()) {
    if (pi.currentSegment(c) == PathIterator.SEG_CLOSE) continue;
    x0 = Math.min(x0, c[0]); y0 = Math.min(y0, c[1]); x1 = Math.max(x1, c[0]); y1 = Math.max(y1, c[1]);
  }
  return x0 > x1 ? new Rectangle2D.Double() : new Rectangle2D.Double(x0, y0, x1 - x0, y1 - y0);
}

// Millimetres per SVG user unit, honouring SVG tab > Units per inch.
float mmPerUnit(SvgDoc doc) {
  if (!Float.isNaN(doc.absMmPerUnit)) return doc.absMmPerUnit;
  int u = P.i("svg.dpi");
  float dpi = u == 1 ? 96 : u == 2 ? 72 : (doc.illustrator ? 72 : 96);
  return doc.pxPerUnit * 25.4f / dpi;
}
String unitsNote(SvgDoc doc) {
  if (!Float.isNaN(doc.absMmPerUnit)) return "";
  int u = P.i("svg.dpi");
  return u == 0 && doc.illustrator ? L("   Illustrator file: read at 72 units per inch") : "";
}
AffineTransform svgFin = new AffineTransform();   // SVG root units -> hoop mm, for the last build
AffineTransform itemXf(SvgItem it) { return it.xf != null ? it.xf : svgFin; }

float luminance(int c) { return (0.2126f * red(c) + 0.7152f * green(c) + 0.0722f * blue(c)) / 255; }

// ---- The SVG generator --------------------------------------------------------
SvgDoc svgDoc;
String pendingSvg;            // set by the file dialog (another thread), picked up in draw()
String svgNote = "";

void svgSelected(File f) { if (f != null) pendingSvg = f.getAbsolutePath(); }

boolean loadSvg(String path) {
  SvgDoc old = svgDoc;
  SvgDoc doc = new SvgDoc(path);
  if (doc.error != null) { status = L("SVG ") + doc.name + ": " + doc.error; println(status); return false; }
  // Reloading the same file keeps the layer settings and thread choices.
  if (old != null && old.path.equals(doc.path)) {
    doc.threadOf.putAll(old.threadOf);
    doc.weightOf.putAll(old.weightOf);
    for (SvgLayer l : doc.layers) for (SvgLayer o : old.layers) if (o.name.equals(l.name)) {
      l.on = o.on; l.over.putAll(o.over);
      for (int k = 0; k < min(l.items.size(), o.items.size()); k++) {
        l.items.get(k).over.putAll(o.items.get(k).over);
        l.items.get(k).threadOf.putAll(o.items.get(k).threadOf);
        l.items.get(k).removed = o.items.get(k).removed;
      }
    }
    for (GradInfo g : doc.grads.values()) {
      GradInfo o = old.grads.get(g.id);
      if (o != null) { g.over.putAll(o.over); g.stops = o.stops; g.stopA = o.stopA; g.stopB = o.stopB; g.swap = o.swap; }
    }
  } else {
    gui.layerSel = -1;
    gui.sel.clear();
    P.set("svg.size", 0);          // a new file starts at real size; fitted below only if it must be
  }
  svgDoc = doc;
  fileDoc = doc;
  P.set("gen.type", SVG_GEN);
  // Larger than the hoop at real size: fit it, and say so.
  Rectangle2D box = null;
  for (SvgLayer l : doc.layers) for (SvgItem it : l.items) { if (box == null) box = (Rectangle2D) it.bounds.clone(); else box.add(it.bounds); }
  String fitted = "";
  float k = mmPerUnit(doc) * P.f("svg.scale") / 100;
  Hoop h = hoops[P.i("m.hoop")];
  if (P.i("svg.size") == 0 && box != null && (box.getWidth() * k > h.w - 10 || box.getHeight() * k > h.h - 10)) {
    P.set("svg.size", 1);
    fitted = L("   It is ") + round((float) box.getWidth() * k) + " x " + round((float) box.getHeight() * k) + L(" mm, larger than the hoop: fitted (SVG tab > Size)");
  }
  final String fit2 = fitted;
  final SvgDoc dd = doc;
  status = L("Loading ") + doc.name + "...";
  // built in the background; when it is ready: fit the view and say what was loaded
  requestRebuild(() -> {
    preview.fit();
    status = L("Loaded ") + dd.name + ": " + dd.layers.size() + L(" layer(s), ") + dd.itemCount() + L(" shape(s), ") + dd.colours.size() + L(" colour(s)") + fit2 + svgNote;
    println(status);
  });
  return true;
}

// The topmost visible shape under a point of the preview (screen coordinates).
SvgItem shapeAt(float sx, float sy) {
  if (!svgActive()) return null;
  float x = (sx - preview.ox) / preview.scale, y = (sy - preview.oy) / preview.scale;
  for (int li = svgDoc.layers.size() - 1; li >= 0; li--) {
    SvgLayer l = svgDoc.layers.get(li);
    if (!l.on) continue;
    for (int k = l.items.size() - 1; k >= 0; k--) {
      SvgItem it = l.items.get(k);
      if (it.removed || it.viewHidden || l.viewHidden) continue;
      Rectangle2D bb = itemXf(it).createTransformedShape(it.bounds).getBounds2D();
      if (!bb.contains(x, y) && !bb.intersects(x - 1.5, y - 1.5, 3, 3)) continue;
      java.awt.Shape s = itemXf(it).createTransformedShape(it.path);
      if (it.fill != NO_PAINT && s.contains(x, y)) return it;
      if (it.stroke != NO_PAINT) {
        float tol = max(1.2f, it.strokeW * (float) Math.sqrt(Math.abs(itemXf(it).getDeterminant())) / 2 + 0.6f);
        if (new BasicStroke(tol * 2).createStrokedShape(s).contains(x, y)) return it;
      }
    }
  }
  return null;
}

// Selecting shapes in the preview. add: Cmd or Shift held (toggle that shape).
void selectShapeAt(float sx, float sy, boolean add) {
  SvgItem it = shapeAt(sx, sy);
  if (!add) gui.sel.clear();
  if (it != null) {
    if (add && gui.sel.contains(it)) gui.sel.remove(it); else if (!gui.sel.contains(it)) gui.sel.add(it);
  }
  afterSelection();
}

// Every visible shape touching a rectangle of the preview (screen coordinates).
void selectShapesIn(float x0, float y0, float x1, float y1, boolean add) {
  if (!svgActive()) return;
  if (!add) gui.sel.clear();
  Rectangle2D r = new Rectangle2D.Float((min(x0, x1) - preview.ox) / preview.scale, (min(y0, y1) - preview.oy) / preview.scale,
    abs(x1 - x0) / preview.scale, abs(y1 - y0) / preview.scale);
  for (SvgLayer l : svgDoc.layers) if (l.on && !l.viewHidden) for (SvgItem it : l.items) if (!it.removed && !it.viewHidden)
    if (!gui.sel.contains(it) && itemXf(it).createTransformedShape(it.bounds).intersects(r)) gui.sel.add(it);
  afterSelection();
}

void selectAllShapes() {
  if (!svgActive()) return;
  gui.sel.clear();
  for (SvgLayer l : svgDoc.layers) if (l.on && !l.viewHidden) for (SvgItem it : l.items) if (!it.removed && !it.viewHidden) gui.sel.add(it);
  afterSelection();
}

void afterSelection() {
  ArrayList<SvgItem> ss = gui.editShapes();
  if (ss.isEmpty()) {
    status = L("No shape selected: the stitch tabs change ") + (gui.editLayer() != null ? L("layer ") + gui.editLayer().name : L("the whole composition"));
    return;
  }
  gui.layerSel = svgDoc.layers.indexOf(gui.layerOf(ss.get(0)));
  if (P.groups.get(gui.group).equals("DESIGN")) gui.goTo("EASY");   // only leave the DESIGN tab; stay elsewhere
  status = ss.size() == 1 ? L("Selected ") + ss.get(0).name + L(": the stitch tabs now change this shape only (orange = its own value)")
    : ss.size() + L(" shapes selected: changes in the stitch tabs go to all of them");
}

void openSvg() { selectInput("Choose an SVG file to embroider", "svgSelected"); }

// Settings plus, when an SVG is in use, its file, layer settings and thread choices.
JSONObject sessionJSON() {
  JSONObject j = P.toJSON();
  if(sharedFillGenerator==P.i("gen.type")) j.setBoolean("sharedRecipeFill",true);
  notesToJSON(j); tileToJSON(j); extrasToJSON(j);
  if (!objOver.isEmpty()) {
    JSONObject os = new JSONObject();
    for (int i : objOver.keySet()) if (!objOver.get(i).isEmpty()) {
      JSONObject o = new JSONObject();
      for (String id : objOver.get(i).keySet()) o.setFloat(id, objOver.get(i).get(id));
      os.setJSONObject(str(i), o);
    }
    j.setJSONObject("objects", os);
  }
  if (objRemoved.size() > 0) {
    JSONArray ra = new JSONArray();
    for (int i : objRemoved) ra.append(i);
    j.setJSONArray("removedObjects", ra);
  }
  if (svgDoc != null) {
    JSONObject s = new JSONObject();
    s.setString("file", svgDoc.path);
    JSONObject th = new JSONObject();
    for (int c : svgDoc.threadOf.keySet()) th.setString(threadKey(c), threadKey(svgDoc.threadOf.get(c)));
    s.setJSONObject("threads", th);
    JSONObject wt = new JSONObject();
    for (int c : svgDoc.weightOf.keySet()) wt.setInt(threadKey(c), svgDoc.weightOf.get(c));
    if (wt.size() > 0) s.setJSONObject("weights", wt);
    JSONArray ls = new JSONArray();
    for (SvgLayer l : svgDoc.layers) {
      JSONObject o = new JSONObject();
      o.setString("name", l.name);
      o.setBoolean("on", l.on);
      JSONObject ov = new JSONObject();
      for (String id : l.over.keySet()) ov.setFloat(id, l.over.get(id));
      o.setJSONObject("settings", ov);
      JSONArray shapes = new JSONArray();
      for (int k = 0; k < l.items.size(); k++) if (!l.items.get(k).over.isEmpty() || !l.items.get(k).threadOf.isEmpty() || l.items.get(k).removed) {
        JSONObject so = new JSONObject();
        so.setInt("index", k);
        so.setString("name", l.items.get(k).name);
        if (l.items.get(k).removed) so.setBoolean("removed", true);
        JSONObject sv = new JSONObject();
        for (String id : l.items.get(k).over.keySet()) sv.setFloat(id, l.items.get(k).over.get(id));
        so.setJSONObject("settings", sv);
        JSONObject st = new JSONObject();
        for (int c : l.items.get(k).threadOf.keySet()) st.setString(threadKey(c), threadKey(l.items.get(k).threadOf.get(c)));
        if (st.size() > 0) so.setJSONObject("threads", st);
        shapes.append(so);
      }
      o.setJSONArray("shapes", shapes);
      ls.append(o);
    }
    s.setJSONArray("layers", ls);
    JSONObject gs = new JSONObject();
    for (GradInfo g : svgDoc.grads.values()) {
      JSONObject o = new JSONObject();
      o.setInt("stops", g.stops); o.setInt("from", g.stopA); o.setInt("to", g.stopB); o.setBoolean("endFirst", g.swap);
      JSONObject ov = new JSONObject();
      for (String id : g.over.keySet()) ov.setFloat(id, g.over.get(id));
      o.setJSONObject("settings", ov);
      gs.setJSONObject(g.id, o);
    }
    s.setJSONObject("gradients", gs);
    j.setJSONObject("svg", s);
  }
  return j;
}

void applySession(JSONObject j) {
  JSONObject s = j.hasKey("svg") ? j.getJSONObject("svg") : null;
  if (s != null && s.getString("file", "").equals("composition")) {
    // a generated composition is made again from its settings (same seed, same shapes)
    P.fromJSON(j);
    compDoc = null;
    rebuild();
  } else if (s != null && new File(s.getString("file", "")).isFile()) {
    svgDoc = null;
    loadSvg(s.getString("file"));
  }
  applySessionTo(j, svgDoc);
}

// Settings, and the SVG's layer, shape, gradient and thread choices, onto a loaded SVG.
void applySessionTo(JSONObject j, SvgDoc doc) {
  JSONObject s = j.hasKey("svg") ? j.getJSONObject("svg") : null;
  P.fromJSON(j);
  sharedFillGenerator=j.getBoolean("sharedRecipeFill",false)?P.i("gen.type"):-1;
  notesFromJSON(j); tileFromJSON(j); extrasFromJSON(j);
  objOver.clear();
  objRemoved.clear();
  if (j.hasKey("removedObjects")) { JSONArray ra = j.getJSONArray("removedObjects"); for (int i = 0; i < ra.size(); i++) objRemoved.append(ra.getInt(i)); }
  lastGen = P.i("gen.type");
  if (j.hasKey("objects")) {
    JSONObject os = j.getJSONObject("objects");
    for (Object key : os.keys()) {
      HashMap<String, Float> m = new HashMap<String, Float>();
      JSONObject o = os.getJSONObject((String) key);
      for (Object id : o.keys()) if (P.map.containsKey((String) id)) m.put((String) id, o.getFloat((String) id));
      objOver.put(int((String) key), m);
    }
  }
  if (s != null && doc != null) {
    JSONObject th = s.getJSONObject("threads");
    if (th != null) for (Object key : th.keys()) doc.threadOf.put(threadFromKey((String) key), threadFromKey(th.getString((String) key)));
    JSONObject wt = s.hasKey("weights") ? s.getJSONObject("weights") : null;
    if (wt != null) for (Object key : wt.keys()) doc.weightOf.put(threadFromKey((String) key), constrain(wt.getInt((String) key), 0, 3));
    JSONArray ls = s.getJSONArray("layers");
    if (ls != null) for (int i = 0; i < ls.size(); i++) {
      JSONObject o = ls.getJSONObject(i);
      for (SvgLayer l : doc.layers) if (l.name.equals(o.getString("name"))) {
        l.on = o.getBoolean("on", true);
        JSONObject ov = o.getJSONObject("settings");
        if (ov != null) for (Object key : ov.keys()) if (P.map.containsKey((String) key)) l.over.put((String) key, ov.getFloat((String) key));
        JSONArray shapes = o.hasKey("shapes") ? o.getJSONArray("shapes") : null;
        if (shapes != null) for (int k = 0; k < shapes.size(); k++) {
          JSONObject so = shapes.getJSONObject(k);
          int idx = so.getInt("index", -1);
          if (idx < 0 || idx >= l.items.size()) continue;
          JSONObject sv = so.getJSONObject("settings");
          if (sv != null) for (Object key : sv.keys()) if (P.map.containsKey((String) key)) l.items.get(idx).over.put((String) key, sv.getFloat((String) key));
          l.items.get(idx).removed = so.getBoolean("removed", false);
          JSONObject st = so.hasKey("threads") ? so.getJSONObject("threads") : null;
          if (st != null) for (Object key : st.keys()) l.items.get(idx).threadOf.put(threadFromKey((String) key), threadFromKey(st.getString((String) key)));
        }
      }
    }
    JSONObject gs = s.hasKey("gradients") ? s.getJSONObject("gradients") : null;
    if (gs != null) for (GradInfo g : doc.grads.values()) if (gs.hasKey(g.id)) {
      JSONObject o = gs.getJSONObject(g.id);
      g.stops = o.getInt("stops", 0); g.stopA = o.getInt("from", 0); g.stopB = o.getInt("to", -1); g.swap = o.getBoolean("endFirst", false);
      JSONObject ov = o.getJSONObject("settings");
      if (ov != null) for (Object key : ov.keys()) if (P.map.containsKey((String) key)) g.over.put((String) key, ov.getFloat((String) key));
    }
  }
  rebuild();
}

final int SVG_GEN = 4;        // position of "SVG file" in the generator list

class SvgGen extends Generator {
  String name() { return "SVG file"; }

  void build(Design d) {
    svgNote = "";
    SvgDoc doc = svgDoc;
    if (doc != null) doc.refreshColours();
    if (doc == null) { svgNote = L("   Open an SVG from the SVG tab (or press O)"); return; }
    // Size and position: real size (times the scale slider) or fitted to the hoop, centred.
    Rectangle2D box = null;
    // All layers, shown or not, so that hiding one does not move the others.
    for (SvgLayer l : doc.layers) for (SvgItem it : l.items) {
      if (box == null) box = (Rectangle2D) it.bounds.clone(); else box.add(it.bounds);
    }
    if (box == null) return;
    float s = mmPerUnit(doc) * P.f("svg.scale") / 100;
    if (P.i("svg.size") == 1) s = (float) Math.min((d.hoop.w - 10) / Math.max(box.getWidth(), 1e-6), (d.hoop.h - 10) / Math.max(box.getHeight(), 1e-6));
    // a tapestry: the drawing fitted inside the tapestry's size
    if (tapOn() && P.i("tap.size") == 0) s = (float) Math.min(P.f("tap.w") / Math.max(box.getWidth(), 1e-6), P.f("tap.h") / Math.max(box.getHeight(), 1e-6));
    AffineTransform fin = new AffineTransform(s, 0, 0, s, -box.getCenterX() * s, -box.getCenterY() * s);
    svgFin = fin;
    // TRANSFORM: each shape about its own centre, then its layer about the
    // layer's centre, then the whole design about the hoop centre
    AffineTransform whole = xfFrom(null, 0, 0);
    for (SvgLayer l : doc.layers) {
      Rectangle2D lb = null;
      for (SvgItem it : l.items) { Rectangle2D b = fin.createTransformedShape(it.bounds).getBounds2D(); if (lb == null) lb = b; else lb.add(b); }
      if (lb == null) continue;
      AffineTransform lt = xfFrom(l.over.isEmpty() ? new HashMap<String, Float>() : l.over, lb.getCenterX(), lb.getCenterY());
      for (SvgItem it : l.items) {
        Rectangle2D ib = fin.createTransformedShape(it.bounds).getBounds2D();
        AffineTransform t = new AffineTransform(whole);
        t.concatenate(lt);
        t.concatenate(xfFrom(it.over.isEmpty() ? new HashMap<String, Float>() : it.over, ib.getCenterX(), ib.getCenterY()));
        t.concatenate(fin);
        it.xf = t;
      }
    }

    HashMap<Integer, Integer> threadIndex = new HashMap<Integer, Integer>();
    int tiny = 0;
    // for knock-out: the drawing order of the visible shapes and their bounds; the
    // shapes above one are found by their bounds, only when asked (see aboveOf)
    koOrder = new ArrayList<SvgItem>(); koBounds = new ArrayList<Rectangle2D>(); koIndex = new HashMap<SvgItem, Integer>(); koCache = new HashMap<String, Area>(); koRingCache.clear();
    for (SvgLayer l : doc.layers) if (l.on) for (SvgItem it : l.items) if (!it.removed) {
      koIndex.put(it, koOrder.size()); koOrder.add(it);
      koBounds.add(it.xf.createTransformedShape(it.path).getBounds2D());
    }
    for (int li = 0; li < doc.layers.size(); li++) {
      SvgLayer layer = doc.layers.get(li);
      if (!layer.on) continue;
      ArrayList<EmbObject> objs = new ArrayList<EmbObject>();
      HashMap<EmbObject, Integer> objSeq = new HashMap<EmbObject, Integer>();
      HashMap<EmbObject, Integer> objStep = new HashMap<EmbObject, Integer>();   // appliqué steps keep their order
      ArrayList<Rectangle2D> boxes = new ArrayList<Rectangle2D>();
      IntList threadsOf = new IntList();
      boolean keepStacking;
      float joinDist = 0;
      ArrayList<ArrayList<PVector>> pendingRuns = new ArrayList<ArrayList<PVector>>();
      HashMap<Integer, Float> pendingWeight = new HashMap<Integer, Float>();   // joined runs: their colour's weight, by thread
      HashMap<Integer, Integer> pendingPasses = new HashMap<Integer, Integer>();   // joined runs: passes from the lines' width (Auto)
      IntList pendingThreads = new IntList();
      P.setCtx(layer.over);            // from here every P.f() sees this layer's own settings
      try {
        boolean fills = P.b("svg.fills"), strokes = P.b("svg.strokes");
        int strokeAs = P.i("svg.strokeas");
        float satinMin = P.f("svg.satinmin"), forceW = P.f("svg.strokew");
        keepStacking = P.i("svg.order") == 0;
        joinDist = P.f("svg.join");
        // TRANSFORM > Copies: each shape is built once per copy (its transform
        // carried round the hoop centre or along the grid); the original comes first.
        ArrayList<SvgItem> runItems = new ArrayList<SvgItem>();
        ArrayList<AffineTransform> runXf = new ArrayList<AffineTransform>();
        HashMap<SvgItem, AffineTransform> baseXf = new HashMap<SvgItem, AffineTransform>();
        for (SvgItem it : layer.items) {
          if (it.removed) continue;
          HashMap<String, Float> cctx = new HashMap<String, Float>(layer.over); cctx.putAll(it.over);
          P.setCtx(cctx);
          baseXf.put(it, it.xf);
          for (AffineTransform c : copyTransforms()) { AffineTransform t = new AffineTransform(c); t.concatenate(it.xf); runItems.add(it); runXf.add(t); }
        }
        for (int ri = 0; ri < runItems.size(); ri++) {
          SvgItem it = runItems.get(ri);
          boolean original = ri == 0 || runItems.get(ri - 1) != it;
          final AffineTransform ixf = runXf.get(ri);      // this copy's transform (the shape's own ixf is left alone)
          // a shape's own settings sit on top of its layer's
          HashMap<String, Float> itemCtx = layer.over;
          if (!it.over.isEmpty()) { itemCtx = new HashMap<String, Float>(layer.over); itemCtx.putAll(it.over); }
          P.setCtx(itemCtx);
          buildingItemTL.set(it);
          int objStart = objs.size(), seqOrder = P.i("seq.order");
          boolean seqStop = P.b("seq.stop") && original;
          fills = P.b("svg.fills"); strokes = P.b("svg.strokes");
          strokeAs = P.i("svg.strokeas");
          satinMin = P.f("svg.satinmin"); forceW = P.f("svg.strokew");
          Path2D.Double tp = new Path2D.Double(it.path, ixf);
          float xrot = atan2((float) ixf.getShearY(), (float) ixf.getScaleX());
          if (fills && it.fill != NO_PAINT) {
            Area area = new Area(tp);
            ArrayList<ArrayList<PVector>> rings;
            // knock-out: the part hidden under fills drawn later is not sewn
            if (useClipper()) {
              rings = ringsOfArea(area);
              if (original && P.b("svg.knockout")) {
                ArrayList<ArrayList<PVector>> ab = aboveRingsOf(it, P.f("svg.kooverlap"));
                if (ab != null) {
                  rings = clipDifference(rings, ab);
                  // gradients cut their bands out of the area: the area must be the cut one too
                  Path2D.Double cutPath = new Path2D.Double(Path2D.WIND_EVEN_ODD);
                  for (ArrayList<PVector> r : rings) { cutPath.moveTo(r.get(0).x, r.get(0).y); for (PVector v : r) cutPath.lineTo(v.x, v.y); cutPath.closePath(); }
                  area = new Area(cutPath);
                }
              }
            } else {
              if (original && P.b("svg.knockout")) { Area ab = aboveOf(it, P.f("svg.kooverlap")); if (ab != null) area.subtract(ab); }
              rings = ringsOfArea(area);
            }
            if (ringsArea(rings) < 1) tiny++;
            else if (!it.gradient && isFabric(doc, it.fill)) { }      // set to fabric: not sewn
            else if (P.b("app.on")) {
              // Appliqué: (1) placement line on the base fabric, stop: lay the patch;
              // (2) tack-down just inside, stop: trim the patch close to it;
              // (3) satin cover over the raw edge. Sewn in this order, one after another.
              int th = thread(d, doc, threadIndex, it.gradient ? it.grad.cols.get(it.grad.a()) : it.fill);
              float cw = P.f("app.width");
              int k0 = objs.size();
              for (ArrayList<PVector> r : rings) {
                RunObject place = new RunObject(closedCopy(r), th, new RunStyle());
                place.step = "placement";
                objs.add(place);
              }
              for (ArrayList<PVector> r : offsetRings(rings, -0.8f)) {
                RunObject tack = new RunObject(closedCopy(r), th, new RunStyle());
                tack.step = "tack-down";
                objs.add(tack);
              }
              for (ArrayList<PVector> r : offsetRings(rings, -cw * 0.3f)) {
                ArrayList<ArrayList<PVector>> rails = mitredRails(closedCopy(r), cw / 2);
                SatinStyle cst = new SatinStyle();
                cst.spacing /= simplifySpacing(0.35f);       // the cover must stay closed: no simplification
                SatinObject cover = new SatinObject(rails.get(0), rails.get(1), th, cst, true);
                cover.step = "cover";
                objs.add(cover);
              }
              boolean firstTack = true, firstCover = true;
              for (int k = k0; k < objs.size(); k++) {
                EmbObject o = objs.get(k);
                if (o.step.equals("tack-down") && firstTack) { o.stopBefore = true; firstTack = false; }
                if (o.step.equals("cover") && firstCover) { o.stopBefore = true; firstCover = false; }
                objStep.put(o, o.step.equals("placement") ? 0 : o.step.equals("tack-down") ? 1 : 2);
                boxes.add(tp.getBounds2D()); threadsOf.append(th);
              }
            }
            else if (!it.gradient) {
              HashMap<String, Float> keepCtx = colourWeight(doc, it, it.fill);
              FillStyle sfs = new FillStyle();
              P.setCtx(keepCtx);
              sfs.angle += xrot;                      // a rotated shape keeps its stitch direction
              int angleMode = P.i("fill.anglemode");
              ArrayList<ArrayList<PVector>> own = null;          // the shape's own outline: shapes above do not change its direction
              if (angleMode > 0 || sfs.mode == 17) { own = ringsOfArea(new Area(tp)); sfs.angle = shapeAxis(own) + (angleMode == 2 ? HALF_PI : 0); }   // long & short follows the shape
              FillObject sf = new FillObject(rings, thread(d, doc, threadIndex, it.fill), sfs);
              if (sfs.mode == 17) {
                sf.tones = toneThreads(d, sf.thread, P.i("ls.tones"), P.f("ls.contrast") / 100);
                int sign = lightEndSign(own, sfs.angle, P.i("ls.light"));
                sf.lightDir = new PVector(cos(sfs.angle) * sign, sin(sfs.angle) * sign);    // towards the lightest end
              }
              sf.toneA = sf.toneB = luminance(it.fill);
              objs.add(sf);
              boxes.add(tp.getBounds2D()); threadsOf.append(threadIndex.get(svgThreadRgb(doc, it.fill)));
            } else {
              // The gradient's own settings sit on top of the layer's.
              GradInfo gi = it.grad;
              HashMap<String, Float> ctx = new HashMap<String, Float>(layer.over);
              ctx.putAll(gi.over);
              ctx.putAll(it.over);
              P.setCtx(ctx);
              ArrayList<int[]> pairs = gi.pairs();
              if (pairs.isEmpty() && !isFabric(doc, gi.cols.get(gi.a()))) {
                HashMap<String, Float> keepCtx = colourWeight(doc, it, gi.cols.get(gi.a()));
                objs.add(new FillObject(rings, thread(d, doc, threadIndex, gi.cols.get(gi.a())), new FillStyle()));
                P.setCtx(keepCtx);
                boxes.add(tp.getBounds2D()); threadsOf.append(threadIndex.get(svgThreadRgb(doc, gi.cols.get(gi.a()))));
              }
              for (int[] pr : pairs) {
                // Bands: each pair of neighbouring stops sews its own strip of the shape.
                Area piece = pairs.size() > 1 ? bandArea(area, it, ixf, pr, pr[0] == 0, pr[1] == gi.n() - 1) : area;
                ArrayList<ArrayList<PVector>> pr_rings = ringsOfArea(piece);
                if (ringsArea(pr_rings) < 0.5f) continue;
                int ca = gi.cols.get(pr[0]), cb = gi.cols.get(pr[1]);
                boolean flip = gi.swap;
                if (gi.swap) { int t = ca; ca = cb; cb = t; }
                boolean fabA = isFabric(doc, ca), fabB = isFabric(doc, cb);
                if (fabA && fabB) continue;                     // fabric to fabric: nothing to sew
                if (fabA) { int t = ca; ca = cb; cb = t; flip = !flip; }      // the thread is always A
                boolean toFabric = fabA || fabB;
                if (toFabric) { P.setCtx(new HashMap<String, Float>(ctx)); P.ctx().put("blend.fabric", 1f); }
                int thA = thread(d, doc, threadIndex, ca), thB = toFabric ? thA : thread(d, doc, threadIndex, cb);
                HashMap<String, Float> keepCtx = colourWeight(doc, it, ca);      // thread A's weight
                FillStyle fs = new FillStyle();
                P.setCtx(keepCtx);
                FillObject f = new FillObject(pr_rings, thA, fs);
                if (toFabric) {
                  // one thread thinning out into the bare cloth
                  addBlend(f, fs, it, ixf, thA, gi.offs.get(pr[0]), gi.offs.get(pr[1]), flip);
                  f.toneA = 1; f.toneB = 0;
                  P.setCtx(ctx);
                  objs.add(f); boxes.add(piece.getBounds2D()); threadsOf.append(thA);
                  continue;
                }
                if (thA != thB) addBlend(f, fs, it, ixf, thB, gi.offs.get(pr[0]), gi.offs.get(pr[1]), gi.swap);
                if (thA == thB) fs.angle += xrot;
                if (fs.mode == 17) fs.angle = shapeAxis(pr_rings) + (P.i("fill.anglemode") == 2 ? HALF_PI : 0);   // long & short: the gradient gives the shades, the shape the direction
                f.toneA = luminance(ca); f.toneB = luminance(cb);
                if (thA == thB) f.toneB = f.toneA;
                objs.add(f); boxes.add(piece.getBounds2D()); threadsOf.append(thA != thB ? -1 : thA);   // -1: two threads
              }
              P.setCtx(itemCtx);
            }
          }
          // the line: the shape's stroke, or (LAYER > Outline shapes that have no line) the
          // edge of a filled shape without one, in the fill's colour and the outline width
          int lineCol = it.stroke;
          boolean outlineOnly = false;
          if (lineCol == NO_PAINT && it.fill != NO_PAINT && P.b("svg.outline")) {
            lineCol = it.gradient ? it.grad.cols.get(it.grad.a()) : it.fill;
            outlineOnly = !isFabric(doc, lineCol);
            if (!outlineOnly) lineCol = NO_PAINT;
          }
          if (strokes && lineCol != NO_PAINT && !isFabric(doc, lineCol)) {
            final float w = forceW > 0 ? forceW : outlineOnly ? P.f("svg.outlinew") : it.strokeW * (float) Math.sqrt(Math.abs(ixf.getDeterminant()));
            boolean satin = strokeAs == 2 || (strokeAs == 0 && w >= satinMin), ripple = strokeAs == 3;
            int th = thread(d, doc, threadIndex, lineCol);
            HashMap<String, Float> keepCtx = colourWeight(doc, it, lineCol);
            if (P.ctx() != keepCtx) pendingWeight.put(th, P.ctx().get("thread.weight"));
            // hidden-line removal: the parts of the line under filled shapes drawn above it are left out
            ArrayList<ArrayList<PVector>> lines = flatten(tp);
            if (outlineOnly) for (ArrayList<PVector> pl : lines) if (PVector.dist(pl.get(0), pl.get(pl.size() - 1)) > 0.01f) pl.add(pl.get(0).copy());   // a fill's edge is always closed
            if (original && P.b("svg.knocklines")) { Area ab = aboveOf(it, 0); if (ab != null) lines = visibleParts(lines, ab); }
            for (ArrayList<PVector> pts : lines) {
              if (polyLen(pts) < 0.6f) { tiny++; continue; }
              if (!satin && !ripple && joinDist > 0) {
                pendingRuns.add(pts); pendingThreads.append(th);
                if (P.i("run.bean") == 3) pendingPasses.put(th, max(autoPasses(w), pendingPasses.containsKey(th) ? pendingPasses.get(th) : 1));
                continue;
              }
              // Satin strokes get mitred corners (see mitredRails).
              if (satin) {
                ArrayList<ArrayList<PVector>> rails = mitredRails(pts, w / 2);
                objs.add(new SatinObject(rails.get(0), rails.get(1), th, new SatinStyle(), true));
              } else if (ripple) objs.add(new RunObject(ripplePath(pts, w, max(0.3f, P.f("hatch.spacing") / densityFactor())), th, new RunStyle()));
              else {
                RunStyle rs = new RunStyle().decoStyle();
                if (P.i("run.bean") == 3) rs.passes = autoPasses(w);
                objs.add(new RunObject(pts, th, rs));
              }
              Rectangle2D bb = boundsOf(pts);
              float m = satin ? w + 0.5f : 0.5f;     // a mitre reaches past half the width
              boxes.add(new Rectangle2D.Double(bb.getX() - m, bb.getY() - m, bb.getWidth() + 2 * m, bb.getHeight() + 2 * m));
              threadsOf.append(th);
            }
            P.setCtx(keepCtx);
          }
          // this shape's objects: where it comes from, its order, a stop before the first
          for (int k = objStart; k < objs.size(); k++) { objs.get(k).src = it; objSeq.put(objs.get(k), seqOrder); }
          if (seqStop && objs.size() > objStart) objs.get(objStart).stopBefore = true;
        }
        buildingItemTL.set(null);
        // Joined running strokes: chained end to end where they (nearly) touch.
        for (ArrayList<PVector> path : joinPaths(pendingRuns, pendingThreads, joinDist)) {
          int th = round(path.get(0).z);
          for (PVector v : path) v.z = 0;
          HashMap<String, Float> keepCtx = P.ctx();
          if (pendingWeight.containsKey(th)) { P.setCtx(keepCtx == null ? new HashMap<String, Float>() : new HashMap<String, Float>(keepCtx)); P.ctx().put("thread.weight", pendingWeight.get(th)); }
          RunStyle jrs = new RunStyle().decoStyle();
          if (pendingPasses.containsKey(th)) jrs.passes = pendingPasses.get(th);
          objs.add(new RunObject(path, th, jrs));
          P.setCtx(keepCtx);
          Rectangle2D bb = boundsOf(path);
          boxes.add(new Rectangle2D.Double(bb.getX() - 0.5f, bb.getY() - 0.5f, bb.getWidth() + 1, bb.getHeight() + 1));
          threadsOf.append(th);
        }
      } finally { P.setCtx(null); }
      // Stacking. The planner may reorder objects inside a design layer to save
      // thread changes, so an object goes one level up whenever it overlaps an
      // earlier object in another thread: it is then always sewn on top of it,
      // as in the drawing. Objects that do not overlap stay free to be grouped.
      int[] level = new int[objs.size()];
      if (keepStacking) for (int k = 0; k < objs.size(); k++) for (int j = 0; j < k; j++) {
        if (!boxes.get(k).intersects(boxes.get(j))) continue;
        boolean differ = threadsOf.get(j) != threadsOf.get(k) || threadsOf.get(k) < 0;
        level[k] = max(level[k], level[j] + (differ ? 1 : 0));
      }
      // SEQUENCE: "Sew it first" goes before every layer, "Sew it last" after (puff still last of all)
      for (int k = 0; k < objs.size(); k++) {
        int key = li * 1000 + min(level[k] + (objStep.containsKey(objs.get(k)) ? 3 * objStep.get(objs.get(k)) : 0), 999);
        Integer so = objSeq.get(objs.get(k));
        if (so != null && so == 1) key -= 500000;
        if (so != null && so == 2) key += 500000;
        d.add(objs.get(k), key);
      }
    }
    if (tiny > 0) svgNote += "   " + tiny + L(" shape(s) too small to sew were left out");
    if (doc.invisible > 0) svgNote += "   " + doc.invisible + L(" invisible shape(s) ignored (fill without area, no stroke)");
    if (doc.unknownColours > 0) svgNote += "   " + doc.unknownColours + L(" colour value(s) not understood, sewn black");
    int flat = 0;
    for (GradInfo g : doc.gradientList()) if (g.pairs().isEmpty() || g.usedColours().size() < 2) flat++;
    if (flat > 0) svgNote += "   " + flat + L(" gradient(s) sewn in one colour (same colour at both chosen stops: see GRADIENTS)");
    int same = 0;
    for (GradInfo g : doc.gradientList()) for (int[] pr : g.pairs()) {
      int ta = svgThreadRgb(doc, g.cols.get(pr[0])), tb = svgThreadRgb(doc, g.cols.get(pr[1]));
      if (ta == tb && ta != FABRIC && g.cols.get(pr[0]) != g.cols.get(pr[1])) { same++; break; }
    }
    if (same > 0) svgNote += "   " + same + L(" gradient(s) sewn solid: both ends use the same thread (to fade one thread out, set the other colour to FABRIC)");
    if (doc.gradientStrokes > 0) svgNote += "   " + doc.gradientStrokes + L(" gradient stroke(s) sewn black");
    svgNote += unitsNote(doc);
    if (doc.unsupported > 0) svgNote += "   " + doc.unsupported + L(" unsupported element(s) ignored (text, image, pattern)");
  }

  // ---- Knock-out and hidden lines ---------------------------------------------------
  ArrayList<SvgItem> koOrder; ArrayList<Rectangle2D> koBounds; HashMap<SvgItem, Integer> koIndex; HashMap<String, Area> koCache;
  // The filled shapes drawn after this one that touch it, as one area (each shrunk
  // by overlap so the shape below runs a little under them), or null.
  Area aboveOf(SvgItem it, float overlap) {
    Integer i = koIndex.get(it);
    if (i == null) return null;
    Rectangle2D b = koBounds.get(i);
    ArrayList<Area> parts = new ArrayList<Area>();
    for (int j = i + 1; j < koOrder.size(); j++) {
      SvgItem o = koOrder.get(j);
      if (o.fill == NO_PAINT || !koBounds.get(j).intersects(b)) continue;
      Area a = koArea(j, overlap);
      if (a != null && !a.isEmpty()) parts.add(a);
    }
    return parts.isEmpty() ? null : unionAll(parts, 0, parts.size());
  }
  // the same with Clipper2: the filled shapes above that touch it, as rings (or null)
  HashMap<String, ArrayList<ArrayList<PVector>>> koRingCache = new HashMap<String, ArrayList<ArrayList<PVector>>>();
  ArrayList<ArrayList<PVector>> aboveRingsOf(SvgItem it, float overlap) {
    Integer i = koIndex.get(it);
    if (i == null) return null;
    Rectangle2D b = koBounds.get(i);
    ArrayList<ArrayList<ArrayList<PVector>>> parts = new ArrayList<ArrayList<ArrayList<PVector>>>();
    for (int j = i + 1; j < koOrder.size(); j++) {
      SvgItem o = koOrder.get(j);
      if (o.fill == NO_PAINT || !koBounds.get(j).intersects(b)) continue;
      String key = j + ":" + overlap;
      ArrayList<ArrayList<PVector>> r = koRingCache.get(key);
      if (r == null) {
        r = ringsOfArea(new Area(new Path2D.Double(o.path, o.xf)));
        if (overlap > 0.01f) r = clipOffset(r, -overlap);
        koRingCache.put(key, r);
      }
      if (!r.isEmpty()) parts.add(r);
    }
    return parts.isEmpty() ? null : clipUnion(parts);
  }

  // Union by halves: much cheaper than adding hundreds of shapes one after another.
  Area unionAll(ArrayList<Area> parts, int a, int b) {
    if (b - a == 1) return new Area(parts.get(a));
    int m = (a + b) / 2;
    Area left = unionAll(parts, a, m);
    left.add(unionAll(parts, m, b));
    return left;
  }
  Area koArea(int j, float overlap) {
    String key = j + ":" + overlap;
    if (koCache.containsKey(key)) return koCache.get(key);
    SvgItem o = koOrder.get(j);
    // thinned within 0.05 mm (half the machine's 0.1 mm step: no stitch can move);
    // hand-drawn outlines with thousands of points make area operations slow
    ArrayList<ArrayList<PVector>> rs = new ArrayList<ArrayList<PVector>>();
    for (ArrayList<PVector> r : ringsOfArea(new Area(new Path2D.Double(o.path, o.xf)))) rs.add(exactGeometry || !geoSimplify ? r : simplifyRing(r, 0.05f));
    Path2D.Double sp = new Path2D.Double(Path2D.WIND_EVEN_ODD);
    for (ArrayList<PVector> r : rs) { if (r.size() < 3) continue; sp.moveTo(r.get(0).x, r.get(0).y); for (PVector v : r) sp.lineTo(v.x, v.y); sp.closePath(); }
    Area a = new Area(sp);
    if (overlap > 0.01f) {
      ArrayList<ArrayList<PVector>> shrunk = offsetRings(rs, -overlap);
      Path2D.Double p = new Path2D.Double(Path2D.WIND_EVEN_ODD);
      for (ArrayList<PVector> r : shrunk) { if (r.size() < 3) continue; p.moveTo(r.get(0).x, r.get(0).y); for (PVector v : r) p.lineTo(v.x, v.y); p.closePath(); }
      a = new Area(p);
    }
    koCache.put(key, a);
    return a;
  }
  // The stretches of the lines outside the area (checked every half millimetre).
  ArrayList<ArrayList<PVector>> visibleParts(ArrayList<ArrayList<PVector>> lines, Area hide) {
    ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
    Rectangle2D hb = hide.getBounds2D();
    for (ArrayList<PVector> pts : lines) {
      ArrayList<PVector> cur = new ArrayList<PVector>();
      for (int i = 0; i < pts.size(); i++) {
        PVector a = pts.get(i), b = i + 1 < pts.size() ? pts.get(i + 1) : null;
        int n = b == null ? 1 : max(1, ceil(PVector.dist(a, b) / 0.5f));
        for (int k = 0; k < n; k++) {
          PVector p = b == null ? a : PVector.lerp(a, b, k / (float) n);
          boolean hidden = hb.contains(p.x, p.y) && hide.contains(p.x, p.y);
          if (!hidden) cur.add(p);
          else if (cur.size() > 1) { out.add(cur); cur = new ArrayList<PVector>(); }
          else cur.clear();
        }
      }
      if (cur.size() > 1) out.add(cur);
    }
    return out;
  }

  // RUN > Passes = Auto: a thin line one pass, a medium one three (bean), a wide one five.
  int autoPasses(float widthMm) { return widthMm < 0.45f ? 1 : widthMm < 0.95f ? 3 : 5; }

  // TRANSFORM > Copies, as transforms in hoop mm (the first one is the shape itself).
  ArrayList<AffineTransform> copyTransforms() {
    ArrayList<AffineTransform> out = new ArrayList<AffineTransform>();
    int mode = P.i("rep.mode");
    if (mode == 1) {
      int n = max(1, P.i("rep.count"));
      for (int i = 0; i < n; i++) out.add(AffineTransform.getRotateInstance(TWO_PI * i / n));
    } else if (mode == 2) {
      int cols = max(1, P.i("rep.cols")), rows = max(1, P.i("rep.rows"));
      float dx = P.f("rep.dx"), dy = P.f("rep.dy");
      out.add(new AffineTransform());
      for (int r = 0; r < rows; r++) for (int c = 0; c < cols; c++) {
        if (r == 0 && c == 0) continue;
        out.add(AffineTransform.getTranslateInstance(c * dx, r * dy));
      }
    } else out.add(new AffineTransform());
    return out;
  }

  // A colour's own thread weight (2 THREADS), unless the shape has its own:
  // P.ctx gets it for the style about to be made. Returns the context to put back.
  HashMap<String, Float> colourWeight(SvgDoc doc, SvgItem it, int colour) {
    HashMap<String, Float> keep = P.ctx();
    if (!doc.weightOf.containsKey(colour) || it.over.containsKey("thread.weight")) return keep;
    P.setCtx(keep == null ? new HashMap<String, Float>() : new HashMap<String, Float>(keep));
    P.ctx().put("thread.weight", (float) doc.weightOf.get(colour));
    return keep;
  }

  int thread(Design d, SvgDoc doc, HashMap<Integer, Integer> index, int svgColour) {
    int rgb = svgThreadRgb(doc, svgColour);
    if (!index.containsKey(rgb)) index.put(rgb, d.thread(rgb, "#" + hex(rgb, 6)));
    return index.get(rgb);
  }

  // Gradient fill: thread A is the first stop, thread B the last. The share of
  // B at a point is how far along the gradient that point lies.
  // Where a point sits along the gradient (0 at its start, 1 at its end), as a
  // function of hoop millimetres.
  float gradientT(SvgItem it, AffineTransform toGrad, float x, float y) {
    double[] q = {x, y};
    toGrad.transform(q, 0, q, 0, 1);
    if (it.radial) return dist((float) q[0], (float) q[1], it.gx1, it.gy1) / max(it.gr, 1e-6f);
    float dx = it.gx2 - it.gx1, dy = it.gy2 - it.gy1;
    return (((float) q[0] - it.gx1) * dx + ((float) q[1] - it.gy1) * dy) / max(dx * dx + dy * dy, 1e-12f);
  }

  // The part of a shape where the gradient runs between two stops: a strip for a
  // linear gradient, a ring for a radial one. The first and last band also take
  // everything before and after the gradient ("pad").
  Area bandArea(Area shape, SvgItem it, AffineTransform fin, int[] pr, boolean first, boolean last) {
    GradInfo gi = it.grad;
    double ta = first ? -1e4 : gi.offs.get(pr[0]), tb = last ? 1e4 : gi.offs.get(pr[1]);
    Path2D.Double band = new Path2D.Double(Path2D.WIND_EVEN_ODD);
    if (it.radial) {
      double ra = Math.max(0, ta) * it.gr, rb = tb * it.gr;
      band.append(new Ellipse2D.Double(it.gx1 - rb, it.gy1 - rb, 2 * rb, 2 * rb), false);
      if (ra > 0) band.append(new Ellipse2D.Double(it.gx1 - ra, it.gy1 - ra, 2 * ra, 2 * ra), false);
    } else {
      double dx = it.gx2 - it.gx1, dy = it.gy2 - it.gy1, L = 1e4;
      band.moveTo(it.gx1 + ta * dx - L * dy, it.gy1 + ta * dy + L * dx);
      band.lineTo(it.gx1 + tb * dx - L * dy, it.gy1 + tb * dy + L * dx);
      band.lineTo(it.gx1 + tb * dx + L * dy, it.gy1 + tb * dy - L * dx);
      band.lineTo(it.gx1 + ta * dx + L * dy, it.gy1 + ta * dy - L * dx);
      band.closePath();
    }
    AffineTransform fwd = new AffineTransform(fin);
    fwd.concatenate(it.gradToRoot);
    Area out = new Area(fwd.createTransformedShape(band));
    out.intersect(shape);
    return out;
  }

  void addBlend(FillObject f, FillStyle fs, final SvgItem it, AffineTransform fin, int threadB, final float oa, final float ob, final boolean swap) {
    final AffineTransform toGrad;
    AffineTransform fwd = new AffineTransform(fin);
    fwd.concatenate(it.gradToRoot);
    try { toGrad = fwd.createInverse(); } catch (Exception e) { return; }      // degenerate: plain fill
    final float dx = it.gx2 - it.gx1, dy = it.gy2 - it.gy1, len2 = dx * dx + dy * dy;
    if (!it.radial && len2 < 1e-12f) return;
    if (fs.mode < 3) fs.mode = 0;      // contour / cross stitch blend as tatami; hatches shade
    f.blend(threadB, (x, y) -> {
      float share = (gradientT(it, toGrad, x, y) - oa) / (ob - oa);
      return swap ? 1 - share : share;
    });
    // Stitch direction: BLEND > Stitch direction (parallel, perpendicular, fixed).
    float ang = 0;
    if (!it.radial) {
      double[] v = {it.gx1, it.gy1, it.gx2, it.gy2};
      fwd.transform(v, 0, v, 0, 2);
      ang = atan2((float) (v[3] - v[1]), (float) (v[2] - v[0]));
    }
    // LAYER > "Gradient fills use this angle too": the layer's stitch angle,
    // unless this gradient has a stitch direction of its own (GRADIENTS tab).
    if (P.b("svg.gradangle") && !it.grad.over.containsKey("blend.dir")) fs.angle = radians(P.f("fill.angle"));
    else fs.angle = blendAngle(ang, !it.radial);
  }

  ArrayList<ArrayList<PVector>> flatten(Path2D.Double p) {
    ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
    ArrayList<PVector> cur = null;
    double[] c = new double[6];
    for (PathIterator pi = p.getPathIterator(null, 0.05); !pi.isDone(); pi.next()) {
      int t = pi.currentSegment(c);
      if (t == PathIterator.SEG_MOVETO) { cur = new ArrayList<PVector>(); out.add(cur); cur.add(new PVector((float) c[0], (float) c[1])); }
      else if (t == PathIterator.SEG_LINETO && cur != null) cur.add(new PVector((float) c[0], (float) c[1]));
      else if (t == PathIterator.SEG_CLOSE && cur != null && cur.size() > 1) cur.add(cur.get(0).copy());
    }
    for (int i = out.size() - 1; i >= 0; i--) if (out.get(i).size() < 2) out.remove(i);
    return out;
  }

  // Satin rails for a stroke, with mitred corners: at each corner the two edges
  // of the column meet on the corner's bisector, so the stitches turn the corner
  // and the outline stays sharp (the last stitch before a corner lies along the
  // bisector). An outer corner sharper than about 60 degrees would mitre too far
  // out, so it is bevelled: the stitches fan round it from the inner corner.
  // The rails come back matched point for point: stitch i runs from L[i] to R[i].
  ArrayList<ArrayList<PVector>> mitredRails(ArrayList<PVector> path, float hw) {
    ArrayList<PVector> p = new ArrayList<PVector>();
    for (PVector v : path) if (p.isEmpty() || PVector.dist(p.get(p.size() - 1), v) > 0.01f) p.add(v);
    boolean closed = p.size() > 3 && PVector.dist(p.get(0), p.get(p.size() - 1)) < 0.02f;
    if (closed) p.remove(p.size() - 1);
    int n = p.size();
    ArrayList<PVector> lv = new ArrayList<PVector>(), rv = new ArrayList<PVector>();
    for (int i = 0; i < n; i++) {
      PVector c = p.get(i);
      PVector a = closed ? p.get((i - 1 + n) % n) : i > 0 ? p.get(i - 1) : null;
      PVector b = closed ? p.get((i + 1) % n) : i < n - 1 ? p.get(i + 1) : null;
      PVector d0 = a == null ? PVector.sub(b, c) : PVector.sub(c, a);
      PVector d1 = b == null ? d0.copy() : PVector.sub(b, c);
      d0.normalize(); d1.normalize();
      PVector n0 = new PVector(-d0.y, d0.x), n1 = new PVector(-d1.y, d1.x);
      PVector m = PVector.add(n0, n1);
      float cosHalf = m.mag() / 2;                 // cosine of half the turn
      if (m.magSq() < 1e-8f) m = d0.copy(); else m.normalize();
      float mitre = hw / max(cosHalf, 0.05f);
      boolean left = d0.x * d1.y - d0.y * d1.x > 0;      // turning left: the left rail is inside
      // the inner point, kept from running past the neighbouring segments
      float segs = min(a == null ? Float.MAX_VALUE : PVector.dist(a, c), b == null ? Float.MAX_VALUE : PVector.dist(b, c));
      float innerLen = min(mitre, sqrt(sq(hw) + sq(segs)));
      PVector inner = PVector.add(c, PVector.mult(m, left ? innerLen : -innerLen));
      ArrayList<PVector> outer = new ArrayList<PVector>();
      if (mitre > 2 * hw) {                        // bevel
        float sgn = left ? -hw : hw;
        outer.add(PVector.add(c, PVector.mult(n0, sgn)));
        outer.add(PVector.add(c, PVector.mult(n1, sgn)));
      } else outer.add(PVector.add(c, PVector.mult(m, left ? -mitre : mitre)));
      for (PVector o : outer) {
        lv.add(left ? inner.copy() : o);
        rv.add(left ? o : inner.copy());
      }
    }
    if (closed) { lv.add(lv.get(0).copy()); rv.add(rv.get(0).copy()); }
    // fill in points between the matched corners, no more than 0.25 mm apart
    ArrayList<PVector> L = new ArrayList<PVector>(), R = new ArrayList<PVector>();
    L.add(lv.get(0)); R.add(rv.get(0));
    for (int k = 0; k + 1 < lv.size(); k++) {
      int cnt = max(1, ceil(max(PVector.dist(lv.get(k), lv.get(k + 1)), PVector.dist(rv.get(k), rv.get(k + 1))) / 0.25f));
      for (int j = 1; j <= cnt; j++) {
        L.add(PVector.lerp(lv.get(k), lv.get(k + 1), j / (float) cnt));
        R.add(PVector.lerp(rv.get(k), rv.get(k + 1), j / (float) cnt));
      }
    }
    ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
    out.add(L); out.add(R);
    return out;
  }

  // Ripple: the stroke echoed side by side across its width, sewn back and forth
  // as one running line.
  ArrayList<PVector> ripplePath(ArrayList<PVector> path, float w, float spacing) {
    ArrayList<PVector> out = new ArrayList<PVector>();
    int n = max(1, floor(w / spacing / 2));
    for (int k = -n; k <= n; k++) {
      ArrayList<PVector> line = k == 0 ? new ArrayList<PVector>(path) : mitredRails(path, abs(k) * spacing).get(k < 0 ? 0 : 1);
      if ((k + n) % 2 == 1) Collections.reverse(line);
      out.addAll(line);
    }
    return out;
  }

  // Chain running strokes whose ends lie within `dist` of each other, either way
  // round. The thread rides in z of the first point.
  ArrayList<ArrayList<PVector>> joinPaths(ArrayList<ArrayList<PVector>> paths, IntList threads, float dist) {
    ArrayList<ArrayList<PVector>> out = new ArrayList<ArrayList<PVector>>();
    if (paths.isEmpty()) return out;
    float cell = max(dist, 0.1f);
    HashMap<Long, ArrayList<Integer>> ends = new HashMap<Long, ArrayList<Integer>>();
    for (int i = 0; i < paths.size(); i++) for (PVector e : new PVector[] {paths.get(i).get(0), paths.get(i).get(paths.get(i).size() - 1)}) {
      long key = ((long) floor(e.x / cell) << 32) ^ (floor(e.y / cell) & 0xffffffffL);
      if (!ends.containsKey(key)) ends.put(key, new ArrayList<Integer>());
      ends.get(key).add(i);
    }
    boolean[] used = new boolean[paths.size()];
    for (int i = 0; i < paths.size(); i++) {
      if (used[i]) continue;
      used[i] = true;
      ArrayList<PVector> chain = new ArrayList<PVector>(paths.get(i));
      for (int side = 0; side < 2; side++) {
        while (true) {
          PVector tip = chain.get(chain.size() - 1);
          int best = -1; boolean flip = false; float bd = dist;
          int gx = floor(tip.x / cell), gy = floor(tip.y / cell);
          for (int a = gx - 1; a <= gx + 1; a++) for (int b = gy - 1; b <= gy + 1; b++) {
            ArrayList<Integer> l = ends.get(((long) a << 32) ^ (b & 0xffffffffL));
            if (l != null) for (int j : l) if (!used[j] && threads.get(j) == threads.get(i)) {
              ArrayList<PVector> q = paths.get(j);
              float d0 = PVector.dist(tip, q.get(0)), d1 = PVector.dist(tip, q.get(q.size() - 1));
              if (d0 <= bd) { bd = d0; best = j; flip = false; }
              if (d1 <= bd) { bd = d1; best = j; flip = true; }
            }
          }
          if (best < 0) break;
          used[best] = true;
          ArrayList<PVector> q = new ArrayList<PVector>(paths.get(best));
          if (flip) Collections.reverse(q);
          chain.addAll(q);
        }
        Collections.reverse(chain);      // then grow the other end
      }
      ArrayList<PVector> c = new ArrayList<PVector>();
      for (PVector v : chain) c.add(v.copy());
      c.get(0).z = threads.get(i);
      out.add(c);
    }
    return out;
  }

  Rectangle2D boundsOf(ArrayList<PVector> pts) {
    float x0 = Float.MAX_VALUE, y0 = Float.MAX_VALUE, x1 = -Float.MAX_VALUE, y1 = -Float.MAX_VALUE;
    for (PVector v : pts) { x0 = min(x0, v.x); y0 = min(y0, v.y); x1 = max(x1, v.x); y1 = max(y1, v.y); }
    return new Rectangle2D.Double(x0, y0, x1 - x0, y1 - y0);
  }

  float ringsArea(ArrayList<ArrayList<PVector>> rings) {
    float total = 0;
    for (ArrayList<PVector> r : rings) {
      float a = 0;
      for (int i = 0; i < r.size(); i++) { PVector p = r.get(i), q = r.get((i + 1) % r.size()); a += p.x * q.y - q.x * p.y; }
      total += abs(a) / 2;
    }
    return total;
  }
}
