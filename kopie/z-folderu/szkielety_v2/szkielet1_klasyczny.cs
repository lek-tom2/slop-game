// 1. chudy, wysoki, skrada sie z uniesionym szponem, druga reka siega po gracza; miedzy zebrami jest pusto
public static class SzkieletKlasyczny {
  const int K=0; static V3 v(double x,double y,double z){return new V3(x,y,z);} static double[] r(params double[] a){return a;}
  static Color H(string s){ return ColorTranslator.FromHtml(s); }
  static Color A(int a,int r,int g,int b){ return Color.FromArgb(a,r,g,b); }
  // osie obrocone o kat wokol wlasnej osi X: dodatni kat pochyla czubek do przodu (-Z)
  static V3[] Pochyl(V3[] g,double st){ double a=st*Math.PI/180; V3 y=g[1]*Math.Cos(a)-g[2]*Math.Sin(a); return new[]{g[0],y,g[0].Cross(y)}; }
  static V3[] Wzdluz(V3 y,V3 bok){ V3 x=(bok-y*bok.Dot(y)).Unit(); return new[]{x,y,x.Cross(y)}; }
  // zgiety palec z 8 trojkatow: nasada ukryta w dloni, gruba kostka, ostry koniec; bok = kierunek wzdluz rzedu palcow
  static void Palec(Model m,string n,V3 a,V3 b,V3 c,double w,V3 bok){ var o=Wzdluz((c-a).Unit(),bok); V3 d=b-a;
    m.Stos(n,K,a,o,r(0,0,0),r(d.Dot(o[1]),w/2,w/2,0,d.Dot(o[0]),d.Dot(o[2])),r((c-a).Dl(),0,0)); }
  // dluga kosc: cienki koniec w a, zamknieta jasna kostka stawu wokol b; gladka = sciana bez cienia rzuconego w pozie neutralnej (np. przez wiszaca dlon)
  static void Gnat(Model m,string n,V3 a,V3 b,double cienko,double grubo,int gladka){ var o=Wzdluz((b-a).Unit(),v(1,0,0)); double l=(b-a).Dl(); var g=m.Stos(n,K,a,o,r(0,cienko/2,cienko/2),r(l,grubo/2,grubo/2),r(l+.5,0,0)); for(int k=0;k<4;k++){ char c=k==gladka?'n':'.'; Farba(m,g,k,(x,y,z)=>y>l-.1?'l':c); } }
  // maluje sciane wedlug miejsca na bryle: f dostaje srodek kazdego piksela we wspolrzednych bryly i oddaje litere palety
  static void Farba(Model m,Bryla b,int k,Func<double,double,double,char> f){ var o=b.Sciana(k); var w=new string[o.H];
    for(int j=0;j<o.H;j++){ var s=new char[o.W]; double h=j+.5; int q=b.R.Length-2; while(q>0&&h>b.V[q,k]) q--; double t=Math.Min(1,(h-b.V[q+1,k])/(b.V[q,k]-b.V[q+1,k])), od=b.Odl(q+1,k)*(1-t)+b.Odl(q,k)*t, y=b.R[q+1][0]*(1-t)+b.R[q][0]*t;
      for(int i=0;i<o.W;i++){ V3 p=b.Nk(k)*od+b.T(k)*(i+.5-o.W/2.0+b.MidU[k]); s[i]=f(p.X,y,p.Z); } w[j]=new string(s); } m.Wzor(b.Nazwa,k,0,0,w); }

