// Szkielet w kapturze (wybor Tomka z 28.12.2026, propozycja 5): zastepuje klasycznego. Stawy, chod i rzut zebrem sa te same co w
// szkielet1_klasyczny.cs, inne sa tylko bryly i kolory. Kolory sa polprzezroczyste na tyle, na ile sie da, zeby Part.Color robil bialy blysk.
public static class SzkieletKaptur {
  const int K=0; static V3 v(double x,double y,double z){return new V3(x,y,z);} static double[] r(params double[] a){return a;}
  static Color H(string s){ return ColorTranslator.FromHtml(s); }

  static Color[] Pa(string s){ return Array.ConvertAll(s.Split(' '),h=>Alfa(H(h))); }
  // ten sam kolor po nalozeniu na Part.Color, ale mozliwie przezroczysty (najmniej 35 procent krycia)
  static Color Alfa(Color c){ int[] b={156,141,108},t={c.R,c.G,c.B}; for(double a=.35;a<1;a+=.05){ var o=new int[3]; bool ok=true; for(int i=0;i<3;i++){ double w=(t[i]-b[i]*(1-a))/a; ok&=w>=-4&&w<=259; o[i]=(int)Math.Round(Math.Max(0,Math.Min(255,w))); } if(ok) return Color.FromArgb((int)Math.Round(a*255),o[0],o[1],o[2]); } return c; }
  static void Gnat(Model m,string n,V3 a,V3 b,double w){ double L=(b-a).Dl(); V3 y=(b-a).Unit(),x=(new V3(1,0,0)-y*y.X).Unit(); m.Stos(n,K,a,new[]{x,y,x.Cross(y)},r(0,w*.76,w*.72),r(w*.95,w*.43,w*.43),r(L-w*.95,w*.42,w*.42),r(L,w*.7,w*.66)); }
  static void Dlon(Model m,string n,V3 a,V3 b,V3 k,double w){ V3 y=(b-a).Unit(),x=(new V3(1,0,0)-y*y.X).Unit(); m.Kosc(n,K,a,b,w*1.3,w*1.0,w*1.9,w*.8); for(int i=-1;i<=1;i++){ V3 p=b-y*.4+x*(i*w*.72); m.Kosc(n+"Palec"+i,K,p,p+(k+x*(i*.22)).Unit()*w*1.5,w*.55,w*.6,w*.3,w*.3); } }
  // noga kluczowana katami od pionu (w przod plus): T = udo, S = golen; odejmujemy katy, ktore sa juz w bryle
  static void Noga(Model m,string S,double t,double T,double G){ double T0=S=="P"?30:1,G0=S=="P"?-7:-41; m.Klucz("udo"+S,t,T-T0,0,0); m.Klucz("golen"+S,t,(G-T)-(G0-T0),0,0); }

  // najkrotszy obrot kierunku a na kierunek b
  static Ram Obroc(V3 a,V3 b){ a=a.Unit(); b=b.Unit(); V3 o=a.Cross(b); return o.Dl()<1e-6?Ram.Jeden():TorCzlonu.Os(o.Unit(),Math.Atan2(o.Dl(),a.Dot(b))); }
  // katy barku i lokcia, przy ktorych lokiec idzie w strone "lok", a dlon w strone "cel" (wszystko w ukladzie tulowia)
  static void Siegnij(V3 bark,V3 lok0,V3 dlon0,V3 lok,V3 cel,out double[] ramie,out double[] przed){ var a=Obroc(lok0-bark,lok-bark); V3 gdzie=bark+a.Kier(lok0-bark); var b=Obroc(dlon0-lok0,TorCzlonu.Odw(a).Kier(cel-gdzie)); ramie=TorCzlonu.Katy(a); przed=TorCzlonu.Katy(b); }

