// 1. chudy, wysoki, jedna reka uniesiona do ciosu, druga siega po gracza; miedzy zebrami jest pusto.
// Bryly i tekstura dokladnie jak w pierwszej prezentacji (kopie\szkielety_v1), tylko podzielone na ruchome czlony.
// Pozycja neutralna to poza z tamtego obrazka: chod w chwili 0 wyglada wlasnie tak.
public static class SzkieletKlasyczny {
  const int K=0; static V3 v(double x,double y,double z){return new V3(x,y,z);} static double[] r(params double[] a){return a;}
  static Color H(string s){ return ColorTranslator.FromHtml(s); }
  // noga kluczowana katami od pionu (w przod plus): T = udo, S = golen; odejmujemy katy, ktore sa juz w bryle
  static void Noga(Model m,string S,double t,double T,double G){ double T0=S=="P"?30:1,G0=S=="P"?-7:-41; m.Klucz("udo"+S,t,T-T0,0,0); m.Klucz("golen"+S,t,(G-T)-(G0-T0),0,0); }

  // najkrotszy obrot kierunku a na kierunek b
  static Ram Obroc(V3 a,V3 b){ a=a.Unit(); b=b.Unit(); V3 o=a.Cross(b); return o.Dl()<1e-6?Ram.Jeden():TorCzlonu.Os(o.Unit(),Math.Atan2(o.Dl(),a.Dot(b))); }
  // katy barku i lokcia, przy ktorych lokiec idzie w strone "lok", a dlon w strone "cel" (wszystko w ukladzie tulowia)
  static void Siegnij(V3 bark,V3 lok0,V3 dlon0,V3 lok,V3 cel,out double[] ramie,out double[] przed){ var a=Obroc(lok0-bark,lok-bark); V3 gdzie=bark+a.Kier(lok0-bark); var b=Obroc(dlon0-lok0,TorCzlonu.Odw(a).Kier(cel-gdzie)); ramie=TorCzlonu.Katy(a); przed=TorCzlonu.Katy(b); }

