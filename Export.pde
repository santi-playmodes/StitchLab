// ---- Export ------------------------------------------------------------------
// JEF: Janome's stitch format. 1 unit = 0.1 mm, Y points up, all moves relative.
// The header layout and hoop code follow the file your earlier sketch produced
// (checked there against pyembroidery); see README for what is still untested.

String exportDesign(String base) {
  try {
    if(!selftesting) { endPreview(); if(buildBusy() || finished!=null || needRebuild) throw new IOException(L("Wait for the preview to finish")); }
    if (report.stitches == 0) throw new IOException("nothing to sew");
    if (tapOn() && hoopTiles().size() >= 2) return tapestryExport();     // a tapestry: one file per part
    if (!plan.problems.isEmpty()) throw new IOException(plan.problems.get(0));
    if (report.outsideHoop) throw new IOException(L("Design leaves the %s sewing field").replace("%s", design.hoop.name));
    new File(sketchPath("exports")).mkdirs();
    String stem = P.i("gen.type") == SVG_GEN && svgDoc != null ? svgDoc.name.replaceAll("(?i)\\.svg$", "") : generators[P.i("gen.type")].name() + "_s" + P.i("gen.seed");
    if (base == null) base = sketchPath("exports/" + stem.toLowerCase().replace(' ', '_')
      + "_s" + P.i("gen.seed") + "_" + year() + nf(month(), 2) + nf(day(), 2) + "_" + nf(hour(), 2) + nf(minute(), 2) + nf(second(), 2));
    writeJef(base + ".jef", plan, design.hoop);
    writeDst(base + ".dst", plan);
    writeSvg(base + ".svg", plan, design.hoop);
    writeWorksheet(base + "_worksheet.svg", plan, design.hoop, new File(base).getName());
    saveJSONObject(sessionJSON(), base + "_settings.json");
    ArrayList<String> txt = new ArrayList<String>();
    txt.add("Stitch Lab export for Janome MC550E, hoop " + design.hoop.name);
    txt.add("Thread order:");
    for (int s = 0; s < plan.spools.size(); s++) {
      EmbThread t = plan.threads.get(plan.spools.get(s));
      txt.add("  " + (s + 1) + ". " + t.name + "  #" + hex(t.rgb, 6) + "  (JEF palette slot " + nearestJanome(t.rgb) + ")");
    }
    txt.addAll(report.lines);
    for (String w : report.warnings) txt.add("WARNING: " + w);
    // read the files back and check them against what the machine accepts
    machineCheck = machineCheck(base, plan, design.hoop);
    machineCheckOpen = !selftesting;
    txt.add("Machine check (files read back):");
    for (String c : machineCheck) txt.add("  " + c);
    saveStrings(base + "_report.txt", txt.toArray(new String[0]));
    preview.renderAll();
    preview.pg.save(base + ".png");
    status = L("Exported ") + new File(base).getName() + L(" (.jef .dst .svg .png, and a worksheet to print at 100 %) to the exports folder") + (design.hoop.h > 200 ? L("   RE36b: the .dst is the fallback if the machine refuses the .jef") : "");
  } catch (Exception e) {
    status = L("Export refused: ") + e.getMessage();
    base = null;
  }
  println(status);
  return base;
}

// ---- Machine check ------------------------------------------------------------------
// After an export the .jef and .dst are read back from the disk (not from memory)
// and checked against what the MC550E accepts. Each line starts with "OK" or "!".
// Limits: 200,000 stitches per design and a 200 x 360 mm field (Janome's
// specification of the 550E); one JEF record moves at most 12.7 mm.
ArrayList<String> machineCheck = new ArrayList<String>();
boolean machineCheckOpen = false;
final int MC550E_MAX_STITCHES = 200000;

