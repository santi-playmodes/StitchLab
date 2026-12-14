// ---- Projects, opening files, undo ------------------------------------------
// A project (.stitchlab) is a JSON file holding everything needed to get back
// to the same design: every setting at composition, layer, shape and gradient
// level, the SVG or image it uses (by path), and the thread choices.
// The SVG and image files are referenced, not copied: keep them next to the
// project (a path relative to the project is tried when the stored one fails).

String projectPath = null;        // the .stitchlab file, once saved or opened
String savedState = null;         // what was last saved, to show unsaved changes
ArrayList<String> history = new ArrayList<String>();
int historyPos = -1;
boolean restoring = false;        // true while undo / redo / open rebuild the design
String pendingOpen = null;        // set by the file dialog (another thread)

void openAny() { selectInput("Open an SVG, an image or a Stitch Lab project", "anySelected"); }
void anySelected(File f) { if (f != null) pendingOpen = f.getAbsolutePath(); }

// One Open for everything: decided by the file's extension.
void openPath(String path) {
  String low = path.toLowerCase();
  if (low.endsWith(".stitchlab") || low.endsWith(".json")) openProject(path);
  else if (low.endsWith(".svg")) loadSvg(path);
  else if (low.endsWith(".png") || low.endsWith(".jpg") || low.endsWith(".jpeg") || low.endsWith(".gif") || low.endsWith(".tga")) loadImageSource(path);
  else status = L("Cannot open ") + new File(path).getName() + L(": not an SVG, an image or a .stitchlab project");
}

JSONObject projectJSON() {
  JSONObject j = sessionJSON();
  j.setString("format", "stitchlab");
  j.setInt("version", 1);
  if (imagePath != null) j.setString("image", imagePath);
  return j;
}

void saveProject(boolean askName) {
  endPreview(); notesDone();
  if (projectPath == null || askName) {
    String suggestion = svgDoc != null ? svgDoc.name.replaceAll("(?i)\\.svg$", "") : generators[P.i("gen.type")].name().toLowerCase().replace(' ', '_');
    selectOutput("Save the Stitch Lab project as", "projectChosen", new File(sketchPath(suggestion + ".stitchlab")));
    return;
  }
  writeProject(projectPath);
}
void projectChosen(File f) {
  if (f == null) return;
  String p = f.getAbsolutePath();
  if (!p.toLowerCase().endsWith(".stitchlab")) {
    p += ".stitchlab";
    if(new File(p).exists()) { status=L("File already exists"); return; }
  }
  pendingSave = p;
}
String pendingSave = null;

void writeProject(String path) { writeProject(path,false); }
void writeProject(String path, boolean creatingExample) {
  JSONObject j = projectJSON();
  // store the SVG and image paths relative to the project too, so a moved folder still opens
  File dir = new File(path).getParentFile();
  if (j.hasKey("svg")) j.getJSONObject("svg").setString("relative", relative(dir, j.getJSONObject("svg").getString("file")));
  if (j.hasKey("image")) j.setString("imageRelative", relative(dir, j.getString("image")));
  // artwork in the project's own folder: only the relative path is kept (no full path of this
  // computer inside the file, and the folder can be moved or shared as it is)
  if (j.hasKey("svg")) { JSONObject s = j.getJSONObject("svg"); String r = s.getString("relative", ""); if (inside(r)) s.setString("file", r); }
  if (j.hasKey("image") && inside(j.getString("imageRelative", ""))) j.setString("image", j.getString("imageRelative"));
  if (!creatingExample && samplePath(path)) { status = L("Choose a destination outside Examples"); return; }
  if (!atomicProject(j, path)) return;
  projectPath = path;
  if(!selftesting) pushState();
  savedState = stateString();
  status = L("Saved project ") + new File(path).getName();
  updateTitle();
}

boolean inside(String rel) { return rel.length() > 0 && !rel.startsWith("..") && !new File(rel).isAbsolute() && !rel.equals("composition"); }
String relative(File dir, String file) {
  try { return dir.toPath().relativize(new File(file).toPath()).toString(); } catch (Exception e) { return file; }
}

void openProject(String path) {
  JSONObject j;
  try { j = loadJSONObject(path); } catch (Exception e) { status = L("Cannot read project ") + new File(path).getName(); return; }
  if (j == null) { status = L("Cannot read project ") + new File(path).getName(); return; }
  if (!j.hasKey("gen.type") || !"stitchlab".equals(j.getString("format", "stitchlab"))) { status = L("Cannot read project ") + new File(path).getName(); return; }
  String previous = stateString();
  boolean replaced=false;
  try {
  File dir = new File(path).getParentFile();
  // a moved project: try the paths stored relative to it
  if (j.hasKey("svg")) {
    JSONObject s = j.getJSONObject("svg");
    s.setString("file",resolveArtwork(dir,s.getString("file",""),s.getString("relative",null),j.getBoolean("collected",false)));
  }
  if(j.hasKey("image")) j.setString("image",resolveArtwork(dir,j.getString("image"),j.getString("imageRelative",null),j.getBoolean("collected",false)));
  restoring = true;
  try {
    replaced=true; resetEverything();
    if (j.hasKey("image") && new File(j.getString("image")).isFile()) loadImageSource(j.getString("image"));
    applySession(j);
  } finally { restoring = false; }
  } catch (Exception ex) {
    if(replaced) restoreState(previous);
    status = L("Cannot read project ") + new File(path).getName();
    return;
  }
  boolean recovered = path.equals(recoveryPath()) || path.equals(previousRecoveryPath());
  projectPath = samplePath(path) || recovered ? null : path;
  history.clear(); historyPos = -1;
  pushState();
  savedState = recovered ? "" : stateString();      // recovered work counts as unsaved: New or Open will ask before throwing it away
  String missing = "";
  if (j.hasKey("svg") && svgDoc == null) missing = "   The SVG " + new File(j.getJSONObject("svg").getString("file", "")).getName() + " was not found: settings loaded without it";
  status = L("Opened project ") + new File(path).getName() + missing;
  if (hasNotes()) { gui.goTo("NOTES"); status += "   " + L("It has notes: 1 DESIGN > NOTES"); }
  preview.fit();
  updateTitle();
}

