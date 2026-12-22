// Szkielety: niskopoligonowe bryly + jedna pikselowa tekstura na model (1 jednostka = 1 piksel tekstury).
// Uruchamia to generuj_szkielety.ps1. Przod modelu to -Z, gora +Y, prawa reka szkieleta +X.
// Kosci to polprzezroczysta nakladka na Part.Color (tak jak slime), zbroja, drewno i oczy sa nieprzezroczyste.
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging;
using System.Globalization; using System.IO; using System.Runtime.InteropServices; using System.Text; using System.Threading.Tasks;

public struct V3 { public double X,Y,Z; public V3(double x,double y,double z){X=x;Y=y;Z=z;}
  public static V3 operator+(V3 a,V3 b){return new V3(a.X+b.X,a.Y+b.Y,a.Z+b.Z);} public static V3 operator-(V3 a,V3 b){return new V3(a.X-b.X,a.Y-b.Y,a.Z-b.Z);}
  public static V3 operator*(V3 a,double s){return new V3(a.X*s,a.Y*s,a.Z*s);}
  public double Dot(V3 b){return X*b.X+Y*b.Y+Z*b.Z;} public V3 Cross(V3 b){return new V3(Y*b.Z-Z*b.Y,Z*b.X-X*b.Z,X*b.Y-Y*b.X);}
  public double Dl(){return Math.Sqrt(Dot(this));} public V3 Unit(){double l=Dl();return new V3(X/l,Y/l,Z/l);} }

public class Obszar { public int W,H,AX=-1,AY=-1; public bool Uzyty; }

// stos przekrojow: kazdy pierscien to { y, polowa szer. X, polowa gleb. Z, sciecie rogow, przesuniecie X, przesuniecie Z }
public class Bryla {
  public string Nazwa; public int Mat,N; public V3 O,X,Y,Z; public double[][] R; public double[,] V; public double[] MidU; public Obszar[] Bok; public Obszar Dol,Gora; public double Jasnosc;
  public Bryla(string n,int mat,V3 o,V3 x,V3 y,V3 z,double[][] r){
    Nazwa=n;Mat=mat;O=o;X=x;Y=y;Z=z;R=new double[r.Length][]; N=4;
    for(int i=0;i<r.Length;i++){ R[i]=new double[6]; Array.Copy(r[i],R[i],r[i].Length); if(R[i][3]>0) N=8; }
    V=new double[R.Length,N]; MidU=new double[N]; Bok=new Obszar[N];
    for(int k=0;k<N;k++){ double lo=1e9,hi=-1e9;
      for(int i=0;i<R.Length;i++){ double a=Rog(i,k).Dot(T(k)),b=Rog(i,k-1).Dot(T(k)); lo=Math.Min(lo,Math.Min(a,b)); hi=Math.Max(hi,Math.Max(a,b)); }
      for(int i=R.Length-2;i>=0;i--) V[i,k]=V[i+1,k]+Math.Sqrt(Math.Pow(Odl(i,k)-Odl(i+1,k),2)+Math.Pow(R[i+1][0]-R[i][0],2));
      MidU[k]=(lo+hi)/2; Bok[k]=new Obszar{W=Math.Max(1,(int)Math.Ceiling(hi-lo-0.02)),H=Math.Max(1,(int)Math.Ceiling(V[0,k]-0.02))}; }
    Dol=Dekiel(0); Gora=Dekiel(R.Length-1); }
  Obszar Dekiel(int i){ return new Obszar{W=Math.Max(1,(int)Math.Ceiling(2*R[i][1]-0.02)),H=Math.Max(1,(int)Math.Ceiling(2*R[i][2]-0.02))}; }
  public V3 Nk(int k){ double a=k*2*Math.PI/N; return new V3(Math.Sin(a),0,-Math.Cos(a)); }
  public V3 T(int k){ double a=k*2*Math.PI/N; return new V3(-Math.Cos(a),0,-Math.Sin(a)); } // w prawo, patrzac na sciane
  public double Odl(int r,int k){ return ((Rog(r,k)+Rog(r,k-1))*0.5).Dot(Nk(k)); }
  public V3 Rog(int r,int k){ var q=R[r]; double hx=q[1],hz=q[2],c=q[3],x,z; k=((k%N)+N)%N;
    if(N==4){ x=k<2?hx:-hx; z=(k==1||k==2)?hz:-hz; }
    else { x=(k==1||k==2)?hx:(k==0||k==3)?hx-c:(k==4||k==7)?-(hx-c):-hx; z=(k==3||k==4)?hz:(k==2||k==5)?hz-c:(k==1||k==6)?-(hz-c):-hz; }
    return new V3(x+q[4],q[0],z+q[5]); }
  public V3 S(V3 l){ return O+X*l.X+Y*l.Y+Z*l.Z; } public V3 Kier(V3 l){ return X*l.X+Y*l.Y+Z*l.Z; }
  public Obszar Sciana(int k){ return k==-1?Dol:k==-2?Gora:Bok[k]; }
}
public class Troj { public int Nr; public V3 A,B,C,N; public double[] UV=new double[6]; public Bryla Br; public int Sc; public Obszar Ob; public double Widac; }

