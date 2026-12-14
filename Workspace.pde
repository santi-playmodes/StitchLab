// Project actions and crash recovery. A failed save never continues a pending replacement.
boolean samplePath(String path) {
  try { return new File(path).getCanonicalFile().toPath().startsWith(new File(sketchPath("examples")).getCanonicalFile().toPath()); }
  catch (IOException e) { return true; }
}
boolean atomicProject(JSONObject j, String path) {
  java.nio.file.Path tmp = null;
  try {
    java.nio.file.Path dst = new File(path).getAbsoluteFile().toPath();
    java.nio.file.Files.createDirectories(dst.getParent());
    tmp = java.nio.file.Files.createTempFile(dst.getParent(), ".stitchlab-", ".tmp");
    java.nio.file.Files.write(tmp, j.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8));
    try { java.nio.file.Files.move(tmp, dst, java.nio.file.StandardCopyOption.REPLACE_EXISTING, java.nio.file.StandardCopyOption.ATOMIC_MOVE); }
    catch (java.nio.file.AtomicMoveNotSupportedException ae) { java.nio.file.Files.move(tmp, dst, java.nio.file.StandardCopyOption.REPLACE_EXISTING); }   // some disks cannot move atomically
    return true;
  } catch (Exception ex) {
    status = L("Save failed") + " · " + ex.getMessage();
    if (tmp != null) try { java.nio.file.Files.deleteIfExists(tmp); } catch (IOException ignored) {}
    return false;
  }
}
String recoveryPath() { return sketchPath("recovery/latest.stitchlab"); }
String previousRecoveryPath() { return sketchPath("recovery/previous.stitchlab"); }
boolean recoveryRotated = false;
int recoveryDue;
void recoveryTick() {
  if (selftesting || shot != null || recoveryDue == 0 || millis() < recoveryDue || previewing || buildBusy() || restoring || gui.active != null) return;
  recoveryDue = 0;
  if (projectChanged() && draggingGuide<0 && railDrag<0) {
    // the first autosave of a session keeps the last session's one as previous.stitchlab
    if (!recoveryRotated) {
      recoveryRotated = true;
      File last = new File(recoveryPath());
      if (last.isFile()) try { java.nio.file.Files.move(last.toPath(), new File(last.getParentFile(), "previous.stitchlab").toPath(), java.nio.file.StandardCopyOption.REPLACE_EXISTING); } catch (IOException ignored) {}
    }
    atomicProject(projectJSON(), recoveryPath());
  }
}
void replaceWork(Runnable next) {
  if (selftesting) { next.run(); return; }
  endPreview(); notesDone();
  if (buildBusy() || finished != null || needRebuild) rebuild();      // finish the build in progress first (the file chosen is not dropped)
  if (projectChanged()) {
    Object[] choices = {L("SAVE"), L("Discard changes"), L("Cancel")};
    int choice = javax.swing.JOptionPane.showOptionDialog(null, L("Save your changes before continuing?"), "Stitch Lab", 0, 3, null, choices, choices[0]);
    if (choice == 0) {
      String path = projectPath;
      if (path == null) {
        java.awt.FileDialog d = new java.awt.FileDialog((java.awt.Frame)null, L("SAVE AS"), java.awt.FileDialog.SAVE);
        d.setFile("Untitled.stitchlab"); d.setVisible(true);
        if (d.getFile() == null) { d.dispose(); return; }
        path = new File(d.getDirectory(), d.getFile()).getAbsolutePath(); d.dispose();
        if (!path.toLowerCase().endsWith(".stitchlab")) {
          path += ".stitchlab";
          if (new File(path).exists()) { status = L("File already exists"); return; }
        }
      }
      writeProject(path);
      if (projectChanged()) return;
    } else if (choice != 1) return;
  }
  next.run();
}

