// 4. mumia (z malego szkieleta nr 2, wedlug obrazka od Tomka, ale nie kopia tej postaci): maly szkielet z wielka glowa owiniety zielonymi bandazami, smutny, z zarzacymi sie oczami.
// Spod bandazy wystaja kosci (skron i palce prawej dloni), za nim ciagnie sie rozwiniety bandaz.
public static class SzkieletMumia {
  const int K=0,KO=5; static V3 v(double x,double y,double z){return new V3(x,y,z);} static double[] r(params double[] a){return a;}
  static Color H(string s){ return ColorTranslator.FromHtml(s); }
  static Color A(int a,int r,int g,int b){ return Color.FromArgb(a,r,g,b); }
  // zwoje bandaza: co h pikseli ciemny szew, nad nim jasny brzeg; sk = skos, f = przesuniecie. Wzory dodane pozniej maluja po wierzchu
  static void Zwoje(Model m,Bryla b,double h,double sk,double f){ for(int k=0;k<b.N;k++){ var o=b.Sciana(k); var w=new string[o.H];
      for(int j=0;j<o.H;j++){ var s=new char[o.W]; double hh=j+.5; int q=b.R.Length-2; while(q>0&&hh>b.V[q,k]) q--; double t=Math.Min(1,(hh-b.V[q+1,k])/(b.V[q,k]-b.V[q+1,k])), od=b.Odl(q+1,k)*(1-t)+b.Odl(q,k)*t, y=b.R[q+1][0]*(1-t)+b.R[q][0]*t;
        for(int i=0;i<o.W;i++){ V3 p=b.Nk(k)*od+b.T(k)*(i+.5-o.W/2.0+b.MidU[k]); double e=y+sk*p.X+.35*sk*p.Z+f+100*h; int n=(int)(e/h); e-=n*h; s[i]=e<1?'s':e<2&&n%2==0?'h':'.'; } w[j]=new string(s); }
      m.Wzor(b.Nazwa,k,0,0,w); }
    foreach(int k in new[]{-1,-2}){ var o=b.Sciana(k); var w=new string[o.H]; for(int j=0;j<o.H;j++){ var s=new char[o.W]; for(int i=0;i<o.W;i++){ int e=(j+i/7)%4; s[i]=e==0?'z':'.'; } w[j]=new string(s); } m.Wzor(b.Nazwa,k,0,0,w); } }