public class Model {
  public string Nazwa,Plik; public List<Bryla> B=new List<Bryla>(); public List<Troj> T=new List<Troj>(); public int AW=64,AH=64; public Color[,] Tex; public Color Baza=Color.FromArgb(156,141,108); public int Ziarno; public int Wszystkich;
  public Dictionary<char,Color> Pal=new Dictionary<char,Color>();
  class Wz { public string N; public int Sc,X,Y; public string[] W; } List<Wz> wz=new List<Wz>();
  static double Rad(double s){return s*Math.PI/180;}
  // pochyl = w przod, obrot = w lewo (jego lewo), przechyl = czubek w strone -X
  public static V3[] Osie(double pochyl,double obrot,double przechyl){ double a=Rad(-pochyl),b=Rad(obrot),c=Rad(przechyl); var o=new V3[3]; V3[] e={new V3(1,0,0),new V3(0,1,0),new V3(0,0,1)};
    for(int i=0;i<3;i++){ V3 p=e[i]; p=new V3(p.X*Math.Cos(c)-p.Y*Math.Sin(c),p.X*Math.Sin(c)+p.Y*Math.Cos(c),p.Z); p=new V3(p.X,p.Y*Math.Cos(a)-p.Z*Math.Sin(a),p.Y*Math.Sin(a)+p.Z*Math.Cos(a)); p=new V3(p.X*Math.Cos(b)+p.Z*Math.Sin(b),p.Y,-p.X*Math.Sin(b)+p.Z*Math.Cos(b)); o[i]=p; } return o; }
  public Bryla Stos(string n,int mat,V3 o,V3[] os,params double[][] r){ var b=new Bryla(n,mat,o,os[0],os[1],os[2],r); B.Add(b); return b; }
  public Bryla Kosc(string n,int mat,V3 a,V3 b,double w0,double d0,double w1,double d1,V3 bok){ V3 y=(b-a).Unit(), x=(bok-y*bok.Dot(y)).Unit(); return Stos(n,mat,a,new[]{x,y,x.Cross(y)},new[]{0,w0/2,d0/2},new[]{(b-a).Dl(),w1/2,d1/2}); }
  public Bryla Kosc(string n,int mat,V3 a,V3 b,double w0,double d0,double w1,double d1){ return Kosc(n,mat,a,b,w0,d0,w1,d1,new V3(1,0,0)); }
  public void Wzor(string n,int sc,int x,int y,params string[] w){ wz.Add(new Wz{N=n,Sc=sc,X=x,Y=y,W=w}); }

  public void Pusto(string n){ foreach(var b in B) if(b.Nazwa==n) foreach(int sc in new[]{-1,-2}){ var o=b.Sciana(sc); var w=new string[Math.Max(0,o.H-2)]; for(int j=0;j<w.Length;j++) w[j]=new string('D',Math.Max(0,o.W-2)); Wzor(n,sc,1,1,w); } } // zebro to obrecz: wierzch i spod ciemne w srodku
  // dlon z trzema szponami: od nadgarstka do konca srodroecza, potem ostrza w kierunku k rozchylone na boki
  public void Szpony(string n,V3 a,V3 b,V3 k,double dl){ V3 y=(b-a).Unit(),x=(new V3(1,0,0)-y*y.X).Unit(); Kosc(n,0,a,b,1.6,1.3,2.8,1.1); for(int i=-1;i<=1;i++){ V3 p=b-y*0.4+x*(i*0.95); Kosc(n+"Szpon"+i,0,p,p+(k+x*(i*0.32)).Unit()*(i==0?dl*1.12:dl),1.0,1.0,0,0); } }

  // ---------------------------------------------------------------- siatka
  int nr; void Dodaj(Bryla b,int sc,V3 p,V3 q,V3 r,double[] a,double[] c,double[] d){ nr++; V3 A=b.S(p),Bb=b.S(q),C=b.S(r); V3 n=(Bb-A).Cross(C-A); if(n.Dl()<1e-6) return;
    T.Add(new Troj{Nr=nr,A=A,B=Bb,C=C,N=n.Unit(),Br=b,Sc=sc,Ob=b.Sciana(sc),UV=new[]{a[0],a[1],c[0],c[1],d[0],d[1]}}); }
  double[] UB(Bryla b,int k,int r,V3 p){ return new[]{p.Dot(b.T(k))-b.MidU[k]+b.Bok[k].W/2.0,b.V[r,k]}; }
  double[] UD(Bryla b,int r,V3 p){ var o=r==0?b.Dol:b.Gora; return new[]{p.X-b.R[r][4]+o.W/2.0,p.Z-b.R[r][5]+o.H/2.0}; }
  public void Buduj(){
    foreach(var b in B){ int m=b.R.Length-1; nr=0;
      for(int k=0;k<b.N;k++) for(int r=0;r<m;r++){ V3 lb=b.Rog(r,k),rb=b.Rog(r,k-1),lt=b.Rog(r+1,k),rt=b.Rog(r+1,k-1);
        Dodaj(b,k,lb,rb,rt,UB(b,k,r,lb),UB(b,k,r,rb),UB(b,k,r+1,rt)); Dodaj(b,k,lb,rt,lt,UB(b,k,r,lb),UB(b,k,r+1,rt),UB(b,k,r+1,lt)); }
      for(int k=1;k<b.N-1;k++){ V3 a=b.Rog(m,0),c=b.Rog(m,k),d=b.Rog(m,k+1); Dodaj(b,-2,a,d,c,UD(b,m,a),UD(b,m,d),UD(b,m,c));
        a=b.Rog(0,0);c=b.Rog(0,k);d=b.Rog(0,k+1); Dodaj(b,-1,a,c,d,UD(b,0,a),UD(b,0,c),UD(b,0,d)); } }
    Wszystkich=T.Count; Ukryte(); Ulozenie(); Maluj();
    foreach(var t in T) for(int i=0;i<3;i++){ t.UV[i*2]=(t.UV[i*2]+t.Ob.AX)/AW; t.UV[i*2+1]=(t.UV[i*2+1]+t.Ob.AY)/AH; } }