ArrayList<String> machineCheck(String base, StitchPlan pl, Hoop hoop) {
  ArrayList<String> out = new ArrayList<String>();
  String ej = verifyJef(base + ".jef", pl), ed = verifyDst(base + ".dst", pl);
  out.add(ej == null ? "OK  " + L("JEF file read back: every needle point as planned") : "!  " + L("JEF file differs from the plan: ") + ej);
  out.add(ed == null ? "OK  " + L("DST file read back: every needle point as planned") : "!  " + L("DST file differs from the plan: ") + ed);
  byte[] raw = loadBytes(base + ".jef");
  if (raw == null || raw.length < 0x74) { out.add("!  " + L("The JEF file could not be read")); return out; }
  ByteBuffer h = ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN);
  int offset = h.getInt(0), colours = h.getInt(24), hoopCode = h.getInt(32);
  int x = 0, y = 0, stitches = 0, jumps = 0, tiny = 0, outside = 0;
  float longest = 0;
  float hx = hoop.w * 5, hy = hoop.h * 5;     // half the field, 0.1 mm
  for (int i = offset; i + 1 < raw.length; i += 2) {
    int b0 = raw[i] & 255, b1 = raw[i + 1] & 255;
    if (b0 == 0x80) {
      if (b1 == 0x10) break;
      if (b1 == 0x02 && i + 3 < raw.length) { x += raw[i + 2]; y -= raw[i + 3]; jumps++; }
      i += 2;
      continue;
    }
    float len = dist(0, 0, raw[i], raw[i + 1]) / 10.0f;
    x += raw[i]; y -= raw[i + 1];
    stitches++;
    longest = max(longest, len);
    if (len > 0 && len < 0.3f) tiny++;
    if (abs(x) > hx || abs(y) > hy) outside++;
  }
  int all = stitches + jumps;
  out.add((all <= MC550E_MAX_STITCHES ? "OK  " : "!  ") + nfc(all) + " " + L("stitches and moves (the machine takes up to") + " " + nfc(MC550E_MAX_STITCHES) + ")");
  out.add((outside == 0 ? "OK  " : "!  ") + (outside == 0 ? L("Every needle point is inside the sewing field of the hoop") + " " + hoop.name.trim() : outside + " " + L("needle points outside the sewing field of the hoop")));
  out.add((longest <= P.f("m.maxstitch") + 0.1f ? "OK  " : "!  ")   // the file holds 0.1 mm steps: a split stitch may round up a little
           + L("Longest stitch") + " " + nf(longest, 1, 1) + " mm (" + L("limit") + " " + nf(P.f("m.maxstitch"), 1, 1) + " mm)");
  out.add((tiny * 100 <= max(1, stitches) ? "OK  " : "!  ") + tiny + " " + L("stitches shorter than 0.3 mm (many of them can break the thread)"));
  int wantHoop = hoop.h > 200 && P.i("m.jefhoop") == 0 ? 0xFFFF : hoop.jefCode;
  if (hoopCode != wantHoop) out.add("!  " + L("Hoop code in the JEF") + ": " + hoopCode);
  else if (hoopCode == 0xFFFF) out.add("i  " + L("Hoop code in the JEF") + ": 65535 " + L("(as Janome's own software writes for the 200 x 360 hoop; not yet tried on this machine: if it refuses the .jef, use the .dst)"));
  else out.add("OK  " + L("Hoop code in the JEF") + ": " + hoopCode);
  if (hoop.w == 140 && hoop.h == 140) out.add("i  " + L("JEF has no code for the 140 x 140 hoop: the file says 140 x 200, and the machine may ask for that hoop. The .dst has no hoop code."));
  out.add((colours == pl.spools.size() ? "OK  " : "!  ") + colours + " " + L("threads, in the order of the report"));
  out.add("i  " + L("Copy the .jef to the top folder of a USB stick of 16 GB or less (FAT32); if the machine does not list it, try the folder the machine makes when it formats the stick. If it refuses the .jef, use the .dst."));
  out.add("i  " + L("Not yet confirmed on a real machine: sew a small test first."));
  return out;
}

boolean machineCheckOk() { for (String c : machineCheck) if (c.startsWith("!")) return false; return machineCheck.size() > 0; }

// The check, over the preview, after an export. A click closes it.
void drawMachineCheck() {
  if (!machineCheckOpen || machineCheck.isEmpty()) return;
  textSize(13);
  float bw = min(CANVAS - 60, 620), lh = 22, bh = 64 + machineCheck.size() * lh;
  float bx = (CANVAS - bw) / 2, by = max(20, (H0 - bh) / 2);
  noStroke(); fill(20, 24, 28, 245); rect(bx, by, bw, bh, 8);
  boolean ok = machineCheckOk();
  fill(ok ? color(120, 210, 140) : color(255, 170, 80)); textSize(16); textAlign(LEFT);
  text(L(ok ? "Machine check: the files are consistent and within the machine's limits" : "Machine check: look at the lines marked !"), bx + 16, by + 30);
  textSize(13);
  for (int i = 0; i < machineCheck.size(); i++) {
    String c = machineCheck.get(i);
    fill(c.startsWith("!") ? color(255, 170, 80) : c.startsWith("OK") ? color(200, 230, 205) : color(170, 180, 182));
    text((c.startsWith("OK") ? "✓ " : c.startsWith("!") ? "! " : "· ") + c.substring(c.indexOf(' ')).trim(), bx + 16, by + 56 + i * lh, bw - 32, lh);
  }
  fill(140, 150, 152); textSize(11);
  text(L("Click anywhere to close"), bx + 16, by + bh - 10);
}