ArrayList<File> galleryFiles;
String[] galleryTitles;
HashMap<String,PImage> thumbnails = new HashMap<String,PImage>();
int galleryPage;
void showGallery(ArrayList<File> files, String[] names) {
  galleryFiles = files; galleryTitles = names; galleryPage = 0;
}
void drawGallery() {
  if (galleryFiles == null) return;
  pushStyle(); noStroke(); fill(8,12,16,226); rect(0,0,W0,H0);
  fill(30,36,41); rect(105,42,1250,816,12);
  fill(244,239,225); textSize(22); textAlign(LEFT); text(L("Examples"),140,88);
  textSize(13); fill(171,201,200); text(L("Open a copy to experiment"),300,86);
  textAlign(RIGHT); text(L("Close") + "   ×",1318,86);
  for (int i=0; i<12; i++) {
    int k=galleryPage*12+i;
    if (k>=galleryFiles.size()) break;
    int x=140+(i%4)*298,y=111+(i/4)*226;
    boolean over=mouseX>=x && mouseX<x+284 && mouseY>=y && mouseY<y+211;
    fill(over?color(47,97,96):color(47,54,60)); rect(x,y,284,211,6);
    String path=galleryFiles.get(k).getAbsolutePath().replaceFirst("[.]stitchlab$", ".png");
    if (!thumbnails.containsKey(path)) {
      PImage pic=new File(path).isFile()?loadImage(path):null;
      if (pic!=null && pic.width>540) pic.resize(540,0);
      thumbnails.put(path,pic);
    }
    PImage pic=thumbnails.get(path);
    if (pic!=null && pic.width>0) {
      float f=min(266.0f/pic.width,166.0f/pic.height);
      image(pic,x+142-pic.width*f/2,y+90-pic.height*f/2,pic.width*f,pic.height*f);
    }
    fill(240,239,230); textAlign(LEFT); textSize(13); text(gui.clip(galleryTitles[k],37),x+11,y+195);
  }
  textAlign(CENTER); textSize(16); fill(208,233,229);
  text("‹          "+(galleryPage+1)+" / "+max(1,(galleryFiles.size()+11)/12)+"          ›",730,828);
  popStyle();
}
void galleryMove(int dir) { galleryPage=constrain(galleryPage+dir,0,max(0,(galleryFiles.size()-1)/12)); }
void galleryPress() {
  if (mouseButton!=LEFT) return;
  if (mouseY>=792 && mouseY<=848 && abs(mouseX-730)<110) { galleryMove(mouseX<730?-1:1); return; }
  if (mouseY<100 || mouseY>858 || mouseX<105 || mouseX>1355) { galleryFiles=null; return; }
  int x=mouseX-140,y=mouseY-111;
  if (x<0 || y<0 || x>=1192 || y>=678 || x%298>=284 || y%226>=211) return;
  int i=galleryPage*12+y/226*4+x/298;
  if (i>=galleryFiles.size()) return;
  final String path=galleryFiles.get(i).getAbsolutePath();
  galleryFiles=null;
  replaceWork(() -> openProject(path));
}

