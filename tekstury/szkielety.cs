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
  public string Nazwa; public int Mat,N; public V3 O,X,Y,Z; public double[][] R; public double[,] V; public double[] MidU; public Obszar[] Bok; public Obszar Dol,Gora; public double Jasnosc; public int Cz;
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

// przeksztalcenie sztywne; katy w stopniach w tej samej kolejnosci co CFrame.fromOrientation (najpierw Z, potem X, na koncu Y)
public struct Ram { public V3 X,Y,Z,O; public static Ram Jeden(){ return new Ram{X=new V3(1,0,0),Y=new V3(0,1,0),Z=new V3(0,0,1)}; }
  public V3 Kier(V3 p){ return X*p.X+Y*p.Y+Z*p.Z; } public V3 P(V3 p){ return O+Kier(p); } public V3 Odwr(V3 p){ V3 d=p-O; return new V3(d.Dot(X),d.Dot(Y),d.Dot(Z)); }
  public static Ram operator*(Ram a,Ram b){ return new Ram{X=a.Kier(b.X),Y=a.Kier(b.Y),Z=a.Kier(b.Z),O=a.P(b.O)}; } public static Ram Przes(V3 o){ var r=Jeden(); r.O=o; return r; }
  public static Ram Kat(double x,double y,double z){ double a=x*Math.PI/180,b=y*Math.PI/180,c=z*Math.PI/180; var rz=new Ram{X=new V3(Math.Cos(c),Math.Sin(c),0),Y=new V3(-Math.Sin(c),Math.Cos(c),0),Z=new V3(0,0,1)};
    var rx=new Ram{X=new V3(1,0,0),Y=new V3(0,Math.Cos(a),Math.Sin(a)),Z=new V3(0,-Math.Sin(a),Math.Cos(a))}; var ry=new Ram{X=new V3(Math.Cos(b),0,-Math.Sin(b)),Y=new V3(0,1,0),Z=new V3(Math.Sin(b),0,Math.Cos(b))}; return ry*rx*rz; } }
// zapisany tor jednego czlonu wzgledem jego stawu: przesuniecie i obrot klatka po klatce (np. wyrwane zebro, ktore leci samo). Skok ponad 15 px to przeniesienie, bez posrednich polozen
public class TorCzlonu { public Ram[] K; public const double SKOK=15;
  public Ram W(double t){ int n=K.Length-1; double x=Math.Max(0,Math.Min(1,t))*n; int i=Math.Min(n-1,(int)x); return Mieszaj(K[i],K[i+1],x-i); }
  public static Ram Odw(Ram a){ var r=new Ram{X=new V3(a.X.X,a.Y.X,a.Z.X),Y=new V3(a.X.Y,a.Y.Y,a.Z.Y),Z=new V3(a.X.Z,a.Y.Z,a.Z.Z)}; r.O=r.Kier(a.O)*-1; return r; }
  public static Ram Os(V3 k,double a){ double c=Math.Cos(a),s=Math.Sin(a); Func<V3,V3> f=p=>p*c+k.Cross(p)*s+k*(k.Dot(p)*(1-c)); return new Ram{X=f(new V3(1,0,0)),Y=f(new V3(0,1,0)),Z=f(new V3(0,0,1))}; }
  public static Ram Mieszaj(Ram a,Ram b,double u){ if((b.O-a.O).Dl()>SKOK) return a; var d=Odw(a)*b; double c=Math.Max(-1,Math.Min(1,(d.X.X+d.Y.Y+d.Z.Z-1)/2)),kat=Math.Acos(c); V3 o=new V3(d.Y.Z-d.Z.Y,d.Z.X-d.X.Z,d.X.Y-d.Y.X); var r=a; r.O=new V3(0,0,0); if(kat>1e-6&&o.Dl()>1e-9) r=r*Os(o.Unit(),kat*u); r.O=a.O*(1-u)+b.O*u; return r; }
  public static double[] Katy(Ram r){ const double S=180/Math.PI; return new[]{Math.Asin(Math.Max(-1,Math.Min(1,-r.Z.Y)))*S,Math.Atan2(r.Z.X,r.Z.Z)*S,Math.Atan2(r.X.Y,r.Y.Y)*S}; } }