  // promien: odleglosc do najblizszego trojkata (albo podlogi), -1 = nic
  static double Traf(List<Troj> l,V3 o,V3 d,double max){ double best=max; bool tr=false;
    for(int i=0;i<l.Count;i++){ var t=l[i]; V3 e1=t.B-t.A,e2=t.C-t.A,p=d.Cross(e2); double det=e1.Dot(p); if(det>-1e-9&&det<1e-9) continue; double inv=1/det; V3 s=o-t.A; double u=s.Dot(p)*inv; if(u<-1e-6||u>1+1e-6) continue;
      V3 q=s.Cross(e1); double v=d.Dot(q)*inv; if(v<-1e-6||u+v>1+1e-6) continue; double w=e2.Dot(q)*inv; if(w>1e-4&&w<best){best=w;tr=true;} }
    return tr?best:-1; }
  static V3[] Kula(int n){ var o=new V3[n]; for(int i=0;i<n;i++){ double y=1-2*(i+0.5)/n,r=Math.Sqrt(1-y*y),f=i*2.39996323; o[i]=new V3(r*Math.Cos(f),y,r*Math.Sin(f)); } return o; }
  void Ukryte(){ var kier=Kula(220); var l=T; // trojkaty, ktorych znikad nie widac (wnetrza stawow, podeszwy), wypadaja
    Parallel.For(0,l.Count,i=>{ var t=l[i]; int ile=0,ok=0;
      for(int a=0;a<5;a++)for(int b=0;b<5-a;b++){ double u=(a+0.33)/5,v=(b+0.33)/5; V3 p=t.A+(t.B-t.A)*u+(t.C-t.A)*v+t.N*0.03; ile++;
        foreach(var d in kier){ if(d.Dot(t.N)<0.08) continue; if(d.Y<0&&p.Y<-d.Y*22) continue; if(Traf(l,p,d,1e6)<0){ ok++; break; } } }
      t.Widac=(double)ok/ile; });
    T=l.FindAll(t=>t.Widac>0); }

  // ---------------------------------------------------------------- atlas
  void Ulozenie(){ var o=new List<Obszar>(); foreach(var t in T) if(!t.Ob.Uzyty){ t.Ob.Uzyty=true; o.Add(t.Ob); }
    o.Sort((a,b)=>a.H!=b.H?b.H-a.H:b.W-a.W); var z=new bool[AW,AH];
    foreach(var r in o){ bool ok=false; for(int y=0;y+r.H<=AH&&!ok;y++)for(int x=0;x+r.W<=AW&&!ok;x++){ bool w=true; for(int j=0;j<=r.H&&w;j++)for(int i=0;i<=r.W&&w;i++) if(x+i<AW&&y+j<AH&&z[x+i,y+j]) w=false;
          if(w){ ok=true; r.AX=x;r.AY=y; for(int j=0;j<=r.H;j++)for(int i=0;i<=r.W;i++) if(x+i<AW&&y+j<AH) z[x+i,y+j]=true; } }
      if(!ok) throw new Exception(Nazwa+": za maly atlas, brak miejsca na "+r.W+"x"+r.H); } }

