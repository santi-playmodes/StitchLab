// Right-click menu on the preview: a right click (without dragging) on a shape
// selects it and lists what can be done to it: its thread, the tabs that
// change it, its layer, a reset. Right-drag still pans.

class MenuItem {
  String label; Runnable act; boolean header;
  MenuItem(String l, Runnable a, boolean h) { label = l; act = a; header = h; }
}

ArrayList<MenuItem> menu = new ArrayList<MenuItem>();
float menuX, menuY;
float MENU_W = 250; final float MENU_ROW = 24;

boolean menuOpen() { return !menu.isEmpty(); }

void menuHeader(String l) { menu.add(new MenuItem(l, null, true)); }
void menuItem(String l, Runnable a) { menu.add(new MenuItem(l, a, false)); }
void menuTab(String l, final String tab) { menuItem(l, () -> { gui.goTo(tab); }); }

// Build the menu for whatever is under the mouse (selecting it if needed).
void openMenuAt(float sx, float sy) {
  menu.clear();
  boolean onFabric = design != null && abs((sx - preview.ox) / preview.scale) <= design.hoop.w / 2 && abs((sy - preview.oy) / preview.scale) <= design.hoop.h / 2;
  if (svgActive()) {
    SvgItem it = shapeAt(sx, sy);
    if (it == null) {
        menuHeader("No shape here"); menuItem("Select all shapes   (Cmd+A)", () -> selectAllShapes());
        backgroundItems(onFabric);
        if (hiddenCount() > 0) menuItem(L("Show everything") + "   (Shift+H)", () -> showEverything());
        for (int k = 1; k < gui.SELECT_KINDS.length - 1; k++) { final int kk = k; menuItem(L("Select: ") + L(gui.SELECT_KINDS[k]), () -> gui.selectKind(kk)); }
        if (removedCount() > 0) menuItem(L("Bring back deleted shapes") + " (" + removedCount() + ")", () -> restoreRemoved());
    } else if (!gui.sel.contains(it)) { gui.sel.clear(); gui.sel.add(it); afterSelection(); }
    if (it!=null && !gui.sel.isEmpty()) shapeMenu();
  } else {
    int i = objectAt(sx, sy);
    if (i >= 0 && !objSel.hasValue(i)) { objSel.clear(); objSel.append(i); afterObjectSelection(); }
    if (i>=0 && objSel.size() > 0) objectMenu();
    else {
      menuHeader("Nothing here"); menuTab("Change the pattern  > DESIGN", "DESIGN");
      backgroundItems(onFabric);
      if (objRemoved.size() > 0) menuItem(L("Bring back deleted objects") + " (" + objRemoved.size() + ")", () -> restoreRemoved());
    }
  }
  tapestryMenu(sx,sy);
  placeMenu(sx,sy);
}