// Everything back to its default: settings, SVG, image, selections.
void resetEverything() {
  for (Param p : P.map.values()) if(!p.group.equals("VIEW") || p.id.startsWith("view.fabric")) p.v = p.def;
  sharedFillGenerator=-1;
  rails=defaultRails(); letterText="Stitch";
  customTile=new ArrayList<ArrayList<PVector>>();
  projectNotes = ""; notesByLang = null; notesFocus = false;
  svgDoc = null; fileDoc = null; compDoc = null; imagePath = null; sourceImage = null;
  gui.layerSel = -1; gui.sel.clear(); gui.gradSel = 0;
  objSel.clear(); objOver.clear(); objRemoved.clear(); objViewHidden.clear();
  previousView=null; railDrag=-1; gui.fillFilter=0;
}

void newProject() {
  restoring = true;
  try { resetEverything(); rebuild(); } finally { restoring = false; }
  projectPath = null;
  history.clear(); historyPos = -1;
  pushState();
  savedState = stateString();
  preview.fit();
  status = L("New project");
  updateTitle();
}

// ---- undo / redo: a snapshot of the whole project after every change ----------
String stateString() {
  JSONObject j=sessionJSON();
  for(Param p:P.inGroup("VIEW")) if(!p.id.startsWith("view.fabric")) j.remove(p.id);
  return j.toString()+(imagePath==null?"":imagePath);
}

void pushState() {
  if (restoring) return;
  String s = stateString();
  if (historyPos >= 0 && history.get(historyPos).equals(s)) return;
  while (history.size() > historyPos + 1) history.remove(history.size() - 1);
  history.add(s);
  recoveryDue = millis() + 1800;
  if (history.size() > 100) history.remove(0);
  historyPos = history.size() - 1;
  updateTitle();
}

void undo() { if (historyPos > 0) { historyPos--; restoreState(history.get(historyPos)); status = L("Undo"); } else status = L("Nothing to undo"); }
void redo() { if (historyPos < history.size() - 1) { historyPos++; restoreState(history.get(historyPos)); status = L("Redo"); } else status = L("Nothing to redo"); }

void restoreState(String s) {
  String img = null;
  int k = s.lastIndexOf('}');
  if (k >= 0 && k < s.length() - 1) img = s.substring(k + 1);
  JSONObject j = parseJSONObject(s.substring(0, k + 1));
  restoring = true;
  try {
    // keep the loaded SVG when it is the same file: only its settings change
    SvgDoc keep = svgDoc;
    for (Param p : P.map.values()) if(!p.group.equals("VIEW") || p.id.startsWith("view.fabric")) p.v = p.def;
    if (img != null && !img.equals(imagePath)) loadImageSource(img);
    if (img == null) { imagePath = null; sourceImage = null; }
    if (keep != null && j.hasKey("svg") && keep.path.equals(j.getJSONObject("svg").getString("file", ""))) {
      keep.threadOf.clear();
      keep.weightOf.clear();
      for (SvgLayer l : keep.layers) { l.over.clear(); l.on = true; for (SvgItem it : l.items) { it.over.clear(); it.threadOf.clear(); it.removed = false; } }
      for (GradInfo g : keep.grads.values()) g.reset();
      applySessionTo(j, keep);
    } else applySession(j);
  } finally { restoring = false; }
  updateTitle();
}

void updateTitle() {
  recoveryDue = millis() + 1800;
  String name = projectPath == null ? "untitled" : new File(projectPath).getName();
  boolean dirty = savedState == null || historyPos < 0 || !history.get(historyPos).equals(savedState);
  surface.setTitle("Stitch Lab  -  " + name + (dirty ? "  (unsaved)" : "") + "  |  Janome MC550E");
}

// ---- Thread inventory ---------------------------------------------------------
// threads.csv in the sketch folder: one thread per line, "name,#rrggbb".
// Edit it to list the spools you own (brand and number in the name); the
// thread picker shows it with "SHOWING MY THREADS". Created from the Janome
// chart the first time.
ArrayList<EmbThread> inventory = new ArrayList<EmbThread>();

void loadInventory() {
  File f = new File(sketchPath("threads.csv"));
  if (!f.isFile()) {
    ArrayList<String> lines = new ArrayList<String>();
    lines.add("# My threads: one per line, name,#rrggbb. Replace these with the spools you own.");
    for (int i = 1; i < JANOME.length; i++) lines.add("Janome chart " + i + ",#" + hex(JANOME[i], 6));
    saveStrings(f.getAbsolutePath(), lines.toArray(new String[0]));
  }
  inventory.clear();
  for (String line : loadStrings(f.getAbsolutePath())) {
    line = line.trim();
    if (line.length() == 0 || line.startsWith("#")) continue;
    int k = line.lastIndexOf(',');
    if (k < 0) continue;
    String hx = line.substring(k + 1).trim().replace("#", "");
    try { inventory.add(new EmbThread(0xff000000 | unhex(hx), line.substring(0, k).trim())); } catch (Exception e) { }
  }
}

// Edits since the project was opened or saved (the undo history says so).
boolean projectChanged() {
  if (historyPos < 0) return false;
  if (savedState == null) return historyPos > 0;
  return !history.get(historyPos).equals(savedState);
}
