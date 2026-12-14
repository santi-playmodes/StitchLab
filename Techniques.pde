// Shared by guided hatching and the reversible tatami row warp.
float guideAt(float t,float[] g) {
  float u=constrain(t,0,1)*4;
  int i=min(3,floor(u));
  return curvePoint(g[max(0,i-1)],g[i],g[i+1],g[min(4,i+2)],u-i);
}
float[] guideValues() {
  float[] v=new float[5];
  for(int i=0;i<5;i++) v[i]=P.f("guide."+i);
  return v;
}

ArrayList<ArrayList<PVector>> customTile=new ArrayList<ArrayList<PVector>>();
ArrayList<ArrayList<PVector>> repeatUnit(int kind) {
  if(kind==3 && !customTile.isEmpty()) return customTile;
  float[][] pts={
    {0,.5f,.5f,0,1,.5f,.5f,1,0,.5f},
    {0,0,.5f,0,.5f,.5f,1,.5f,1,1},
    {0,.5f,.25f,.5f,.25f,.25f,.75f,.25f,.75f,.75f,.25f,.75f,.25f,.5f,.75f,.5f,1,.5f}
  };
  ArrayList<PVector> line=new ArrayList<PVector>();
  float[] unit=pts[kind==3?0:kind];
  for(int i=0;i<unit.length;i+=2) line.add(new PVector(unit[i],unit[i+1]));
  return oneRing(line);
}
void captureTile(SvgItem it) {
  java.awt.Shape source=itemXf(it).createTransformedShape(it.path);
  Rectangle2D b=source.getBounds2D();
  double size=Math.max(b.getWidth(),b.getHeight());
  if(size<0.01) return;
  AffineTransform t=new AffineTransform();
  t.translate(.5,.5); t.scale(1/size,1/size); t.translate(-b.getCenterX(),-b.getCenterY());
  ArrayList<ArrayList<PVector>> unit=new SvgGen().flatten(new Path2D.Double(source,t));
  int n=0;
  for(ArrayList<PVector> line:unit) n+=line.size();
  if(n>512 || unit.size()>16 || n<2) { status=L("Choose a simpler motif"); return; }
  customTile=unit; needRebuild=true; status=L("Motif captured");
}
void tileToJSON(JSONObject j) {
  if(customTile.isEmpty()) return;
  JSONArray paths=new JSONArray();
  for(ArrayList<PVector> line:customTile) {
    JSONArray points=new JSONArray();
    for(PVector p:line) { points.append(p.x); points.append(p.y); }
    paths.append(points);
  }
  j.setJSONArray("repeatTile",paths);
}
void tileFromJSON(JSONObject j) {
  customTile=new ArrayList<ArrayList<PVector>>();
  if(!j.hasKey("repeatTile")) return;
  JSONArray paths=j.getJSONArray("repeatTile");
  for(int i=0;i<paths.size();i++) {
    JSONArray a=paths.getJSONArray(i); ArrayList<PVector> line=new ArrayList<PVector>();
    for(int k=0;k+1<a.size();k+=2) line.add(new PVector(a.getFloat(k),a.getFloat(k+1)));
    if(line.size()>1) customTile.add(line);
  }
}

final int CARD_GEN=12, TYPE_GEN=13, RAIL_GEN=14;
String letterText="Stitch";
class LetterGen extends Generator {
  String name() { return "Lettering"; }
  String[] sweepGroups() { return new String[]{"DESIGN"}; }
  void build(Design d) {
    int[] th=threads(d);
    java.awt.Font f=new java.awt.Font(P.i("letter.font")==0?"SansSerif":P.i("letter.font")==1?"Serif":"Monospaced",P.b("letter.bold")?1:0,100);
    java.awt.font.FontRenderContext frc=new java.awt.font.FontRenderContext(null,true,true);
    java.awt.Shape outline=new java.awt.font.TextLayout(letterText, f,frc).getOutline(null);
    Rectangle2D b=outline.getBounds2D();
    double scale=Math.min(sizeFor(d,1)/Math.max(1,b.getWidth()),65/Math.max(1,b.getHeight()));
    AffineTransform t=new AffineTransform(); t.scale(scale,scale); t.translate(-b.getCenterX(),-b.getCenterY());
    ArrayList<ArrayList<PVector>> rings=ringsOfArea(new Area(t.createTransformedShape(outline)));
    float bow=P.f("letter.bow");
    if(bow!=0) {
      rings=densify(rings,1);
      for(ArrayList<PVector> ring:rings) for(PVector p:ring) p.y+=bow*(sq((float)(2*p.x/Math.max(1,b.getWidth()*scale)))-.5f);
    }
    if(!rings.isEmpty()) d.add(new FillObject(rings,th[0],new FillStyle()),0);
  }
}

// Nine swatches, indexed left to right. Actual machine statistics remain in the report.
class CardGen extends Generator {
  String name() { return "Swatch sheet"; }
  String[] sweepGroups() { return new String[]{"DESIGN"}; }
  void build(Design d) {
    int[] th=threads(d);
    for(int k=0;k<9;k++) {
      float x=(k%3-1)*38,y=(k/3-1)*38;
      FillStyle fs=new FillStyle();
      float factor=1+(k%3-1)*.2f;
      fs.angle+=radians((k/3-1)*30);
      fs.spacing*=factor; fs.hatch.spacing*=factor;
      d.add(new FillObject(oneRing(rectPath(x-14,y-14,x+14,y+14)),th[0],fs),0);
    }
  }
}