  public static Model Zrob(){ var m=new Model{Nazwa="Mumia",Plik="szkielet4",Ziarno=40,Baza=Color.FromArgb(74,120,84)};
    m.Palety[K]=new[]{ A(176,14,34,40),A(120,16,40,44),A(66,18,46,46),A(28,20,50,46),A(0,20,50,46),A(34,206,226,150),A(66,206,226,150) };
    m.Palety.Add(new[]{ H("#4E4238"),H("#6B5C4C"),H("#857560"),H("#9C8D6C"),H("#A99A78"),H("#B8AA88"),H("#C6B997") });
    m.Pal['s']=A(136,14,34,40); m.Pal['z']=A(92,14,34,40); m.Pal['n']=A(0,20,50,46); m.Pal['h']=A(70,206,226,150); m.Pal['P']=H("#2A1626"); m.Pal['p']=H("#5A2A34"); m.Pal['O']=H("#F08A34"); m.Pal['Y']=H("#FFC24E"); m.Pal['W']=H("#FFF3C4");
    m.Pal['m']=H("#142420"); m.Pal['B']=H("#B8AA88"); m.Pal['b']=H("#9C8D6C"); m.Pal['k']=H("#4E4238");
    int[] strony={1,-1};
    // ---- tulow
    m.Czlon("tulow",null,v(0,4.8,.3));
    Zwoje(m,m.Stos("miednica",K,v(0,3.8,.3),Model.Osie(0,0,0),r(0,1.5,1.3),r(1.8,2.5,1.8)),3,.3,0);
    Zwoje(m,m.Stos("brzuch",K,v(0,5.2,.4),Model.Osie(5,0,0),r(0,1.9,1.5),r(2.4,2.7,2.0),r(5.4,2.3,1.7)),2.6,-.35,.6);
    // ---- glowa: waska broda, szerokie czolo, czubek sciety na ukos
    m.Czlon("glowa","tulow",v(0,10.0,.2)); var g=Model.Osie(5,0,-8); V3 c0=v(0,9.6,-.5); Func<double,double,double,V3> C=(x,y,z)=>c0+g[0]*x+g[1]*y+g[2]*z;
    var cz=m.Stos("czaszka",K,c0,g,r(0,3.7,3.6,1.0,0,-.4),r(2.8,6.0,5.4,1.2),r(6.5,7.1,6.2,1.3),r(10.8,7.2,6.2,1.3)); Zwoje(m,cz,3.4,.22,1.2);
    var os=Model.Osie(1,0,-19); Zwoje(m,m.Stos("czubek",K,C(0,9.6,0),os,r(0,7.0,6.0,1.4),r(2.6,6.5,5.6,1.4)),2.6,0,.4);
    m.Wzor("czaszka",0,0,2,".PPP....PPP.","PYYOP..PYYOP","PYYOP..PYYOP","POOWP..POOWP","pPPPp..pPPPp"); // oczy
    m.Wzor("czaszka",0,1,7,"nnnnnnnnnn","nnnmmmmnnn","nnmnnnnmnn"); // smutna mina
    m.Wzor("czaszka",1,0,1,".B","Bk","BB",".b"); m.Wzor("czaszka",2,0,1,"BBkB","kBkb","BkB","bB"); // odslonieta skron
    foreach(int s in strony){ string S=s>0?"P":"L"; var b=m.Kosc("brew"+S,K,C(.7*s,9.7,-6.0),C(6.7*s,7.6,-5.7),1.5,1.4,1.3,1.4,g[1]); b.Jasnosc=.12; }
    // luzny koniec bandaza z tylu glowy
    m.Czlon("koniec","glowa",C(-4.5,8.5,5.9)); Zwoje(m,m.Kosc("koniec",K,C(-4.5,9.0,5.8),C(-5.6,1.5,8.6),2.4,.5,1.8,.4),2.6,.4,0);
    foreach(int s in strony){ string S=s>0?"P":"L";
      // ---- reka: cienkie ramie, szeroki mankiet z bandaza, dlon z palcami
      V3 bark=v(3.0*s,9.2,.2),lok=v(4.5*s,6.4,.1),na=v(5.0*s,4.2,-.4); m.Czlon("reka"+S,"tulow",bark);
      Zwoje(m,m.Kosc("ramie"+S,K,lok,bark,1.4,1.4,1.9,1.9),2.4,.4,0);
      Zwoje(m,m.Kosc("mankiet"+S,K,na,lok+v(0,.4,0),3.0,3.0,2.3,2.3),2.2,.3,.5);
      int d=s>0?KO:K; m.Kosc("dlon"+S,d,na+v(.1*s,-1.3,-.2),na+v(0,.3,0),2.2,1.9,1.9,1.7);
      for(int i=-1;i<=1;i++) m.Kosc("palec"+S+i,d,na+v(.1*s-.1,-3.0,-.9+i*.75),na+v(.1*s,-1.0,-.2+i*.68),.5,.5,.85,.65);
      m.Kosc("kciuk"+S,d,na+v(-1.5*s,-1.8,-1.4),na+v(-.6*s,-.4,-.3),.5,.5,.9,.9);
      // ---- noga: cienka, z szeroka stopa z warstw bandaza
      V3 bio=v(1.4*s,4.6,.3),ko=v(2.4*s,2.4,.2); m.Czlon("noga"+S,null,bio); Zwoje(m,m.Kosc("noga"+S,K,ko,bio,1.6,1.6,1.7,1.7),2.2,.4,0);
      m.Czlon("noga"+S+"stopa","noga"+S,ko);
      Zwoje(m,m.Stos("stopa"+S,K,v(2.6*s,0,-.2),Model.Osie(0,-10*s,0),r(0,2.4,2.9,1.0,0,-.3),r(1.5,2.0,2.3,.9,0,0),r(3.0,1.1,1.1,.4,0,.4)),2.0,.12,.9); }
    // ---- bandaz ciagnacy sie po ziemi
    m.Czlon("wstega",null,v(-1.0,4.6,1.7)); Zwoje(m,m.Kosc("wstega",K,v(-1.5,.3,5.6),v(-.9,4.9,1.5),2.8,.4,2.0,.4),2.8,.3,0);
    m.Czlon("wstega2","wstega",v(-1.5,.35,5.5)); Zwoje(m,m.Kosc("wstega2",K,v(-2.2,.28,11.2),v(-1.5,.36,5.0),2.0,.5,2.1,.6),2.8,.3,0);
    foreach(int s in strony) m.Kosc("rozdarcie"+(s>0?"P":"L"),K,v(-2.4+.95*s,.26,14.0-s*.6),v(-2.2+.5*s,.26,10.8),.6,.16,.8,.16);

    Action<string,double,double,double,double> q=(c,t,x,y,z)=>m.Klucz(c,t,x,y,z);
    Action<string,double,double,double,double> N=(S,t,T,F,Z)=>{ double z=S=="P"?Z:-Z; q("noga"+S,t,T,0,z); q("noga"+S+"stopa",t,F-T,0,-z); }; // T = noga, F = stopa wzgledem ziemi
    // chod: smetne czlapanie, glowa zwieszona i kolysze sie, jedna reka siega do przodu
    m.Ruch("chod",0.9,true);
    foreach(string S in new[]{"P","L"}){ double f=S=="P"?0:.5; N(S,f,30,4,0); N(S,(f+.25)%1,0,0,0); N(S,(f+.5)%1,-30,-20,0); N(S,(f+.75)%1,4,-6,14); }
    q("tulow",0,-7,5,0); q("tulow",.25,-9,0,-6); q("tulow",.5,-7,-5,0); q("tulow",.75,-9,0,6);
    q("glowa",.05,2,-4,0); q("glowa",.3,-3,0,8); q("glowa",.55,2,4,0); q("glowa",.8,-3,0,-3);
    q("koniec",.1,-6,0,-6); q("koniec",.6,8,0,8);
    q("rekaP",0,34,0,8); q("rekaP",.5,62,0,8); q("rekaL",0,30,0,-10); q("rekaL",.5,-14,0,-10);
    q("wstega",0,0,-5,0); q("wstega",.5,0,5,0); q("wstega2",.15,0,-9,0); q("wstega2",.65,0,9,0);

    // atak: rozklada szeroko rece, wyskakuje i lapie gracza, walac glowa
    m.Ruch("atak",0.8,false);
    foreach(int s in strony){ string S=s>0?"P":"L"; double a=s>0?48:8; q("reka"+S,0,a,0,9*s); q("reka"+S,.3,-14,0,92*s); q("reka"+S,.4,20,0,84*s); q("reka"+S,.52,118,0,-6*s); q("reka"+S,.66,104,0,-6*s); q("reka"+S,1,a,0,9*s); }
    q("tulow",0,-8,0,0); q("tulow",.3,16,0,0); q("tulow",.52,-32,0,0); q("tulow",.66,-30,0,0); q("tulow",1,-8,0,0);
    q("glowa",0,0,0,2); q("glowa",.3,8,0,-2); q("glowa",.52,8,0,6); q("glowa",.66,-2,0,6); q("glowa",1,0,0,2);
    q("koniec",0,0,0,0); q("koniec",.3,-8,0,0); q("koniec",.5,40,0,0); q("koniec",.66,10,0,0); q("koniec",1,0,0,0);
    N("P",0,12,0,0); N("P",.3,20,0,4); N("P",.46,-24,-24,8); N("P",.6,22,0,3); N("P",1,12,0,0);
    N("L",0,-12,0,0); N("L",.3,-6,0,4); N("L",.46,-34,-34,8); N("L",.6,-20,-8,3); N("L",1,-12,0,0);
    q("wstega",0,0,0,0); q("wstega",.3,0,4,0); q("wstega",.5,0,-4,0); q("wstega",1,0,0,0); q("wstega2",0,0,0,0); q("wstega2",.35,0,10,0); q("wstega2",.6,0,-10,0); q("wstega2",1,0,0,0);
    q("biodra",0,0,0,0); q("biodra",.3,0,0,1.5); q("biodra",.43,0,3,-2.5); q("biodra",.54,0,0,-5); q("biodra",.7,0,0,-5); q("biodra",1,0,0,0);
    m.Buduj(); return m; }
}