  // ---------------------------------------------------------------- tekstura
  static double Los(int x,int y,int z,int s){ unchecked{ uint h=(uint)(x*374761393+y*668265263+z*1274126177+s*974634777); h=(h^(h>>13))*1274126177; h^=h>>16; h*=2246822519; h^=h>>13; return (h&0xFFFFFF)/16777215.0; } }
  static double G(double t){ return t*t*(3-2*t); }
  static double Szum(V3 p,double f,int s){ double x=p.X*f+50,y=p.Y*f+50,z=p.Z*f+50; int a=(int)x,b=(int)y,c=(int)z; double u=G(x-a),w=G(y-b),q=G(z-c),o=0;
    for(int i=0;i<2;i++)for(int j=0;j<2;j++)for(int k=0;k<2;k++) o+=Los(a+i,b+j,c+k,s)*(i==0?1-u:u)*(j==0?1-w:w)*(k==0?1-q:q); return o; }
  static Color H(string s){ return ColorTranslator.FromHtml(s); }
  static readonly Color[] KOSC={ Color.FromArgb(196,50,36,38),Color.FromArgb(146,52,38,40),Color.FromArgb(94,54,40,42),Color.FromArgb(46,56,42,44),Color.FromArgb(0,56,42,44),Color.FromArgb(66,255,250,226),Color.FromArgb(132,255,250,226) };
  static readonly Color[] ZELAZO={ H("#1C1F24"),H("#2A2F35"),H("#3A4147"),H("#4B5359"),H("#5E676B"),H("#737C7D"),H("#8B9391") };
  static readonly Color[] RDZA={ H("#271814"),H("#392118"),H("#4B2B1D"),H("#5E3722"),H("#6F4429"),H("#7F5232"),H("#8E623D") };
  static readonly Color[] DREWNO={ H("#231610"),H("#321F15"),H("#422A1B"),H("#533521"),H("#644329"),H("#745131"),H("#84603B") };
  static readonly Color[] SZMATA={ H("#200F12"),H("#2F1518"),H("#401D1F"),H("#522423"),H("#632D2A"),H("#723833"),H("#80453B") };
  static readonly Color[] SKORA={ H("#1F1512"),H("#2E1F19"),H("#402B21"),H("#52382A"),H("#644634"),H("#75543F"),H("#86634B") };
  Color Kolor(int mat,V3 p,V3 n,double ao,double dod){ int z=Ziarno;
    double s=0.52*Szum(p,0.21,3+z)+0.33*Szum(p,0.47,7+z)+0.15*Szum(p,1.7,9+z); double L=0.70+(s-0.5)*1.35+n.Y*0.07-ao*0.85+dod;
    int i=Math.Max(0,Math.Min(6,(int)Math.Floor(L*7)));
    if(mat==1) return (Szum(p,0.33,21+z)*0.7+Szum(p,0.9,23+z)*0.3)>0.60?RDZA[i]:ZELAZO[i];
    if(mat==2) return DREWNO[i]; if(mat==3) return SZMATA[i]; if(mat==4) return SKORA[i]; return KOSC[i]; }
  void Maluj(){ Tex=new Color[AW,AH]; var ust=new bool[AW,AH]; var kier=Kula(160); var zrob=new HashSet<Obszar>(); var prace=new List<Troj>(); foreach(var t in T) if(zrob.Add(t.Ob)) prace.Add(t); var siatka=T;
    foreach(var t0 in prace){ var t=t0; var b=t.Br; int k=t.Sc; var ob=t.Ob;
      Parallel.For(0,ob.H,j=>{ for(int i=0;i<ob.W;i++){ V3 l,n; 
        if(k>=0){ double u=i+0.5-ob.W/2.0+b.MidU[k],w=j+0.5; int r=b.R.Length-2; while(r>0&&w>b.V[r,k]) r--; double q=(w-b.V[r+1,k])/(b.V[r,k]-b.V[r+1,k]); q=Math.Max(0.02,Math.Min(0.98,q));
          double lo=b.Rog(r+1,k).Dot(b.T(k))*(1-q)+b.Rog(r,k).Dot(b.T(k))*q, hi=b.Rog(r+1,k-1).Dot(b.T(k))*(1-q)+b.Rog(r,k-1).Dot(b.T(k))*q; u=Math.Max(lo+0.05,Math.Min(hi-0.05,u));
          l=b.Nk(k)*(b.Odl(r+1,k)*(1-q)+b.Odl(r,k)*q)+b.T(k)*u+new V3(0,b.R[r+1][0]*(1-q)+b.R[r][0]*q,0);
          double dy=b.R[r+1][0]-b.R[r][0], dn=b.Odl(r+1,k)-b.Odl(r,k); n=(b.Nk(k)*dy-new V3(0,1,0)*dn).Unit(); }
        else { var q=b.R[k==-1?0:b.R.Length-1]; double x=i+0.5-ob.W/2.0,z=j+0.5-ob.H/2.0; x=Math.Max(-q[1]+0.05,Math.Min(q[1]-0.05,x)); z=Math.Max(-q[2]+0.05,Math.Min(q[2]-0.05,z)); l=new V3(x+q[4],q[0],z+q[5]); n=new V3(0,k==-1?-1:1,0); }
        V3 P=b.S(l),Nn=b.Kier(n); double ao=0,waga=0; V3 st=P+Nn*0.06;
        foreach(var d in kier){ double c=d.Dot(Nn); if(c<=0.05) continue; waga+=c; double h=Traf(siatka,st,d,8); if(d.Y<0&&st.Y/-d.Y<8){ double g=st.Y/-d.Y; h=h<0?g:Math.Min(h,g); } if(h>=0) ao+=c*(1-h/8)*(h<8?1:0); }
        ao/=waga; double dod=b.Jasnosc; if(k>=0&&ob.H>2){ if(j==0) dod+=0.05; if(j==ob.H-1) dod-=0.07; }
        Tex[ob.AX+i,ob.AY+j]=Kolor(b.Mat,P,Nn,ao,dod); } });
      for(int j=0;j<ob.H;j++)for(int i=0;i<ob.W;i++) ust[ob.AX+i,ob.AY+j]=true; }
    foreach(var w in wz) foreach(var b in B) if(b.Nazwa==w.N){ var o=b.Sciana(w.Sc); if(!o.Uzyty) continue; for(int j=0;j<w.W.Length;j++)for(int i=0;i<w.W[j].Length;i++){ char c=w.W[j][i]; if(c=='.'||w.X+i<0||w.X+i>=o.W||w.Y+j<0||w.Y+j>=o.H) continue;
        if(!Pal.ContainsKey(c)) throw new Exception("brak koloru "+c); Tex[o.AX+w.X+i,o.AY+w.Y+j]=Pal[c]; } }
    for(int p=0;p<3;p++){ var kop=(bool[,])ust.Clone(); for(int x=0;x<AW;x++)for(int y=0;y<AH;y++) if(!kop[x,y]) for(int s=0;s<4;s++){ int a=x+(s==0?-1:s==1?1:0),c=y+(s==2?-1:s==3?1:0); if(a>=0&&c>=0&&a<AW&&c<AH&&kop[a,c]){ Tex[x,y]=Tex[a,c]; ust[x,y]=true; break; } } }
    for(int x=0;x<AW;x++)for(int y=0;y<AH;y++) if(!ust[x,y]) Tex[x,y]=KOSC[3]; }