String scopeName() {
  int n=svgActive()?gui.sel.size():objSel.size();
  if (n>0) return n+" "+L(svgActive()?"shapes selected":"objects selected");
  SvgLayer l=gui.editLayer();
  return l==null?L("Whole design"):L("Layer")+" · "+gui.clip(l.name,28);
}
void zoomSelection() {
  Rectangle2D b=null;
  ArrayList<java.awt.Shape> list=gui.highlightedObjects();
  if(svgActive()) for(SvgItem it:gui.editShapes()) list.add(itemXf(it).createTransformedShape(it.bounds));
  for(java.awt.Shape s:list) { if(b==null) b=s.getBounds2D(); else b.add(s.getBounds2D()); }
  if(b==null) return;
  preview.scale=min(80,(CANVAS-100)/max(1,(float)max((float)b.getWidth(),(float)b.getHeight())));
  preview.ox=CANVAS/2-(float)b.getCenterX()*preview.scale; preview.oy=CANVAS/2-(float)b.getCenterY()*preview.scale; preview.invalidate();
}
float[] previousView;
void locateHeat() {
  if (previousView!=null) {
    preview.scale=previousView[0]; preview.ox=previousView[1]; preview.oy=previousView[2]; P.set("view.mode",previousView[3]);
    previousView=null;
  } else {
    previousView=new float[]{preview.scale,preview.ox,preview.oy,P.f("view.mode")};
    int best=0;
    for(int i=0;i<report.heat.length;i++) for(int j=0;j<report.heat[i].length;j++) if(report.heat[i][j]>best) {
      best=report.heat[i][j]; preview.scale=28;
      preview.ox=CANVAS/2-(i-report.hw+0.5f)*28; preview.oy=CANVAS/2-(j-report.hh+0.5f)*28;
    }
    P.set("view.mode",2);
  }
  preview.invalidate();
}
JSONObject copiedStyle;
JSONObject captureStyle() {
  JSONObject j=new JSONObject();
  for(String group:STYLE_GROUPS) for(Param p:P.inGroup(group))
    if(!p.id.startsWith("seq.") && !p.id.startsWith("app.") && !p.id.equals("svg.order") && !gui.mixed(p)) j.setFloat(p.id,gui.shown(p));
  return j;
}
void pasteStyle(JSONObject j) {
  for(String group:STYLE_GROUPS) for(Param p:P.inGroup(group)) if(j.hasKey(p.id)) gui.apply(p,j.getFloat(p.id));
  needRebuild=true;
}
void styleLibrary(boolean saveIt) {
  String path=sketchPath("styles.json");
  try {
    JSONObject lib=new File(path).isFile()?loadJSONObject(path):new JSONObject();
    if(saveIt) {
      String name=javax.swing.JOptionPane.showInputDialog(L("Style name"));
      if(name==null || name.trim().isEmpty()) return;
      name=name.trim();
      if(lib.hasKey(name) && javax.swing.JOptionPane.showConfirmDialog(null,L("Replace saved style?"),name,0)!=0) return;
      lib.setJSONObject(name,captureStyle());
      if(atomicProject(lib,path)) status=L("Style saved")+" · "+name;
    } else {
      ArrayList<String> names=new ArrayList<String>();
      for(Object k:lib.keys()) names.add(k.toString());
      if(names.isEmpty()) { status=L("Save a style first"); return; }
      Collections.sort(names);
      Object name=javax.swing.JOptionPane.showInputDialog(null,L("Apply saved style"),scopeName(),3,null,names.toArray(),names.get(0));
      if(name!=null) pasteStyle(lib.getJSONObject(name.toString()));
    }
  } catch(Exception e) { status=e.toString(); }
}
void styleActions() {
  menuItem("Copy stitch style",()->{ copiedStyle=captureStyle(); status=L("Style copied"); });
  if(copiedStyle!=null) menuItem("Paste stitch style",()->pasteStyle(copiedStyle));
  menuItem("Save stitch style…",()->styleLibrary(true));
  menuItem("Apply saved style…",()->styleLibrary(false));
}
void selectionActions() {
  menuTab("All in one","EASY");
  menuItem("Zoom to selection",()->zoomSelection());
  menuItem("Styles  ›",()->showStyleActions()); menuTab("Sewing order","ORDER");
}

