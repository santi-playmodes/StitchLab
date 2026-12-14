// Processing CLI --run reviewtest. Only writes into a temporary directory.
void reviewTest() {
  selftesting=true;
  int failures=0;
  try {
    String dir=java.nio.file.Files.createTempDirectory("stitchlab-review").toString()+File.separator;
    String tmp=dir+"check.jef";
    failures+=fillEditChecks(dir);
    for(int gen=CARD_GEN;gen<=RAIL_GEN;gen++) {
      resetEverything(); P.set("gen.type",gen);
      int[] modes=gen==CARD_GEN?new int[]{0,18,19,20}:new int[]{0};
      for(int mode:modes) {
        P.set("fill.mode",mode);
        String error=checkCurrent(tmp);
        writeDst(dir+"check.dst",plan);
        if(error==null) error=verifyDst(dir+"check.dst",plan);
        if(error!=null) failures++;
        println("[review] "+gen+" mode "+mode+" stitches "+report.stitches+" "+(error==null?"OK":error));
      }
    }
    resetEverything(); P.set("gen.type",CARD_GEN);
    P.set("fill.bend",3);
    for(int k=1;k<=3;k++) { P.set("fill.texture",k); if(checkCurrent(tmp)!=null) failures++; }
    resetEverything(); rebuild(); gui.goTo("DESIGN"); gui.draw();
    for(String tag:new String[]{"file:NEW","export","param:gen.seed"}) {
      menu.clear(); String prior=stateString();
      for(Hit h:gui.hits) if(h.tag.equals(tag)) {
        mouseX=round(h.x+h.w*.7f);mouseY=round(h.y+8);mouseButton=RIGHT;mousePressed();mouseReleased();break;
      }
      boolean ok=menuOpen() && prior.equals(stateString()) && gui.active==null;
      println("[review] secondary "+tag+" "+ok); if(!ok) failures++;
    }
    mouseButton=LEFT;menu.clear();
    if(!galleryTest(true)) failures++;
    preview.fit();
    SvgItem stem=svgDoc.layers.get(1).items.get(0);
    gui.sel.clear(); gui.sel.add(stem); afterSelection(); drawSelectionBar();
    ovActs.get(0).run(); drawSelectionBar();
    if(ovActs.size()!=5+gui.LINE_SHORT.length) failures++;
    else {
      ovActs.get(5+2).run(); rebuild();
      if(round(gui.shown(P.get("svg.strokeas")))!=2 || stem.over.containsKey("fill.mode")) failures++;
    }
    barPopup=0;
    preview.fit();
    gui.sel.clear(); gui.sel.add(svgDoc.layers.get(0).items.get(0)); afterSelection(); drawSelectionBar();
    if(comparisonCard("Review",report).getComponentCount()!=3) failures++;
    int count=removedCount();
    float[] del=ovRects.get(4);
    mouseButton=RIGHT; mouseX=round(del[0]+5); mouseY=round(del[1]+5); mousePressed(); mouseReleased();
    if(!menuOpen() || removedCount()!=count) failures++;
    menu.clear(); mouseButton=LEFT;
    if(plan.spools.size()>1) {
      playSection(0); int until=stopPlaybackAt;
      if(until<=0 || until>=plan.cmds.size()) failures++;
      preview.playhead=until-1; preview.draw();
      if(preview.playing || preview.playhead!=until) failures++;
    }
    gui.sel.clear();
    if(projectPath!=null || !hasNotes()) failures++;
    captureTile(svgDoc.layers.get(0).items.get(0));
    rails[0]=-52; letterText="Test";
    writeProject(dir+"test.stitchlab");
    resetEverything();openProject(dir+"test.stitchlab");
    if(customTile.isEmpty() || rails[0]!=-52 || !letterText.equals("Test")) failures++;
    resetEverything(); P.set("gen.type",CARD_GEN); P.set("fill.mode",20); rebuild();
    gui.goTo("HATCH"); gui.draw(); mouseButton=LEFT;
    mouseX=gui.x0+12;mouseY=round(gui.contentTop+4+34+57);
    mousePressed(); mouseY+=10; mouseDragged(); mouseReleased();
    if(P.f("guide.0")!=5) { println("[review] guide editing failed"); failures++; }
    resetEverything(); P.set("gen.type",CARD_GEN); P.set("xf.scale",240);
    for(String language:new String[]{"ca","en"}) {
      lang=language;rebuild();
      if(!report.outsideHoop || exportDesign(dir+"over")!=null || new File(dir+"over.jef").exists()) failures++;
    }
    resetEverything(); rebuild();
    Cmd stitch=new Cmd(C_STITCH,0,0,0,0);
    for(int i=0;i<200001;i++) plan.cmds.add(stitch);
    try { writeJef(dir+"huge.jef",plan,design.hoop); failures++; } catch(IOException expected) { if(new File(dir+"huge.jef").exists()) failures++; }
    resetEverything(); rebuild();
    failures+=usabilityTests(tmp);
    for(File f:new File(sketchPath("examples")).listFiles()) if(f.getName().endsWith(".stitchlab")) {
      openProject(f.getAbsolutePath()); String err=checkExample(tmp);
      if(err!=null) { println("[review] "+f+" "+err); failures++; }
    }
    println("[review] "+failures+" failures");
  } catch(Exception e) { e.printStackTrace(); println("[review] FAILED"); }
}