void shapeMenu() {
  final ArrayList<SvgItem> ss = new ArrayList<SvgItem>(gui.sel);
  menuHeader(ss.size() == 1 ? L("Shape: ") + ss.get(0).name : ss.size() + " " + L("shapes selected"));
  // threads: one entry per colour these shapes use
  IntList cols = new IntList();
  boolean anyGrad = false, anyStroke = false, anyFill = false;
  for (SvgItem it : ss) {
    if (it.gradient) { anyGrad = true; anyFill = true; for (int c : it.grad.usedColours()) if (!cols.hasValue(c)) cols.append(c); }
    else if (it.fill != NO_PAINT) { anyFill = true; if (!cols.hasValue(it.fill)) cols.append(it.fill); }
    if (it.stroke != NO_PAINT) { anyStroke = true; if (!cols.hasValue(it.stroke)) cols.append(it.stroke); }
  }
  for (int k = 0; k < min(cols.size(), 6); k++) {
    final int c = cols.get(k);
    menuItem(L("Thread for ") + (c == FABRIC ? L("clear stops") : "#" + hex(c, 6)) + " " + L(ss.size() == 1 ? "(this shape)" : "(these shapes)") + "...",
      () -> { gui.paletteOnlySel = true; gui.paletteFor = c; });
  }
  if (ss.size() == 1 && cols.size() > 0) {
    final int c0 = cols.get(0);
    menuItem(L("Select all shapes with this colour") + " (#" + hex(c0, 6) + ")", () -> { gui.sel.clear(); gui.sel.addAll(gui.shapesWithColour(c0)); afterSelection(); });
  }
  if(ss.size()==1) menuItem("Capture as repeat motif",()->captureTile(ss.get(0)));
  if (anyFill) menuTab("Fill stitches  > FILL", "FILL");
  if (anyFill && gui.shown(P.get("fill.mode"))>=3) menuTab("Hatching  > HATCH", "HATCH");
  if (anyGrad) menuTab("Gradient  > GRADIENTS", "GRADIENTS");
  if (anyStroke) { menuTab("Running stitches  > RUN","RUN"); menuTab("Satin stitches  > SATIN","SATIN"); }
  selectionActions();
  menuItem("More settings  ›",()->showStitchSettings());
  final SvgLayer l = gui.layerOf(ss.get(0));
  if (l != null && ss.stream().allMatch(item -> gui.layerOf(item)==l)) menuItem(L("Select its whole layer (") + l.name + ")", () -> { gui.sel.clear(); for (SvgItem it : l.items) if (!it.removed) gui.sel.add(it); afterSelection(); });
  menuItem(L("Reset ") + L(ss.size() == 1 ? "this shape" : "these shapes") + " " + L("(settings and threads)"), () -> {
    for (SvgItem it : ss) { it.over.clear(); it.threadOf.clear(); }
    needRebuild = true;
  });
  menuItem(L("Delete") + "   (⌫)", () -> deleteSelection());
  if (removedCount() > 0) menuItem(L("Bring back deleted shapes") + " (" + removedCount() + ")", () -> restoreRemoved());
  menuItem(L("Hide from the view") + "   (H)", () -> hideSelection());
  menuItem(L("Show only the selection") + "   (I)", () -> showOnlySelection());
  if (hiddenCount() > 0) menuItem(L("Show everything") + "   (Shift+H)", () -> showEverything());
  menuItem(L("Select: ") + L(gui.SELECT_KINDS[2]), () -> gui.selectKind(2));
  menuItem(L("Select: ") + L(gui.SELECT_KINDS[4]), () -> gui.selectKind(4));
  menuItem("Deselect   (Esc)", () -> { gui.sel.clear(); afterSelection(); });
}

void objectMenu() {
  boolean sat=false,run=false,fillArea=false;
  for(int index:objSel) if(index>=0 && index<design.objects.size()) {
    EmbObject o=design.objects.get(index);
    if(o instanceof SatinObject) sat=true; else if(o instanceof RunObject) run=true; else fillArea=true;
  }
  menuHeader(objSel.size() == 1 ? L("Object ") + (objSel.get(0) + 1) : objSel.size() + " " + L("objects selected"));
  selectionActions();
  if (sat) menuTab("Satin stitches  > SATIN", "SATIN");
  if (run) menuTab("Running stitches  > RUN", "RUN");
  if (fillArea) { menuTab("Fill stitches  > FILL", "FILL"); menuTab("Hatching  > HATCH", "HATCH"); }
  menuItem("More settings  ›",()->showStitchSettings());
  menuItem(L("Reset ") + L(objSel.size() == 1 ? "this object" : "these objects"), () -> { for (int i : objSel) objOver.remove(i); needRebuild = true; });
  menuItem(L("Delete") + "   (⌫)", () -> deleteSelection());
  if (objRemoved.size() > 0) menuItem(L("Bring back deleted objects") + " (" + objRemoved.size() + ")", () -> restoreRemoved());
  menuItem(L("Hide from the view") + "   (H)", () -> hideSelection());
  menuItem(L("Show only the selection") + "   (I)", () -> showOnlySelection());
  if (hiddenCount() > 0) menuItem(L("Show everything") + "   (Shift+H)", () -> showEverything());
  menuItem("Deselect   (Esc)", () -> { objSel.clear(); afterObjectSelection(); });
}

void drawMenu() {
  if (!menuOpen()) return;
  float h = menu.size() * MENU_ROW + 8;
  noStroke(); fill(0, 90); rect(menuX + 3, menuY + 4, MENU_W, h, 5);
  fill(30, 35, 40); stroke(80, 96, 100); strokeWeight(1); rect(menuX, menuY, MENU_W, h, 5); noStroke();
  textSize(12); textAlign(LEFT);
  for (int i = 0; i < menu.size(); i++) {
    MenuItem m = menu.get(i);
    float y = menuY + 4 + i * MENU_ROW;
    boolean over = !m.header && mouseX >= menuX && mouseX < menuX + MENU_W && mouseY >= y && mouseY < y + MENU_ROW;
    if (over) { fill(48, 91, 95); rect(menuX + 3, y, MENU_W - 6, MENU_ROW, 3); }
    fill(m.header ? color(255, 170, 80) : color(226, 233, 226));
    String caption=L(m.label);
    while(caption.length()>1 && textWidth(caption)>MENU_W-22) caption=caption.substring(0,caption.length()-2)+"…";
    text(caption, menuX + 10, y + 16);
  }
}