// Janome thread chart used by JEF headers (slot 0 is unused).
int[] JANOME = {
  0x000000, 0x000000, 0xFFFFFF, 0xFFFF17, 0xFAA060, 0x5C7649, 0x40C030, 0x65C2C8,
  0xAC80BE, 0xF5BCCB, 0xFF0000, 0xC08000, 0x0000F0, 0xE4C35D, 0xA52A2A, 0xD5B0D4,
  0xFCF294, 0xF0D0C0, 0xFFC000, 0xC9A480, 0x9B3D4B, 0xA0B8CC, 0x7FC21C, 0xB9B9B9,
  0xA0A0A0, 0x98D6BD, 0xB8F0F0, 0x368BA0, 0x4F83AB, 0x386A91, 0x00206B, 0xE5C5CA,
  0xF9676B, 0xE3311F, 0xE2A188, 0xB59474, 0xE4CF99, 0xE1CB00, 0xE1ADD4, 0xC3007E,
  0x80004B, 0xA060B0, 0xC04020, 0xCAE0C0, 0x899856, 0x00AA00, 0x218A21, 0x5DAE94,
  0x4CBF8F, 0x007772, 0x707070, 0xF2FFFF, 0xB15818, 0xCB8A07, 0xF7927B, 0x98692D,
  0xA27148, 0x7B554A, 0x4F3946, 0x523A97, 0x0000A0, 0x0096DE, 0xB2DD53, 0xFA8FBB,
  0xDE649E, 0xB55066, 0x5E5747, 0x4C881F, 0xE4DC79, 0xCB8A1A, 0xC6AA42, 0xECB02C,
  0xF88040, 0xFFE505, 0xFA7A7A, 0x6BE000, 0x386CAE, 0xD0BAB0, 0xE3BE81
};

int nearestJanome(int rgb) {
  int best = 1;
  float bd = Float.MAX_VALUE;
  for (int i = 1; i < JANOME.length; i++) {
    float d = sq(red(rgb) - (JANOME[i] >> 16 & 255)) + sq(green(rgb) - (JANOME[i] >> 8 & 255)) + sq(blue(rgb) - (JANOME[i] & 255));
    if (d < bd) { bd = d; best = i; }
  }
  return best;
}