public class Segment { public string Nazwa; public int Rodzic=-1; public V3 Os; }
public class Animacja { public string Nazwa; public double Czas; public bool Petla; public SortedDictionary<string,SortedList<double,double[]>> K=new SortedDictionary<string,SortedList<double,double[]>>(StringComparer.Ordinal); public double[] Dy=new double[48]; public SortedDictionary<string,TorCzlonu> Tory=new SortedDictionary<string,TorCzlonu>(StringComparer.Ordinal); public double Puszcza=-1;
  // gladka krzywa bez przestrzelenia miedzy kluczami (w ekstremach zwalnia do zera)
  double Nach(SortedList<double,double[]> k,int i,int c){ int n=k.Count; if(!Petla&&(i==0||i==n-1)) return 0; int p=(i-1+n)%n,q=(i+1)%n; double t=k.Keys[i],a=(k.Values[i][c]-k.Values[p][c])/(t-k.Keys[p]+(i==0?1:0)),b=(k.Values[q][c]-k.Values[i][c])/(k.Keys[q]-t+(i==n-1?1:0)); return a*b<=0?0:2*a*b/(a+b); }
  public double[] Wartosc(string s,double t){ SortedList<double,double[]> k; if(!K.TryGetValue(s,out k)) return null; int n=k.Count; if(n==1) return k.Values[0]; if(Petla) t-=Math.Floor(t); else t=Math.Max(0,Math.Min(1,t)); int i=n-1; while(i>=0&&k.Keys[i]>t) i--; if(!Petla){ if(i<0) return k.Values[0]; if(i==n-1) return k.Values[i]; }
    int a=(i+n)%n,b=(i+1)%n; double ta=k.Keys[a]-(i<0?1:0),tb=k.Keys[b]+(i==n-1?1:0),h=tb-ta,u=(t-ta)/h,u2=u*u,u3=u2*u; var o=new double[3]; for(int c=0;c<3;c++) o[c]=(2*u3-3*u2+1)*k.Values[a][c]+(u3-2*u2+u)*h*Nach(k,a,c)+(3*u2-2*u3)*k.Values[b][c]+(u3-u2)*h*Nach(k,b,c); return o; }
  public double DyW(double t){ int n=Dy.Length; if(Petla) t-=Math.Floor(t); else t=Math.Max(0,Math.Min(1-1.0/n,t)); double x=t*n; int i=(int)x; return Dy[i%n]*(1-(x-i))+Dy[(i+1)%n]*(x-i); } }