  static void Glowa(Model m,V3 c0,V3[] g){ Func<double,double,double,V3> C=(x,y,z)=>c0+g[0]*x+g[1]*y+g[2]*z;
    var cz=m.Stos("czaszka",K,c0,g,r(-.1,2.5,2.5,0,0,.5),r(4.0,4.6,4.35,1.35,0,.8),r(6.75,3.8,3.8,1.25,0,.8),r(8.2,1.75,1.9,0,0,.9));
    foreach(int k in new[]{0,1,7}) Farba(m,cz,k,(x,y,z)=>{ double a=Math.Abs(x); if(y>4.45) return y<6.7?'n':'.'; if(y<.9||z>-2.65) return '.'; if(a>1.5&&a<2.5) return y>2.5?(y<3.6?'g':'D'):y>1.5?'G':'D'; return 'D'; });
    // luk policzkowy to zgiety klin od nosa do ucha, galaz zuchwy konczy sie krawedzia na boku czaszki: nie widac ich koncow
    foreach(int s in new[]{1,-1}){ string n=s>0?"P":"L";
      var b=m.Kosc("brew"+n,K,C(4.0*s,5.2,-2.75),C(-.2*s,3.95,-4.4),1.1,1.2,1.4,1.8,g[1]); b.Jasnosc=.08; for(int k=0;k<4;k++) m.Wzor(b.Nazwa,k,0,0,"ll");
      Palec(m,"jarzmo"+n,C(.8*s,.6,-3.7),C(3.25*s,.95,-2.5),C(3.45*s,1.9,.3),1.2,g[1]);
      m.Kosc("galaz"+n,K,C(3.15*s,.8,.2),C(1.4*s,-4.1,-2.6),0,1.9,.9,1.4,g[0]); }
    var sz=m.Stos("szczeka",K,c0,g,r(-1.2,2.2,1.5,0,0,-3.1),r(.5,1.8,1.4,0,0,-3.2),r(3.7,.55,.9,0,0,-3.7));
    var ga=m.Stos("gardlo",K,c0,g,r(-4.4,1.6,.7,0,0,-2.3),r(.6,2.45,1.0,0,0,-2.0)); ga.Jasnosc=-.6; for(int k=0;k<4;k++) Farba(m,ga,k,(x,y,z)=>'D');
    var j=Pochyl(g,20); m.Stos("zuchwa",K,C(0,-5.1,-2.5),j,r(0,1.6,1.0),r(1.9,2.2,1.4));
    m.Wzor("szczeka",0,0,0,".....",".....","..D..",".cDc.","TtTtT"); foreach(int k in new[]{1,3}) Farba(m,sz,k,(x,y,z)=>y>1.9?'D':y>0?'n':((int)(z+20))%2==0?'T':'t');
    m.Wzor("zuchwa",0,0,0,"TtTtT"); m.Wzor("zuchwa",1,0,0,"tTt"); m.Wzor("zuchwa",3,0,0,"tTt"); m.Wzor("zuchwa",-2,0,0,"TtTtT","tDDDt","DDDDD"); }

