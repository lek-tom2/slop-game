// 3. przygarbiony wojownik: rogaty zardzewialy helm, naramienniki, miecz i okragla drewniana tarcza; 12 ruchomych czlonow, chod i atak
public static class SzkieletWojownik {
  const int K=0,ZE=1,DR=2,SZ=3,SK=4,ST=5,CI=6; // kosc, zelazo, drewno, szmata, skora, stal, cien
  static V3 v(double x,double y,double z){return new V3(x,y,z);} static double[] r(params double[] a){return a;}
  static Color H(string s){ return ColorTranslator.FromHtml(s); }
  static Color H(int a,string s){ var c=H(s); return Color.FromArgb(a,c.R,c.G,c.B); }
  static Color[] Rampa(params string[] s){ var o=new Color[7]; for(int i=0;i<7;i++) o[i]=H(s[i]); return o; }

  static void Kolory(Model m){
    m.Palety[ZE]=Rampa("#1D2127","#2A3037","#3B434B","#4C555E","#5B656E","#6B757D","#7E8990");
    m.ProgRdzy=9; // rdza z szumu wylaczona: kilka spokojnych plam malowanych recznie (litery p, o, O)
    m.Palety[SZ]=Rampa("#2A0F12","#431719","#581D1F","#6C2425","#7F2C2A","#8F3630","#9E433A");
    m.Palety.Add(Rampa("#2A3037","#3B434B","#5B656E","#6B757D","#7E8990","#8A959B","#9AA5A9"));   // 5 stal
    m.Palety.Add(Rampa("#151114","#151114","#1A1517","#1A1517","#1F191B","#1F191B","#1F191B"));   // 6 cien
    m.Pal['D']=H("#1A1517"); m.Pal['g']=H("#C4F8F4");
    m.Pal['T']=H(150,"#FFFAE6"); m.Pal['k']=H(140,"#32262A"); m.Pal['c']=H(90,"#36282A");
    m.Pal['w']=H("#6E4D30"); m.Pal['W']=H("#7C5937"); m.Pal['v']=H("#5F4229"); m.Pal['q']=H("#2C1D14"); m.Pal['x']=H("#A3804F");
    m.Pal['z']=H("#86692F"); m.Pal['Z']=H("#A88A48"); m.Pal['e']=H("#B4BFC1"); m.Pal['u']=H("#97A2A7"); m.Pal['n']=H("#7E8990"); m.Pal['m']=H("#5B656E"); m.Pal['i']=H("#3B434B"); m.Pal['p']=H("#855539"); m.Pal['o']=H("#734831"); m.Pal['O']=H("#502F21"); }

  // obrecz wokol dolu osmiobocznej bryly: dwa ostatnie rzedy pikseli, nity co drugi piksel
  static void Obrecz(Model m,Bryla b){ for(int k=0;k<8;k++){ int y=(int)Math.Round(b.V[1,k]),w=b.Bok[k].W; string a="",c=""; for(int x=0;x<w;x++){ a+=(w-1-2*x)%4==0?"u":"n"; c+="m"; } m.Wzor(b.Nazwa,k,0,y,a,c); } }

  static void Plama(Model m,string n,int bok,int x,int y,params string[] w){ m.Wzor(n,bok,x,y,w); }