// A click while the menu is open: run the item under it, or just close.
void menuPressed() {
  int i = floor((mouseY - menuY - 4) / MENU_ROW);
  boolean inside = mouseX >= menuX && mouseX < menuX + MENU_W && i >= 0 && i < menu.size();
  Runnable act = inside && !menu.get(i).header ? menu.get(i).act : null;
  menu.clear();
  if (act != null) act.run();
  if (needRebuild) requestRebuild();
}

// the preview's background, and the fabric when the click was on it
void backgroundItems(boolean onFabric) {
  menuItem("Fit view",()->preview.fit());
  menuItem("Measure",()->{ measuring=true; measure=null; });
  menuTab("Hoop and placement","TRANSFORM");
  if(!gui.picks().isEmpty()) menuItem("Selection…",()->scopeMenu());
  if (onFabric) menuItem(L("Fabric colour") + "...", () -> gui.openPicker(false));
  menuItem(L("Background colour") + "...", () -> gui.openPicker(true));
}

void placeMenu(float x,float y) {
  MENU_W=250; textSize(12);
  for(MenuItem m:menu) MENU_W=min(600,max(MENU_W,textWidth(L(m.label))+32));
  menuX=constrain(x,4,W0-MENU_W-4);
  menuY=max(4,min(y,H0-menu.size()*MENU_ROW-12));
}
void exactValue(Param p,boolean gradient) {
  float v=gradient && !gui.gradTargets().isEmpty()?gui.gradShown(gui.gradTargets().get(0),p):gui.shown(p);
  String value=javax.swing.JOptionPane.showInputDialog(L(p.label)+"  ["+p.lo+" … "+p.hi+"]",str(v));
  if(value==null) return;
  try {
    float x=Float.parseFloat(value.trim().replace(',','.'));
    if(!Float.isFinite(x) || x<p.lo || x>p.hi) throw new NumberFormatException();
    if(gradient) gui.setGradAll(p,x); else gui.apply(p,x);
  } catch(NumberFormatException e) { status=L("Value outside range")+" · "+p.lo+" … "+p.hi; }
}
void panelMenu() {
  menu.clear(); gui.lastClickTag=null;
  for(int i=gui.hits.size()-1;i>=0;i--) {
    final Hit hit=gui.hits.get(i);
    if(!hit.in(mouseX,mouseY)) continue;
    String t=hit.tag;
    String id=t.substring(t.indexOf(':')+1);
    if(t.startsWith("colour:") || t.startsWith("tcolour:")) { hit.act.run(); }
    else if(t.startsWith("param:") || t.startsWith("gparam:") || t.startsWith("dial:")) {
      final Param p=P.get(id); final boolean grad=t.startsWith("gparam:");
      menuHeader(L(p.label)+" · "+(grad?L("GRADIENTS"):gui.perLayer(p.group)?scopeName():L("Whole design")));
      if(p.type==T_SLIDER) menuItem("Enter exact value…",()->exactValue(p,grad));
      if(p.type==T_CHOICE && !grad) menuItem("Previous option",()->gui.apply(p,(round(gui.shown(p))+p.opts.length-1)%p.opts.length));
      menuItem(grad || (gui.perLayer(p.group) && (!gui.picks().isEmpty() || gui.editLayer()!=null))?"Reset to inherited value":"Reset to default",()->{
        if(grad) { for(GradInfo g:gui.gradTargets()) g.over.remove(p.id); needRebuild=true; }
        else gui.resetParam(p);
      });
      menuItem("Help…",()->javax.swing.JOptionPane.showMessageDialog(null,wrapHelp(helpFor(p.id)),L(p.label),1));
    } else if(t.startsWith("tile:") || t.startsWith("style:") || t.startsWith("linetile:")) {
      menuHeader(scopeName());
      menuItem("Apply to target",hit.act);
      if(t.startsWith("tile:")) {
        final int k=Integer.parseInt(id);
        menuItem("Compare with current fill…",()->compareFill(k));
        menuItem(!gui.picks().isEmpty() || gui.editLayer()!=null?"Reset to inherited value":"Reset to default",
          ()->gui.resetParam(P.get("fill.mode")));
        menuItem(favourite(k)?"Remove from favourites":"Add to favourites",()->toggleFavourite(k));
      }
      styleActions();
    } else if(t.startsWith("layer:") || t.startsWith("eye:") || t.startsWith("check:")) {
      if(id.equals("all")) { menuItem("All layers (shared settings)",hit.act); }
      else {
        final int li=Integer.parseInt(id); final SvgLayer l=svgDoc.layers.get(li);
        menuHeader(l.name);
        menuItem("Edit layer",()->{ gui.sel.clear(); gui.layerSel=li; gui.goTo("EASY"); });
        menuItem("Select layer shapes",()->{ gui.sel.clear(); for(SvgItem it:l.items) if(!it.removed) gui.sel.add(it); afterSelection(); });
        menuItem(l.viewHidden?"Show layer":"Hide in preview only",()->{ l.viewHidden=!l.viewHidden; preview.invalidate(); });
        menuItem(l.on?"Exclude from sewing":"Include in sewing",()->{ l.on=!l.on; needRebuild=true; });
        menuItem("Reset layer settings",()->{ l.over.clear(); needRebuild=true; });
      }
    } else if(t.startsWith("grad:")) {
      final GradInfo g=svgDoc.grads.get(id);
      if(g!=null) {
        menuHeader(g.id+" · "+g.items.size()+" "+L("shapes"));
        menuItem("Select shapes",hit.act);
        menuItem("Swap sewing order",()->{ g.swap=!g.swap; needRebuild=true; });
        menuItem("Fade to fabric",()->gui.setGrad(g,P.get("blend.fabric"),1));
        menuItem("Reset gradient",()->{ g.reset(); needRebuild=true; });
      }
    } else if(t.startsWith("block:") || t.startsWith("playblock:")) {
      final int k=Integer.parseInt(id);
      menuHeader(L("ORDER")+" · "+(k+1));
      menuItem("Select shapes",()->gui.selectBlock(k));
      for(Hit h:gui.hits) if(h.tag.equals("playblock:"+k)) menuItem("Play from here",h.act);
      menuItem("Play this colour only",()->{
        int pos=0, block=0;
        if(k>0) for(int j=0;j<plan.cmds.size();j++) if(plan.cmds.get(j).type==C_COLOR && ++block==k) { pos=j; break; }
        playSection(pos);
      });
      menuItem("Inspect sources",()->{ gui.selectBlock(k); zoomSelection(); gui.goTo("EASY"); });
      menuItem("Show jumps",()->{ P.set("view.travel",1); preview.invalidate(); });
    } else if(t.startsWith("file:")) {
      menuHeader("Stitch Lab");
      menuItem("Examples",()->gui.openExamples());
      if(new File(recoveryPath()).isFile()) menuItem("Recover last autosave",()->replaceWork(()->openProject(recoveryPath())));
      if(new File(previousRecoveryPath()).isFile()) menuItem("Recover the autosave of the previous session",()->replaceWork(()->openProject(previousRecoveryPath())));
      menuItem("OPEN",()->openAny());
      menuItem("SAVE AS",()->saveProject(true));
      menuItem("Collect project with artwork…",()->collectCopy());
    } else if(t.equals("scope")) { scopeMenu(); }
    else if(t.equals("export") || t.equals("issues")) issueMenu();
    else if(t.startsWith("tab:") || t.startsWith("step:")) {
      menuHeader(L("STITCH LAB")); menuItem("Open page",hit.act); styleActions();
    }
    break;
  }
  placeMenu(mouseX,mouseY);
}
String wrapHelp(String s) {
  String out=""; int n=0;
  for(String word:s.split(" ")) { if(n+word.length()>65) { out+="\n"; n=0; } out+=word+" "; n+=word.length()+1; }
  return out;
}
void issueMenu() {
  menuHeader(L("Machine check"));
  if(report.hotCells>0 || previousView!=null) menuItem(previousView!=null?"Return to view":"Zoom to densest point",()->locateHeat());
  if(report.outsideHoop) menuItem("FIT TO HOOP",()->fitToHoop(1));
  menuTab("MACHINE","MACHINE"); menuTab("ORDER","ORDER"); menuTab("TAPESTRY","TAPESTRY");
  menuItem("Full report…",()->fullReport());
}