String checkExample(String path) {
  if(!tapOn() || hoopTiles().size()<2) return checkCurrent(path);
  try {
    TapGrid grid=currentGrid();
    ArrayList<TapPart> parts=tapParts(grid);
    if(parts.size()<2) return "Missing tapestry parts";
    for(TapPart part:parts) {
      StitchPlan piece=new Planner().plan(part.design);
      Validator v=new Validator(); v.large=false;
      Report r=v.check(piece,grid.hoop);
      if(r.stitches==0 || r.outsideHoop || !piece.problems.isEmpty()) return "Invalid tapestry part "+part.index;
      writeJef(path,piece,grid.hoop,r);
      String error=verifyJef(path,piece);
      if(error!=null) return error;
      writeDst(path+".dst",piece,r);
      error=verifyDst(path+".dst",piece);
      new File(path+".dst").delete();
      if(error!=null) return error;
    }
    return null;
  } catch(Exception e) {return e.toString();}
}

boolean galleryTest(boolean button) {
  gui.openExamples();
  boolean listed=button && galleryFiles!=null && galleryFiles.size()>=27;
  if(listed) {
    galleryMove(1);
    // Example 18 is the second card in the second row on page two.
    mouseX=140+298+40; mouseY=111+226+40; mouseButton=LEFT; galleryPress();
  }
  boolean ok=listed && galleryFiles==null && projectPath==null && hasNotes() && svgActive();
  println("[examples gallery] example 18 opened as a copy "+ok+(ok?" OK":" FAIL"));
  galleryFiles=null;
  return ok;
}