  // ---------------------------------------------------------------- pliki
  public string Info(){ V3 lo,hi; Granice(out lo,out hi); int z=0; var u=new HashSet<Obszar>(); foreach(var t in T) if(u.Add(t.Ob)) z+=t.Ob.W*t.Ob.H; return string.Format(CultureInfo.InvariantCulture,"{0}: {1} trojkatow (przed usunieciem ukrytych {2}), bryl {3}, wymiar {4:0.0} x {5:0.0} x {6:0.0} px, tekstura {7} px z {8}",Nazwa,T.Count,Wszystkich,B.Count,hi.X-lo.X,hi.Y-lo.Y,hi.Z-lo.Z,z,AW*AH); }
  public void Granice(out V3 lo,out V3 hi){ lo=new V3(1e9,1e9,1e9);hi=new V3(-1e9,-1e9,-1e9); foreach(var t in T) foreach(var p in new[]{t.A,t.B,t.C}){ lo=new V3(Math.Min(lo.X,p.X),Math.Min(lo.Y,p.Y),Math.Min(lo.Z,p.Z)); hi=new V3(Math.Max(hi.X,p.X),Math.Max(hi.Y,p.Y),Math.Max(hi.Z,p.Z)); } }
  public void ZapiszPng(string plik,int sk,bool naKosci){ using(var b=new Bitmap(AW*sk,AH*sk,PixelFormat.Format32bppArgb)){ var bd=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.WriteOnly,b.PixelFormat); var buf=new int[b.Width*b.Height];
      for(int y=0;y<b.Height;y++)for(int x=0;x<b.Width;x++){ var c=Tex[x/sk,y/sk]; if(naKosci) c=Zloz(c,Baza); buf[y*b.Width+x]=c.ToArgb(); } Marshal.Copy(buf,0,bd.Scan0,buf.Length); b.UnlockBits(bd); b.Save(plik,ImageFormat.Png);} }
  // opis modelu do wklejenia w Studio (Szkielety.build.luau buduje z niego te sama bryle bez wgrywania): osie, pierscienie, miejsca w atlasie,
  // numery usunietych trojkatow, suma kontrolna; tekstura jako znaki palety, wiersz po wierszu
  public string Luau(){ var c=CultureInfo.InvariantCulture; var s=new StringBuilder(); var jest=new HashSet<string>(); foreach(var t in T) jest.Add(B.IndexOf(t.Br)+":"+t.Nr);
    s.Append("return { nazwa = \""+Nazwa+"\", W = "+AW+", H = "+AH+", baza = { "+Baza.R+", "+Baza.G+", "+Baza.B+" }, bryly = {\n"); double suma;
    for(int n=0;n<B.Count;n++){ var b=B[n]; suma=0; var l=new List<string>(); Action<double> d=q=>{ q=Math.Round(q,3); suma+=Math.Round(q*1000); l.Add(q.ToString("0.###",c)); };
      foreach(var q in new[]{b.O,b.X,b.Y}){ d(q.X);d(q.Y);d(q.Z); } s.Append("{{"+string.Join(",",l)+"},{"); l.Clear();
      for(int i=0;i<b.R.Length;i++){ l.Clear(); int ile=b.R[i][5]!=0?6:b.R[i][4]!=0?5:b.N==8?4:3; for(int j=0;j<ile;j++) d(b.R[i][j]); s.Append((i>0?",":"")+"{"+string.Join(",",l)+"}"); } l.Clear();
      foreach(var o in b.Bok){ d(o.AX);d(o.AY); } d(b.Dol.AX);d(b.Dol.AY);d(b.Gora.AX);d(b.Gora.AY); s.Append("},{"+string.Join(",",l)+"},{"); l.Clear();
      int razem=b.N*(b.R.Length-1)*2+(b.N-2)*2; for(int i=1;i<=razem;i++) if(!jest.Contains(n+":"+i)) d(i); s.Append(string.Join(",",l)+"},"+suma.ToString("0",c)+"},\n"); }
    var pal=new Dictionary<int,char>(); const string zn="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"; int my=0; foreach(var t in T) my=Math.Max(my,t.Ob.AY+t.Ob.H); var w=new StringBuilder(); var sum=new List<string>();
    for(int y=0;y<my;y++){ int mx=0; foreach(var t in T) if(y>=t.Ob.AY&&y<t.Ob.AY+t.Ob.H) mx=Math.Max(mx,t.Ob.AX+t.Ob.W); var wi=new StringBuilder(); int su=0; for(int x=0;x<mx;x++){ int k=Tex[x,y].ToArgb(); if(!pal.ContainsKey(k)) pal[k]=zn[pal.Count]; wi.Append(pal[k]); su=(su+(x+1)*(int)pal[k])%99991; } w.Append("\""+wi+"\",\n"); sum.Add(su.ToString()); }
    s.Append("}, paleta = {"); foreach(var p in pal){ var k=Color.FromArgb(p.Key); s.Append(" [\""+p.Value+"\"] = 0x"+k.R.ToString("X2")+k.G.ToString("X2")+k.B.ToString("X2")+k.A.ToString("X2")+","); }
    s.Append(" }, sumy = {"+string.Join(",",sum)+"}, wiersze = {\n"+w+"} }\n"); return s.ToString(); }
  public static Color Zloz(Color c,Color b){ double a=c.A/255.0; return Color.FromArgb((int)Math.Round(b.R*(1-a)+c.R*a),(int)Math.Round(b.G*(1-a)+c.G*a),(int)Math.Round(b.B*(1-a)+c.B*a)); }
}

