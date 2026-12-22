# Model slime'a: jedna niskopoligonowa bryla + jedna pikselowa tekstura (64x32 duze piksele, 1024x512 bez rozmycia).
# Tekstura jest polprzezroczysta nakladka (ciemne i jasne plamy, oczy, usta), a kolor ciala daje Part.Color,
# wiec ten sam model moze miec dowolny kolor i miga na bialo po trafieniu tak jak obecne moby.
# Zapisuje slime_pixel.png i podglady. Bryle w Studio buduje src/tak/Slime.build.luau.
param([string]$Podglady = $PSScriptRoot)
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Drawing2D; using System.Drawing.Imaging;
using System.Globalization; using System.IO; using System.Runtime.InteropServices; using System.Text;

public struct V3 { public double X,Y,Z; public V3(double x,double y,double z){X=x;Y=y;Z=z;}
  public static V3 operator+(V3 a,V3 b){return new V3(a.X+b.X,a.Y+b.Y,a.Z+b.Z);} public static V3 operator-(V3 a,V3 b){return new V3(a.X-b.X,a.Y-b.Y,a.Z-b.Z);}
  public static V3 operator*(V3 a,double s){return new V3(a.X*s,a.Y*s,a.Z*s);}
  public double Dot(V3 b){return X*b.X+Y*b.Y+Z*b.Z;} public V3 Cross(V3 b){return new V3(Y*b.Z-Z*b.Y,Z*b.X-X*b.Z,X*b.Y-Y*b.X);}
  public V3 Unit(){double l=Math.Sqrt(Dot(this));return new V3(X/l,Y/l,Z/l);} }
public class Tri { public V3 A,B,C,N; public double[] UV; public Color Kolor; public bool Tekstura; }

public static class Slime {
  // ---------------------------------------------------------------- ksztalt (jednostka = 1 piksel tekstury)
  public const int AW=64, AH=32, SK=16, R=6, S=8;
  static readonly double[] Y={0,1.0,2.6,6.2,9.2,10.9};      // wysokosc pierscieni
  static readonly double[] D={7.3,7.6,7.0,6.5,4.9,2.7};      // odleglosc scian przod/tyl/boki od srodka
  static readonly double[] H={4.6,4.8,4.6,4.5,3.1,1.5};      // polowa szerokosci tych scian (reszta to sciete rogi)
  static readonly double[,] d=new double[R,S]; static readonly double[,] v=new double[R,S];
  static readonly int[] X0={0,0,12,8,24,16,36,24}, Y0={0,16,0,16,0,16,0,16}, SZ={12,8,12,8,12,8,12,8}; const int MARG=2;
  const int GX=36,GY=20, DX=54,DY=22; // srodki czapki gornej i spodu w atlasie
  static V3 N(int k){ double a=k*Math.PI/4; return new V3(Math.Sin(a),0,-Math.Cos(a)); } // 0 = przod (-Z), 2 = +X, 4 = tyl
  static V3 T(int k){ double a=k*Math.PI/4; return new V3(-Math.Cos(a),0,-Math.Sin(a)); } // w prawo, patrzac na sciane
  static V3 Rog(int r,int k){ k=(k+S)%S; int m=(k+1)%S; V3 a=N(k),b=N(m); double det=a.X*b.Z-a.Z*b.X; return new V3((d[r,k]*b.Z-a.Z*d[r,m])/det,Y[r],(a.X*d[r,m]-d[r,k]*b.X)/det); }
  static Slime(){
    var los=new Random(12);
    for(int r=0;r<R;r++) for(int k=0;k<S;k++){ double b=k%2==0?D[r]:(D[r]+H[r])/Math.Sqrt(2);
      double j=k==0?0:(los.NextDouble()-0.5)*0.4; d[r,k]=b+j; } // lekko nierowny, przod rowny (tam jest twarz)
    for(int r=0;r<R;r++){ double s=(d[r,1]+d[r,7])/2; d[r,1]=d[r,7]=s; }
    for(int k=0;k<S;k++) for(int r=R-2;r>=0;r--) v[r,k]=v[r+1,k]+Math.Sqrt(Math.Pow(d[r,k]-d[r+1,k],2)+Math.Pow(Y[r+1]-Y[r],2));
  }
  public static List<Tri> Siatka(){
    var l=new List<Tri>();
    for(int k=0;k<S;k++) for(int r=0;r<R-1;r++){
      V3 lb=Rog(r,k), rb=Rog(r,k-1), lt=Rog(r+1,k), rt=Rog(r+1,k-1);
      Dodaj(l,lb,rb,rt,UV(k,r,lb),UV(k,r,rb),UV(k,r+1,rt)); Dodaj(l,lb,rt,lt,UV(k,r,lb),UV(k,r+1,rt),UV(k,r+1,lt)); }
    for(int k=1;k<S-1;k++){ // czapka i spod
      V3 a=Rog(R-1,0),b=Rog(R-1,k),c=Rog(R-1,k+1); Dodaj(l,a,c,b,Plasko(a,GX,GY),Plasko(c,GX,GY),Plasko(b,GX,GY));
      a=Rog(0,0);b=Rog(0,k);c=Rog(0,k+1); Dodaj(l,a,b,c,Spod(a),Spod(b),Spod(c)); }
    return l; }
  static double[] UV(int k,int r,V3 p){ return new[]{X0[k]+SZ[k]/2+p.Dot(T(k)),Y0[k]+MARG+v[r,k]}; }
  static double[] Plasko(V3 p,int cx,int cy){ return new[]{cx+p.X,cy+p.Z}; }
  static double[] Spod(V3 p){ return new[]{DX+p.X*0.9,DY+p.Z*0.9}; }
  static void Dodaj(List<Tri> l,V3 a,V3 b,V3 c,double[] ua,double[] ub,double[] uc){
    l.Add(new Tri{A=a,B=b,C=c,N=(b-a).Cross(c-a).Unit(),Tekstura=true,UV=new[]{ua[0]/AW,ua[1]/AH,ub[0]/AW,ub[1]/AH,uc[0]/AW,uc[1]/AH}}); }