  public static Model Zrob(){ var m=new Model{Nazwa="Klasyczny",Plik="szkielet1",Ziarno=0};
    m.Pal['D']=H("#1D1719"); m.Pal['G']=H("#FF6A38"); m.Pal['g']=H("#FFD070"); m.Pal['T']=A(150,255,250,230); // oczodoly, zar w oczach, zeby
    m.Pal['t']=A(196,50,36,38); m.Pal['c']=A(94,54,40,42); m.Pal['n']=A(0,56,42,44); m.Pal['l']=A(66,255,250,226); // te same odcienie co kosc: bardzo ciemny, ciemny, zwykly, jasny
    var pr=Model.Osie(0,0,0); int[] strony={1,-1};
    // ---- tulow
    m.Czlon("tulow",null,v(0,12.6,.6));
    var kr=m.Stos("kregoslup",K,v(0,12.75,2.0),Pochyl(pr,5),r(0,.9,0),r(7.6,.85,.8,0,0,.8),r(15.6,.5,.5)); for(int k=0;k<4;k++) Farba(m,kr,k,(x,y,z)=>((int)(y+20))%2==0?'c':'.');
    // obrecz z 12 trojkatow: romb, ktory z przodu opada; ja = jasnosc
    Action<string,double,double,double,double,double> Z=(n,y,h,z,p,ja)=>{ m.Stos(n,K,v(0,y,z-h*.97),Model.Osie(p,0,0),r(0,h*.95,h*.95,h*.95),r(1.0,h,h,h)).Jasnosc=ja; m.Pusto(n); };
    Z("miednica",11.9,1.75,2.2,4,-.14); foreach(int s in strony){ string S=s>0?"P":"L"; m.Stos("biodro"+S,K,v(1.5*s,12.1,1.0),Model.Osie(-10,24*s,-18*s),r(0,.8,0),r(2.9,1.5,1.0)); }
    Z("zebro1",17.1,2.5,2.4,14,.1); Z("zebro2",19.6,3.0,2.7,14,.1); Z("zebro3",22.0,2.8,2.15,14,.1);
    m.Kosc("mostek",K,v(0,23.2,-3.35),v(0,18.3,-2.85),1.9,1.0,0,0);
    foreach(int s in strony){ string S=s>0?"P":"L";
      m.Kosc("obojczyk"+S,K,v(.2*s,22.6,-3.1),v(4.7*s,23.3,.1),1.0,0,1.0,1.0,v(0,1,0));
      m.Stos("lopatka"+S,K,v(1.6*s,19.1,2.0),Model.Osie(0,-14*s,-10*s),r(0,0,0),r(3.9,1.5,.5)); }
    // ---- glowa
    m.Czlon("glowa","tulow",v(0,27.0,.6)); Glowa(m,v(0,28.1,-.8),pr);
    foreach(int s in strony){ string S=s>0?"P":"L"; V3 ba=v(5.0*s,23.0,.4),lo=v(5.8*s,18.0,.5),na=v(6.6*s,13.0,.5),bi=v(2.2*s,12.4,.6),ko=v(2.3*s,7.0,.5);
      // dlon skrecona o 40 stopni: palce zginaja sie w strone p (do tylu i do ciala), ich rzad biegnie wzdluz q; po podniesieniu reki szpon patrzy na gracza
      double c4=Math.Cos(40*Math.PI/180),s4=Math.Sin(40*Math.PI/180); V3 p=v(-s*s4,0,c4),q=v(c4,0,s*s4); double fi=32*Math.PI/180; V3 h=v(0,-Math.Cos(fi),0)+p*Math.Sin(fi),w=p*Math.Cos(fi)+v(0,Math.Sin(fi),0),d=na+h*2.3;
      // ---- reka
      m.Czlon("ramie"+S,"tulow",ba); Gnat(m,"ramie"+S,lo+(ba-lo)*.045,ba,1.0,2.0,-1);
      m.Czlon("przedramie"+S,"ramie"+S,lo); Gnat(m,"przedramie"+S,na+(lo-na)*.042,lo,.66,2.0,-1); m.Kosc("dlon"+S,K,na-h*.5,d,1.0,1.0,2.6,1.0,q);
      for(int i=-1;i<=1;i++){ double e=i==0?.5:0; Palec(m,"palec"+S+i,d+q*(i*.7)-h*1.0,d+q*(i*1.5)+h*(1.5+e),d+q*(i*2.4)+h*(2.45+e)+w*1.8,1.0,q); }
      Palec(m,"kciuk"+S,na+h*.5,d-q*(2.1*s)-h*.9+w*.5,d-q*(2.4*s)+h*.5+w*1.0,1.0,q);
      // ---- noga
      m.Czlon("udo"+S,null,bi); Gnat(m,"udo"+S,ko+v(0,-.1,0),bi,1.0,2.0,s>0?1:3);
      m.Czlon("golen"+S,"udo"+S,ko); Gnat(m,"golen"+S,v(2.3*s,1.2,.9),ko,1.0,2.0,-1);
      m.Kosc("stopa"+S,K,v(2.3*s,.7,2.0),v(2.5*s,.3,-2.95),1.6,1.4,2.6,.6); m.Wzor("stopa"+S,0,0,0,".t.",".t."); m.Wzor("stopa"+S,2,0,0,".t.",".t."); }

    // dlonie troche jasniejsze: szpon ma byc widoczny z daleka
    foreach(var b in m.B) if(b.Nazwa.StartsWith("dlon")||b.Nazwa.StartsWith("palec")||b.Nazwa.StartsWith("kciuk")) b.Jasnosc=.1;

    m.Ruch("chod",1.1,true);
    foreach(int s in strony){ string S=s>0?"P":"L"; double f=s>0?0:0.5; Action<string,double,double,double,double> q=(c,t,x,y,z)=>m.Klucz(c,(t+f)%1,x,y,z);
      q("udo"+S,0,44,0,0); q("udo"+S,0.5,-14,0,0); q("udo"+S,0.75,30,0,0);
      q("golen"+S,0,-22,0,0); q("golen"+S,0.15,-30,0,0); q("golen"+S,0.5,-34,0,0); q("golen"+S,0.70,-78,0,0); q("golen"+S,0.9,-34,0,0); }
    m.Klucz("tulow",0,-25,-8,0); m.Klucz("tulow",0.25,-28,0,-4); m.Klucz("tulow",0.5,-25,8,0); m.Klucz("tulow",0.75,-28,0,4); m.Klucz("biodra",0.25,.45,0,0); m.Klucz("biodra",0.75,-.45,0,0);
    m.Klucz("glowa",0,21,6,0); m.Klucz("glowa",0.25,25,0,5); m.Klucz("glowa",0.5,21,-6,0); m.Klucz("glowa",0.75,25,0,-5);
    m.Klucz("ramieP",0,158,4,34); m.Klucz("ramieP",0.5,167,0,33); m.Klucz("przedramieP",0,84,0,0); m.Klucz("przedramieP",0.5,74,0,0);
    m.Klucz("ramieL",0,90,14,6); m.Klucz("ramieL",0.5,80,6,6); m.Klucz("przedramieL",0,30,0,0); m.Klucz("przedramieL",0.5,40,0,0);

    m.Ruch("atak",0.75,false);
    m.Klucz("ramieP",0,162,0,34); m.Klucz("ramieP",0.3,188,0,36); m.Klucz("ramieP",0.5,100,20,-5); m.Klucz("ramieP",0.65,58,36,-12); m.Klucz("ramieP",1,162,0,34);
    m.Klucz("przedramieP",0,79,0,0); m.Klucz("przedramieP",0.3,34,0,0); m.Klucz("przedramieP",0.5,12,0,0); m.Klucz("przedramieP",0.65,22,0,0); m.Klucz("przedramieP",1,79,0,0);
    m.Klucz("ramieL",0,85,10,6); m.Klucz("ramieL",0.3,66,14,3); m.Klucz("ramieL",0.5,-24,0,-5); m.Klucz("ramieL",1,85,10,6); m.Klucz("przedramieL",0,35,0,0); m.Klucz("przedramieL",0.3,16,0,0); m.Klucz("przedramieL",0.5,56,0,0); m.Klucz("przedramieL",1,35,0,0);
    m.Klucz("tulow",0,-26,0,0); m.Klucz("tulow",0.3,7,-22,6); m.Klucz("tulow",0.5,-38,24,0); m.Klucz("tulow",0.65,-38,30,0); m.Klucz("tulow",1,-26,0,0);
    m.Klucz("glowa",0,22,0,0); m.Klucz("glowa",0.3,1,20,-5); m.Klucz("glowa",0.5,32,-18,0); m.Klucz("glowa",0.65,32,-22,0); m.Klucz("glowa",1,22,0,0);
    m.Klucz("udoP",0,-12,0,0); m.Klucz("udoP",0.5,-26,0,0); m.Klucz("udoP",1,-12,0,0); m.Klucz("golenP",0,-30,0,0); m.Klucz("golenP",0.5,-16,0,0); m.Klucz("golenP",1,-30,0,0);
    m.Klucz("udoL",0,34,0,0); m.Klucz("udoL",0.5,52,0,0); m.Klucz("udoL",1,34,0,0); m.Klucz("golenL",0,-30,0,0); m.Klucz("golenL",0.5,-50,0,0); m.Klucz("golenL",1,-30,0,0);
    m.Klucz("biodra",0,0,0,0); m.Klucz("biodra",0.3,0,0,1.6); m.Klucz("biodra",0.5,0,0,-3.6); m.Klucz("biodra",1,0,0,0);
    m.Buduj(); return m; }
}