// ================================================================== trzy propozycje
public static class Szkielety {
  const int K=0,ZE=1,DR=2,SZ=3,SK=4; static V3 v(double x,double y,double z){return new V3(x,y,z);} static double[] r(params double[] a){return a;}
  static Color H(string s){ return ColorTranslator.FromHtml(s); }
  static void Kolory(Model m,string oko,string blask){ m.Pal['D']=H("#1D1719"); m.Pal['d']=H("#3B2F2E"); m.Pal['G']=H(oko); m.Pal['g']=H(blask); m.Pal['T']=Color.FromArgb(150,255,250,230); m.Pal['t']=H("#2A2122"); m.Pal['k']=H("#5A4C45"); }

  // 1. chudy, wysoki, jedna reka uniesiona do ciosu, druga siega po gracza; miedzy zebrami jest pusto
  public static Model Klasyczny(){ var m=new Model{Nazwa="Klasyczny",Plik="szkielet1",Ziarno=0}; Kolory(m,"#E0603A","#F6B25A");
    V3 t0=v(0,13.2,0.9); var tors=Model.Osie(12,0,0); Func<double,double,double,V3> P=(s,f,x)=>t0+tors[1]*s-tors[2]*f+tors[0]*x;
    m.Stos("miednica",K,v(0,11.1,0.6),Model.Osie(4,0,0),r(0,1.9,1.3),r(2.6,3.4,1.8));
    m.Kosc("kregoslup",K,v(0,13,0.9),P(10.6,0.2,0),1.7,1.7,1.5,1.5);
    m.Stos("zebro1",K,P(1.6,1.1,0),tors,r(0,2.5,1.9),r(1.1,2.9,2.0));
    m.Stos("zebro2",K,P(3.7,1.4,0),tors,r(0,3.4,2.3),r(1.1,3.7,2.4));
    m.Stos("zebro3",K,P(5.8,1.5,0),tors,r(0,3.9,2.5),r(1.1,4.0,2.5));
    m.Stos("obojczyk",K,P(7.9,1.0,0),tors,r(0,4.6,2.1),r(1.3,4.6,1.7)); foreach(var z in new[]{"zebro1","zebro2","zebro3","obojczyk"}) m.Pusto(z);
    m.Kosc("mostek",K,P(2.4,3.6,0),P(8.8,2.9,0),1.1,0.7,1.5,0.7);
    var g=Model.Osie(-3,-8,5); V3 c0=P(10.7,1.7,0); Func<double,double,double,V3> C=(x,y,z)=>c0+g[0]*x+g[1]*y+g[2]*z;
    m.Stos("czaszka",K,c0,g,r(0,3.1,3.4,.7,0,-.5),r(2.6,4.7,4.5,1.2),r(6.6,4.9,4.8,1.4),r(9,3.2,3.1,1,0,.2));
    m.Stos("zuchwa",K,C(0,-2.5,-0.9),Model.Osie(9,-8,5),r(0,2.1,2.1),r(1.9,2.5,2.5));
    m.Wzor("czaszka",0,0,4,".DD.DD.",".Dg.gD.",".DG.GD.","...D...",".......",".tTtTt.");
    m.Wzor("zuchwa",0,0,0,"TtTtT"); m.Wzor("czaszka",0,4,0,"..","k.","kk");
    V3 bp=P(8.4,0.9,5.0),bl=P(8.4,0.9,-5.0);
    m.Kosc("ramieP",K,bp,v(8.9,18.8,-2.6),2.0,2.0,1.5,1.5); m.Kosc("przedramieP",K,v(8.9,18.2,-2.4),v(9.6,23.0,-5.4),2.1,2.1,1.4,1.4); m.Szpony("dlonP",v(9.6,22.7,-5.2),v(9.7,24.8,-6.6),v(0.05,0.55,-0.85),3.6);
    m.Kosc("ramieL",K,bl,v(-8.0,17.2,-2.8),2.0,2.0,1.5,1.5); m.Kosc("przedramieL",K,v(-8.1,16.9,-2.4),v(-7.6,18.6,-7.8),2.1,2.1,1.4,1.4); m.Szpony("dlonL",v(-7.6,18.5,-7.5),v(-7.4,19.8,-9.7),v(0.05,0.30,-0.95),3.6);
    m.Kosc("udoP",K,v(2.1,12.2,0.7),v(2.4,6.8,-2.4),2.1,2.1,1.6,1.6); m.Kosc("goleP",K,v(2.4,7.5,-2.5),v(2.4,1.0,-1.7),2.3,2.3,1.5,1.5); m.Stos("stopaP",K,v(2.4,0,-2.9),Model.Osie(0,-6,0),r(0,1.4,2.4),r(1.4,1.1,1.8,0,0,.5));
    m.Kosc("udoL",K,v(-2.1,12.2,0.7),v(-2.5,6.8,0.6),2.1,2.1,1.6,1.6); m.Kosc("goleL",K,v(-2.5,7.5,0.2),v(-2.5,2.4,4.6),2.3,2.3,1.5,1.5); m.Stos("stopaL",K,v(-2.5,0.9,3.6),Model.Osie(28,6,0),r(0,1.4,2.4),r(1.4,1.1,1.8,0,0,.5));
    m.Buduj(); return m; }