  // ---------------------------------------------------------------- tekstura
  static double Los(int x,int y,int z,int s){ unchecked{ uint h=(uint)(x*374761393+y*668265263+z*1274126177+s*974634777); h=(h^(h>>13))*1274126177; h^=h>>16; h*=2246822519; h^=h>>13; return (h&0xFFFFFF)/16777215.0; } }
  static double G(double t){ return t*t*(3-2*t); }
  static double Szum(V3 p,double f,int s){ double x=p.X*f+50,y=p.Y*f+50,z=p.Z*f+50; int a=(int)x,b=(int)y,c=(int)z; double u=G(x-a),w=G(y-b),q=G(z-c),o=0;
    for(int i=0;i<2;i++)for(int j=0;j<2;j++)for(int k=0;k<2;k++) o+=Los(a+i,b+j,c+k,s)*(i==0?1-u:u)*(j==0?1-w:w)*(k==0?1-q:q); return o; }
  static readonly int[] A={104,72,42,18,0,34,70}; // krycie poziomow: 4 ciemne, czysty kolor, 2 jasne
  static Color Poziom(V3 p,double przes){
    double n=0.62*Szum(p,0.24,3)+0.28*Szum(p,0.5,7)+0.10*Szum(p,1.7,9);
    n=(n-0.5)*1.8+0.54+(p.Y/Y[R-1]-0.5)*0.42+przes;
    int i=(int)Math.Floor(n*7); i=Math.Max(0,Math.Min(6,i));
    return i>=5?Color.FromArgb(A[i],255,250,205):Color.FromArgb(A[i],14,30,46); }
  static readonly Color OKO=Color.FromArgb(255,22,27,36), BLYSK=Color.FromArgb(255,244,246,232), USTA=Color.FromArgb(235,40,26,38), LSN=Color.FromArgb(178,255,255,240);
  public static Color[,] Tekstura(){
    var t=new Color[AW,AH]; for(int x=0;x<AW;x++)for(int y=0;y<AH;y++) t[x,y]=Color.FromArgb(24,14,30,46);
    for(int k=0;k<S;k++) for(int i=0;i<SZ[k];i++) for(int j=0;j<16;j++){
      double u=i+0.5-SZ[k]/2, w=j+0.5-MARG; int r=R-2; while(r>0&&w>v[r,k]) r--;
      double q=(w-v[r+1,k])/(v[r,k]-v[r+1,k]); q=Math.Max(-0.5,Math.Min(1.5,q)); double dd=d[r+1,k]+(d[r,k]-d[r+1,k])*q, yy=Y[r+1]+(Y[r]-Y[r+1])*q;
      t[X0[k]+i,Y0[k]+j]=Poziom(N(k)*dd+T(k)*u+new V3(0,yy,0),yy<1.1?-0.14:0); }
    for(int i=-4;i<4;i++)for(int j=-4;j<4;j++) t[GX+i,GY+j]=Poziom(new V3(i+0.5,Y[R-1],j+0.5),0);
    for(int i=-8;i<8;i++)for(int j=-6;j<10;j++) if(DX+i<AW&&DY+j<AH&&DX+i>=46) t[DX+i,DY+j]=Color.FromArgb(150,14,30,46);
    // twarz (przod: srodek x=6): oczy 2x3 z jednym jasnym pikselem, krotkie usta
    int cx=X0[0]+6, oy=Y0[0]+MARG+5;
    for(int s=0;s<2;s++) for(int i=0;i<2;i++) for(int j=0;j<3;j++) t[cx+(s==0?-4:2)+i,oy+j]=OKO;
    t[cx-4,oy]=BLYSK; t[cx+2,oy]=BLYSK;
    t[cx-1,oy+3]=USTA; t[cx,oy+3]=USTA;
    // blysk galarety na gornej krawedzi, po lewej stronie twarzy
    t[cx-2,oy-3]=LSN; t[cx-1,oy-3]=LSN; t[cx-2,oy-2]=LSN;
    return t; }
  public static void ZapiszTeksture(string plik){ var t=Tekstura();
    using(var b=new Bitmap(AW*SK,AH*SK,PixelFormat.Format32bppArgb)){ var bd=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.WriteOnly,b.PixelFormat); var buf=new int[b.Width*b.Height];
      for(int y=0;y<b.Height;y++)for(int x=0;x<b.Width;x++) buf[y*b.Width+x]=t[x/SK,y/SK].ToArgb(); Marshal.Copy(buf,0,bd.Scan0,buf.Length); b.UnlockBits(bd); b.Save(plik,ImageFormat.Png);} }
  // odleglosci scian od srodka [pierscien][sciana] do wklejenia w Slime.build.luau (tekstura pasuje tylko do tej samej bryly)
  public static string Tabela(){ var sb=new StringBuilder(); for(int r=0;r<R;r++){ sb.Append("\t{ "); for(int k=0;k<S;k++) sb.Append(d[r,k].ToString("0.####",CultureInfo.InvariantCulture)+(k<S-1?", ":" },\n")); } return sb.ToString(); }

  // bryla jako .glb (bez tekstury) do wgrania przez Open Cloud; kazdy trojkat ma wlasne rogi, wiec cieniowanie zostaje plaskie
  public static void ZapiszGlb(string plik){ var s=Siatka(); int n=s.Count*3; var c=CultureInfo.InvariantCulture; var ms=new MemoryStream(); var w=new BinaryWriter(ms); double sr=Y[R-1]/2; var lo=new[]{9e9,9e9,9e9}; var hi=new[]{-9e9,-9e9,-9e9};
    foreach(var t in s) foreach(var p in new[]{t.A,t.B,t.C}){ var q=new[]{p.X,p.Y-sr,p.Z}; for(int i=0;i<3;i++){ float f=(float)q[i]; w.Write(f); lo[i]=Math.Min(lo[i],f); hi[i]=Math.Max(hi[i],f); } }
    foreach(var t in s) for(int i=0;i<3;i++){ w.Write((float)t.N.X); w.Write((float)t.N.Y); w.Write((float)t.N.Z); }
    foreach(var t in s) foreach(double u in t.UV) w.Write((float)u);
    for(int i=0;i<n;i++) w.Write((ushort)i); while(ms.Length%4!=0) w.Write((byte)0);
    string js=string.Format(c,"{{\"asset\":{{\"version\":\"2.0\"}},\"scene\":0,\"scenes\":[{{\"nodes\":[0]}}],\"nodes\":[{{\"name\":\"Slime\",\"mesh\":0}}],\"meshes\":[{{\"name\":\"Slime\",\"primitives\":[{{\"attributes\":{{\"POSITION\":0,\"NORMAL\":1,\"TEXCOORD_0\":2}},\"indices\":3}}]}}],"+
      "\"accessors\":[{{\"bufferView\":0,\"componentType\":5126,\"count\":{0},\"type\":\"VEC3\",\"min\":[{1:R},{2:R},{3:R}],\"max\":[{4:R},{5:R},{6:R}]}},{{\"bufferView\":1,\"componentType\":5126,\"count\":{0},\"type\":\"VEC3\"}},{{\"bufferView\":2,\"componentType\":5126,\"count\":{0},\"type\":\"VEC2\"}},{{\"bufferView\":3,\"componentType\":5123,\"count\":{0},\"type\":\"SCALAR\"}}],"+
      "\"bufferViews\":[{{\"buffer\":0,\"byteOffset\":0,\"byteLength\":{7}}},{{\"buffer\":0,\"byteOffset\":{7},\"byteLength\":{7}}},{{\"buffer\":0,\"byteOffset\":{8},\"byteLength\":{9}}},{{\"buffer\":0,\"byteOffset\":{10},\"byteLength\":{11}}}],\"buffers\":[{{\"byteLength\":{12}}}]}}",
      n,lo[0],lo[1],lo[2],hi[0],hi[1],hi[2],n*12,n*24,n*8,n*32,n*2,ms.Length);
    var j=new List<byte>(Encoding.ASCII.GetBytes(js)); while(j.Count%4!=0) j.Add(32); var bin=ms.ToArray();
    using(var o=new BinaryWriter(File.Create(plik))){ o.Write(0x46546C67u); o.Write(2u); o.Write((uint)(28+j.Count+bin.Length)); o.Write((uint)j.Count); o.Write(0x4E4F534Au); o.Write(j.ToArray()); o.Write((uint)bin.Length); o.Write(0x004E4942u); o.Write(bin); } }

  // ---------------------------------------------------------------- podglad (wlasny maly renderer, tylko do obejrzenia)
  static double Lin(double c){ return Math.Pow(c/255,2.2); }
  public static List<Tri> Postaw(double szer,V3 gdzie,double obrot,Color kolor){ var l=new List<Tri>(); double s=szer/(2*D[1]), ca=Math.Cos(obrot), sa=Math.Sin(obrot);
    Func<V3,V3> o=p=>new V3(p.X*ca+p.Z*sa,p.Y,-p.X*sa+p.Z*ca);
    foreach(var t in Siatka()) l.Add(new Tri{A=o(t.A)*s+gdzie,B=o(t.B)*s+gdzie,C=o(t.C)*s+gdzie,N=o(t.N),UV=t.UV,Tekstura=true,Kolor=kolor}); return l; }
  public static void Pudelko(List<Tri> l,V3 c,V3 r,Color k){ V3[] n={new V3(1,0,0),new V3(-1,0,0),new V3(0,1,0),new V3(0,-1,0),new V3(0,0,1),new V3(0,0,-1)};
    foreach(var m in n){ V3 a=Math.Abs(m.Y)>0?new V3(1,0,0):new V3(0,1,0), b=m.Cross(a); Func<double,double,V3> p=(i,j)=>{ V3 q=m+a*i+b*j; return c+new V3(q.X*r.X/2,q.Y*r.Y/2,q.Z*r.Z/2); };
      l.Add(new Tri{A=p(-1,-1),B=p(1,-1),C=p(1,1),N=m,Kolor=k}); l.Add(new Tri{A=p(-1,-1),B=p(1,1),C=p(-1,1),N=m,Kolor=k}); } }
  public static void Postac(List<Tri> l,V3 g){ Color s=Color.FromArgb(226,196,160), t=Color.FromArgb(70,92,120), n=Color.FromArgb(52,56,66);
    Pudelko(l,g+new V3(0,3,0),new V3(2,2,1),t); Pudelko(l,g+new V3(-1.5,3,0),new V3(1,2,1),s); Pudelko(l,g+new V3(1.5,3,0),new V3(1,2,1),s);
    Pudelko(l,g+new V3(-0.5,1,0),new V3(0.96,2,1),n); Pudelko(l,g+new V3(0.5,1,0),new V3(0.96,2,1),n); Pudelko(l,g+new V3(0,4.6,0),new V3(1.2,1.2,1.2),s); }

  static void Raster(V3[] p,int W,int Hh,double[] zb,int[] id,int nr,bool persp){ // p: x,y ekranu, z = 1/glebokosc albo glebokosc swiatla (wieksze = blizej)
    double ar=(p[1].X-p[0].X)*(p[2].Y-p[0].Y)-(p[1].Y-p[0].Y)*(p[2].X-p[0].X); if(Math.Abs(ar)<1e-9) return;
    int x0=(int)Math.Max(0,Math.Floor(Math.Min(p[0].X,Math.Min(p[1].X,p[2].X)))), x1=(int)Math.Min(W-1,Math.Ceiling(Math.Max(p[0].X,Math.Max(p[1].X,p[2].X))));
    int y0=(int)Math.Max(0,Math.Floor(Math.Min(p[0].Y,Math.Min(p[1].Y,p[2].Y)))), y1=(int)Math.Min(Hh-1,Math.Ceiling(Math.Max(p[0].Y,Math.Max(p[1].Y,p[2].Y))));
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){ double px=x+0.5,py=y+0.5;
      double b=((px-p[0].X)*(p[2].Y-p[0].Y)-(py-p[0].Y)*(p[2].X-p[0].X))/ar, c=((p[1].X-p[0].X)*(py-p[0].Y)-(p[1].Y-p[0].Y)*(px-p[0].X))/ar, a=1-b-c;
      if(a<-1e-7||b<-1e-7||c<-1e-7) continue; double z=a*p[0].Z+b*p[1].Z+c*p[2].Z; int i=y*W+x; if(z>zb[i]){ zb[i]=z; if(id!=null) id[i]=nr; } } }

  public static Bitmap Render(List<Tri> sc,int W0,int H0,V3 kam,V3 cel,double fov,string trawa){
    const int AA=3; int W=W0*AA,Hh=H0*AA; V3 f=(cel-kam).Unit(), pr=f.Cross(new V3(0,1,0)).Unit(), g=pr.Cross(f); double sk=Hh/2/Math.Tan(fov*Math.PI/360);
    var zb=new double[W*Hh]; var id=new int[W*Hh]; for(int i=0;i<id.Length;i++) id[i]=-1;
    V3 sl=new V3(-0.558,0.7276,-0.3987), sx=sl.Cross(new V3(0,1,0)).Unit(), sy=sx.Cross(sl); const int SM=2400; const double ZAS=26; var sb=new double[SM*SM]; for(int i=0;i<sb.Length;i++) sb[i]=-1e9;
    Func<V3,V3> naSl=p=>{ V3 q=p-cel; return new V3((q.Dot(sx)/ZAS+0.5)*SM,(q.Dot(sy)/ZAS+0.5)*SM,q.Dot(sl)); };
    for(int n=0;n<sc.Count;n++){ var t=sc[n]; V3[] w={t.A,t.B,t.C}; var e=new V3[3]; var m=new V3[3];
      for(int i=0;i<3;i++){ V3 q=w[i]-kam; double z=q.Dot(f); e[i]=new V3(W/2+q.Dot(pr)*sk/z,Hh/2-q.Dot(g)*sk/z,1/z); m[i]=naSl(w[i]); }
      Raster(e,W,Hh,zb,id,n,true); Raster(m,SM,SM,sb,null,0,false); }
    var tx=Tekstura(); var gr=new Color[32,32]; using(var b=new Bitmap(trawa)) for(int x=0;x<32;x++)for(int y=0;y<32;y++) gr[x,y]=b.GetPixel(x*32+16,y*32+16);
    var o=new double[W0*H0*3];
    for(int y=0;y<Hh;y++)for(int x=0;x<W;x++){ V3 dir=(f+pr*((x+0.5-W/2)/sk)-g*((y+0.5-Hh/2)/sk)); int i=y*W+x; double cr,cg,cb; V3 P,Nn; bool niebo=false;
      double tg=dir.Y<-1e-6?-kam.Y/dir.Y:1e9; double dl=zb[i]>0?1/zb[i]:1e9; // dir ma skladowa 1 wzdluz f, wiec parametr = glebokosc
      if(dl<tg){ var t=sc[id[i]]; P=kam+dir*dl; Nn=t.N; Color k=t.Kolor; cr=k.R;cg=k.G;cb=k.B;
        if(t.Tekstura){ V3 e1=t.B-t.A,e2=t.C-t.A,q=P-t.A; double d00=e1.Dot(e1),d01=e1.Dot(e2),d11=e2.Dot(e2),d20=q.Dot(e1),d21=q.Dot(e2),dn=d00*d11-d01*d01, bb=(d11*d20-d01*d21)/dn, cc=(d00*d21-d01*d20)/dn, aa=1-bb-cc;
          int tu=(int)((aa*t.UV[0]+bb*t.UV[2]+cc*t.UV[4])*AW), tv=(int)((aa*t.UV[1]+bb*t.UV[3]+cc*t.UV[5])*AH); Color c=tx[Math.Max(0,Math.Min(AW-1,tu)),Math.Max(0,Math.Min(AH-1,tv))]; double al=c.A/255.0;
          cr=cr*(1-al)+c.R*al; cg=cg*(1-al)+c.G*al; cb=cb*(1-al)+c.B*al; } }
      else if(tg<1e8){ P=kam+dir*tg; Nn=new V3(0,1,0); int a=(int)Math.Floor(P.X/24*32),b=(int)Math.Floor(P.Z/24*32); Color c=gr[((a%32)+32)%32,((b%32)+32)%32]; cr=c.R;cg=c.G;cb=c.B; }
      else { P=kam; Nn=dir; niebo=true; double h=Math.Min(1,Math.Max(0,dir.Unit().Y*2.2)); cr=150-90*h;cg=190-60*h;cb=222-12*h; }
      double lr,lg,lb;
      if(niebo){ lr=Lin(cr);lg=Lin(cg);lb=Lin(cb); }
      else { double nl=Math.Max(0,Nn.Dot(sl)), cien=0; if(nl>0){ V3 q=naSl(P+Nn*0.04); int c0=0; for(int a=-2;a<=2;a++)for(int b=-2;b<=2;b++){ int sxx=(int)q.X+a*3,syy=(int)q.Y+b*3; if(sxx<0||syy<0||sxx>=SM||syy>=SM||sb[syy*SM+sxx]<q.Z+0.02) c0++; } cien=c0/25.0; }
        double am=0.40+0.14*Nn.Y, su=0.98*nl*cien; lr=Lin(cr)*(am*0.92+su*1.05); lg=Lin(cg)*(am*1.0+su); lb=Lin(cb)*(am*1.18+su*0.92);
        double gl=(P-kam).Dot(f), mg=1-Math.Exp(-Math.Max(0,gl-14)/170); lr=lr*(1-mg)+Lin(150)*mg; lg=lg*(1-mg)+Lin(190)*mg; lb=lb*(1-mg)+Lin(222)*mg; }
      int j=(y/AA*W0+x/AA)*3; o[j]+=lr;o[j+1]+=lg;o[j+2]+=lb; }
    var bm=new Bitmap(W0,H0,PixelFormat.Format24bppRgb); var bd=bm.LockBits(new Rectangle(0,0,W0,H0),ImageLockMode.WriteOnly,bm.PixelFormat); var buf=new byte[bd.Stride*H0];
    for(int y=0;y<H0;y++)for(int x=0;x<W0;x++) for(int c=0;c<3;c++) buf[y*bd.Stride+x*3+2-c]=(byte)Math.Max(0,Math.Min(255,255*Math.Pow(o[(y*W0+x)*3+c]/(AA*AA),1/2.2)));
    Marshal.Copy(buf,0,bd.Scan0,buf.Length); bm.UnlockBits(bd); return bm; }

  public static string Info(){ var s=Siatka(); double x0=9e9,x1=-9e9,z0=9e9,z1=-9e9; foreach(var t in s) foreach(var p in new[]{t.A,t.B,t.C}){ x0=Math.Min(x0,p.X);x1=Math.Max(x1,p.X);z0=Math.Min(z0,p.Z);z1=Math.Max(z1,p.Z);} return string.Format(CultureInfo.InvariantCulture,"trojkaty {0}, wymiar {1:0.00} x {2:0.00} x {3:0.00}, srodek x {4:0.00} z {5:0.00}",s.Count,x1-x0,Y[R-1],z1-z0,(x0+x1)/2,(z0+z1)/2); }
}
'@
[Slime]::ZapiszTeksture("$PSScriptRoot\slime_pixel.png")
[Slime]::ZapiszGlb("$PSScriptRoot\slime.glb")
[Slime]::Info(); [Slime]::Tabela()