void writeJef(String path, StitchPlan pl, Hoop hoop) throws IOException { writeJef(path, pl, hoop, report); }
void writeJef(String path, StitchPlan pl, Hoop hoop, Report report) throws IOException {
  int moves = 0;
  ByteArrayOutputStream body = new ByteArrayOutputStream();
  boolean trimRecords = P.b("m.trimcmd");
  int x = 0, y = 0;
  for (Cmd c : pl.cmds) {
    int tx = round(c.x * 10), ty = round(c.y * 10);
    if (c.type == C_STITCH || c.type == C_JUMP) {
      // One record moves at most 127 units; jumps are cut into 10 mm pieces.
      int steps = max(1, ceil(max(abs(tx - x), abs(ty - y)) / (c.type == C_JUMP ? 100.0f : 127.0f)));
      int sx = x, sy = y;
      for (int i = 1; i <= steps; i++) {
        int nx = round(lerp(sx, tx, i / (float) steps)), ny = round(lerp(sy, ty, i / (float) steps));
        if (c.type == C_JUMP) {
          if (nx == x && ny == y) continue;
          body.write(0x80); body.write(0x02);
        }
        if (c.type == C_STITCH && (abs(nx) > hoop.w * 5 || abs(ny) > hoop.h * 5)) throw new IOException(L("Design leaves the %s sewing field").replace("%s", hoop.name));
        moves++;
        body.write((nx - x) & 255); body.write((y - ny) & 255);
        x = nx; y = ny;
      }
    } else if (c.type == C_TRIM && trimRecords) {
      moves += 3;
      // Three zero-length jumps: what pyembroidery writes for a JEF trim, and so what Ink/Stitch exports.
      for (int k = 0; k < 3; k++) { body.write(0x80); body.write(0x02); body.write(0); body.write(0); }
    } else if (c.type == C_COLOR) {
      body.write(0x80); body.write(0x01); body.write(0); body.write(0);
    } else if (c.type == C_END) {
      body.write(0x80); body.write(0x10);
    }
  }
  if (moves > MC550E_MAX_STITCHES) throw new IOException(L("Too many machine moves") + " (" + moves + ")");
  int colours = pl.spools.size();
  ByteBuffer h = ByteBuffer.allocate(0x74 + colours * 8).order(ByteOrder.LITTLE_ENDIAN);
  h.putInt(0x74 + colours * 8);                     // where the stitches start
  h.putInt(0x14);
  h.put((year() + nf(month(), 2) + nf(day(), 2) + nf(hour(), 2) + nf(minute(), 2) + nf(second(), 2)).getBytes());
  h.put((byte) 0); h.put((byte) 0);
  h.putInt(colours);
  h.putInt(body.size() / 2);                        // two-byte words, controls included
  // Hoop. For the 200 x 360 frame there is no published code; Janome's own
  // software wrote 65535 (0xFFFF) in a design made for the 550E's 360 mm hoop
  // (a JPX from Janome, read 2026-12-13), so that is the default here.
  h.putInt(hoop.h > 200 && P.i("m.jefhoop") == 0 ? 0xFFFF : hoop.jefCode);
  // Half extents measured from the hoop centre, so the design keeps its place.
  int ex = ceil(max(abs(report.minX), abs(report.maxX)) * 10), ey = ceil(max(abs(report.minY), abs(report.maxY)) * 10);
  h.putInt(ex); h.putInt(ey); h.putInt(ex); h.putInt(ey);
  int[][] frames = {{550, 550}, {250, 250}, {700, 1000}, {round(hoop.w * 5), round(hoop.h * 5)}};
  for (int[] f : frames) {
    boolean fits = f[0] - ex >= 0 && f[1] - ey >= 0;
    for (int k = 0; k < 4; k++) h.putInt(fits ? f[k % 2] - (k % 2 == 0 ? ex : ey) : -1);
  }
  for (int s = 0; s < colours; s++) h.putInt(nearestJanome(pl.threads.get(pl.spools.get(s)).rgb));
  for (int s = 0; s < colours; s++) h.putInt(0x0D);
  try (OutputStream out = new FileOutputStream(path)) {
    out.write(h.array());
    body.writeTo(out);
  }
}

// Read a JEF back and compare every needle point with the plan.
// Returns null when they agree, otherwise a description of the first difference.
String verifyJef(String path, StitchPlan pl) {
  byte[] raw = loadBytes(path);
  ByteBuffer h = ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN);
  int offset = h.getInt(0), colours = h.getInt(24), words = h.getInt(28);
  if (offset != 0x74 + colours * 8) return "header offset";
  if (words != (raw.length - offset) / 2) return "word count";
  if (colours != pl.spools.size()) return "colour count";
  ArrayList<int[]> want = new ArrayList<int[]>();
  for (Cmd c : pl.cmds) if (c.type == C_STITCH) want.add(new int[] {round(c.x * 10), round(c.y * 10)});
  int x = 0, y = 0, n = 0, changes = 0;
  boolean ended = false;
  for (int i = offset; i + 1 < raw.length; i += 2) {
    int b0 = raw[i] & 255, b1 = raw[i + 1] & 255;
    if (b0 == 0x80) {
      if (b1 == 0x10) { ended = true; break; }
      if (i + 3 >= raw.length) return "truncated control";
      if (b1 == 0x01) changes++;
      else if (b1 == 0x02) { x += raw[i + 2]; y -= raw[i + 3]; }
      else return "unknown control " + b1;
      i += 2;
      continue;
    }
    x += raw[i]; y -= raw[i + 1];
    if (n >= want.size()) return "extra stitch";
    if (want.get(n)[0] != x || want.get(n)[1] != y) return "stitch " + n + " at " + x + "," + y + " expected " + want.get(n)[0] + "," + want.get(n)[1];
    n++;
  }
  if (!ended) return "no end record";
  if (n != want.size()) return "missing stitches (" + n + " of " + want.size() + ")";
  if (changes != colours - 1) return "colour changes";
  return null;
}

