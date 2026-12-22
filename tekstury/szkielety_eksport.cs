
// Zapis modelu z ruchomymi czlonami: jedna siatka, kazdy czlon ma wlasna kosc (Bone). Kosc glowna "biodra" stoi miedzy stopami, nic do niej nie jest przyczepione.
public static class Eksport {
  static readonly CultureInfo c=CultureInfo.InvariantCulture; static string L(double q){ return Math.Round(q,3).ToString("0.###",c); }
  static string Skroc(string s){ var o=new StringBuilder(); for(int i=0;i<s.Length;){ int j=i; while(j<s.Length&&s[j]==s[i]) j++; if(j-i>1) o.Append(j-i); o.Append(s[i]); i=j; } return o.ToString(); } // aaaaabbbc = 5a3bc
  // opis do wklejenia w Studio; liczby maja sumy kontrolne, bo wklejanie dlugich wierszy robi literowki
  public static string Luau(Model m){ var s=new StringBuilder(); var jest=new HashSet<string>(); foreach(var t in m.T) jest.Add(m.B.IndexOf(t.Br)+":"+t.Nr); double suma=0; var l=new List<string>(); Action<double> d=q=>{ q=Math.Round(q,3); suma+=Math.Round(q*1000); l.Add(q.ToString("0.###",c)); };
    s.Append("return { nazwa = \""+m.Nazwa+"\", W = "+m.AW+", H = "+m.AH+", baza = { "+m.Baza.R+", "+m.Baza.G+", "+m.Baza.B+" }, czlony = {\n");
    foreach(var k in m.Cz){ l.Clear(); d(k.Os.X);d(k.Os.Y);d(k.Os.Z); s.Append("{\""+k.Nazwa+"\","+(k.Rodzic+1)+","+string.Join(",",l)+"},"); } s.Append("\n}, sumaCzlonow = "+suma.ToString("0",c)+", bryly = {\n");
    for(int n=0;n<m.B.Count;n++){ var b=m.B[n]; suma=0; l.Clear(); foreach(var q in new[]{b.O,b.X,b.Y}){ d(q.X);d(q.Y);d(q.Z); } s.Append("{{"+string.Join(",",l)+"},{");
      for(int i=0;i<b.R.Length;i++){ l.Clear(); int ile=b.R[i][5]!=0?6:b.R[i][4]!=0?5:b.N==8?4:3; for(int j=0;j<ile;j++) d(b.R[i][j]); s.Append((i>0?",":"")+"{"+string.Join(",",l)+"}"); } l.Clear();
      foreach(var o in b.Bok){ d(o.AX);d(o.AY); } d(b.Dol.AX);d(b.Dol.AY);d(b.Gora.AX);d(b.Gora.AY); s.Append("},{"+string.Join(",",l)+"},{"); l.Clear();
      int razem=b.N*(b.R.Length-1)*2+(b.N-2)*2; for(int i=1;i<=razem;i++) if(!jest.Contains(n+":"+i)) d(i); s.Append(string.Join(",",l)+"},"+suma.ToString("0",c)+","+(b.Cz+1)+"},\n"); }
    s.Append("}, ruchy = {\n"); foreach(var r in m.Ruchy.Values){ suma=0; l.Clear(); foreach(double q in r.Dy) d(q); s.Append(r.Nazwa+" = { czas = "+L(r.Czas)+", petla = "+(r.Petla?"true":"false")+", dy = {"+string.Join(",",l)+"},\nklucze = {");
      foreach(var p in r.K){ s.Append(" "+p.Key+" = {"); foreach(var q in p.Value){ l.Clear(); d(q.Key); foreach(double x in q.Value) d(x); s.Append("{"+string.Join(",",l)+"},"); } s.Append("},"); } s.Append(" }"); if(r.Tory.Count>0){ s.Append(", puszcza = "+L(r.Puszcza)+",\ntory = {"); foreach(var p in r.Tory){ s.Append(" "+p.Key+" = {"); foreach(var q in p.Value.K){ l.Clear(); d(q.O.X);d(q.O.Y);d(q.O.Z); foreach(double x in TorCzlonu.Katy(q)) d(x); s.Append("{"+string.Join(",",l)+"},"); } s.Append("},"); } s.Append(" }"); }
      
s.Append(", suma = "+suma.ToString("0",c)+" },\n"); }
    // gdzie po ruchu jest punkt (1,2,3) pikseli od stawu kazdego czlonu: porownanie liczenia w Luau z tym tutaj
    s.Append("}, proba = {\n"); foreach(var r in m.Ruchy.Values) foreach(double t in new[]{0.3,0.55}){ l.Clear(); var o=m.Poza(r.Nazwa,t); for(int i=0;i<o.Length;i++){ var p=o[i].P(m.Cz[i].Os+new V3(1,2,3)); l.Add(L(p.X));l.Add(L(p.Y));l.Add(L(p.Z)); } s.Append("{\""+r.Nazwa+"\","+L(t)+",{"+string.Join(",",l)+"}},\n"); }
    var pal=new Dictionary<int,char>(); const string zn="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ!#$%&*+-/="; int my=0; foreach(var t in m.T) my=Math.Max(my,t.Ob.AY+t.Ob.H); var w=new StringBuilder(); var sum=new List<string>();
    for(int y=0;y<my;y++){ int mx=0; foreach(var t in m.T) if(y>=t.Ob.AY&&y<t.Ob.AY+t.Ob.H) mx=Math.Max(mx,t.Ob.AX+t.Ob.W); var wi=new StringBuilder(); int su=0; for(int x=0;x<mx;x++){ int k=m.Tex[x,y].ToArgb(); if(!pal.ContainsKey(k)) pal[k]=zn[pal.Count]; wi.Append(pal[k]); su=(su+(x+1)*(int)pal[k])%99991; } w.Append("\""+Skroc(wi.ToString())+"\",\n"); sum.Add(su.ToString()); }
    s.Append("}, paleta = {"); foreach(var p in pal){ var k=Color.FromArgb(p.Key); s.Append(" [\""+p.Value+"\"] = 0x"+k.R.ToString("X2")+k.G.ToString("X2")+k.B.ToString("X2")+k.A.ToString("X2")+","); }
    s.Append(" }, sumy = {"+string.Join(",",sum)+"}, wiersze = {\n"+w+"} }\n"); return s.ToString(); }
  // to samo jako .glb do wgrania: jedna siatka (kazdy trojkat ma wlasne rogi, wiec cieniowanie jest plaskie), skora i kosci; stopy w punkcie 0, od razu w studsach
  static string W3(V3 p){ return string.Format(c,"[{0:R},{1:R},{2:R}]",(float)p.X,(float)p.Y,(float)p.Z); }
  public static void Glb(Model m,string plik,double skala){ int n=m.T.Count*3,kosci=m.Cz.Count+1; if(n>65535||kosci>255) throw new Exception("za duzo rogow albo kosci"); var ms=new MemoryStream(); var w=new BinaryWriter(ms); var wid=new List<string>(); var acc=new List<string>(); int pocz=0; var lo=new V3(9e9,9e9,9e9); var hi=new V3(-9e9,-9e9,-9e9);
    Action<int,int,string,string> koniec=(typ,ile,rodzaj,dod)=>{ int dl=(int)ms.Length-pocz; while(ms.Length%4!=0) w.Write((byte)0); wid.Add("{\"buffer\":0,\"byteOffset\":"+pocz+",\"byteLength\":"+dl+"}"); acc.Add("{\"bufferView\":"+(wid.Count-1)+",\"componentType\":"+typ+",\"count\":"+ile+",\"type\":\""+rodzaj+"\""+dod+"}"); pocz=(int)ms.Length; };
    foreach(var t in m.T) foreach(var q in new[]{t.A,t.B,t.C}){ var p=q*skala; p=new V3((float)p.X,(float)p.Y,(float)p.Z); w.Write((float)p.X);w.Write((float)p.Y);w.Write((float)p.Z); lo=new V3(Math.Min(lo.X,p.X),Math.Min(lo.Y,p.Y),Math.Min(lo.Z,p.Z)); hi=new V3(Math.Max(hi.X,p.X),Math.Max(hi.Y,p.Y),Math.Max(hi.Z,p.Z)); } koniec(5126,n,"VEC3",",\"min\":"+W3(lo)+",\"max\":"+W3(hi));
    foreach(var t in m.T) for(int i=0;i<3;i++){ w.Write((float)t.N.X);w.Write((float)t.N.Y);w.Write((float)t.N.Z); } koniec(5126,n,"VEC3","");
    foreach(var t in m.T) foreach(double u in t.UV) w.Write((float)u); koniec(5126,n,"VEC2","");
    foreach(var t in m.T) for(int i=0;i<3;i++) w.Write(new byte[]{(byte)(t.Br.Cz+1),0,0,0}); koniec(5121,n,"VEC4","");
    foreach(var t in m.T) for(int i=0;i<3;i++){ w.Write(1f);w.Write(0f);w.Write(0f);w.Write(0f); } koniec(5126,n,"VEC4","");
    for(int i=0;i<kosci;i++){ V3 p=i==0?new V3(0,0,0):m.Cz[i-1].Os*-skala; foreach(double q in new[]{1,0,0,0,0,1,0,0,0,0,1,0,p.X,p.Y,p.Z,1}) w.Write((float)q); } koniec(5126,kosci,"MAT4","");
    for(int i=0;i<n;i++) w.Write((ushort)i); koniec(5123,n,"SCALAR","");
    var nody=new List<string>{"{\"name\":\""+m.Nazwa+"\",\"mesh\":0,\"skin\":0}"}; var jo=new List<string>(); for(int i=0;i<kosci;i++){ jo.Add((i+1).ToString()); var dz=new List<string>(); for(int j=0;j<m.Cz.Count;j++) if(m.Cz[j].Rodzic==i-1) dz.Add((j+2).ToString()); V3 os=i==0?new V3(0,0,0):(m.Cz[i-1].Os-(m.Cz[i-1].Rodzic<0?new V3(0,0,0):m.Cz[m.Cz[i-1].Rodzic].Os))*skala; nody.Add("{\"name\":\""+(i==0?"biodra":m.Cz[i-1].Nazwa)+"\",\"translation\":"+W3(os)+(dz.Count>0?",\"children\":["+string.Join(",",dz)+"]":"")+"}"); }
    string js="{\"asset\":{\"version\":\"2.0\"},\"scene\":0,\"scenes\":[{\"nodes\":[0,1]}],\"nodes\":["+string.Join(",",nody)+"],\"meshes\":[{\"name\":\""+m.Nazwa+"\",\"primitives\":[{\"attributes\":{\"POSITION\":0,\"NORMAL\":1,\"TEXCOORD_0\":2,\"JOINTS_0\":3,\"WEIGHTS_0\":4},\"indices\":6}]}],\"skins\":[{\"inverseBindMatrices\":5,\"skeleton\":1,\"joints\":["+string.Join(",",jo)+"]}],\"accessors\":["+string.Join(",",acc)+"],\"bufferViews\":["+string.Join(",",wid)+"],\"buffers\":[{\"byteLength\":"+ms.Length+"}]}";
    var j2=new List<byte>(Encoding.ASCII.GetBytes(js)); while(j2.Count%4!=0) j2.Add(32); var bin=ms.ToArray();
    using(var o=new BinaryWriter(File.Create(plik))){ o.Write(0x46546C67u); o.Write(2u); o.Write((uint)(28+j2.Count+bin.Length)); o.Write((uint)j2.Count); o.Write(0x4E4F534Au); o.Write(j2.ToArray()); o.Write((uint)bin.Length); o.Write(0x004E4942u); o.Write(bin); } }
}