public class Model {
  public string Nazwa,Plik; public List<Bryla> B=new List<Bryla>(); public List<Troj> T=new List<Troj>(); public int AW=64,AH=64; public Color[,] Tex; public Color Baza=Color.FromArgb(156,141,108); public int Ziarno; public double Ziarnistosc=1.35; public int Wszystkich;
  public Dictionary<char,Color> Pal=new Dictionary<char,Color>();
  class Wz { public string N; public int Sc,X,Y; public string[] W; } List<Wz> wz=new List<Wz>();
  static double Rad(double s){return s*Math.PI/180;}
  // pochyl = w przod, obrot = w lewo (jego lewo), przechyl = czubek w strone -X
  public static V3[] Osie(double pochyl,double obrot,double przechyl){ double a=Rad(-pochyl),b=Rad(obrot),c=Rad(przechyl); var o=new V3[3]; V3[] e={new V3(1,0,0),new V3(0,1,0),new V3(0,0,1)};
    for(int i=0;i<3;i++){ V3 p=e[i]; p=new V3(p.X*Math.Cos(c)-p.Y*Math.Sin(c),p.X*Math.Sin(c)+p.Y*Math.Cos(c),p.Z); p=new V3(p.X,p.Y*Math.Cos(a)-p.Z*Math.Sin(a),p.Y*Math.Sin(a)+p.Z*Math.Cos(a)); p=new V3(p.X*Math.Cos(b)+p.Z*Math.Sin(b),p.Y,-p.X*Math.Sin(b)+p.Z*Math.Cos(b)); o[i]=p; } return o; }
  // czlony: ruchome kawalki; kazda bryla dodana po Czlon(...) nalezy do niego. Os = punkt obrotu (staw) w pozycji neutralnej
  public List<Segment> Cz=new List<Segment>(); public Dictionary<string,Animacja> Ruchy=new Dictionary<string,Animacja>(); Animacja br;
  public void Czlon(string n,string rodzic,V3 os){ int r=-1; if(rodzic!=null){ r=Cz.FindIndex(c=>c.Nazwa==rodzic); if(r<0) throw new Exception("czlon "+n+": nie ma (jeszcze) rodzica "+rodzic); } if(Cz.Exists(c=>c.Nazwa==n)) throw new Exception("czlon "+n+" juz jest"); if(Cz.Count==0&&B.Count>0) throw new Exception("pierwszy Czlon musi byc przed pierwsza bryla"); Cz.Add(new Segment{Nazwa=n,Rodzic=r,Os=os}); }
  public void Ruch(string n,double sekundy,bool petla){ br=new Animacja{Nazwa=n,Czas=sekundy,Petla=petla}; Ruchy[n]=br; }
  public void Klucz(string czlon,double t,double x,double y,double z){ if(czlon!="biodra"&&!Cz.Exists(c=>c.Nazwa==czlon)) throw new Exception("klucz: nie ma czlonu "+czlon); if(t<0||t>1||(br.Petla&&t>=1)) throw new Exception("klucz "+czlon+": czas "+t+" (w petli od 0 do ponizej 1)"); if(!br.K.ContainsKey(czlon)) br.K[czlon]=new SortedList<double,double[]>(); br.K[czlon][t]=new[]{x,y,z}; }
  // tor czlonu w biezacym ruchu: swiat(t) = gdzie jest caly czlon (Jeden = tam, gdzie w pozycji neutralnej). Wolac po wszystkich kluczach
  public void Tor(string czlon,int klatek,Func<double,Ram> swiat){ int nr=Cz.FindIndex(c=>c.Nazwa==czlon); var s=Cz[nr]; var k=new Ram[klatek+1]; for(int i=0;i<=klatek;i++){ double t=(double)i/klatek; k[i]=Ram.Przes(s.Os*-1)*TorCzlonu.Odw(PozaTeraz(t)[s.Rodzic])*swiat(t)*Ram.Przes(s.Os); } br.Tory[czlon]=new TorCzlonu{K=k}; }
  public Ram[] PozaTeraz(double t){ return PozaW(br,t,false); }
  public void Puszcza(double t){ br.Puszcza=t; }
  public Ram[] Poza(string ruch,double t){ return PozaW(ruch==null?null:Ruchy[ruch],t,true); }
  Ram[] PozaW(Animacja r,double t,bool wys){ var o=new Ram[Cz.Count]; var p=r==null?null:r.Wartosc("biodra",t); if(p==null) p=new double[3]; var ko=Ram.Przes(new V3(p[0],r!=null&&wys?p[1]+r.DyW(t):0,p[2]));
    for(int i=0;i<Cz.Count;i++){ var s=Cz[i]; var m=s.Rodzic<0?ko:o[s.Rodzic]; var k=r==null?null:r.Wartosc(s.Nazwa,t); TorCzlonu tor; if(r!=null&&r.Tory.TryGetValue(s.Nazwa,out tor)) m=m*Ram.Przes(s.Os)*tor.W(t)*Ram.Przes(s.Os*-1); else if(k!=null) m=m*Ram.Przes(s.Os)*Ram.Kat(k[0],k[1],k[2])*Ram.Przes(s.Os*-1); o[i]=m; } return o; }
  static bool Noga(string n){ return n.StartsWith("udo")||n.StartsWith("golen")||n.StartsWith("noga"); }
  // wysokosc bioder w kazdej chwili tak, zeby nizsza stopa stala na ziemi (biodra: dodatkowy skok albo przysiad)
  void Podloga(){ if(!Cz.Exists(c=>Noga(c.Nazwa))) return; foreach(var r in Ruchy.Values) for(int i=0;i<r.Dy.Length;i++){ var o=PozaW(r,(double)i/r.Dy.Length,false); double lo=1e9; foreach(var q in T) if(Noga(Cz[q.Br.Cz].Nazwa)) foreach(var p in new[]{q.A,q.B,q.C}) lo=Math.Min(lo,o[q.Br.Cz].P(p).Y); r.Dy[i]=-lo; } }
  // cala postac w jednej pozie jako jedna bryla (wersja z daleka): bez trojkatow, ktorych w tej pozie nie widac
  public List<Troj> Scalone(string ruch,double t){ var o=Poza(ruch,t); var l=new List<Troj>(); foreach(var q in T){ var r=o[q.Br.Cz]; l.Add(new Troj{Nr=q.Nr,A=r.P(q.A),B=r.P(q.B),C=r.P(q.C),N=r.Kier(q.N),UV=q.UV,Br=q.Br,Sc=q.Sc,Ob=q.Ob}); } return Widoczne(l,q=>l,true); }
  public Bryla Stos(string n,int mat,V3 o,V3[] os,params double[][] r){ var b=new Bryla(n,mat,o,os[0],os[1],os[2],r); b.Cz=Math.Max(0,Cz.Count-1); B.Add(b); return b; }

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
  public void Buduj(){ if(Cz.Count==0) Cz.Add(new Segment{Nazwa="calosc"});
    foreach(var b in B){ int m=b.R.Length-1; nr=0;
      for(int k=0;k<b.N;k++) for(int r=0;r<m;r++){ V3 lb=b.Rog(r,k),rb=b.Rog(r,k-1),lt=b.Rog(r+1,k),rt=b.Rog(r+1,k-1);
        Dodaj(b,k,lb,rb,rt,UB(b,k,r,lb),UB(b,k,r,rb),UB(b,k,r+1,rt)); Dodaj(b,k,lb,rt,lt,UB(b,k,r,lb),UB(b,k,r+1,rt),UB(b,k,r+1,lt)); }
      for(int k=1;k<b.N-1;k++){ V3 a=b.Rog(m,0),c=b.Rog(m,k),d=b.Rog(m,k+1); Dodaj(b,-2,a,d,c,UD(b,m,a),UD(b,m,d),UD(b,m,c));
        a=b.Rog(0,0);c=b.Rog(0,k);d=b.Rog(0,k+1); Dodaj(b,-1,a,c,d,UD(b,0,a),UD(b,0,c),UD(b,0,d)); } }
    Wszystkich=T.Count; Ukryte(); Ulozenie(); Maluj(); Podloga();
    foreach(var t in T) for(int i=0;i<3;i++){ t.UV[i*2]=(t.UV[i*2]+t.Ob.AX)/AW; t.UV[i*2+1]=(t.UV[i*2+1]+t.Ob.AY)/AH; } }