// Stitch plan as SVG in millimetres, for inspection or for opening in Inkscape.
void writeSvg(String path, StitchPlan pl, Hoop hoop) {
  ArrayList<String> svg = new ArrayList<String>();
  svg.add("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + hoop.w + "mm\" height=\"" + hoop.h + "mm\" viewBox=\""
    + (-hoop.w / 2) + " " + (-hoop.h / 2) + " " + hoop.w + " " + hoop.h + "\">");
  StringBuilder d = null;
  int th = 0;
  for (Cmd c : pl.cmds) {
    if (c.type == C_STITCH) {
      if (d == null) { d = new StringBuilder("M"); th = c.thread; } else d.append(" L");
      d.append(nf(c.x, 1, 1).replace(',', '.')).append(' ').append(nf(c.y, 1, 1).replace(',', '.'));
    } else if (d != null) {
      svg.add("<path d=\"" + d + "\" fill=\"none\" stroke=\"#" + hex(pl.threads.get(th).rgb, 6) + "\" stroke-width=\"0.3\" stroke-linejoin=\"round\"/>");
      d = null;
    }
  }
  svg.add("</svg>");
  saveStrings(path, svg.toArray(new String[0]));
}

// ---- DST (Tajima) --------------------------------------------------------------
// The 550E also reads DST. It has no hoop code, so it is the safe file for the
// 200 x 360 frame (RE36b), whose JEF hoop code is not documented. DST has no
// thread colours: the colour changes are there, the machine asks for each.
// Units 0.1 mm, Y up, each record moves at most 121 units per axis.
final int DST_STITCH = 0, DST_JUMP = 1, DST_COLOR = 2, DST_END = 3;

byte[] dstRecord(int dx, int dy, int kind) {
  int x = dx, y = -dy, b0 = 0, b1 = 0, b2 = 0x03;
  if (kind == DST_JUMP) b2 |= 0x80;
  if (kind == DST_COLOR) b2 = 0xC3;
  if (kind == DST_END) b2 = 0xF3;
  if (x > 40) { b2 |= 0x04; x -= 81; } if (x < -40) { b2 |= 0x08; x += 81; }
  if (x > 13) { b1 |= 0x04; x -= 27; } if (x < -13) { b1 |= 0x08; x += 27; }
  if (x > 4) { b0 |= 0x04; x -= 9; } if (x < -4) { b0 |= 0x08; x += 9; }
  if (x > 1) { b1 |= 0x01; x -= 3; } if (x < -1) { b1 |= 0x02; x += 3; }
  if (x > 0) { b0 |= 0x01; x -= 1; } if (x < 0) { b0 |= 0x02; x += 1; }
  if (y > 40) { b2 |= 0x20; y -= 81; } if (y < -40) { b2 |= 0x10; y += 81; }
  if (y > 13) { b1 |= 0x20; y -= 27; } if (y < -13) { b1 |= 0x10; y += 27; }
  if (y > 4) { b0 |= 0x20; y -= 9; } if (y < -4) { b0 |= 0x10; y += 9; }
  if (y > 1) { b1 |= 0x80; y -= 3; } if (y < -1) { b1 |= 0x40; y += 3; }
  if (y > 0) { b0 |= 0x80; y -= 1; } if (y < 0) { b0 |= 0x40; y += 1; }
  return new byte[] {(byte) b0, (byte) b1, (byte) b2};
}

int[] dstDecode(byte b0, byte b1, byte b2) {
  int x = 0, y = 0;
  if ((b0 & 0x01) != 0) x += 1; if ((b0 & 0x02) != 0) x -= 1; if ((b0 & 0x04) != 0) x += 9; if ((b0 & 0x08) != 0) x -= 9;
  if ((b1 & 0x01) != 0) x += 3; if ((b1 & 0x02) != 0) x -= 3; if ((b1 & 0x04) != 0) x += 27; if ((b1 & 0x08) != 0) x -= 27;
  if ((b2 & 0x04) != 0) x += 81; if ((b2 & 0x08) != 0) x -= 81;
  if ((b0 & 0x80) != 0) y += 1; if ((b0 & 0x40) != 0) y -= 1; if ((b0 & 0x20) != 0) y += 9; if ((b0 & 0x10) != 0) y -= 9;
  if ((b1 & 0x80) != 0) y += 3; if ((b1 & 0x40) != 0) y -= 3; if ((b1 & 0x20) != 0) y += 27; if ((b1 & 0x10) != 0) y -= 27;
  if ((b2 & 0x20) != 0) y += 81; if ((b2 & 0x10) != 0) y -= 81;
  return new int[] {x, -y};
}