JSONObject favouriteFills;
boolean favourite(int k) {
  if(favouriteFills==null) {
    File f=new File(sketchPath("favourites.json"));
    try { if(f.isFile()) favouriteFills=loadJSONObject(f.getAbsolutePath()); } catch(Exception ignored) {}
    if(favouriteFills==null) favouriteFills=new JSONObject();
  }
  return favouriteFills.hasKey(str(k));
}
void toggleFavourite(int k) {
  if(favourite(k)) favouriteFills.remove(str(k)); else favouriteFills.setBoolean(str(k),true);
  atomicProject(favouriteFills,sketchPath("favourites.json"));
}
String costLine(Report r) {
  return nfc(r.stitches)+" "+L("stitches")+"   ·   "+minutes(r.seconds)+"   ·   "+r.jumps+" "+L("jumps")+"   ·   "+r.trims+" "+L("trims")+"   ·   "+r.hotCells+" mm² "+L("dense");
}
// Render both candidates using the same view. Copy pixels before the next build.
javax.swing.JPanel comparisonCard(String title, Report metrics) {
  preview.renderAll();
  PImage shotImage=preview.pg.get();
  shotImage.resize(318,318);
  javax.swing.JPanel panel=new javax.swing.JPanel(new java.awt.BorderLayout(0,6));
  panel.add(new javax.swing.JLabel(title,javax.swing.SwingConstants.CENTER),java.awt.BorderLayout.NORTH);
  panel.add(new javax.swing.JLabel(new javax.swing.ImageIcon((java.awt.Image)shotImage.getNative())),java.awt.BorderLayout.CENTER);
  javax.swing.JTextArea stats=new javax.swing.JTextArea(costLine(metrics),2,26);
  stats.setEditable(false); stats.setOpaque(false); stats.setWrapStyleWord(true); stats.setLineWrap(true);
  panel.add(stats,java.awt.BorderLayout.SOUTH);
  return panel;
}
void compareFill(int k) {
  if(buildBusy() || finished!=null) { status=L("Wait for the preview to finish"); return; }
  Param p=P.get("fill.mode"); Report before=report;
  float old=p.v; int oldShared=sharedFillGenerator;
  ArrayList<HashMap<String,Float>> targets=new ArrayList<HashMap<String,Float>>();
  for(Gui.Pick pick:gui.picks()) targets.add(pick.over);
  if(targets.isEmpty() && gui.editLayer()!=null) targets.add(gui.editLayer().over);
  ArrayList<Float> values=new ArrayList<Float>();
  for(HashMap<String,Float> target:targets) values.add(target.get(p.id));
  boolean keep=false;
  int originalPosition=preview.playhead;
  boolean running=preview.playing;
  float z=preview.scale,ox=preview.ox,oy=preview.oy;
  previewing=true;
  try {
    if(!targets.isEmpty()) zoomSelection();
    javax.swing.JPanel pair=new javax.swing.JPanel(new java.awt.GridLayout(1,2,16,0));
    pair.add(comparisonCard(L("Current"),before));
    gui.apply(p,k); rebuild();
    if(report==before) return;
    pair.add(comparisonCard(L(gui.FILL_SHORT[k]),report));
    keep=javax.swing.JOptionPane.showConfirmDialog(null,pair,L("Apply this fill?")+"   ·   "+scopeName(),0,-1)==0;
  } finally {
    preview.scale=z; preview.ox=ox; preview.oy=oy; preview.invalidate();
    previewing=false;
    if(!keep) {
      p.v=old; sharedFillGenerator=oldShared;
      for(int i=0;i<targets.size();i++) if(values.get(i)==null) targets.get(i).remove(p.id); else targets.get(i).put(p.id,values.get(i));
      rebuild(); preview.seek(originalPosition); preview.playing=running;
    } else pushState();
  }
}
void scopeMenu() {
  menu.clear(); menuHeader(scopeName());
  if(!gui.picks().isEmpty()) selectionActions(); else styleActions();
  if(new File(recoveryPath()).isFile()) menuItem("Recover last autosave",()->replaceWork(()->openProject(recoveryPath())));
  if(new File(previousRecoveryPath()).isFile()) menuItem("Recover the autosave of the previous session",()->replaceWork(()->openProject(previousRecoveryPath())));
  menuItem("Collect project with artwork…",()->collectCopy());
  menuTab("MACHINE","MACHINE"); menuTab("VIEW","VIEW");
  placeMenu(mouseX,mouseY);
}

void fullReport() {
  javax.swing.JTextArea details=new javax.swing.JTextArea(String.join("\n\n",report.lines)+"\n\n"+String.join("\n",report.warnings),20,60);
  details.setLineWrap(true); details.setWrapStyleWord(true); details.setEditable(false); details.setCaretPosition(0);
  javax.swing.JOptionPane.showMessageDialog(null,new javax.swing.JScrollPane(details),L("Full report…"),-1);
}
void showStitchSettings() {
  menu.clear(); menuHeader(scopeName());
  menuTab("FILL","FILL"); menuTab("HATCH","HATCH"); menuTab("RUN","RUN"); menuTab("SATIN","SATIN");
  menuTab("VOLUME","VOLUME"); menuTab("GENERAL","LAYER");
  menuTab("Size, angle, position  > TRANSFORM","TRANSFORM"); menuTab("Sewing order","ORDER");
  placeMenu(mouseX,mouseY);
}
void showStyleActions() {
  menu.clear(); menuHeader(scopeName()); styleActions(); placeMenu(mouseX,mouseY);
}
void tapestryMenu(float x,float y) {
  if(!tapOn()) return;
  final TapGrid grid=currentGrid();
  if(grid==null || grid.parts()<2) return;
  float correction=1+P.f("tap.shrink")/100;
  float u=(x-preview.ox)*correction/preview.scale, v=(y-preview.oy)*correction/preview.scale;
  final int tile=grid.cellOf(u,v);
  if(!grid.tile(tile).contains(u,v)) return;
  menuItem(L("Zoom to panel")+" "+grid.name(tile),()->{
    PVector p=grid.centre(tile);
    preview.scale=(CANVAS-78)*correction/max(grid.uw,grid.uh);
    preview.ox=CANVAS/2-preview.scale*p.x/correction;preview.oy=CANVAS/2-preview.scale*p.y/correction;
    preview.invalidate();gui.goTo("TAPESTRY");
  });
}