function K($r, $g, $b) { [System.Drawing.Color]::FromArgb($r, $g, $b) }
$trawa = "$PSScriptRoot\trawa_pixel.png"
# 1) z bliska: przod, bok i tyl
$s = New-Object 'System.Collections.Generic.List[Tri]'
$s.AddRange([Slime]::Postaw(3, (New-Object V3 3.9, 0, 0), 0.25, (K 122 186 84)))
$s.AddRange([Slime]::Postaw(3, (New-Object V3 0, 0, 0), -0.75, (K 122 186 84)))
$s.AddRange([Slime]::Postaw(3, (New-Object V3 -3.9, 0, 0), 2.6, (K 122 186 84)))
$b = [Slime]::Render($s, 1400, 620, (New-Object V3 0, 3.4, -9.5), (New-Object V3 0, 0.95, 0), 38, $trawa)
$b.Save("$Podglady\podglad_slime_blisko.png"); $b.Dispose()
# 2) w kolorach i rozmiarach obecnych mobow, z postacia gracza dla skali
$s = New-Object 'System.Collections.Generic.List[Tri]'
[Slime]::Postac($s, (New-Object V3 9.2, 0, 0.6))
$s.AddRange([Slime]::Postaw(2.5, (New-Object V3 5.6, 0, -0.6), 0.15, (K 110 200 90)))
$s.AddRange([Slime]::Postaw(1.6, (New-Object V3 3, 0, -1.2), 0.1, (K 150 90 220)))
$s.AddRange([Slime]::Postaw(4, (New-Object V3 -0.6, 0, -0.4), 0, (K 230 160 60)))
$s.AddRange([Slime]::Postaw(8, (New-Object V3 -8, 0, 1.5), -0.25, (K 200 40 40)))
$b = [Slime]::Render($s, 1400, 620, (New-Object V3 0, 5.5, -19), (New-Object V3 0, 2, 0), 40, $trawa)
$b.Save("$Podglady\podglad_slime_kolory.png"); $b.Dispose()
