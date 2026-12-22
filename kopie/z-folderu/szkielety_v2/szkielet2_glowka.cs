// 2. maly, z wielka glowa i duzymi oczami jak slime
public static class SzkieletGlowka {
  const int K=0; static V3 v(double x,double y,double z){return new V3(x,y,z);} static double[] r(params double[] a){return a;}
  static Color H(string s){ return ColorTranslator.FromHtml(s); }
  static void Kolory(Model m){ m.Pal['D']=H("#1D1719"); m.Pal['g']=H("#F4F6E8"); m.Pal['T']=Color.FromArgb(170,255,250,230); m.Pal['B']=Color.FromArgb(128,255,252,236); m.Pal['k']=H("#4A3B37");
    // spokojniejsze plamy niz domyslne: mniejsze skoki miedzy sasiednimi odcieniami kosci
    m.Palety[K]=new[]{ Color.FromArgb(190,50,36,38),Color.FromArgb(134,52,38,40),Color.FromArgb(80,54,40,42),Color.FromArgb(34,56,42,44),Color.FromArgb(0,56,42,44),Color.FromArgb(46,255,250,226),Color.FromArgb(98,255,250,226) }; }

  static readonly V3[] WPRZOD={v(1,0,0),v(0,0,-1),v(0,1,0)}, WBOK={v(0,-1,0),v(1,0,0),v(0,0,1)}; // stos ulozony od tylu do przodu, stos ulozony od lewej do prawej
  static V3[] Wzdluz(V3 a,V3 b){ V3 y=(b-a).Unit(),x=(v(1,0,0)-y*y.X).Unit(); return new[]{x,y,x.Cross(y)}; }
  // pierscien czaszki odchylonej do tylu o st stopni: punkt z przodu (y,z), glebokosc, polowa szerokosci, sciecie rogow
  static double[] Obrecz(double st,double y,double z,double gleb,double szer,double ciecie){ double a=st*Math.PI/180; return r(y*Math.Cos(a)+z*Math.Sin(a),szer,gleb/2,ciecie,0,z*Math.Cos(a)-y*Math.Sin(a)+gleb/2); }