float[] defaultRails() { return new float[]{-48,-6,-48,6, -26,-20,-22,-9, 3,-7,-3,7, 22,9,26,20, 48,-6,48,6}; }
float[] rails=defaultRails();
int railDrag=-1;
class RailGen extends Generator {
  String name() { return "Turning satin"; }
  String[] sweepGroups() { return new String[]{"SATIN"}; }
  void build(Design d) {
    ArrayList<PVector> l=new ArrayList<PVector>(),r=new ArrayList<PVector>();
    for(int k=0;k<4;k++) {
      int n=ceil(max(dist(rails[k*4],rails[k*4+1],rails[k*4+4],rails[k*4+5]),dist(rails[k*4+2],rails[k*4+3],rails[k*4+6],rails[k*4+7]))/.2f)+1;
      for(int j=0;j<=n;j++) {
        if(j==0 && k>0) continue;
        PVector a=railPoint(k,0,j/(float)n),b=railPoint(k,2,j/(float)n);
        l.add(a); r.add(b);
      }
    }
    d.add(new SatinObject(l,r,threads(d)[0],new SatinStyle(),true),0);
  }
}
PVector railPoint(int k,int offset,float t) {
  int a=max(0,k-1)*4+offset,b=k*4+offset,c=b+4,e=min(4,k+2)*4+offset;
  return new PVector(curvePoint(rails[a],rails[b],rails[c],rails[e],t),curvePoint(rails[a+1],rails[b+1],rails[c+1],rails[e+1],t));
}
boolean railEditing() { return P.i("gen.type")==RAIL_GEN && gui.P_groupIs("DESIGN") && gui.search.isEmpty() && !menuOpen(); }
AffineTransform railTransform() {
  AffineTransform t=new AffineTransform();
  t.translate(preview.ox,preview.oy); t.scale(preview.scale,preview.scale); t.concatenate(xfFrom(null,0,0));
  HashMap<String,Float> m=objOver.get(0);
  if(m!=null && !m.isEmpty()) {
    float x0=999,x1=-999,y0=999,y1=-999;
    for(int i=0;i<rails.length;i+=2) { x0=min(x0,rails[i]);x1=max(x1,rails[i]);y0=min(y0,rails[i+1]);y1=max(y1,rails[i+1]); }
    t.concatenate(xfFrom(m,(x0+x1)/2,(y0+y1)/2));
  }
  return t;
}
boolean railControls(boolean press) {
  if(!railEditing()) return false;
  float[] pts=new float[rails.length]; railTransform().transform(rails,0,pts,0,10);
  if(press) {
    for(int i=0;i<pts.length;i+=2) if(dist(mouseX,mouseY,pts[i],pts[i+1])<10) { railDrag=i; return true; }
    return false;
  }
  pushStyle(); strokeWeight(1.5f); stroke(40,56,60);
  for(int i=0;i<pts.length;i+=4) line(pts[i],pts[i+1],pts[i+2],pts[i+3]);
  for(int i=0;i<pts.length;i+=2) { fill(i%4==0?color(255,168,67):color(80,210,210)); circle(pts[i],pts[i+1],12); }
  popStyle(); return false;
}
void moveRail() {
  float[] p={mouseX,mouseY};
  try { railTransform().createInverse().transform(p,0,p,0,1); } catch(Exception e) {return;}
  rails[railDrag]=constrain(p[0],-180,180); rails[railDrag+1]=constrain(p[1],-180,180);
}
void extrasToJSON(JSONObject j) {
  if(!letterText.equals("Stitch")) j.setString("letterText",letterText);
  if(!Arrays.equals(rails,defaultRails())) { JSONArray a=new JSONArray(); for(float v:rails) a.append(v); j.setJSONArray("satinRails",a); }
}
void extrasFromJSON(JSONObject j) {
  letterText=j.getString("letterText","Stitch"); if(letterText.trim().isEmpty()) letterText="Stitch";
  rails=defaultRails();
  if(j.hasKey("satinRails")) for(int i=0;i<rails.length;i++) rails[i]=constrain(j.getJSONArray("satinRails").getFloat(i),-180,180);
}
void editLetters() {
  String value=javax.swing.JOptionPane.showInputDialog(L("Lettering"),letterText);
  if(value!=null && !value.trim().isEmpty() && value.length()<=100) { letterText=value.trim(); needRebuild=true; }
}

// A small, editable profile shared by All in One, Fill, and Hatch.
// Sliders below it still provide exact millimetres and individual resets.
int draggingGuide=-1;
float guideCentre;
float guidePanel(float y) {
  float left=gui.x0+12,w=gui.w-24,cy=y+57;
  noStroke();fill(26,32,36);rect(gui.x0,y,gui.w,114,6);
  stroke(68,81,86);strokeWeight(1);line(left,cy,left+w,cy);
  float[] values=new float[5];
  for(int i=0;i<5;i++) {
    values[i]=gui.shown(P.get("guide."+i));
    float x=left+w*i/4;
    line(x,y+7,x,y+107);
  }
  noFill();stroke(104,195,193);strokeWeight(1.7f);
  beginShape();
  for(int i=0;i<=120;i++) vertex(left+w*i/120,cy+constrain(guideAt(i/120.0f,values),-26,26)*2);
  endShape();
  for(int i=0;i<5;i++) {
    float x=left+w*i/4,v=cy+values[i]*2;
    noStroke();fill(i==draggingGuide?color(255,172,78):color(191,232,223));circle(x,v,10);
    final int k=i;
    gui.hits.add(new Hit(x-10,v-10,20,20,()->{ draggingGuide=k;guideCentre=cy; }));
    gui.tag("param:guide."+i);
  }
  return y+123;
}