  // 2. maly, z wielka glowa i duzymi oczami jak slime
  public static Model Glowka(){ var m=new Model{Nazwa="Glowka",Plik="szkielet2",Ziarno=40}; Kolory(m,"#F4F6E8","#F4F6E8");
    m.Stos("miednica",K,v(0,3.6,0.3),Model.Osie(0,0,0),r(0,1.5,1.2),r(1.6,2.4,1.7));
    m.Stos("zebra",K,v(0,5.0,0.4),Model.Osie(5,0,0),r(0,1.9,1.5),r(2.4,2.9,2.1),r(5.2,2.5,1.8));
    var g=Model.Osie(0,0,-4); V3 c0=v(0,9.7,-0.5);
    m.Stos("czaszka",K,c0,g,r(0,4.4,4.2,1.2,0,-.3),r(3,6.6,6,2.1),r(8,6.9,6.3,2.4),r(11.2,5.3,4.9,2),r(12.6,2.8,2.6,1.1));
    m.Wzor("czaszka",0,0,6,".gDD.gDD.",".DDD.DDD.",".DDD.DDD.",".DDD.DDD.","....d....",".........","..tTtTt..");
    m.Wzor("czaszka",0,5,1,".k","k.",".k",".k");
    m.Wzor("zebra",0,0,1,"DD..DD","......","DD..DD"); m.Wzor("zebra",1,0,1,"DDDDD",".....","DDDDD"); m.Wzor("zebra",3,0,1,"DDDDD",".....","DDDDD"); m.Wzor("zebra",2,0,1,"DD..DD","......","DD..DD");
    m.Kosc("ramieP",K,v(2.7,9.0,-0.2),v(5.8,7.2,-1.8),1.7,1.7,1.7,1.7); m.Kosc("dlonP",K,v(5.6,7.0,-1.5),v(7.0,9.2,-5.4),1.9,1.9,2.4,1.5);
    m.Kosc("ramieL",K,v(-2.7,9.0,-0.2),v(-6.4,7.6,-1.4),1.7,1.7,1.7,1.7); m.Kosc("dlonL",K,v(-6.2,7.2,-1.3),v(-8.8,11.0,-3.2),1.9,1.9,2.4,1.5);
    m.Kosc("nogaP",K,v(1.5,4.6,0.2),v(1.9,0.8,-1.5),1.7,1.7,1.9,1.9); m.Stos("stopaP",K,v(1.9,0,-2.2),Model.Osie(0,-8,0),r(0,1.5,2.1),r(1.4,1.2,1.6,0,0,.3));
    m.Kosc("nogaL",K,v(-1.5,4.6,0.4),v(-1.9,1.9,2.6),1.7,1.7,1.9,1.9); m.Stos("stopaL",K,v(-1.9,0.8,2.2),Model.Osie(26,8,0),r(0,1.5,2.1),r(1.4,1.2,1.6,0,0,.3));
    m.Buduj(); return m; }

