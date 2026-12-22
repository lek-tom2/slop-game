// Maly renderer tylko do ogladania modeli na dysku (slonce i trawa jak w grze). Nie jest czescia gry.
public class Tro { public V3 A,B,C,N; public double[] UV; public Color Kolor; public Color[,] Tex; }
public static class Podglad {
  public static void Postaw(List<Tro> l,Model m,double skala,V3 gdzie,double obrotStopnie){ double a=obrotStopnie*Math.PI/180,ca=Math.Cos(a),sa=Math.Sin(a); Func<V3,V3> o=p=>new V3(p.X*ca+p.Z*sa,p.Y,-p.X*sa+p.Z*ca);
    foreach(var t in m.T) l.Add(new Tro{A=o(t.A)*skala+gdzie,B=o(t.B)*skala+gdzie,C=o(t.C)*skala+gdzie,N=o(t.N),UV=t.UV,Tex=m.Tex,Kolor=m.Baza}); }
  public static void PostawRuch(List<Tro> l,Model m,double skala,V3 gdzie,double obrotStopnie,string ruch,double czas){ var ra=m.Poza(ruch,czas); double a=obrotStopnie*Math.PI/180,ca=Math.Cos(a),sa=Math.Sin(a); Func<V3,V3> o=p=>new V3(p.X*ca+p.Z*sa,p.Y,-p.X*sa+p.Z*ca);
    foreach(var t in m.T){ var r=ra[t.Br.Cz]; l.Add(new Tro{A=o(r.P(t.A))*skala+gdzie,B=o(r.P(t.B))*skala+gdzie,C=o(r.P(t.C))*skala+gdzie,N=o(r.Kier(t.N)),UV=t.UV,Tex=m.Tex,Kolor=m.Baza}); } }
  public static void Slime(List<Tro> l,string glb,string png,double szer,V3 gdzie,double obrotStopnie,Color kolor){ var b=File.ReadAllBytes(glb); int js=BitConverter.ToInt32(b,12),p=20+js+8; int n=(BitConverter.ToInt32(b,20+js))/34; while((n*34+3)/4*4>BitConverter.ToInt32(b,20+js)) n--; n=n/3*3;
    Color[,] tx=new Color[64,32]; using(var bm=new Bitmap(png)) for(int x=0;x<64;x++)for(int y=0;y<32;y++) tx[x,y]=bm.GetPixel(x*16+8,y*16+8);
    double a=obrotStopnie*Math.PI/180,ca=Math.Cos(a),sa=Math.Sin(a),s=szer/15.34; Func<V3,V3> o=q=>new V3(q.X*ca+q.Z*sa,q.Y,-q.X*sa+q.Z*ca);
    Func<int,V3> f=i=>new V3(BitConverter.ToSingle(b,p+i*4),BitConverter.ToSingle(b,p+i*4+4),BitConverter.ToSingle(b,p+i*4+8)); Func<int,float> u=i=>BitConverter.ToSingle(b,p+n*24+i*4);
    for(int i=0;i<n;i+=3){ V3 A=o(f(i*3)+new V3(0,5.45,0))*s+gdzie,B=o(f(i*3+3)+new V3(0,5.45,0))*s+gdzie,C=o(f(i*3+6)+new V3(0,5.45,0))*s+gdzie; l.Add(new Tro{A=A,B=B,C=C,N=(B-A).Cross(C-A).Unit(),Kolor=kolor,Tex=tx,UV=new double[]{u(i*2),u(i*2+1),u(i*2+2),u(i*2+3),u(i*2+4),u(i*2+5)}}); } }
  static double Lin(double c){ return Math.Pow(c/255,2.2); }
  static void Raster(V3[] p,int W,int Hh,double[] zb,int[] id,int nr){ double ar=(p[1].X-p[0].X)*(p[2].Y-p[0].Y)-(p[1].Y-p[0].Y)*(p[2].X-p[0].X); if(Math.Abs(ar)<1e-9) return; if(id!=null&&ar>0) return; // tylne sciany niewidoczne, jak w grze
    int x0=(int)Math.Max(0,Math.Floor(Math.Min(p[0].X,Math.Min(p[1].X,p[2].X)))), x1=(int)Math.Min(W-1,Math.Ceiling(Math.Max(p[0].X,Math.Max(p[1].X,p[2].X)))), y0=(int)Math.Max(0,Math.Floor(Math.Min(p[0].Y,Math.Min(p[1].Y,p[2].Y)))), y1=(int)Math.Min(Hh-1,Math.Ceiling(Math.Max(p[0].Y,Math.Max(p[1].Y,p[2].Y))));
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){ double px=x+0.5,py=y+0.5, b=((px-p[0].X)*(p[2].Y-p[0].Y)-(py-p[0].Y)*(p[2].X-p[0].X))/ar, c=((p[1].X-p[0].X)*(py-p[0].Y)-(p[1].Y-p[0].Y)*(px-p[0].X))/ar, a=1-b-c;
      if(a<-1e-7||b<-1e-7||c<-1e-7) continue; double z=a*p[0].Z+b*p[1].Z+c*p[2].Z; int i=y*W+x; if(z>zb[i]){ zb[i]=z; if(id!=null) id[i]=nr; } } }
  public static Bitmap Render(List<Tro> sc,int W0,int H0,V3 kam,V3 cel,double fov,string trawa,double zas,int AA){
    int W=W0*AA,Hh=H0*AA; V3 f=(cel-kam).Unit(), pr=f.Cross(new V3(0,1,0)).Unit(), g=pr.Cross(f); double sk=Hh/2/Math.Tan(fov*Math.PI/360);
    var zb=new double[W*Hh]; var id=new int[W*Hh]; for(int i=0;i<id.Length;i++) id[i]=-1;
    V3 sl=new V3(-0.558,0.7276,-0.3987), sx=sl.Cross(new V3(0,1,0)).Unit(), sy=sx.Cross(sl); const int SM=3000; var sb=new double[SM*SM]; for(int i=0;i<sb.Length;i++) sb[i]=-1e9;
    Func<V3,V3> naSl=p=>{ V3 q=p-cel; return new V3((q.Dot(sx)/zas+0.5)*SM,(q.Dot(sy)/zas+0.5)*SM,q.Dot(sl)); };
    for(int n=0;n<sc.Count;n++){ var t=sc[n]; V3[] w={t.A,t.B,t.C}; var e=new V3[3]; var m=new V3[3]; for(int i=0;i<3;i++){ V3 q=w[i]-kam; double z=q.Dot(f); e[i]=new V3(W/2+q.Dot(pr)*sk/z,Hh/2-q.Dot(g)*sk/z,1/z); m[i]=naSl(w[i]); }
      Raster(e,W,Hh,zb,id,n); Raster(m,SM,SM,sb,null,0); }
    var gr=new Color[32,32]; using(var b=new Bitmap(trawa)) for(int x=0;x<32;x++)for(int y=0;y<32;y++) gr[x,y]=b.GetPixel(x*32+16,y*32+16);
    var o=new double[W0*H0*3];
    Parallel.For(0,H0,Y=>{ for(int y=Y*AA;y<Y*AA+AA;y++)for(int x=0;x<W;x++){ V3 dir=(f+pr*((x+0.5-W/2)/sk)-g*((y+0.5-Hh/2)/sk)); int i=y*W+x; double cr,cg,cb; V3 P,Nn; bool niebo=false; double jas=1;
      double tg=dir.Y<-1e-6?-kam.Y/dir.Y:1e9, dl=zb[i]>0?1/zb[i]:1e9;
      if(dl<tg){ jas=1.65; var t=sc[id[i]]; P=kam+dir*dl; Nn=t.N; Color k=t.Kolor; cr=k.R;cg=k.G;cb=k.B;
        if(t.Tex!=null){ V3 e1=t.B-t.A,e2=t.C-t.A,q=P-t.A; double d00=e1.Dot(e1),d01=e1.Dot(e2),d11=e2.Dot(e2),d20=q.Dot(e1),d21=q.Dot(e2),dn=d00*d11-d01*d01, bb=(d11*d20-d01*d21)/dn, cc=(d00*d21-d01*d20)/dn, aa=1-bb-cc; int AW=t.Tex.GetLength(0),AH=t.Tex.GetLength(1);
          int tu=(int)((aa*t.UV[0]+bb*t.UV[2]+cc*t.UV[4])*AW), tv=(int)((aa*t.UV[1]+bb*t.UV[3]+cc*t.UV[5])*AH); Color c=t.Tex[Math.Max(0,Math.Min(AW-1,tu)),Math.Max(0,Math.Min(AH-1,tv))]; double al=c.A/255.0; cr=cr*(1-al)+c.R*al; cg=cg*(1-al)+c.G*al; cb=cb*(1-al)+c.B*al; } }
      else if(tg<1e8){ P=kam+dir*tg; Nn=new V3(0,1,0); int a=(int)Math.Floor(P.X/24*32),b=(int)Math.Floor(P.Z/24*32); Color c=gr[((a%32)+32)%32,((b%32)+32)%32]; cr=c.R;cg=c.G;cb=c.B; }
      else { P=kam; Nn=dir; niebo=true; double h=Math.Min(1,Math.Max(0,dir.Unit().Y*2.2)); cr=150-90*h;cg=190-60*h;cb=222-12*h; }
      double lr,lg,lb; if(niebo){ lr=Lin(cr);lg=Lin(cg);lb=Lin(cb); }
      else { double nl=Math.Max(0,Nn.Dot(sl)), cien=0; if(nl>0){ V3 q=naSl(P+Nn*0.04); int c0=0; for(int a=-2;a<=2;a++)for(int b=-2;b<=2;b++){ int sxx=(int)q.X+a*2,syy=(int)q.Y+b*2; if(sxx<0||syy<0||sxx>=SM||syy>=SM||sb[syy*SM+sxx]<q.Z+0.03) c0++; } cien=c0/25.0; }
        double am=0.40+0.14*Nn.Y, su=0.98*nl*cien; if(jas==1) jas=0.6; lr=jas*Lin(cr)*(am*0.92+su*1.05); lg=jas*Lin(cg)*(am*1.0+su); lb=jas*Lin(cb)*(am*1.18+su*0.92); double gl=(P-kam).Dot(f), mg=1-Math.Exp(-Math.Max(0,gl-14)/170); lr=lr*(1-mg)+Lin(150)*mg; lg=lg*(1-mg)+Lin(190)*mg; lb=lb*(1-mg)+Lin(222)*mg; }
      int j=(Y*W0+x/AA)*3; o[j]+=lr;o[j+1]+=lg;o[j+2]+=lb; } });
    var bm=new Bitmap(W0,H0,PixelFormat.Format24bppRgb); var bd=bm.LockBits(new Rectangle(0,0,W0,H0),ImageLockMode.WriteOnly,bm.PixelFormat); var buf=new byte[bd.Stride*H0];
    for(int y=0;y<H0;y++)for(int x=0;x<W0;x++) for(int c=0;c<3;c++) buf[y*bd.Stride+x*3+2-c]=(byte)Math.Max(0,Math.Min(255,255*Math.Pow(o[(y*W0+x)*3+c]/(AA*AA),1/2.2)));
    Marshal.Copy(buf,0,bd.Scan0,buf.Length); bm.UnlockBits(bd); return bm; }
}