  public static Model Zrob(){ var m=new Model{Nazwa="Glowka",Plik="szkielet2",Ziarno=54}; Kolory(m);
    // ---- tulow: kregoslup z tylu (na gorze zweza sie w szyje schowana w glowie), trzy zebra-obrecze, mostek, miednica z dwoma skrzydlami
    m.Czlon("tulow",null,v(0,4.8,0.4));
    m.Kosc("kregoslup",K,v(0,4.4,1.35),v(0,20,.6),1.7,1.8,0,0);
    double[][] ob={r(8.7,2.8,1.75,2.6,1.6),r(7.4,3.05,2.0,3.0,1.9),r(6.1,2.5,1.65,2.8,1.85)};
    for(int i=0;i<3;i++){ var q=ob[i]; m.Stos("zebro"+i,K,v(0,q[0],0),Model.Osie(8,0,0),r(0,q[1],q[2]),r(.8,q[3],q[4])).Jasnosc=.12; m.Pusto("zebro"+i); }
    m.Kosc("mostek",K,v(0,7.7,-1.6),v(0,9.0,-1.38),1.3,.5,1.3,.5).Jasnosc=.12; m.Wzor("zebro2",0,2,0,"DD");
    m.Stos("miednica",K,v(0,4.6,0.4),WBOK,r(-2.6,.85,1.0,0,-.05),r(0,.4,.8,0,.3),r(2.6,.85,1.0,0,-.05)).Jasnosc=.08;
    // ---- glowa: c = spod brody
    m.Czlon("glowa","tulow",v(0,12.0,0.7)); V3 c=v(0,9.6,-0.4); const double A=4;
    // kula: spod, policzki, brew, czolo, ciemie, czubek; sciana z oczami ma rowno 10 pikseli i pod brwia ucieka do srodka
    m.Stos("czaszka",K,c,Model.Osie(-A,0,0),Obrecz(A,2.8,-4.8,8.2,4.5,1.4),Obrecz(A,4.9,-5.45,11.25,6.5,1.5),Obrecz(A,9.2,-6.2,12.6,6.95,1.95),Obrecz(A,11.5,-5.65,11.5,6.2,2.2),Obrecz(A,13.0,-4.2,8.6,4.7,2.0),Obrecz(A,13.75,-1.76,4.2,2.4,1.0));
    m.Stos("szczeka",K,c,Model.Osie(0,0,0),r(1.9,3.7,2.1,0.9,0,-3.6),r(4.35,5.2,1.6,1.7,0,-4.6));
    m.Stos("zuchwa",K,c+v(0,.5,-3.4),Model.Osie(17,0,0),r(.2,2.7,2.6),r(2.2,3.5,2.7));
    m.Kosc("nos",K,c+v(0,9.3,-5.62),c+v(0,4.2,-5.62),1.8,1.0,2.4,1.0);
    // oczy: 4 piksele na wprost i jeden za rogiem, zeby oczodol bylo widac takze z boku
    m.Wzor("czaszka",0,0,7,"gDDD..gDDD","DDDD..DDDD","DDDD..DDDD","DDDD..DDDD",".DDD..DDD."); m.Wzor("czaszka",1,2,9,"DD","DD"); m.Wzor("czaszka",7,0,9,"DD","DD");
    m.Wzor("czaszka",0,2,2,"BB","B."); // polysk na czole jak u slime
    m.Wzor("czaszka",0,6,0,"D..","D..","DD.",".k.",".kk","..k"); // peknieta skron: jeden zygzak od czubka do brwi
    m.Wzor("szczeka",0,3,0,"D");
    m.Wzor("zuchwa",0,0,0,"DTDTDTD"); m.Wzor("zuchwa",-2,0,0,"DTDTDTD");
    foreach(int s in new[]{1,-1}){ string S=s>0?"P":"L"; // P = prawa (+X), L = lewa (-X)
      // ---- reka: bark, cienka kosc, nadgarstek, dlon i trzy krotkie, podkurczone palce
      V3 bark=v(s*3.8,8.7,0.1), kon=v(s*4.4,3.4,0.1); m.Czlon("reka"+S,"tulow",bark); var o=Wzdluz(kon,bark);
      m.Stos("reka"+S,K,bark,o,r(-5.1,1.2,.72,0,0,.7),r(-3.7,0.5,0.5),r(0.8,0.95,0.95));
      for(int i=-1;i<=1;i++){ V3 p=bark+o[1]*(-4.6)+o[0]*(i*.6)+o[2]*.45; var u=Wzdluz(p+(o[1]*(-1)+o[0]*(i*.3)+o[2]*(i==0?1.03:.33)).Unit(),p); m.Stos("palec"+S+i,K,p,u,r(-2,.38,0,0,0,.3),r(0,.32,.5)); }
      // ---- noga: biodro, cienka kosc, kostka i stopa
      V3 bio=v(s*1.6,4.6,0.3); m.Czlon("noga"+S,null,bio);
      m.Stos("noga"+S,K,bio,Model.Osie(0,0,0),r(-3.8,0.8,0.8),r(-2.0,0.5,0.5),r(0.5,0.75,0.75));
      m.Stos("stopa"+S,K,v(s*1.7,0,1.3),WPRZOD,r(0,.85,.75,0,0,.75),r(3.4,1.2,.45,0,0,.45)); }

    // ---- chod: kaczy, drobne kroki, tulow i glowa kolysza sie na boki, raczki wyciagniete do gracza
    m.Ruch("chod",0.7,true);
    foreach(int s in new[]{1,-1}){ string S=s>0?"P":"L"; double f=s>0?0:0.5; Action<string,double,double,double,double> q=(n,t,x,y,z)=>m.Klucz(n,(t+f)%1,x,y,z);
      q("noga"+S,0,26,0,2*s); q("noga"+S,0.5,-26,0,2*s); q("noga"+S,0.75,4,0,16*s);
      q("reka"+S,0.25,108,-12*s,6*s); q("reka"+S,0.75,86,-12*s,6*s); }
    m.Klucz("tulow",0.25,-6,0,-8); m.Klucz("tulow",0.75,-6,0,8); m.Klucz("glowa",0.32,13,0,-6); m.Klucz("glowa",0.82,13,0,6);
    m.Klucz("biodra",0.25,.4,0,0); m.Klucz("biodra",0.75,-.4,0,0);

    // ---- atak: odchyla sie, skacze do przodu i gryzie wielka glowa (twarz caly czas do gracza), rece leca w gore
    m.Ruch("atak",0.75,false);
    foreach(int s in new[]{1,-1}){ string S=s>0?"P":"L"; Action<double,double,double,double> q=(t,x,y,z)=>m.Klucz("reka"+S,t,x,y,z);
      q(0,97,-12*s,6*s); q(0.28,-35,0,25*s); q(0.44,10,0,122*s); q(0.52,10,0,108*s); q(0.66,20,0,100*s); q(1,97,-12*s,6*s); }
    m.Klucz("tulow",0,-6,0,0); m.Klucz("tulow",0.28,20,0,0); m.Klucz("tulow",0.5,-30,0,0); m.Klucz("tulow",0.64,-26,0,0); m.Klucz("tulow",1,-6,0,0);
    m.Klucz("glowa",0,13,0,0); m.Klucz("glowa",0.28,16,0,0); m.Klucz("glowa",0.42,26,0,0); m.Klucz("glowa",0.5,20,0,0); m.Klucz("glowa",0.6,2,0,0); m.Klucz("glowa",0.74,14,0,0); m.Klucz("glowa",1,13,0,0);
    m.Klucz("nogaP",0,14,0,2); m.Klucz("nogaP",0.28,20,0,4); m.Klucz("nogaP",0.5,-30,0,6); m.Klucz("nogaP",0.72,20,0,2); m.Klucz("nogaP",1,14,0,2);
    m.Klucz("nogaL",0,-14,0,-2); m.Klucz("nogaL",0.28,-10,0,-4); m.Klucz("nogaL",0.5,-40,0,-6); m.Klucz("nogaL",0.72,-14,0,-2); m.Klucz("nogaL",1,-14,0,-2);
    m.Klucz("biodra",0,0,0,0); m.Klucz("biodra",0.28,0,0,2); m.Klucz("biodra",0.42,0,3,-3); m.Klucz("biodra",0.55,0,1,-6); m.Klucz("biodra",0.7,0,0,-5); m.Klucz("biodra",1,0,0,0);
    m.Buduj(); return m; }
}
