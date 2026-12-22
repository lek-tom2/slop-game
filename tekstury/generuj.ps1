# Rysuje bezszwowe tekstury 32x32 o duzych pikselach (powiekszone do 1024x1024 bez rozmycia):
# miekkie plamy kilku bliskich, przygaszonych odcieni. Potem sklada podglad.
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging;
public static class Pix {
  const int N=32;
  static int W(int a,int m){ return ((a%m)+m)%m; }
  // szum bez szwow: siatka gx na gy punktow, gladkie przejscia
  static double[,] Szum(int seed,int gx,int gy){
    var r=new Random(seed); var p=new double[gx,gy]; for(int i=0;i<gx;i++)for(int j=0;j<gy;j++)p[i,j]=r.NextDouble();
    var o=new double[N,N];
    for(int x=0;x<N;x++)for(int y=0;y<N;y++){ double u=(double)x*gx/N,v=(double)y*gy/N; int a=(int)u,b=(int)v; double s=u-a,t=v-b; s=s*s*(3-2*s); t=t*t*(3-2*t);
      double q=p[a,b]*(1-s)+p[W(a+1,gx),b]*s, w=p[a,W(b+1,gy)]*(1-s)+p[W(a+1,gx),W(b+1,gy)]*s; o[x,y]=q*(1-t)+w*t; }
    return o; }
  static double[,] Suma(double[] wagi, params double[][,] s){
    var o=new double[N,N]; double lo=9,hi=-9;
    for(int x=0;x<N;x++)for(int y=0;y<N;y++){ for(int k=0;k<s.Length;k++)o[x,y]+=wagi[k]*s[k][x,y]; lo=Math.Min(lo,o[x,y]); hi=Math.Max(hi,o[x,y]); }
    for(int x=0;x<N;x++)for(int y=0;y<N;y++)o[x,y]=(o[x,y]-lo)/(hi-lo); return o; }
  static void Save(Func<int,int,Color> c,string path){ int S=32;
    using(var b=new Bitmap(N*S,N*S,PixelFormat.Format24bppRgb)){ using(var g=Graphics.FromImage(b)) for(int x=0;x<N;x++)for(int y=0;y<N;y++) using(var br=new SolidBrush(c(x,y))) g.FillRectangle(br,x*S,y*S,S,S); b.Save(path,ImageFormat.Png);} }
  static Color Z(string[] pal,double v){ return ColorTranslator.FromHtml(pal[Math.Min(pal.Length-1,(int)(v*pal.Length))]); }
  public static void Trawa(string path){
    var v=Suma(new[]{0.6,0.8,0.4},Szum(3,4,5),Szum(8,8,16),Szum(21,32,32));
    var pal=new[]{"#2F4E2A","#32532B","#36582C","#3A5D2D","#3F622E","#46672F","#506D32"};
    Save((x,y)=>Z(pal,v[x,y]),path); }
  public static void Kamien(string path,bool szary){
    var v=Suma(new[]{1.0,0.6,0.18},Szum(5,4,3),Szum(14,11,6),Szum(31,32,32));
    var pal=szary?new[]{"#47433F","#4C4843","#514D47","#56524B","#5C574F","#625D54"}:new[]{"#6A5D40","#716445","#786A49","#80714E","#887953","#918159"};
    Save((x,y)=>Z(pal,v[x,y]),path); }
  // ruiny: duze cegly 16x8, cienka fuga, odcien na cegle i lekkie plamy
  public static void Ruiny(string path){
    var v=Suma(new[]{1.0,0.5},Szum(9,8,8),Szum(17,32,32)); var r=new Random(4); var t=new double[4,2]; for(int i=0;i<4;i++)for(int j=0;j<2;j++)t[i,j]=r.NextDouble();
    var pal=new[]{"#5B554F","#635D56","#6C655D","#756E65","#7E776D"};
    Save((x,y)=>{ int k=y/8,yy=y%8,xx=W(x+(k%2)*8,N); int m=xx/16; xx%=16;
      if(yy==7||xx==15) return ColorTranslator.FromHtml("#3D3835");
      double q=0.5*t[k,m]+0.5*v[x,y]; if(yy==0) q+=0.22; if(yy==6) q-=0.2; return Z(pal,Math.Max(0,Math.Min(0.999,q))); },path); }
  // liscie: mocniejszy kontrast niz reszta, ciemne granatowo-zielone i jasne oliwkowe plamy (jak na zdjeciu od Tomka)
  public static void Liscie(string path){
    var v=Suma(new[]{0.7,0.8,0.4},Szum(41,5,6),Szum(44,10,13),Szum(47,32,32));
    var pal=new[]{"#1E3029","#1E3029","#24392B","#2E4730","#3D5833","#4F6838","#66793F","#7F8B4A","#959B58"};
    Save((x,y)=>Z(pal,v[x,y]),path); }
  // podglad: liscie teraz (kamien z oliwkowym odcieniem z Ozdob) obok nowej tekstury
  public static void PodgladLisci(string d){
    using(var b=new Bitmap(1100,600)) using(var g=Graphics.FromImage(b)) using(var fo=new Font("Segoe UI",20,FontStyle.Bold)){
      g.InterpolationMode=System.Drawing.Drawing2D.InterpolationMode.NearestNeighbor; g.PixelOffsetMode=System.Drawing.Drawing2D.PixelOffsetMode.Half; g.Clear(Color.FromArgb(18,19,24));
      g.DrawString("Li\u015bcie teraz",fo,Brushes.White,16,16); g.DrawString("Nowa tekstura li\u015bci",fo,Brushes.White,556,16);
      var m=new ColorMatrix(); m.Matrix00=0.62f; m.Matrix11=0.92f; m.Matrix22=0.58f; var ia=new ImageAttributes(); ia.SetColorMatrix(m);
      for(int i=0;i<2;i++) using(var t=new Bitmap(d+"\\"+(i==0?"kamien_pixel":"liscie_pixel")+".png")) for(int x=0;x<2;x++)for(int y=0;y<2;y++)
        g.DrawImage(t,new Rectangle(20+i*540+x*256,68+y*256,256,256),0,0,t.Width,t.Height,GraphicsUnit.Pixel,i==0?ia:null);
      b.Save(d+"\\podglad_lisci.png",ImageFormat.Png);} }
  public static void Podglad(string d){
    string[] f={"trawa_pixel","kamien_pixel","mur_pixel","ruiny_pixel"}; string[] n={"Trawa","Kamie\u0144 (\u015bciany kafelk\u00f3w)","Mur na kra\u0144cach mapy","Rozwalone budowle"};
    using(var b=new Bitmap(2180,600)) using(var g=Graphics.FromImage(b)) using(var fo=new Font("Segoe UI",20,FontStyle.Bold)){
      g.InterpolationMode=System.Drawing.Drawing2D.InterpolationMode.NearestNeighbor; g.PixelOffsetMode=System.Drawing.Drawing2D.PixelOffsetMode.Half; g.Clear(Color.FromArgb(18,19,24));
      for(int i=0;i<4;i++){ int X=20+i*540; g.DrawString(n[i],fo,Brushes.White,X-4,16); using(var t=new Bitmap(d+"\\"+f[i]+".png")) for(int x=0;x<2;x++)for(int y=0;y<2;y++) g.DrawImage(t,new Rectangle(X+x*256,68+y*256,256,256)); }
      b.Save(d+"\\podglad_tekstur_4.png",ImageFormat.Png);} }
}
'@
[Pix]::Trawa("$PSScriptRoot\trawa_pixel.png")
[Pix]::Kamien("$PSScriptRoot\kamien_pixel.png", $false)
[Pix]::Kamien("$PSScriptRoot\mur_pixel.png", $true)
[Pix]::Ruiny("$PSScriptRoot\ruiny_pixel.png")
[Pix]::Podglad("$PSScriptRoot")
[Pix]::Liscie("$PSScriptRoot\liscie_pixel.png")
[Pix]::PodgladLisci("$PSScriptRoot")