void writeDst(String path, StitchPlan pl) throws IOException { writeDst(path, pl, report); }
void writeDst(String path, StitchPlan pl, Report report) throws IOException {
  ByteArrayOutputStream body = new ByteArrayOutputStream();
  int x = 0, y = 0, records = 0, colours = 0;
  for (Cmd c : pl.cmds) {
    int tx = round(c.x * 10), ty = round(c.y * 10);
    if (c.type == C_STITCH || c.type == C_JUMP) {
      int steps = max(1, ceil(max(abs(tx - x), abs(ty - y)) / 121.0f));
      int sx = x, sy = y;
      for (int i = 1; i <= steps; i++) {
        int nx = round(lerp(sx, tx, i / (float) steps)), ny = round(lerp(sy, ty, i / (float) steps));
        if (c.type == C_JUMP && nx == x && ny == y) continue;
        body.write(dstRecord(nx - x, ny - y, c.type == C_JUMP ? DST_JUMP : DST_STITCH));
        records++;
        x = nx; y = ny;
      }
    } else if (c.type == C_COLOR) { body.write(dstRecord(0, 0, DST_COLOR)); records++; colours++; }
    else if (c.type == C_END) { body.write(dstRecord(0, 0, DST_END)); records++; }
  }
  StringBuilder h = new StringBuilder();
  java.util.Locale L = java.util.Locale.ROOT;
  String label = new File(path).getName().replaceAll("\\.dst$", "");
  h.append(String.format(L, "LA:%-16s\r", label.length() > 16 ? label.substring(0, 16) : label));
  h.append(String.format(L, "ST:%7d\r", records));
  h.append(String.format(L, "CO:%3d\r", colours));
  h.append(String.format(L, "+X:%5d\r", max(0, round(report.maxX * 10))));
  h.append(String.format(L, "-X:%5d\r", max(0, round(-report.minX * 10))));
  h.append(String.format(L, "+Y:%5d\r", max(0, round(-report.minY * 10))));
  h.append(String.format(L, "-Y:%5d\r", max(0, round(report.maxY * 10))));
  h.append(String.format(L, "AX:%+6d\r", x));
  h.append(String.format(L, "AY:%+6d\r", -y));
  h.append("MX:+    0\rMY:+    0\rPD:******\r");
  byte[] head = new byte[512];
  java.util.Arrays.fill(head, (byte) ' ');
  byte[] hb = h.toString().getBytes("US-ASCII");
  System.arraycopy(hb, 0, head, 0, min(hb.length, 511));
  head[min(hb.length, 511)] = 0x1A;
  try (OutputStream out = new FileOutputStream(path)) { out.write(head); body.writeTo(out); }
}

// Read a DST back and compare every needle point with the plan (null = same).
String verifyDst(String path, StitchPlan pl) {
  byte[] raw = loadBytes(path);
  if (raw.length < 515) return "too short";
  ArrayList<int[]> want = new ArrayList<int[]>();
  for (Cmd c : pl.cmds) if (c.type == C_STITCH) want.add(new int[] {round(c.x * 10), round(c.y * 10)});
  int x = 0, y = 0, n = 0;
  for (int i = 512; i + 2 < raw.length; i += 3) {
    int b2 = raw[i + 2] & 0xFF;
    if (b2 == 0xF3) return n == want.size() ? null : "stitches " + n + " of " + want.size();
    if (b2 == 0xC3) continue;
    int[] d = dstDecode(raw[i], raw[i + 1], raw[i + 2]);
    x += d[0]; y += d[1];
    if ((b2 & 0x80) != 0) continue;            // jump
    if (n >= want.size() || want.get(n)[0] != x || want.get(n)[1] != y) return "stitch " + n + " differs";
    n++;
  }
  return "no end record";
}