  // promien: odleglosc do najblizszego trojkata (albo podlogi), -1 = nic
  static double Traf(List<Troj> l,V3 o,V3 d,double max){ double best=max; bool tr=false;
    for(int i=0;i<l.Count;i++){ var t=l[i]; V3 e1=t.B-t.A,e2=t.C-t.A,p=d.Cross(e2); double det=e1.Dot(p); if(det>-1e-9&&det<1e-9) continue; double inv=1/det; V3 s=o-t.A; double u=s.Dot(p)*inv; if(u<-1e-6||u>1+1e-6) continue;
      V3 q=s.Cross(e1); double v=d.Dot(q)*inv; if(v<-1e-6||u+v>1+1e-6) continue; double w=e2.Dot(q)*inv; if(w>1e-4&&w<best){best=w;tr=true;} }
    return tr?best:-1; }
  static V3[] Kula(int n){ var o=new V3[n]; for(int i=0;i<n;i++){ double y=1-2*(i+0.5)/n,r=Math.Sqrt(1-y*y),f=i*2.39996323; o[i]=new V3(r*Math.Cos(f),y,r*Math.Sin(f)); } return o; }
  static List<Troj> Widoczne(List<Troj> l,Func<Troj,List<Troj>> zaslona,bool ziemia){ var kier=Kula(220); // trojkaty, ktorych znikad nie widac (wnetrza stawow, podeszwy), wypadaja
    Parallel.For(0,l.Count,i=>{ var t=l[i]; var zl=zaslona(t); int ile=0,ok=0;
      for(int a=0;a<5;a++)for(int b=0;b<5-a;b++){ double u=(a+0.33)/5,v=(b+0.33)/5; V3 p=t.A+(t.B-t.A)*u+(t.C-t.A)*v+t.N*0.03; ile++;
        foreach(var d in kier){ if(d.Dot(t.N)<0.08) continue; if(ziemia&&d.Y<0&&p.Y<-d.Y*22) continue; if(Traf(zl,p,d,1e6)<0){ ok++; break; } } }
      t.Widac=(double)ok/ile; });
    return l.FindAll(t=>t.Widac>0); }
  // ruchome czlony: trojkat wypada tylko wtedy, gdy zaslania go jego wlasny czlon (inne moga sie odsunac)
  void Ukryte(){ var g=new Dictionary<int,List<Troj>>(); foreach(var t in T){ if(!g.ContainsKey(t.Br.Cz)) g[t.Br.Cz]=new List<Troj>(); g[t.Br.Cz].Add(t); } T=Widoczne(T,t=>g[t.Br.Cz],Cz.Count==1); }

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
  public List<Color[]> Palety=new List<Color[]>{KOSC,ZELAZO,DREWNO,SZMATA,SKORA}; public Color[] PaletaRdzy=RDZA; public double ProgRdzy=0.60;
  Color Kolor(int mat,V3 p,V3 n,double ao,double dod){ int z=Ziarno;
    double s=0.52*Szum(p,0.21,3+z)+0.33*Szum(p,0.47,7+z)+0.15*Szum(p,1.7,9+z); double L=0.70+(s-0.5)*Ziarnistosc+n.Y*0.07-ao*0.85+dod;
    int i=Math.Max(0,Math.Min(6,(int)Math.Floor(L*7)));
    if(mat==1) return (Szum(p,0.33,21+z)*0.7+Szum(p,0.9,23+z)*0.3)>ProgRdzy?PaletaRdzy[i]:Palety[1][i];
    return Palety[mat][i]; }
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