  public static Model Zrob(){ var m=new Model{Nazwa="Wojownik",Plik="szkielet3",Ziarno=80,AW=128}; Kolory(m); var E=Model.Osie(0,0,0);

    // ------------------------------------------------------------ tulow
    m.Czlon("tulow",null,v(0,12.0,0.4));
    m.Stos("miednica",K,v(0,9.9,0.5),E,r(0,1.6,1.4),r(2.4,3.3,1.9));
    m.Stos("pas",SK,v(0,11.9,0.5),E,r(0,3.7,2.3),r(1.3,3.6,2.2)); m.Pusto("pas"); m.Wzor("pas",0,3,0,"zZ","zz");
    V3 sp=v(0,7.8,2.45).Unit(), st=v(0,8.0,-0.35).Unit(), ex=v(1,0,0);
    m.Stos("szmataP",SZ,v(0,4.6,-3.8),new[]{ex,sp,ex.Cross(sp)},r(0,0,0,0,.5),r(2.0,1.5,.2),r(8.0,1.8,.3)); m.Stos("szmataT",SZ,v(0,4.4,2.6),new[]{ex,st,ex.Cross(st)},r(0,0,0,0,-.6),r(2.2,1.8,.2),r(8.2,2.0,.3));
    m.Kosc("ledzwie",K,v(0,12.6,1.2),v(0,15.6,1.5),1.8,1.8,1.8,1.8);
    m.Stos("cien",CI,v(0,15.2,0.4),E,r(0,2.8,1.7),r(5.4,3.7,1.15));
    m.Stos("obojczyk",K,v(0,20.3,0.3),E,r(0,5.8,1.5),r(1.0,5.6,1.3));
    m.Stos("zebro1",K,v(0,18.45,0.3),E,r(0,4.5,2.6),r(1.0,4.6,2.5)); m.Stos("zebro2",K,v(0,16.6,0.3),E,r(0,4.2,2.7),r(1.0,4.4,2.7)); m.Stos("zebro3",K,v(0,14.75,0.3),E,r(0,3.2,2.3),r(1.0,3.5,2.4));
    foreach(var z in new[]{"zebro1","zebro2","zebro3","obojczyk"}) foreach(var b in m.B) if(b.Nazwa==z) b.Jasnosc=0.22;
    V3 mo=v(0,4.7,0.85).Unit(); m.Stos("mostek",K,v(0,16.1,-2.85),new[]{ex,mo,ex.Cross(mo)},r(0,.55,0),r(4.8,1.0,.55)).Jasnosc=0.2;
    m.Kosc("grzbiet",K,v(0,14.4,3.0),v(0,20.1,2.95),1.4,1.2,1.7,1.2).Jasnosc=0.1; m.Kosc("szyja",K,v(0,19.4,2.9),v(0,24.8,-2.4),2.3,2.1,0,0);

    // ------------------------------------------------------------ glowa
    V3 c0=v(0,22.0,-1.6); m.Czlon("glowa","tulow",v(0,22.0,-0.2)); Func<double,double,double,V3> C=(x,y,z)=>c0+v(x,y,z);
    m.Stos("czaszka",K,c0,E,r(-0.6,2.7,0,0,0,0.2),r(2.5,4.6,4.6,1.7,0,.5),r(7.0,4.9,4.8,1.7,0,.5));
    m.Wzor("czaszka",0,0,0,"DDDDDDD","DDDDDDD","DggDggD","DDDDDDD","DDDDDDD","DDDDDDD"); foreach(int k in new[]{1,7}) m.Wzor("czaszka",k,0,0,"DDD","DDD","DDD","DDD","DDD");
    m.Stos("czaszkaS",K,c0,E,r(0.4,2.4,2.0,0,0,-3.1),r(2.1,2.5,2.0,0,0,-3.1),r(3.4,3.15,1.9,0,0,-3.1)); m.Wzor("czaszkaS",0,0,0,"...D...",".......","TkTkTkT"); m.Wzor("czaszka",4,3,2,"..k","..k",".kk",".k.","k..");
    m.Stos("zuchwa",K,C(0,-1.5,-3.0),Model.Osie(-6,0,0),r(0,1.6,1.9),r(2.4,2.1,1.9)); for(int k=0;k<4;k++) m.Wzor("zuchwa",k,0,0,"DDDDDD");
    var G=Model.Osie(-7,0,0); // helm odchylony: czolo wyzej (widac oczy), kark nizej
    Obrecz(m,m.Stos("helm",ZE,c0,G,r(5.7,5.6,5.6,1.8,0,-.3),r(7.7,5.5,5.5,1.75,0,-.3),r(10.7,4.1,4.3,1.3,0,-.3),r(12.6,0,2.4,0,0,-.3)));
    m.Stos("grzebien",ST,c0,G,r(7.6,.6,5.8,0,0,-.3),r(11.0,.6,4.8,0,0,-.3),r(13.3,.45,2.6,0,0,-.3));
    m.Kosc("nosal",ST,C(0,3.2,-5.6),C(0,8.2,-5.2),0,0,2.2,1.0);
    foreach(int s in new[]{1,-1}) m.Kosc("policzek"+(s>0?"P":"L"),ZE,C(3.7*s,-0.8,-2.7),C(4.3*s,6.6,-3.2),2.0,.7,3.5,.7,v(.5,0,.866*s));
    m.Stos("rogL",K,C(-4.6,8.3,0.2),new[]{v(.5,.866,0),v(-.866,.5,0),v(0,0,1)},r(0,1.25,1.25),r(2.7,.95,.95,0,.3),r(5.8,0,0,0,2.2));
    m.Stos("rogP",K,C(4.6,8.3,0.2),new[]{v(.5,-.866,0),v(.866,.5,0),v(0,0,1)},r(0,1.25,1.25),r(1.9,1.05,1.05,0,-.2),r(3.0,0,0,0,-1.0,.4));

    Plama(m,"policzekP",0,0,5,"oo..","ooo.","Oo..");
    Plama(m,"helm",0,6,4,".o","oo"); Plama(m,"helm",7,0,3,"oo.","opo","ooO","ooO");                                      // z przodu nad lewym okiem
    Plama(m,"helm",4,5,3,".oo","opo","oOo"); Plama(m,"helm",3,0,3,"o..","ooo","oOp","ooo"); Plama(m,"helm",2,0,5,"o..","oo.","oOo"); // z tylu po prawej
    Plama(m,"helm",2,3,8,"oo","O.");                                                                                          // zaciek pod zlamanym rogiem
    foreach(int k in new[]{0,4}) Plama(m,"helm",k,3,0,"ii","ii","ii","ii","ii","ii");


    // ------------------------------------------------------------ rece i nogi: konce kosci w stawie zamyka graniasta galka
    foreach(int s in new[]{1,-1}){ string S=s>0?"P":"L"; Action<string,V3,double,double> galka=(n,o,w,h)=>m.Stos(n,K,o+v(0,-h,0),E,r(0,0,0),r(h,w,w),r(2*h,0,0));
      m.Czlon("ramie"+S,"tulow",v(6.4*s,20.7,0.3));
      m.Kosc("ramie"+S,K,v(7.2*s,15.0,0.3),v(6.5*s,22.6,0.3),1.5,1.5,0,0);
      var N=Model.Osie(0,0,-14*s); V3 nb=v(6.7*s,19.0,0.3); m.Stos("naramiennik"+S,ZE,nb,N,r(1.0,2.7,2.9),r(3.7,1.2,1.6)); m.Stos("nadstawka"+S,ZE,nb,N,r(-0.9,2.3,2.5),r(1.4,2.2,2.4));
      for(int k=0;k<4;k++){ m.Wzor("naramiennik"+S,k,0,2,"nnnnnn"); if(k%2==1) m.Wzor("naramiennik"+S,k,0,3,"nnnnnn"); }
      if(s>0){ Plama(m,"naramiennikP",1,2,0,"oo.","opo"); Plama(m,"nadstawkaP",0,0,0,"oo.","oop","Oo."); } else Plama(m,"naramiennikL",2,2,0,"oo","po");
      m.Czlon("przedramie"+S,"ramie"+S,v(7.2*s,15.0,0.3)); galka("lokiec"+S,v(7.2*s,15.0,0.3),1.35,1.8);
      if(s>0){ m.Stos("przedramieP",K,v(7.4,9.8,0.3),new[]{v(1,0,0),v(0,1,0),v(0,0,1)},r(0,1.35,1.6),r(1.1,.62,.62),r(5.2,.95,.9,0,-.2)); for(int i=-1;i<=1;i++) m.Stos("palec"+i,K,v(7.4,7.6,0.3+i*1.15),E,r(0,1.3,.42),r(2.3,1.3,.42)); }
      else { m.Kosc("przedramieL",K,v(-7.4,7.9,0.3),v(-7.2,15.0,0.3),0,0,1.9,1.8).Jasnosc=0.25; m.Stos("dlonL",K,v(-7.4,7.6,0.3),E,r(0,1.5,1.3),r(2.9,.75,.7)).Jasnosc=0.25; foreach(int k in new[]{-1,0,2}) m.Wzor("dlonL",k,1,k<0?0:1,"c","c","c"); }
      m.Czlon("udo"+S,null,v(2.8*s,11.2,0.5)); m.Kosc("udo"+S,K,v(2.9*s,6.0,0.3),v(2.3*s,12.2,0.5),1.4,1.4,2.1,2.1);
      m.Czlon("golen"+S,"udo"+S,v(2.9*s,6.0,0.3)); galka("kolano"+S,v(2.9*s,6.0,0.3),1.4,1.9);
      m.Kosc("golen"+S,K,v(3.0*s,1.0,0.5),v(2.9*s,5.8,0.3),1.4,1.4,1.7,1.7); m.Stos("stopa"+S,K,v(3.0*s,0,-0.4),E,r(0,1.7,2.3),r(1.6,1.0,1.3,0,0,.8)); m.Wzor("stopa"+S,0,s>0?1:0,1,"k.k","k.k"); }

    // ------------------------------------------------------------ miecz: w pozycji neutralnej ostrze patrzy do przodu
    V3 gr=v(7.4,8.8,0.3); m.Czlon("miecz","przedramieP",gr); var M=new[]{v(1,0,0),v(0,0,-1),v(0,1,0)};
    m.Stos("rekojesc",SK,gr,M,r(-2.6,.55,.55),r(2.0,.55,.55)); m.Stos("glowica",SK,gr,M,r(-3.9,0,0),r(-2.3,1.0,1.0)); foreach(int k in new[]{-2,0,1,2,3}) m.Wzor("glowica",k,0,0,"zz","zz","zz");
    m.Stos("jelec",SK,gr,M,r(1.9,2.7,.8),r(3.0,2.7,.8)); for(int i=-2;i<4;i++) m.Wzor("jelec",i,0,0,"zzzzzz","zzzzzz");
    m.Stos("ostrze",ST,gr,M,r(2.8,1.5,.45),r(13.2,1.35,.4),r(16.2,0,0)); foreach(int k in new[]{0,2}) for(int j=0;j<14;j++) m.Wzor("ostrze",k,0,j,"e.e"); foreach(int k in new[]{0,2}) { m.Wzor("ostrze",k,k==0?0:2,4,"o","o"); m.Wzor("ostrze",k,1,11,"oo","oO"); }

    // ------------------------------------------------------------ tarcza: w pozycji neutralnej na zewnatrz lewego przedramienia, wierzchem do -X
    V3 tr=v(-7.4,8.8,0.3); m.Czlon("tarcza","przedramieL",tr); var R=new[]{v(0,1,0),v(-1,0,0),v(0,0,1)}; V3 t0=tr+v(-1.6,0,0);
    m.Stos("tarcza",ZE,t0,R,r(0,5.4,5.4,3.16),r(1.3,4.5,4.5,2.64)); for(int k=0;k<8;k++) m.Wzor("tarcza",k,0,0,k==3?"noooo":"nnunn",k==3?"oOOOm":"mmmmm");
    m.Wzor("tarcza",-2,0,0,"wwqWWWqvv","wwqWWwqvv","wvqWWwqvv","wvqWWWqwv","wwqWWWqwv","qwqwWWqvv","xqwwWWqvv","wxqWWWqvv","wwqWWWqvv");
    m.Wzor("tarcza",-1,1,1,"wwqvvvqww","wwqvvvqww","wwqvvvqww","wwqvvvqww","wwqvvvqww","wwqvvvqww","wwqvvvqww","wwqvvvqww","wwqvvvqww");
    m.Stos("umbo",ST,t0,R,r(1.0,1.9,1.9,1.11),r(2.6,0,0,0));
    m.Kosc("uchwyt",SK,tr+v(-1.2,-4.4,0),tr+v(-1.2,4.4,0),0.9,1.0,0.9,1.0);

    // ------------------------------------------------------------ chod: ciezki marsz za tarcza
    m.Ruch("chod",1.1,true);
    foreach(int s in new[]{1,-1}){ string S=s>0?"P":"L"; double f=s>0?0:0.5; Action<string,double,double,double,double> q=(c,t,x,y,z)=>m.Klucz(c,(t+f)%1,x,y,z);
      double[] ct={0,.08,.15,.25,.35,.42,.50,.58,.67,.75,.83,.92}, cu={32,33,19,0,-9,-15,-18,-9,12,33,41,38}, cg={-17,-33,-19,-1,-1,-1,-42,-68,-81,-78,-55,-32};
      for(int i=0;i<ct.Length;i++){ q("udo"+S,ct[i],cu[i],0,0); q("golen"+S,ct[i],cg[i],0,0); } }
    m.Klucz("tulow",0.10,-24,7,4); m.Klucz("tulow",0.34,-17,1,1); m.Klucz("tulow",0.60,-24,-7,-4); m.Klucz("tulow",0.84,-17,-1,-1);
    m.Klucz("glowa",0.14,22,-6,-4); m.Klucz("glowa",0.38,15,0,-1); m.Klucz("glowa",0.64,22,6,4); m.Klucz("glowa",0.88,15,0,1);
    m.Klucz("biodra",0.25,0.7,0,0); m.Klucz("biodra",0.75,-0.7,0,0);
    m.Klucz("ramieP",0.05,-13,0,9); m.Klucz("ramieP",0.55,1,0,9); m.Klucz("przedramieP",0.12,101,0,0); m.Klucz("przedramieP",0.37,94,0,0); m.Klucz("przedramieP",0.62,99,0,0); m.Klucz("przedramieP",0.87,92,0,0); m.Klucz("miecz",0,14,-8,0);
    m.Klucz("ramieL",0.12,60,-20,-6); m.Klucz("ramieL",0.37,53,-20,-6); m.Klucz("ramieL",0.62,59,-20,-6); m.Klucz("ramieL",0.87,52,-20,-6); m.Klucz("przedramieL",0,62,0,0); m.Klucz("tarcza",0,0,0,70);

    // ------------------------------------------------------------ atak: zamach nad glowa (chwila bezruchu), ostrze poziomo w t = 0.5, dociecie do ziemi, powrot; tulow prowadzi, potem ramie, lokiec i nadgarstek
    m.Ruch("atak",0.8,false);
    m.Klucz("tulow",0,-20,0,0); m.Klucz("tulow",0.24,9,-24,3); m.Klucz("tulow",0.33,8,-25,3); m.Klucz("tulow",0.52,-37,20,-3); m.Klucz("tulow",0.66,-34,17,-2); m.Klucz("tulow",1,-20,0,0);
    m.Klucz("glowa",0,18,0,0); m.Klucz("glowa",0.24,-2,18,0); m.Klucz("glowa",0.33,-1,18,0); m.Klucz("glowa",0.52,31,-16,2); m.Klucz("glowa",0.66,28,-13,1); m.Klucz("glowa",1,18,0,0);
    m.Klucz("ramieP",0,-6,0,9); m.Klucz("ramieP",0.25,138,0,16); m.Klucz("ramieP",0.34,143,0,16); m.Klucz("ramieP",0.55,58,0,-6); m.Klucz("ramieP",0.68,50,0,-5); m.Klucz("ramieP",1,-6,0,9);
    m.Klucz("przedramieP",0,97,0,0); m.Klucz("przedramieP",0.25,46,0,0); m.Klucz("przedramieP",0.35,42,0,0); m.Klucz("przedramieP",0.56,6,0,0); m.Klucz("przedramieP",0.68,12,0,0); m.Klucz("przedramieP",1,97,0,0);
    m.Klucz("miecz",0,14,-8,0); m.Klucz("miecz",0.25,-48,0,0); m.Klucz("miecz",0.36,-52,0,0); m.Klucz("miecz",0.57,-49,0,0); m.Klucz("miecz",0.68,-46,0,0); m.Klucz("miecz",1,14,-8,0);
    m.Klucz("ramieL",0,56,-20,-6); m.Klucz("ramieL",0.25,30,-6,-26); m.Klucz("ramieL",0.34,30,-6,-26); m.Klucz("ramieL",0.55,8,-24,-28); m.Klucz("ramieL",0.68,12,-24,-24); m.Klucz("ramieL",1,56,-20,-6); m.Klucz("przedramieL",0,62,0,0); m.Klucz("tarcza",0,0,0,70);
    m.Klucz("udoP",0,-8,0,0); m.Klucz("udoP",0.3,4,0,0); m.Klucz("udoP",0.51,-22,0,0); m.Klucz("udoP",0.68,-22,0,0); m.Klucz("udoP",1,-8,0,0);
    m.Klucz("golenP",0,-50,0,0); m.Klucz("golenP",0.3,-56,0,0); m.Klucz("golenP",0.51,-39,0,0); m.Klucz("golenP",0.68,-39,0,0); m.Klucz("golenP",1,-50,0,0);
    m.Klucz("udoL",0,18,0,0); m.Klucz("udoL",0.3,30,0,0); m.Klucz("udoL",0.42,46,0,0); m.Klucz("udoL",0.51,34,0,0); m.Klucz("udoL",0.68,34,0,0); m.Klucz("udoL",0.84,44,0,0); m.Klucz("udoL",1,18,0,0);
    m.Klucz("golenL",0,-18,0,0); m.Klucz("golenL",0.3,-38,0,0); m.Klucz("golenL",0.42,-48,0,0); m.Klucz("golenL",0.51,-34,0,0); m.Klucz("golenL",0.68,-34,0,0); m.Klucz("golenL",0.84,-46,0,0); m.Klucz("golenL",1,-18,0,0);
    m.Klucz("biodra",0,0,0,0); m.Klucz("biodra",0.3,0,0,1.6); m.Klucz("biodra",0.51,0,0,-3.0); m.Klucz("biodra",0.68,0,0,-3.0); m.Klucz("biodra",1,0,0,0);
    m.Buduj(); return m; }
}