// A portable copy always gets a fresh folder. Keep the active project's save path.
void collectCopy() {
  if(buildBusy() || finished!=null) { status=L("Wait for the preview to finish"); return; }
  String base=projectPath==null?"StitchLab":new File(projectPath).getName().replaceFirst("[.]stitchlab$","");
  java.awt.FileDialog d=new java.awt.FileDialog((java.awt.Frame)null,L("Collect project with artwork…"),java.awt.FileDialog.SAVE);
  d.setFile(base+"-copy"); d.setVisible(true);
  if(d.getFile()==null) { d.dispose(); return; }
  File dir=new File(d.getDirectory(),d.getFile()); d.dispose();
  if(samplePath(dir.getAbsolutePath()) || !dir.mkdir()) { status=L("Choose a new folder name"); return; }
  JSONObject j=projectJSON();
  try {
    if(j.hasKey("svg") && !j.getJSONObject("svg").getString("file").equals("composition")) {
      JSONObject s=j.getJSONObject("svg");
      File f=new File(s.getString("file"));
      java.nio.file.Files.copy(f.toPath(),new File(dir,f.getName()).toPath());
      s.setString("file",f.getName()); s.setString("relative",f.getName());      // beside the project: no full path
    }
    if(j.hasKey("image")) {
      File f=new File(j.getString("image"));
      java.nio.file.Files.copy(f.toPath(),new File(dir,f.getName()).toPath());
      j.setString("image",f.getName()); j.setString("imageRelative",f.getName());
    }
    j.setBoolean("collected",true);
    if(atomicProject(j,new File(dir,base+".stitchlab").getAbsolutePath())) status=L("Saved project ")+dir.getAbsolutePath();
  } catch(Exception e) { status=L("Save failed")+" · "+e.getMessage(); }
}

String resolveArtwork(File dir,String path,String relative,boolean localFirst) {
  if(path.equals("composition")) return path;
  File sibling=relative==null?null:new File(dir,relative);
  if(!new File(path).isAbsolute() && new File(dir,path).isFile()) return new File(dir,path).getAbsolutePath();   // stored relative to the project
  if(localFirst && sibling!=null && sibling.isFile()) return sibling.getAbsolutePath();
  if(new File(path).isFile()) return path;
  if(sibling!=null && sibling.isFile()) return sibling.getAbsolutePath();
  if(path.length()==0) return path;
  if(!selftesting && shot==null) {
    java.awt.FileDialog d=new java.awt.FileDialog((java.awt.Frame)null,L("Locate missing artwork")+" · "+new File(path).getName(),java.awt.FileDialog.LOAD);
    d.setDirectory(dir.getAbsolutePath()); d.setVisible(true);
    String found=d.getFile()==null?null:new File(d.getDirectory(),d.getFile()).getAbsolutePath(); d.dispose();
    return found==null ? path : found;     // cancelled: open the settings without it (as before), the status says so
  }
  return path;
}

boolean simulationMenu() {
  for(float[] rect:simRects) if(mouseX>=rect[0] && mouseX<rect[0]+rect[2] && mouseY>=rect[1] && mouseY<rect[1]+rect[3]) {
    menu.clear(); menuHeader(preview.playhead+" / "+plan.cmds.size());
    menuItem("Go to command…",()->{
      String s=javax.swing.JOptionPane.showInputDialog(L("Command number"),str(preview.playhead));
      if(s!=null) try { preview.seek(Integer.parseInt(s.trim())); } catch(NumberFormatException ignored) {}
    });
    menuItem("Play this colour only",()->playSection(preview.colourStart(-1)));
    menuTab("Sewing order","ORDER");
    menuItem("Show jumps",()->{P.set("view.travel",1);preview.invalidate();});
    placeMenu(mouseX,mouseY); return true;
  }
  return false;
}
int stopPlaybackAt=-1;
void playSection(int from) {
  preview.playFrom(from);
  stopPlaybackAt=plan.cmds.size();
  for(int i=from+1;i<plan.cmds.size();i++) if(plan.cmds.get(i).type==C_COLOR) { stopPlaybackAt=i; break; }
}