// Compare planned top stitches, ignoring travel and tie positions that can change
// when the planner optimises the order of the surrounding shapes.
int plannedFill(int index) {
  FillStyle s=((FillObject)design.objects.get(index)).st;
  return s.satin?13:s.mode>=3?s.hatch.mode:s.mode;
}
String topPath(int index) {
  StringBuilder path=new StringBuilder();
  for(Cmd c:plan.cmds) if(c.type==C_STITCH && c.kind==K_TOP && c.obj==index)
    path.append(round(c.x*10)).append(',').append(round(c.y*10)).append(' ');
  return path.toString();
}
int fillEditChecks(String dir) {
  int failed=0;
  resetEverything(); P.set("gen.type",5); rebuild(); preview.fit();
  gui.goTo("EASY"); gui.draw();
  mouseButton=RIGHT; mouseX=round(preview.ox); mouseY=round(preview.oy-54*preview.scale);
  mousePressed(); mouseReleased();
  int entry=-1;
  for(int i=0;i<menu.size();i++) if(menu.get(i).label.contains("> FILL")) entry=i;
  if(entry<0 || !objSel.hasValue(1)) throw new IllegalStateException("Hatch study selection");
  mouseButton=LEFT;mouseX=round(menuX+15);mouseY=round(menuY+4+(entry+.5f)*MENU_ROW);
  mousePressed();mouseReleased();
  String original=topPath(1);
  boolean panel=gui.P_groupIs("FILL") && gui.click("tile:8") && plannedFill(1)==8 && !topPath(1).equals(original);
  if(!panel) failed++;
  // Right-clicking a tile also has its own Apply action.
  gui.draw();
  for(Hit hit:gui.hits) if(hit.tag.equals("tile:4")) {
    mouseButton=RIGHT; mouseX=round(hit.x+10); mouseY=round(hit.y+10);
    mousePressed(); mouseReleased(); break;
  }
  mouseButton=LEFT;
  if(menu.size()<2 || menu.get(1).header) failed++;
  else {
    mouseX=round(menuX+12); mouseY=round(menuY+4+1.5f*MENU_ROW);
    mousePressed(); mouseReleased();
    if(plannedFill(1)!=4 || !gui.click("tile:8")) failed++;
  }
  menu.clear();
  gui.goTo("EASY"); objSel.clear(); objSel.append(2); drawSelectionBar();
  float[] button=ovRects.get(0);
  mouseX=round(button[0]+5); mouseY=round(button[1]+5);mousePressed();mouseReleased();drawSelectionBar();
  String before=topPath(2);
  float[] tile=ovRects.get(5+11);
  mouseX=round(tile[0]+5);mouseY=round(tile[1]+5);mousePressed();mouseReleased();
  boolean bar=plannedFill(2)==11 && !topPath(2).equals(before) && plannedFill(1)==8 && plannedFill(0)==3;
  if(!bar) failed++;
  println("[fill edits] panel "+panel+" floating "+bar+" requested 8,11 got "+plannedFill(1)+","+plannedFill(2));
  writeProject(dir+"hatches.stitchlab"); newProject(); openProject(dir+"hatches.stitchlab");
  if(plannedFill(1)!=8 || plannedFill(2)!=11) failed++;
  objSel.clear();objSel.append(1);objSel.append(2);
  if(!gui.click("tile:0") || plannedFill(1)!=0 || plannedFill(2)!=0) failed++;
  pushState(); undo();
  if(plannedFill(1)!=8 || plannedFill(2)!=11) failed++;
  redo();
  if(plannedFill(1)!=0 || plannedFill(2)!=0) failed++;
  objSel.clear(); objSel.append(1); objSel.append(2);
  Param fillMode=P.get("fill.mode");
  gui.resetParam(fillMode); rebuild();
  if(plannedFill(1)!=4 || plannedFill(2)!=5 || !gui.mixed(P.get("fill.mode"))) failed++;
  objSel.clear(); gui.apply(fillMode,0); rebuild();
  if(plannedFill(0)!=0 || plannedFill(8)!=0) failed++;
  writeProject(dir+"shared.stitchlab"); newProject(); openProject(dir+"shared.stitchlab");
  if(plannedFill(1)!=0 || plannedFill(2)!=0) failed++;
  gui.resetParam(fillMode); rebuild();
  objSel.append(1);
  for(int mode=0;mode<=fillMode.hi;mode++) {
    gui.apply(fillMode,mode); rebuild();
    if(plannedFill(1)!=mode || plannedFill(0)!=3 || topPath(1).isEmpty()) {
      println("[fill edits] failed mode "+mode); failed++;
    }
  }
  objSel.clear(); objSel.append(8);
  String previous="";
  for(int mode=0;mode<=2;mode++) {
    gui.apply(fillMode,mode); rebuild();
    String path=topPath(8);
    if(path.isEmpty() || path.equals(previous)) failed++;
    previous=path;
  }
  for(int gen:new int[]{0,3,7,IMAGE_GEN}) {
    resetEverything(); P.set("gen.type",gen); P.set("gen.count",5); rebuild();
    int idx=gen==0?7:0;
    String prior=topPath(idx);
    objSel.append(idx); gui.apply(fillMode,4); rebuild();
    boolean ok=plannedFill(idx)==4 && !topPath(idx).isEmpty() && !prior.equals(topPath(idx));
    println("[fill edits] generator "+gen+" "+ok);
    if(!ok) failed++;
  }
  resetEverything(); rebuild(); preview.fit();
  for(int i=0;i<2;i++) {
    objSel.clear(); objSel.append(i); drawSelectionBar();
    ovActs.get(0).run();
    if(!gui.P_groupIs(i==0?"RUN":"SATIN") || barPopup!=0) failed++;
  }
  objSel.clear(); resetEverything(); rebuild();
  println("[fill edits] failures "+failed);
  return failed;
}