  public static Model Zrob(){ var m=new Model{Nazwa="Klasyczny",Plik="szkielet1",Ziarno=0};
    m.Pal['D']=H("#1D1719"); m.Pal['G']=H("#E0603A"); m.Pal['g']=H("#F6B25A"); m.Pal['T']=Color.FromArgb(150,255,250,230); m.Pal['t']=H("#2A2122"); m.Pal['k']=H("#5A4C45");
    V3 t0=v(0,13.2,0.9); var tors=Model.Osie(12,0,0); Func<double,double,double,V3> P=(s,f,x)=>t0+tors[1]*s-tors[2]*f+tors[0]*x;
    m.Czlon("tulow",null,v(0,12.6,.8));
    m.Stos("miednica",K,v(0,11.1,0.6),Model.Osie(4,0,0),r(0,1.9,1.3),r(2.6,3.4,1.8));
    m.Kosc("kregoslup",K,v(0,13,0.9),P(10.6,0.2,0),1.7,1.7,1.5,1.5);
    m.Stos("zebro1",K,P(1.6,1.1,0),tors,r(0,2.5,1.9),r(1.1,2.9,2.0));
    m.Stos("zebro3",K,P(5.8,1.5,0),tors,r(0,3.9,2.5),r(1.1,4.0,2.5));
    m.Stos("obojczyk",K,P(7.9,1.0,0),tors,r(0,4.6,2.1),r(1.3,4.6,1.7)); foreach(var z in new[]{"zebro1","zebro3","obojczyk"}) m.Pusto(z);
    m.Kosc("mostek",K,P(2.4,3.6,0),P(8.8,2.9,0),1.1,0.7,1.5,0.7);
    // srodkowe zebro w dwoch polowkach: lewa siedzi w tulowiu, prawa to trzy czlony (tyl, bok, przod), ktore szkielet wyrywa razem i rzuca,
    // a potem odrastaja z kregoslupa. Kazda polowka to luk z trzech listew; razem wygladaja z zewnatrz jak pelna bryla r(0,3.4,2.3),r(1.1,3.7,2.4)
    V3 zo=P(3.7,1.4,0); Func<double,double,double,V3> Zb=(x,y,z)=>zo+tors[0]*x+tors[1]*y+tors[2]*z;
    Action<int,int> prosta=(s,f)=>{ string n="zebro2"+(f>0?"t":"p")+(s>0?"P":"L"); m.Stos(n,K,zo,tors,r(0,1.7,.5,0,1.7*s,1.8*f),r(1.1,1.85,.5,0,1.85*s,1.9*f)); m.Wzor(n,f>0?0:2,(f>0)==(s>0)?1:0,0,"DDD","DDD"); };
    Action<int> boczna=s=>{ string n="zebro2b"+(s>0?"P":"L"); m.Stos(n,K,zo,tors,r(0,.5,1.3,0,2.9*s,0),r(1.1,.5,1.4,0,3.2*s,0)); m.Wzor(n,s>0?3:1,0,0,"DDDDDDDD","DDDDDDDD"); };
    prosta(-1,1); prosta(-1,-1); boczna(-1); V3 rogT=Zb(3.05,.55,1.7),rogP=Zb(3.05,.55,-1.7);
    m.Czlon("zebro","tulow",Zb(0,.55,1.85)); prosta(1,1); m.Czlon("zebroBok","zebro",rogT); boczna(1); m.Czlon("zebroPrzod","zebroBok",rogP); prosta(1,-1);
    m.Czlon("glowa","tulow",P(10.2,.3,0));
    var g=Model.Osie(-3,-8,5); V3 c0=P(10.7,1.7,0); Func<double,double,double,V3> C=(x,y,z)=>c0+g[0]*x+g[1]*y+g[2]*z;
    m.Stos("czaszka",K,c0,g,r(0,3.1,3.4,.7,0,-.5),r(2.6,4.7,4.5,1.2),r(6.6,4.9,4.8,1.4),r(9,3.2,3.1,1,0,.2));
    m.Stos("zuchwa",K,C(0,-2.5,-0.9),Model.Osie(9,-8,5),r(0,2.1,2.1),r(1.9,2.5,2.5));
    m.Wzor("czaszka",0,0,4,".DD.DD.",".Dg.gD.",".DG.GD.","...D...",".......",".tTtTt.");
    m.Wzor("zuchwa",0,0,0,"TtTtT"); m.Wzor("czaszka",0,4,0,"..","k.","kk");
    V3 bp=P(8.4,0.9,5.0),bl=P(8.4,0.9,-5.0);
    m.Czlon("ramieP","tulow",bp); m.Kosc("ramieP",K,bp,v(8.9,18.8,-2.6),2.0,2.0,1.5,1.5);
    m.Czlon("przedramieP","ramieP",v(8.9,18.7,-2.5)); m.Kosc("przedramieP",K,v(8.9,18.2,-2.4),v(9.6,23.0,-5.4),2.1,2.1,1.4,1.4); m.Szpony("dlonP",v(9.6,22.7,-5.2),v(9.7,24.8,-6.6),v(0.05,0.55,-0.85),3.6);
    m.Czlon("ramieL","tulow",bl); m.Kosc("ramieL",K,bl,v(-8.0,17.2,-2.8),2.0,2.0,1.5,1.5);
    m.Czlon("przedramieL","ramieL",v(-8.05,17.1,-2.6)); m.Kosc("przedramieL",K,v(-8.1,16.9,-2.4),v(-7.6,18.6,-7.8),2.1,2.1,1.4,1.4); m.Szpony("dlonL",v(-7.6,18.5,-7.5),v(-7.4,19.8,-9.7),v(0.05,0.30,-0.95),3.6);
    m.Czlon("udoP",null,v(2.1,12.2,.7)); m.Kosc("udoP",K,v(2.1,12.2,0.7),v(2.4,6.8,-2.4),2.1,2.1,1.6,1.6);
    m.Czlon("golenP","udoP",v(2.4,7.1,-2.4)); m.Kosc("goleP",K,v(2.4,7.5,-2.5),v(2.4,1.0,-1.7),2.3,2.3,1.5,1.5); m.Stos("stopaP",K,v(2.4,0,-2.9),Model.Osie(0,-6,0),r(0,1.4,2.4),r(1.4,1.1,1.8,0,0,.5));
    m.Czlon("udoL",null,v(-2.1,12.2,.7)); m.Kosc("udoL",K,v(-2.1,12.2,0.7),v(-2.5,6.8,0.6),2.1,2.1,1.6,1.6);
    m.Czlon("golenL","udoL",v(-2.5,7.1,.5)); m.Kosc("goleL",K,v(-2.5,7.5,0.2),v(-2.5,2.4,4.6),2.3,2.3,1.5,1.5); m.Stos("stopaL",K,v(-2.5,0.9,3.6),Model.Osie(28,6,0),r(0,1.4,2.4),r(1.4,1.1,1.8,0,0,.5));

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