// ---- Worksheet (printed at 100 %) ----------------------------------------------------
// The hoop's sewing field at real size with a 1 cm grid (like the plastic template
// that comes with the hoop), the centre cross, the design, where the needle starts
// and ends, and the thread list, fabric and backing. Print it at 100 % (no scaling)
// to place the design on the fabric or to check it against the frame.
void writeWorksheet(String path, StitchPlan pl, Hoop hoop, String title) { writeWorksheet(path, pl, hoop, title, report); }
void writeWorksheet(String path, StitchPlan pl, Hoop hoop, String title, Report report) {
  float m = 12, side = 92;                               // margins and the text column, in mm
  float W = hoop.w + 2 * m + side, H = max(hoop.h + 2 * m + 14, 150);
  float ox = m + hoop.w / 2, oy = m + 14 + hoop.h / 2;    // hoop centre on the sheet
  ArrayList<String> o = new ArrayList<String>();
  o.add("<?xml version=\"1.0\" encoding=\"UTF-8\"?>");
  o.add("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + nfp(W) + "mm\" height=\"" + nfp(H) + "mm\" viewBox=\"0 0 " + nfp(W) + " " + nfp(H) + "\" font-family=\"Helvetica, Arial, sans-serif\">");
  o.add("<rect width=\"100%\" height=\"100%\" fill=\"white\"/>");
  o.add("<text x=\"" + m + "\" y=\"" + (m + 4) + "\" font-size=\"5\">" + xmlEsc(title) + "</text>");
  o.add("<text x=\"" + m + "\" y=\"" + (m + 10) + "\" font-size=\"3\" fill=\"#555\">" + xmlEsc(L("Print at 100 % (actual size). The 1 cm squares must measure 1 cm.")) + "</text>");
  // grid and hoop field
  for (float x = -floor(hoop.w / 20) * 10; x <= hoop.w / 2; x += 10) o.add(svgLine(ox + x, oy - hoop.h / 2, ox + x, oy + hoop.h / 2, "#d8d8d8", 0.2f, ""));
  for (float y = -floor(hoop.h / 20) * 10; y <= hoop.h / 2; y += 10) o.add(svgLine(ox - hoop.w / 2, oy + y, ox + hoop.w / 2, oy + y, "#d8d8d8", 0.2f, ""));
  o.add("<rect x=\"" + nfp(ox - hoop.w / 2) + "\" y=\"" + nfp(oy - hoop.h / 2) + "\" width=\"" + nfp(hoop.w) + "\" height=\"" + nfp(hoop.h) + "\" fill=\"none\" stroke=\"#333\" stroke-width=\"0.4\" stroke-dasharray=\"3 2\"/>");
  o.add(svgLine(ox - hoop.w / 2, oy, ox + hoop.w / 2, oy, "#888", 0.3f, " stroke-dasharray=\"1 1\""));
  o.add(svgLine(ox, oy - hoop.h / 2, ox, oy + hoop.h / 2, "#888", 0.3f, " stroke-dasharray=\"1 1\""));
  // stitches, as paths per run of one thread
  StringBuilder d = null; int th = -1; boolean down = false;
  for (Cmd c : pl.cmds) {
    if (c.type == C_STITCH) {
      if (d == null || c.thread != th || !down) {
        if (d != null) o.add("<path d=\"" + d + "\" fill=\"none\" stroke=\"#" + hex(pl.threads.get(th).rgb, 6) + "\" stroke-width=\"0.25\" stroke-linejoin=\"round\"/>");
        d = new StringBuilder(); th = c.thread; d.append("M").append(nfp(ox + c.x)).append(" ").append(nfp(oy + c.y));
      } else d.append(" L").append(nfp(ox + c.x)).append(" ").append(nfp(oy + c.y));
      down = true;
    } else if (c.type != C_STITCH) down = false;
  }
  if (d != null) o.add("<path d=\"" + d + "\" fill=\"none\" stroke=\"#" + hex(pl.threads.get(th).rgb, 6) + "\" stroke-width=\"0.25\" stroke-linejoin=\"round\"/>");
  // start and end
  Cmd first = null, last = null;
  for (Cmd c : pl.cmds) if (c.type == C_STITCH) { if (first == null) first = c; last = c; }
  if (first != null) {
    o.add("<circle cx=\"" + nfp(ox + first.x) + "\" cy=\"" + nfp(oy + first.y) + "\" r=\"1.6\" fill=\"none\" stroke=\"#2a9d4a\" stroke-width=\"0.6\"/>");
    o.add("<circle cx=\"" + nfp(ox + last.x) + "\" cy=\"" + nfp(oy + last.y) + "\" r=\"1.6\" fill=\"none\" stroke=\"#d33\" stroke-width=\"0.6\"/>");
  }
  // the text column
  float tx = m + hoop.w + 10, ty = m + 22;
  String[] info = {
    L("Hoop: ") + hoop.name.replaceAll("\\s+", " "),
    L("size ") + nf(report.maxX - report.minX, 1, 1) + " x " + nf(report.maxY - report.minY, 1, 1) + " mm",
    nfc(report.stitches) + L(" stitches   ") + pl.spools.size() + L(" colour blocks   "),
    report.lines.size() > 4 ? report.lines.get(4) : "",
    fabricType() > 0 ? L("fabric: ") + L(P.get("fabric.type").opts[fabricType()]) : "",
    fabricType() > 0 ? L("backing: ") + L(FAB_BACKING[fabricType()]) : ""};
  for (String l : info) if (l.length() > 0) { for (String part : wrap(l, 44)) { o.add("<text x=\"" + nfp(tx) + "\" y=\"" + nfp(ty) + "\" font-size=\"3\">" + xmlEsc(part) + "</text>"); ty += 4.2f; } }
  ty += 4;
  o.add("<text x=\"" + nfp(tx) + "\" y=\"" + nfp(ty) + "\" font-size=\"3.4\" font-weight=\"bold\">" + xmlEsc(L("Thread order")) + "</text>");
  ty += 5;
  for (int s = 0; s < pl.spools.size() && ty < H - 6; s++) {
    EmbThread t = pl.threads.get(pl.spools.get(s));
    o.add("<rect x=\"" + nfp(tx) + "\" y=\"" + nfp(ty - 3) + "\" width=\"6\" height=\"3.6\" fill=\"#" + hex(t.rgb, 6) + "\" stroke=\"#555\" stroke-width=\"0.15\"/>");
    o.add("<text x=\"" + nfp(tx + 8) + "\" y=\"" + nfp(ty) + "\" font-size=\"3\">" + (s + 1) + ". " + xmlEsc(t.name) + "  (Janome " + nearestJanome(t.rgb) + ")</text>");
    ty += 4.6f;
  }
  o.add("<text x=\"" + nfp(tx) + "\" y=\"" + nfp(min(ty + 6, H - 4)) + "\" font-size=\"2.6\" fill=\"#2a9d4a\">o " + xmlEsc(L("start")) + "</text>");
  o.add("<text x=\"" + nfp(tx + 20) + "\" y=\"" + nfp(min(ty + 6, H - 4)) + "\" font-size=\"2.6\" fill=\"#d33\">o " + xmlEsc(L("end")) + "</text>");
  o.add("</svg>");
  saveStrings(path, o.toArray(new String[0]));
}
String svgLine(float x0, float y0, float x1, float y1, String col, float w, String extra) {
  return "<line x1=\"" + nfp(x0) + "\" y1=\"" + nfp(y0) + "\" x2=\"" + nfp(x1) + "\" y2=\"" + nfp(y1) + "\" stroke=\"" + col + "\" stroke-width=\"" + nfp(w) + "\"" + extra + "/>";
}
String xmlEsc(String s) { return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"); }
ArrayList<String> wrap(String s, int n) {
  ArrayList<String> out = new ArrayList<String>();
  String cur = "";
  for (String wd : s.split(" ")) { if (cur.length() + wd.length() + 1 > n && cur.length() > 0) { out.add(cur); cur = wd; } else cur = cur.length() == 0 ? wd : cur + " " + wd; }
  if (cur.length() > 0) out.add(cur);
  return out;
}

// The worksheet alone (6 SEW > MACHINE), into the exports folder.
void worksheetOnly() {
  if (plan == null || report.stitches == 0) return;
  new File(sketchPath("exports")).mkdirs();
  String stem = P.i("gen.type") == SVG_GEN && svgDoc != null ? svgDoc.name.replaceAll("(?i)\\.svg$", "") : generators[P.i("gen.type")].name() + "_s" + P.i("gen.seed");
  String path = sketchPath("exports/" + stem.toLowerCase().replace(' ', '_') + "_worksheet.svg");
  writeWorksheet(path, plan, design.hoop, stem);
  status = L("Worksheet written: ") + new File(path).getName() + L(" (exports folder). Print it at 100 %.");
}