  public static Model Zrob(){ var m=new Model{Nazwa="Kaptur",Plik="szkielet5",AW=128,AH=128,Ziarnistosc=.75};
    m.Palety[0]=Pa("#4E3B3C #705A50 #94795F #B39A78 #C8B28C #D6C39E #E3D3B0"); m.Palety.Add(Pa("#120D12 #120D12 #17111A #17111A #1D1620 #1D1620 #241B27")); m.Palety.Add(Pa("#1E1238 #2A1A4E #372265 #452C7C #553794 #6745AA #7B57BE")); m.Palety.Add(Pa("#8A6420 #A87C2A #C49436 #DCAC44 #EEC258 #F8D674 #FFE99A"));
    m.Pal['D']=H("#17111A"); m.Pal['T']=H("#FFFDF0"); m.Pal['t']=H("#6B5450"); m.Pal['G']=H("#35E0D0"); m.Pal['g']=H("#D4FFF6");
    V3 t0=v(0,13.2,0.9); var tors=Model.Osie(12,0,0); Func<double,double,double,V3> P=(s,f,x)=>t0+tors[1]*s-tors[2]*f+tors[0]*x;
    m.Czlon("tulow",null,v(0,12.6,.8));
    m.Stos("miednica",K,v(0,11,.6),Model.Osie(4,0,0),r(0,1.8,1.3),r(1.2,3.2,1.9),r(2.8,3.8,2.0)); m.Pusto("miednica");
    m.Kosc("kregoslup",K,v(0,13,.9),P(10.6,.2,0),2,2,1.8,1.8);
    m.Stos("zebro1",K,P(1.6,1.1,0),tors,r(0,2.7,1.9,1.3),r(1.2,2.9,2.0,1.3)); m.Stos("zebro3",K,P(5.9,1.4,0),tors,r(0,4.0,2.6,1.3),r(1.4,4.3,2.8,1.3)); m.Stos("obojczyk",K,P(8.4,1.1,0),tors,r(0,4.7,2.0),r(1.3,4.4,1.6)); foreach(var z in new[]{"zebro1","zebro3","obojczyk"}) m.Pusto(z);
    m.Kosc("mostek",K,P(2.4,3.6,0),P(8.8,3.25,0),1.1,.8,1.7,.8);
    // kolnierz i peleryna wisza na tulowiu, kaptur obraca sie z glowa
    m.Stos("kolnierz",6,P(8.25,.55,0),tors,r(0,6.4,4.0,1.4),r(1.5,5.8,3.8,1.3),r(2.6,4.4,3.2,1)); m.Stos("zapinka",7,P(8.1,4.45,0),tors,r(0,1.1,.7),r(1.8,1.1,.7));
    for(int i=-2;i<=2;i++){ double x=i*2.35,g0=(i&1)*.22+(i==1||i==-1?.12:Math.Abs(i)*.2); V3 a=P(9.1,-2.75-g0,x),b=v(x*1.25,8+(i&1)*1.2,6.2+g0+(2-Math.Abs(i))*.5),c=v(x*1.4,(i&1)!=0?3.6:2.0,7.8+g0+(2-Math.Abs(i))*.5); m.Kosc("plaszcz"+i,6,a,b,2.9,1.2,3.3,1.0); m.Kosc("plaszczD"+i,6,b+(b-c).Unit()*.3,c,3.1,.75,.4,.5); }
    // srodkowe zebro w dwoch polowkach: lewa siedzi w tulowiu, prawa to trzy czlony (tyl, bok, przod), ktore szkielet wyrywa razem i rzuca,
    // a potem odrastaja z kregoslupa. Kazda polowka to luk z trzech listew; razem wygladaja z zewnatrz jak pelna bryla r(0,3.4,2.3),r(1.1,3.7,2.4)
    V3 zo=P(3.7,1.4,0); Func<double,double,double,V3> Zb=(x,y,z)=>zo+tors[0]*x+tors[1]*y+tors[2]*z;
    Action<int,int> prosta=(s,f)=>{ string n="zebro2"+(f>0?"t":"p")+(s>0?"P":"L"); m.Stos(n,K,zo,tors,r(0,1.7,.5,0,1.7*s,1.8*f),r(1.1,1.85,.5,0,1.85*s,1.9*f)); m.Wzor(n,f>0?0:2,(f>0)==(s>0)?1:0,0,"DDD","DDD"); };
    Action<int> boczna=s=>{ string n="zebro2b"+(s>0?"P":"L"); m.Stos(n,K,zo,tors,r(0,.5,1.3,0,2.9*s,0),r(1.1,.5,1.4,0,3.2*s,0)); m.Wzor(n,s>0?3:1,0,0,"DDDDDDDD","DDDDDDDD"); };
    prosta(-1,1); prosta(-1,-1); boczna(-1); V3 rogT=Zb(3.05,.55,1.7),rogP=Zb(3.05,.55,-1.7);
    m.Czlon("zebro","tulow",Zb(0,.55,1.85)); prosta(1,1); m.Czlon("zebroBok","zebro",rogT); boczna(1); m.Czlon("zebroPrzod","zebroBok",rogP); prosta(1,-1);
    m.Czlon("glowa","tulow",P(10.2,.3,0));
    var g=Model.Osie(0,-8,4); V3 c0=P(10.8,2.4,0); Func<double,double,double,V3> C=(x,y,z)=>c0+g[0]*x+g[1]*y+g[2]*z;
    var cz=m.Stos("czaszka",K,c0,g,r(0,3.3,3.6,.6,0,-.7),r(2.2,3.9,4.2,.8,0,-.5),r(3.4,5.0,4.8,.8),r(7,5.2,5.1,1.1),r(9.2,4.3,4.2,1.2,0,.2),r(10.3,2.6,2.6,.9,0,.3));
    int cx=(cz.Bok[0].W-9)/2,ch=cz.Bok[0].H; m.Wzor("czaszka",0,cx,ch-8-(ch>13?1:0),"DDDD.DDDD","DDgD.DgDD","DGGD.DGGD",".DD...DD.","....D....","...D.D..."); m.Wzor("czaszka",0,cx+1,ch-2,"TtTtTtT","TtTtTtT");
    m.Stos("paszcza",5,C(0,-1.6,-.6),g,r(0,2.5,2.7),r(1.8,2.6,2.8)); var zu=m.Stos("zuchwa",K,C(0,-2.75,-1.25),Model.Osie(7,-8,4),r(0,2.3,2.4,.5),r(1.0,3.1,3.2,.6),r(2.2,3.2,3.3,.6)); m.Wzor("zuchwa",0,Math.Max(0,(zu.Bok[0].W-5)/2),0,"TtTtT");
    m.Stos("kaptur",6,C(0,-1.6,1.9),g,r(0,5.4,4.0,1.2),r(5,6.2,5.0,1.4),r(9.4,6.2,5.4,1.6),r(12.4,4.6,4.6,1.4,0,.9),r(14.8,2.6,2.8,.8,0,2.8),r(16.4,.8,1.0,0,0,5.2));
    foreach(int s in new[]{1,-1}){ m.Kosc("brzeg"+s,6,C(s*5.3,-2,-2.6),C(s*5.6,8.4,-4.2),1.7,2.8,1.8,3.6); m.Kosc("brzegG"+s,6,C(s*5.6,7.9,-4.1+s*.1),C(0,11.6,-4.4+s*.1),3.4,1.9,3.2,2.2+s*.1,g[2]); }
    foreach(var br in m.B) if(br.Nazwa.StartsWith("zebro2")) br.Jasnosc=.3; // nosi ja w dloni i rzuca, wiec nie moze byc tak ciemna jak wnetrze klatki
    V3 bp=P(8.4,0.9,5.0),bl=P(8.4,0.9,-5.0);
    m.Czlon("ramieP","tulow",bp); Gnat(m,"ramieP",bp,v(8.9,18.8,-2.6),1.9);
    m.Czlon("przedramieP","ramieP",v(8.9,18.7,-2.5)); Gnat(m,"przedramieP",v(8.9,18.2,-2.4),v(9.6,23.0,-5.4),1.9); Dlon(m,"dlonP",v(9.6,22.8,-5.25),v(9.7,24.8,-6.55),v(.05,.7,-.7),1.9);
    m.Czlon("ramieL","tulow",bl); Gnat(m,"ramieL",bl,v(-8.0,17.2,-2.8),1.9);
    m.Czlon("przedramieL","ramieL",v(-8.05,17.1,-2.6)); Gnat(m,"przedramieL",v(-8.1,16.9,-2.4),v(-7.6,18.6,-7.8),1.9); Dlon(m,"dlonL",v(-7.6,18.55,-7.5),v(-7.4,19.75,-9.6),v(.05,.25,-.95),1.9);
    m.Czlon("udoP",null,v(2.1,12.2,.7)); Gnat(m,"udoP",v(2.1,12.2,0.7),v(2.4,6.8,-2.4),1.9);
    m.Czlon("golenP","udoP",v(2.4,7.1,-2.4)); Gnat(m,"goleP",v(2.4,7.75,-2.5),v(2.4,1.0,-1.7),2.0); m.Stos("stopaP",K,v(2.4,0,-3),Model.Osie(0,-6,0),r(0,1.6,2.7),r(.9,1.5,2.4),r(1.8,1.0,1.3,0,0,.9));
    m.Czlon("udoL",null,v(-2.1,12.2,.7)); Gnat(m,"udoL",v(-2.1,12.2,0.7),v(-2.5,6.8,0.6),1.9);
    m.Czlon("golenL","udoL",v(-2.5,7.1,.5)); Gnat(m,"goleL",v(-2.5,7.5,0),v(-2.5,2.4,4.6),2.0); m.Stos("stopaL",K,v(-2.5,.9,3.5),Model.Osie(28,6,0),r(0,1.6,2.7),r(.9,1.5,2.4),r(1.8,1.0,1.3,0,0,.9));

    m.Ruch("chod",1.1,true);
    foreach(string S in new[]{"P","L"}){ double f=S=="P"?0:.5; Noga(m,S,f,30,-7); Noga(m,S,(f+.25)%1,15,-13); Noga(m,S,(f+.5)%1,1,-41); Noga(m,S,(f+.75)%1,34,-46); }
    m.Klucz("tulow",0,0,0,0); m.Klucz("tulow",.25,-3,5,-3); m.Klucz("tulow",.5,0,8,0); m.Klucz("tulow",.75,-3,5,3);
    m.Klucz("glowa",0,0,0,0); m.Klucz("glowa",.25,3,-4,3); m.Klucz("glowa",.5,0,-7,0); m.Klucz("glowa",.75,3,-4,-3);
    m.Klucz("ramieP",0,0,0,0); m.Klucz("ramieP",.5,14,0,0); m.Klucz("przedramieP",0,0,0,0); m.Klucz("przedramieP",.5,-14,0,0);
    m.Klucz("ramieL",0,0,0,0); m.Klucz("ramieL",.5,-22,0,0); m.Klucz("przedramieL",0,0,0,0); m.Klucz("przedramieL",.5,16,0,0);

    m.Ruch("atak",0.75,false); Action<string,double,double,double,double> q=(c,t,x,y,z)=>m.Klucz(c,t,x,y,z);
    q("ramieP",0,0,0,0); q("ramieP",.3,62,0,0); q("ramieP",.5,-6,30,0); q("ramieP",.65,-26,42,0); q("ramieP",1,0,0,0);
    q("przedramieP",0,0,0,0); q("przedramieP",.3,-8,0,0); q("przedramieP",.5,-62,0,0); q("przedramieP",.65,-66,0,0); q("przedramieP",1,0,0,0);
    q("ramieL",0,0,0,0); q("ramieL",.3,12,0,0); q("ramieL",.5,-58,0,0); q("ramieL",1,0,0,0); q("przedramieL",0,0,0,0); q("przedramieL",.5,20,0,0); q("przedramieL",1,0,0,0);
    q("tulow",0,0,0,0); q("tulow",.3,16,-20,4); q("tulow",.5,-20,24,0); q("tulow",.65,-20,28,0); q("tulow",1,0,0,0);
    q("glowa",0,0,0,0); q("glowa",.3,-10,18,-3); q("glowa",.5,14,-18,0); q("glowa",.65,14,-20,0); q("glowa",1,0,0,0);
    Noga(m,"P",0,30,-7); Noga(m,"P",.3,24,-10); Noga(m,"P",.5,46,-9); Noga(m,"P",.65,46,-9); Noga(m,"P",1,30,-7);
    Noga(m,"L",0,1,-41); Noga(m,"L",.3,8,-38); Noga(m,"L",.5,-16,-48); Noga(m,"L",.65,-16,-48); Noga(m,"L",1,1,-41);
    q("biodra",0,0,0,0); q("biodra",.3,0,0,1.6); q("biodra",.5,0,0,-3.6); q("biodra",.65,0,0,-3.6); q("biodra",1,0,0,0);

    // rzut: siega do klatki piersiowej, szarpie, wyrywa prawa polowke zebra, bierze zamach i rzuca; nowa polowka odrasta z kregoslupa.
    // W grze od chwili Puszcza leci osobny pocisk, a czlon "zebro" jest wtedy daleko albo schowany w kregoslupie
    m.Ruch("rzut",2.0,false); const double W=.75; Action<string,double,double,double,double> q0=q; q=(c,t,x,y,z)=>q0(c,Math.Round(t==1?1:t*W,4),x,y,z); // sam rzut trwa 1.5 s, reszta to odrastanie
    V3 lokiec=v(8.9,18.7,-2.5),dlon=v(9.7,24.6,-6.9); double[] a1,a2;
    Siegnij(bp,lokiec,dlon,v(9.2,18.2,-4.2),v(3.4,17.0,-6.0),out a1,out a2);
    q("ramieP",0,0,0,0); q("przedramieP",0,0,0,0); foreach(double t in new[]{.16,.21,.28}){ q("ramieP",t,a1[0],a1[1],a1[2]); q("przedramieP",t,a2[0],a2[1],a2[2]); }
    Siegnij(bp,lokiec,dlon,v(9.0,19.0,-4.8),v(9.0,17.5,-12.5),out a1,out a2); q("ramieP",.35,a1[0],a1[1],a1[2]); q("przedramieP",.35,a2[0],a2[1],a2[2]);
    q("ramieP",.5,62,0,0); q("ramieP",.54,60,0,0); q("ramieP",.62,-6,30,0); q("ramieP",.7,-26,42,0); q("ramieP",.88,0,0,0); q("ramieP",1,0,0,0);
    q("przedramieP",.5,-4,0,0); q("przedramieP",.54,-2,0,0); q("przedramieP",.62,-62,0,0); q("przedramieP",.7,-66,0,0); q("przedramieP",.88,0,0,0); q("przedramieP",1,0,0,0);
    q("ramieP",1.0/W*.76,10,0,18); q("ramieP",1.0/W*.9,10,0,18); // odsuwa reke, zeby bylo widac odrastanie
    q("ramieL",0,0,0,0); q("ramieL",.18,14,0,-6); q("ramieL",.35,30,0,-10); q("ramieL",.5,14,0,0); q("ramieL",.62,-58,0,0); q("ramieL",.88,0,0,0); q("przedramieL",0,0,0,0); q("przedramieL",.62,20,0,0); q("przedramieL",.88,0,0,0);
    q("tulow",0,0,0,0); q("tulow",.16,-8,10,0); q("tulow",.2,-6,10,4); q("tulow",.24,-9,10,-4); q("tulow",.28,-10,12,2); q("tulow",.35,12,-8,0); q("tulow",.5,16,-20,4); q("tulow",.54,15,-20,4); q("tulow",.62,-20,24,0); q("tulow",.7,-20,28,0); q("tulow",.86,0,0,0); q("tulow",1.0/W*.72,-3,-8,0); q("tulow",1.0/W*.88,-3,-8,0); q("tulow",1.0/W*.95,5,0,0); q("tulow",1,0,0,0);
    q("glowa",0,0,0,0); q("glowa",.14,-14,-4,0); q("glowa",.28,-16,-6,0); q("glowa",.36,2,6,0); q("glowa",.5,-10,18,-3); q("glowa",.62,14,-18,0); q("glowa",.7,14,-20,0); q("glowa",.84,0,0,0); q("glowa",1.0/W*.72,-14,-14,0); q("glowa",1.0/W*.88,-14,-14,0); q("glowa",1.0/W*.95,2,0,0); q("glowa",1,0,0,0);
    foreach(double t in new[]{0,.28}){ Noga(m,"P",t*W,30,-7); Noga(m,"L",t*W,1,-41); } Noga(m,"P",.5*W,24,-10); Noga(m,"P",.62*W,46,-9); Noga(m,"P",.7*W,46,-9); Noga(m,"P",.88*W,30,-7); Noga(m,"L",.5*W,8,-38); Noga(m,"L",.62*W,-16,-48); Noga(m,"L",.7*W,-16,-48); Noga(m,"L",.88*W,1,-41);
    q("biodra",0,0,0,0); q("biodra",.28,0,0,0); q("biodra",.5,0,0,1.6); q("biodra",.62,0,0,-3.6); q("biodra",.7,0,0,-3.6); q("biodra",.88,0,0,0);
    int tu=m.Cz.FindIndex(c=>c.Nazwa=="tulow"),pr=m.Cz.FindIndex(c=>c.Nazwa=="przedramieP"),gl=m.Cz.FindIndex(c=>c.Nazwa=="glowa"); const double chwyt=.21,pusc=.44,znika=.62; V3 sr=P(4.2,1.4,1.85);
    Func<double,double,double,double> rosnie=(t,od,dok)=>{ double u=Math.Max(0,Math.Min(1,(t-od)/(dok-od))); return u*u*(3-2*u); };
    var trzyma=TorCzlonu.Odw(m.PozaTeraz(chwyt)[pr])*m.PozaTeraz(chwyt)[tu]; V3 kd=(dlon-lokiec).Unit(),kn=v(.6,0,0)+v(0,kd.Z,-kd.Y)*.8; kn=(kn-kd*kn.Dot(kd)).Unit(); // w zamachu trzyma polowke za koniec, reszta luku wystaje ponad dlon
    var wDloni=Ram.Przes(dlon+kd*3.2+kn.Cross(kd)*1.1)*new Ram{X=kn.Cross(kd),Y=kn,Z=kd}*TorCzlonu.Odw(new Ram{X=tors[0],Y=tors[1],Z=tors[2]})*Ram.Przes(sr*-1);
    Func<Ram,Ram,double,Ram> miedzy=(a,b,u)=>{ u=Math.Max(0,Math.Min(1,u)); u=u*u*(3-2*u); return TorCzlonu.Mieszaj(a*Ram.Przes(sr),b*Ram.Przes(sr),u)*Ram.Przes(sr*-1); };
    var start=m.PozaTeraz(pusc)[pr]*wDloni; m.Puszcza(pusc);
    m.Tor("zebro",100,t=>{ if(t<=chwyt+1e-9) return m.PozaTeraz(t)[tu]; if(t<=pusc+1e-9) return m.PozaTeraz(t)[pr]*miedzy(trzyma,wDloni,(t-.23)/.09);
      if(t<znika){ double s=(t-pusc)*2.0; var o=start; o.O=new V3(0,0,0); o=TorCzlonu.Os(new V3(1,0,0),-s*16)*o; return Ram.Przes(start.P(sr)+v(0,8*s-40*s*s,-190*s))*o*Ram.Przes(sr*-1); }
      // schowana: tylna listwa stoi pionowo w srodku kregoslupa, potem wychyla sie na bok jak galaz
      double u=rosnie(t,.63,.77); var poz=Ram.Przes(Zb(0,.55+.6*(1-u),1.85-.55*(1-u)))*TorCzlonu.Os(tors[2],Math.PI/2*(1-u))*Ram.Przes(Zb(0,.55,1.85)*-1); return m.PozaTeraz(t)[tu]*poz; });
    // bok i przod sa wtedy zlozone wzdluz tylnej listwy potem wyrastaja na zewnatrz i zaginaja sie z powrotem do mostka
    int ze=m.Cz.FindIndex(c=>c.Nazwa=="zebro"),zb=ze+1; Func<V3,double,Ram> zawias=(o,k)=>Ram.Przes(o)*TorCzlonu.Os(tors[1],k)*Ram.Przes(o*-1);
    m.Tor("zebroBok",100,t=>m.PozaTeraz(t)[ze]*zawias(rogT,t<znika?0:Math.PI/180*(90-145*rosnie(t,.68,.79)+55*rosnie(t,.80,.93))));
    m.Tor("zebroPrzod",100,t=>m.PozaTeraz(t)[zb]*zawias(rogP,t<znika?0:Math.PI/180*(90-150*rosnie(t,.72,.83)+60*rosnie(t,.84,.97))));
    m.Buduj(); return m; }
}
