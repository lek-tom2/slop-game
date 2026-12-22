// 2. maly, z wielka glowa i duzymi oczami jak slime.
// Bryly i tekstura dokladnie jak w pierwszej prezentacji (kopie\szkielety_v1), tylko podzielone na ruchome czlony.
// Pozycja neutralna to poza z tamtego obrazka: chod w chwili 0 wyglada wlasnie tak.
public static class SzkieletGlowka {
  const int K=0; static V3 v(double x,double y,double z){return new V3(x,y,z);} static double[] r(params double[] a){return a;}
  static Color H(string s){ return ColorTranslator.FromHtml(s); }
  // T = noga, F = stopa, katy od pionu i od ziemi (w przod plus), Z = noga w bok; odejmujemy katy, ktore sa juz w bryle
  static void Noga(Model m,string S,double t,double T,double F,double Z){ double T0=S=="P"?24:-39,F0=S=="P"?0:-26,z=S=="P"?Z:-Z; m.Klucz("noga"+S,t,T-T0,0,z); m.Klucz("noga"+S+"stopa",t,(F-T)-(F0-T0),0,-z); }

  public static Model Zrob(){ var m=new Model{Nazwa="Glowka",Plik="szkielet2",Ziarno=40};
    m.Pal['D']=H("#1D1719"); m.Pal['d']=H("#3B2F2E"); m.Pal['g']=H("#F4F6E8"); m.Pal['T']=Color.FromArgb(150,255,250,230); m.Pal['t']=H("#2A2122"); m.Pal['k']=H("#5A4C45");
    m.Czlon("tulow",null,v(0,4.6,.4));
    m.Stos("miednica",K,v(0,3.6,0.3),Model.Osie(0,0,0),r(0,1.5,1.2),r(1.6,2.4,1.7));
    m.Stos("zebra",K,v(0,5.0,0.4),Model.Osie(5,0,0),r(0,1.9,1.5),r(2.4,2.9,2.1),r(5.2,2.5,1.8));
    m.Wzor("zebra",0,0,1,"DD..DD","......","DD..DD"); m.Wzor("zebra",1,0,1,"DDDDD",".....","DDDDD"); m.Wzor("zebra",3,0,1,"DDDDD",".....","DDDDD"); m.Wzor("zebra",2,0,1,"DD..DD","......","DD..DD");
    m.Czlon("glowa","tulow",v(0,10.0,.2)); var g=Model.Osie(0,0,-4); V3 c0=v(0,9.7,-0.5);
    m.Stos("czaszka",K,c0,g,r(0,4.4,4.2,1.2,0,-.3),r(3,6.6,6,2.1),r(8,6.9,6.3,2.4),r(11.2,5.3,4.9,2),r(12.6,2.8,2.6,1.1));
    m.Wzor("czaszka",0,0,6,".gDD.gDD.",".DDD.DDD.",".DDD.DDD.",".DDD.DDD.","....d....",".........","..tTtTt..");
    m.Wzor("czaszka",0,5,1,".k","k.",".k",".k");
    m.Czlon("rekaP","tulow",v(2.7,9.0,-.2)); m.Kosc("ramieP",K,v(2.7,9.0,-0.2),v(5.8,7.2,-1.8),1.7,1.7,1.7,1.7); m.Kosc("dlonP",K,v(5.6,7.0,-1.5),v(7.0,9.2,-5.4),1.9,1.9,2.4,1.5);
    m.Czlon("rekaL","tulow",v(-2.7,9.0,-.2)); m.Kosc("ramieL",K,v(-2.7,9.0,-0.2),v(-6.4,7.6,-1.4),1.7,1.7,1.7,1.7); m.Kosc("dlonL",K,v(-6.2,7.2,-1.3),v(-8.8,11.0,-3.2),1.9,1.9,2.4,1.5);
    m.Czlon("nogaP",null,v(1.5,4.6,.2)); m.Kosc("nogaP",K,v(1.5,4.6,0.2),v(1.9,0.8,-1.5),1.7,1.7,1.9,1.9);
    m.Czlon("nogaPstopa","nogaP",v(1.9,.9,-1.4)); m.Stos("stopaP",K,v(1.9,0,-2.2),Model.Osie(0,-8,0),r(0,1.5,2.1),r(1.4,1.2,1.6,0,0,.3));
    m.Czlon("nogaL",null,v(-1.5,4.6,.4)); m.Kosc("nogaL",K,v(-1.5,4.6,0.4),v(-1.9,1.9,2.6),1.7,1.7,1.9,1.9);
    m.Czlon("nogaLstopa","nogaL",v(-1.9,2.0,2.5)); m.Stos("stopaL",K,v(-1.9,0.8,2.2),Model.Osie(26,8,0),r(0,1.5,2.1),r(1.4,1.2,1.6,0,0,.3));

    // chod: kaczy, drobne kroki, tulow i glowa kolysza sie na boki
    m.Ruch("chod",0.7,true); Action<string,double,double,double,double> q=(c,t,x,y,z)=>m.Klucz(c,t,x,y,z);
    foreach(string S in new[]{"P","L"}){ double f=S=="P"?0:.5; Noga(m,S,f,24,0,0); Noga(m,S,(f+.25)%1,-5,0,0); Noga(m,S,(f+.5)%1,-39,-26,0); Noga(m,S,(f+.75)%1,-2,-8,16); }
    q("tulow",0,0,0,0); q("tulow",.25,0,0,-7); q("tulow",.5,0,0,0); q("tulow",.75,0,0,7);
    q("glowa",.07,0,0,0); q("glowa",.32,0,0,5); q("glowa",.57,0,0,0); q("glowa",.82,0,0,-5);
    q("rekaP",0,0,0,0); q("rekaP",.5,0,-10,18); q("rekaL",0,0,0,0); q("rekaL",.5,0,10,14);

    // atak: odchyla sie, skacze do przodu i gryzie wielka glowa, rece lapia gracza
    m.Ruch("atak",0.75,false);
    q("rekaP",0,0,0,0); q("rekaP",.28,0,-25,45); q("rekaP",.5,0,48,-4); q("rekaP",.64,0,48,-4); q("rekaP",1,0,0,0);
    q("rekaL",0,0,0,0); q("rekaL",.28,0,25,-30); q("rekaL",.5,0,-48,14); q("rekaL",.64,0,-48,14); q("rekaL",1,0,0,0);
    q("tulow",0,0,0,0); q("tulow",.28,18,0,0); q("tulow",.5,-28,0,0); q("tulow",.64,-24,0,0); q("tulow",1,0,0,0);
    q("glowa",0,0,0,0); q("glowa",.28,6,0,0); q("glowa",.42,16,0,0); q("glowa",.5,10,0,0); q("glowa",.6,-6,0,0); q("glowa",.74,4,0,0); q("glowa",1,0,0,0);
    Noga(m,"P",0,24,0,0); Noga(m,"P",.28,24,0,4); Noga(m,"P",.5,-26,-30,6); Noga(m,"P",.72,24,0,0); Noga(m,"P",1,24,0,0);
    Noga(m,"L",0,-39,-26,0); Noga(m,"L",.28,-20,-8,4); Noga(m,"L",.5,-46,-46,6); Noga(m,"L",.72,-39,-26,0); Noga(m,"L",1,-39,-26,0);
    q("biodra",0,0,0,0); q("biodra",.28,0,0,2); q("biodra",.42,0,3,-3); q("biodra",.55,0,1,-6); q("biodra",.7,0,0,-5); q("biodra",1,0,0,0);
    m.Buduj(); return m; }
}
