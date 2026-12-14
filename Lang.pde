// ---- Language of the controls and info tips ---------------------------------
// The program is written in English. In Catalan, every label, button, tab,
// choice and info tip is looked up in lang/ca_*.tsv ("English<TAB>Català", or
// "id<TAB>tip" for the tips). Anything missing there stays in English.
// The choice is kept in prefs.json, next to the sketch (not in projects).

String lang = "ca";                                // default: Catalan
final String[] LANGS = {"ca", "en"}, LANG_NAMES = {"CATALÀ", "ENGLISH"};
HashMap<String, String> uiCa, helpCaMap;

String L(String en) {
  if (en == null || !lang.equals("ca")) return en;
  if (uiCa == null) loadLang();
  String t = uiCa.get(en);
  return t == null ? en : t;
}

HashMap<String, String> helpCa() {
  if (helpCaMap == null) loadLang();
  return helpCaMap;
}

void loadLang() {
  uiCa = new HashMap<String, String>();
  helpCaMap = new HashMap<String, String>();
  readTsv("lang/ca_ui.tsv", uiCa);
  readTsv("lang/ca_extra.tsv", uiCa);
  readTsv("lang/ca_help.tsv", helpCaMap);
}

void readTsv(String file, HashMap<String, String> into) {
  File f = new File(sketchPath(file));
  if (!f.isFile()) return;
  String[] lines = loadStrings(f.getAbsolutePath());
  if (lines == null) return;
  for (String l : lines) {
    int tab = l.indexOf('\t');
    if (tab <= 0) continue;
    String a = l.substring(0, tab).replace("\\n", "\n"), b = l.substring(tab + 1).replace("\\n", "\n");
    if (b.trim().length() > 0) into.put(a, b);
  }
}

void setLang(String l) {
  lang = l;
  savePrefs();
}

void loadPrefs() {
  File f = new File(sketchPath("prefs.json"));
  if (!f.isFile()) return;
  try {
    JSONObject j = loadJSONObject(f.getAbsolutePath());
    String l = j.getString("lang", lang);
    uiPref = j.getFloat("ui", 1);
    if (j.hasKey("bg")) bgColour = 0xff000000 | unhex(j.getString("bg"));
    for (String k : LANGS) if (k.equals(l)) lang = l;
  } catch (Exception e) { }
}

void savePrefs() {
  JSONObject j = new JSONObject();
  j.setString("lang", lang);
  j.setFloat("ui", uiPref);
  j.setString("bg", hex(bgColour, 6));
  saveJSONObject(j, sketchPath("prefs.json"));
}

// The dropdown in the panel header: the current language; click to choose.
boolean langOpen = false;
final float LANG_W = 92, LANG_BW = 50;
float langX() { return gui.x0 + 122; }

void drawLangButton() {
  float x = langX(), y = 14;
  int k = lang.equals("ca") ? 0 : 1;
  gui.button(x, y, LANG_BW, 24, LANGS[k].toUpperCase() + " ▾", langOpen, () -> langOpen = !langOpen);
  gui.tag("ui:lang");
}

// Drawn last, over everything; its clicks come before the panel's.
void drawLangMenu() {
  if (!langOpen) return;
  float x = langX(), y = 40;
  noStroke(); fill(0, 90); rect(x + 3, y + 4, LANG_W, LANGS.length * 26 + 6, 4);
  fill(30, 35, 40); stroke(80, 96, 100); strokeWeight(1); rect(x, y, LANG_W, LANGS.length * 26 + 6, 4); noStroke();
  textSize(11); textAlign(LEFT);
  for (int i = 0; i < LANGS.length; i++) {
    float ry = y + 3 + i * 26;
    boolean on = LANGS[i].equals(lang), over = mouseX >= x && mouseX < x + LANG_W && mouseY >= ry && mouseY < ry + 26;
    if (over || on) { fill(over ? color(48, 91, 95) : color(44, 52, 58)); rect(x + 3, ry, LANG_W - 6, 24, 3); }
    fill(on ? color(255, 170, 80) : color(226, 233, 226));
    text(LANG_NAMES[i], x + 10, ry + 16);
  }
}

boolean langPressed() {
  if (!langOpen) return false;
  float x = langX(), y = 40;
  int i = floor((mouseY - y - 3) / 26);
  if (mouseX >= x && mouseX < x + LANG_W && i >= 0 && i < LANGS.length) setLang(LANGS[i]);
  // a click on the language button itself is left to the button (it closes the list)
  boolean onButton = mouseX >= x && mouseX < x + LANG_BW && mouseY >= 14 && mouseY < 38;
  if (!onButton) langOpen = false;
  return !onButton;
}
