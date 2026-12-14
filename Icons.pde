// ---- Small pictures for the options of a setting ---------------------------------
// Drawn in the drop-down lists, next to a setting's value, in the floating bar
// and on the shapes. Lines only, in the current stroke colour.

// Settings that have a picture for each option.
boolean hasIcons(String id) {
  return id != null && (id.equals("fill.mode") || id.equals("svg.strokeas") || id.equals("fill.bend") || id.equals("blend.mode")
    || id.equals("blend.dir") || id.equals("satin.style") || id.equals("hatch.wave") || id.equals("motif.shape")
    || id.equals("fabric.type") || id.equals("rep.mode") || id.equals("seq.order") || id.equals("run.style"));
}

void choiceIcon(String id, int k, float x, float y, float w, float h) {
  noFill();
  float cx = x + w / 2, cy = y + h / 2;
  if (id.equals("fill.mode")) { gui.fillIcon(k, x, y, w, h); return; }
  if (id.equals("svg.strokeas")) { gui.lineIcon(k, x, y, w, h); return; }
  if (id.equals("run.style")) {     // the real stitch path of each style, drawn small (1 unit = 1 px)
    ArrayList<PVector> path = new ArrayList<PVector>();
    path.add(new PVector(x + 3, cy)); path.add(new PVector(x + w - 3, cy));
    ArrayList<PVector> pts = decoLine(path, k, k == 2 ? 6 : 4, h * 0.55f, 9, 11);
    beginShape(); for (PVector p : pts) vertex(p.x, p.y); endShape();
    return;
  }
  if (id.equals("fill.bend")) {
    for (float v = y + 3; v < y + h; v += 4) {
      float px = x, py = v + bendY(k, 0, w, h);
      for (float u = 2; u <= w; u += 2) { float qy = v + bendY(k, u, w, h); line(px, py, x + u, qy); px = x + u; py = qy; }
    }
    return;
  }
  if (id.equals("blend.mode")) {
    // two threads (light and dark strokes) mixing the way the technique does
    for (float u = 0; u < w; u += 2.5f) {
      float t = u / w;
      for (float v = y; v < y + h; v += 3) {
        boolean b = k == 0 ? noiseLike(u, v) < t : k == 1 ? ((int) ((v - y) / 3) % max(1, round(1 + 4 * (1 - t)))) == 0 : k == 2 ? noiseLike(u, v) < t * 0.6f : k == 3 ? noiseLike(u * 3, v * 3) < t : (u < w * t);
        if (k == 1) { if (b) line(x + u, v, x + u + 2.5f, v); }
        else if (b) line(x + u, v, x + u + 2, v);
        else if (k == 4 || k == 2) point(x + u, v);
      }
    }
    return;
  }
  if (id.equals("blend.dir")) {
    // the gradient as an arrow, the stitches as lines
    stroke(255, 170, 80); line(x + 2, cy, x + w - 4, cy); line(x + w - 4, cy, x + w - 8, cy - 3); line(x + w - 4, cy, x + w - 8, cy + 3);
    stroke(200, 208, 205);
    for (float u = 4; u < w - 4; u += 4) {
      if (k == 1) line(x + u - 2, cy - h * 0.3f, x + u + 2, cy - h * 0.3f);
      else if (k == 2 || k == 0) line(x + u, y + 1, x + u, cy - 2);
      else line(x + u - 2, y + 1, x + u + 2, cy - 2);
    }
    return;
  }
  if (id.equals("satin.style")) {
    if (k == 1) { for (float u = 0; u < w; u += 5) { line(x + u, y + h - 2, x + u + 5, y + h - 2); line(x + u, y + h - 2, x + u, y + 2); } return; }
    boolean up = true; float px = x, py = y + 2;
    for (float u = 0; u <= w; u += 2) {
      float carve = k == 2 ? ((u * 0.5f) % 6 < 1 ? 1 : 0) : k == 3 ? (abs(((u * 0.4f) % 8) - 4) < 0.8f ? 1 : 0) : k == 4 ? (sin(u * 0.4f) > 0.85f ? 1 : 0) : 0;
      float qy = up ? y + h - 2 - carve * 3 : y + 2 + carve * 3;
      line(px, py, x + u, qy); px = x + u; py = qy; up = !up;
    }
    return;
  }
  if (id.equals("hatch.wave")) {
    for (float v = y + 4; v < y + h; v += 7) {
      float px = x, py = v;
      for (float u = 1; u <= w; u += 1) {
        float t = u * 0.35f, off;
        if (k == 1) off = 2.5f * sin(t);
        else if (k == 2) off = 2.5f * (abs((t / PI) % 2 - 1) * 2 - 1);
        else if (k == 3) off = sin(t) > 0 ? 2.5f : -2.5f;
        else if (k == 4) off = -2.5f * abs(sin(t / 2));
        else if (k == 5) off = 2.5f * sin(t) - 0.6f * cos(2 * t);
        else off = 0;
        line(px, py, x + u, v + off); px = x + u; py = v + off;
      }
    }
    return;
  }
  if (id.equals("motif.shape")) { motifIcon(k == 7 ? -1 : k, cx, cy, min(w, h) / 2 - 1); return; }
  if (id.equals("fabric.type")) {
    // a weave: tighter, looser or knitted
    float g = k == 1 ? 3 : k == 2 ? 3.6f : k == 3 ? 2.4f : k == 4 ? 2 : k == 5 ? 0 : k == 6 ? 3 : k == 7 ? 4 : 0;
    if (k == 0) { line(x + 4, cy, x + w - 4, cy); return; }
    if (k == 5) { noStroke(); fill(150, 158, 160); rect(x + 2, y + 2, w - 4, h - 4, 2); noFill(); return; }
    if (k == 6) { for (float u = x + 2; u < x + w - 4; u += 5) for (float v = y + 2; v < y + h - 3; v += 4) { line(u, v, u + 2.5f, v + 3); line(u + 2.5f, v + 3, u + 5, v); } return; }
    if (k == 7) { for (int i = 0; i < 30; i++) { float u = x + 2 + (i * 37 % 100) / 100.0f * (w - 4), v = y + 2 + (i * 61 % 100) / 100.0f * (h - 4); ellipse(u, v, 3, 3); } return; }
    for (float u = x + 1; u < x + w; u += g) line(u, y + 1, u, y + h - 1);
    for (float v = y + 1; v < y + h; v += g) line(x + 1, v, x + w - 1, v);
    return;
  }
  if (id.equals("rep.mode")) {
    if (k == 0) { motifIcon(1, cx, cy, h / 2 - 2); return; }
    if (k == 1) { for (int i = 0; i < 6; i++) { float a = TWO_PI * i / 6; motifIcon(3, cx + cos(a) * h * 0.32f, cy + sin(a) * h * 0.32f, h * 0.16f); } return; }
    for (int i = 0; i < 3; i++) for (int j = 0; j < 2; j++) motifIcon(1, x + w * (0.25f + 0.25f * i), y + h * (0.3f + 0.4f * j), h * 0.17f);
    return;
  }
  if (id.equals("seq.order")) {
    // three blocks; the chosen one first, last, or in its place
    float bw = (w - 8) / 3;
    for (int i = 0; i < 3; i++) {
      boolean mine = (k == 1 && i == 0) || (k == 2 && i == 2) || (k == 0 && i == 1);
      if (mine) { noStroke(); fill(255, 170, 80); rect(x + 2 + i * (bw + 2), y + 4, bw, h - 8, 2); noFill(); stroke(200, 208, 205); }
      else rect(x + 2 + i * (bw + 2), y + 4, bw, h - 8, 2);
    }
  }
}