  // 3. przygarbiony wojownik: zardzewialy helm, naramienniki, miecz i drewniana tarcza
  public static Model Wojownik(){ var m=new Model{Nazwa="Wojownik",Plik="szkielet3",Ziarno=80,AW=128}; Kolory(m,"#58C8D8","#B6F2EE"); m.Pal['R']=H("#5E676B"); m.Pal['r']=H("#3A4147"); m.Pal['N']=H("#9AA29F"); m.Pal['l']=H("#372216"); m.Pal['s']=H("#332219"); m.Pal['z']=H("#86692F");
    V3 t0=v(0,13.4,1.2); var tors=Model.Osie(16,0,0); Func<double,double,double,V3> P=(s,f,x)=>t0+tors[1]*s-tors[2]*f+tors[0]*x;
    m.Stos("miednica",K,v(0,11.3,0.8),Model.Osie(5,0,0),r(0,2.3,1.6),r(2.7,3.8,2.2)); m.Wzor("miednica",0,0,0,"ssszzsss"); m.Wzor("miednica",1,0,0,"sssss"); m.Wzor("miednica",2,0,0,"ssssssss"); m.Wzor("miednica",3,0,0,"sssss");
    m.Kosc("szmataP",SZ,v(0,13.2,-1.8),v(0.3,5.6,-2.7),4.6,0.6,3.4,0.4); m.Kosc("szmataT",SZ,v(0,13.0,2.9),v(-0.3,5.2,4.2),4.8,0.6,3.8,0.4);
    m.Kosc("kregoslup",K,v(0,13.2,1.2),P(10.4,0.4,0),2.0,2.0,1.8,1.8);
    m.Stos("zebro1",K,P(1.6,1.2,0),tors,r(0,2.9,2.1),r(1.7,3.3,2.3)); m.Stos("zebro2",K,P(4.1,1.5,0),tors,r(0,4.0,2.6),r(1.8,4.3,2.7)); m.Stos("zebro3",K,P(6.7,1.4,0),tors,r(0,4.9,2.7),r(2.0,5.2,2.1)); foreach(var z in new[]{"zebro1","zebro2","zebro3"}) m.Pusto(z);
    var g=Model.Osie(2,0,0); V3 c0=P(9.7,2.3,0); Func<double,double,double,V3> C=(x,y,z)=>c0+g[0]*x+g[1]*y+g[2]*z;
    m.Stos("czaszka",K,c0,g,r(0,3.3,3.6,.8,0,-.4),r(2.7,4.8,4.6,1.3),r(6,4.9,4.8,1.4));
    m.Stos("zuchwa",K,C(0,-2.6,-1.0),Model.Osie(10,0,0),r(0,2.1,2.2),r(2,2.5,2.6));
    m.Stos("helm",ZE,c0,g,r(5.3,5.6,5.5,1.8),r(7.2,5.7,5.6,1.8),r(10.2,4.3,4.2,1.4),r(12,1.5,1.5,.5)); m.Kosc("nosal",ZE,C(0,6.6,-5.4),C(0,2.3,-5.1),1.3,0.9,1.0,0.7);
    m.Wzor("czaszka",0,0,1,".DD.DD.",".Dg.gD.","...D...",".......",".tTtTt."); m.Wzor("zuchwa",0,0,0,"TtTtT");
    V3 bp=P(8.0,1.0,6.2),bl=P(8.0,1.0,-6.2);
    m.Stos("naramiennikP",ZE,bp+v(0.4,-1.0,0),Model.Osie(6,0,-20),r(0,2.7,2.8),r(1.8,2.4,2.5),r(3.1,1.2,1.4)); m.Stos("naramiennikL",ZE,bl+v(-0.4,-1.0,0),Model.Osie(6,0,20),r(0,2.7,2.8),r(1.8,2.4,2.5),r(3.1,1.2,1.4));
    m.Kosc("ramieP",K,bp,v(9.2,16.6,-0.8),2.3,2.3,1.9,1.9); m.Kosc("przedramieP",K,v(9.2,16.8,-0.2),v(9.8,15.7,-5.6),2.5,2.5,1.8,1.8); m.Kosc("dlonP",K,v(9.8,15.8,-5.2),v(9.9,15.4,-7.6),2.2,2.4,2.4,2.4);
    V3 h=v(9.9,15.5,-6.5),d=v(0.12,0.93,-0.30).Unit(),bk=v(0.85,0,0.55); m.Kosc("rekojesc",SK,h-d*2.8,h+d*1.6,1.1,1.1,1.1,1.1,bk); m.Kosc("jelec",ZE,h+d*1.5,h+d*2.6,5.0,1.4,5.0,1.4,bk); for(int i=-2;i<4;i++) m.Wzor("jelec",i,0,0,"zzzzz","zzzzz");
    V3 mx=(bk-d*bk.Dot(d)).Unit(); m.Stos("ostrze",ZE,h+d*2.5,new[]{mx,d,mx.Cross(d)},r(0,1.25,.45),r(10.6,1.15,.4),r(13.4,.1,.1));
    m.Kosc("ramieL",K,bl,v(-8.8,16.4,-2.0),2.3,2.3,1.9,1.9); m.Kosc("przedramieL",K,v(-8.8,16.6,-1.6),v(-7.0,15.6,-6.6),2.5,2.5,1.8,1.8);
    V3 tn=v(-0.35,0.10,-0.93).Unit(), tx=v(1,0,0); tx=(tx-tn*tx.Dot(tn)).Unit(); m.Stos("tarcza",DR,v(-7.3,15.2,-6.8),new[]{tx,tn,tx.Cross(tn)},r(0,5.4,5.4,1.8),r(1.2,5.0,5.0,1.6));
    m.Wzor("tarcza",-2,0,0,"RRRRRRRRRR","R..l..l..R","R..l..l..R","R..lRRl..R","R..RNNR..R","R..RRRR..R","R..lrrl..R","R..l..l..R","R..l..l..R","RRRRRRRRRR"); for(int i=0;i<8;i++) m.Wzor("tarcza",i,0,0,"RRRRRRRRRRRR","rrrrrrrrrrrr");
    m.Kosc("udoL",K,v(-2.5,12.0,0.8),v(-3.6,6.8,-2.6),2.6,2.6,2.0,2.0); m.Kosc("goleL",K,v(-3.6,7.6,-2.7),v(-3.6,1.2,-1.9),2.9,2.9,1.9,1.9); m.Stos("stopaL",K,v(-3.6,0,-3.1),Model.Osie(0,10,0),r(0,1.7,2.8),r(1.6,1.3,2.0,0,0,.6));
    m.Kosc("udoP",K,v(2.5,12.0,0.8),v(3.7,6.6,-0.4),2.6,2.6,2.0,2.0); m.Kosc("goleP",K,v(3.7,7.4,-0.8),v(4.0,1.4,3.4),2.9,2.9,1.9,1.9); m.Stos("stopaP",K,v(4.1,0,2.3),Model.Osie(0,-16,0),r(0,1.7,2.8),r(1.6,1.3,2.0,0,0,.6));
    m.Buduj(); return m; }
}
