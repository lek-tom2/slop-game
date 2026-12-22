# Rysuje dwie bezszwowe tekstury skrzynki 32x32 w stylu terenu (duze piksele, miekkie plamy kilku bliskich,
# przygaszonych odcieni), powiekszone do 1024x1024 bez rozmycia: drewno_pixel.png i zloto_pixel.png.
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging;
public static class PixSkrzynka {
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
  static void Save(double[,] v,string[] pal,string path){ int S=32;
    using(var b=new Bitmap(N*S,N*S,PixelFormat.Format24bppRgb)){ using(var g=Graphics.FromImage(b)) for(int x=0;x<N;x++)for(int y=0;y<N;y++) using(var br=new SolidBrush(ColorTranslator.FromHtml(pal[Math.Min(pal.Length-1,(int)(v[x,y]*pal.Length))]))) g.FillRectangle(br,x*S,y*S,S,S); b.Save(path,ImageFormat.Png);} }
  // drewno: plamy wydluzone w poziomie (sloje)
  public static void Drewno(string path){
    Save(Suma(new[]{0.8,1.0,0.35},Szum(5,3,7),Szum(12,5,16),Szum(33,16,32)), new[]{"#54361F","#5F3E24","#6A4629","#754E2E","#805735","#8C623D"}, path); }
  // zloto: szerokie, spokojne plamy starego mosiadzu
  public static void Zloto(string path){
    Save(Suma(new[]{1.0,0.7,0.25},Szum(6,4,4),Szum(15,9,8),Szum(29,32,32)), new[]{"#8E6727","#9C742C","#AB8233","#BA913D","#C9A04A","#D9B35E"}, path); }
}
'@
[PixSkrzynka]::Drewno("$PSScriptRoot\drewno_pixel.png")
[PixSkrzynka]::Zloto("$PSScriptRoot\zloto_pixel.png")