float bendY(int k, float u, float w, float h) {
  if (k == 1) { float t = (u - w / 2) / (w / 2); return -h * 0.25f * (1 - t * t); }
  if (k == 2) return 1.8f * sin(u * 0.25f);
  return 0;
}
float noiseLike(float u, float v) { return frac(sin(u * 12.9898f + v * 78.233f) * 43758.547f); }

// circle, star, flower, leaf, heart, triangle, spiral (kind < 0: a mix of three)
void motifIcon(int kind, float cx, float cy, float r) {
  if (kind < 0) { motifIcon(1, cx - r * 0.5f, cy - r * 0.3f, r * 0.45f); motifIcon(0, cx + r * 0.5f, cy - r * 0.2f, r * 0.4f); motifIcon(4, cx, cy + r * 0.5f, r * 0.4f); return; }
  beginShape();
  int n = kind == 1 ? 10 : kind == 5 ? 3 : 48;
  for (int i = 0; i <= n; i++) {
    float t = TWO_PI * i / n, rr = r, px, py;
    if (kind == 1) { rr = i % 2 == 0 ? r : r * 0.45f; t -= HALF_PI; }
    if (kind == 2) rr = r * (0.55f + 0.45f * abs(cos(2.5f * t)));
    if (kind == 3) { px = r * cos(t); py = r * 0.45f * sin(t) * abs(sin(t)); }
    else if (kind == 4) { float s = r / 17; px = s * 16 * pow(sin(t), 3); py = -s * (13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)); }
    else if (kind == 5) { t -= HALF_PI; px = r * cos(t); py = r * sin(t); }
    else if (kind == 6) { float a = TWO_PI * 2.5f * i / n; px = r * i / n * cos(a); py = r * i / n * sin(a); }
    else { px = rr * cos(t); py = rr * sin(t); }
    vertex(cx + px, cy + py);
  }
  endShape();
}
