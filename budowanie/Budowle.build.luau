-- BUDOWLE Z SZAREJ CEGŁY (wzory Ruin*, Wieza*, MurObronny*, Przeslo* w Mapa.Wzory). Zapis, jak powstały bryły.
-- Bloki uruchamia się po kolei w edytorze (Edit), nigdy w Play. Pracują na roboczym folderze ServerStorage._KitWzory2
-- i podglądzie workspace._KitPodglad, nie na mapie. Ostatni blok wkłada gotowe bryły do Mapa.Wzory.
-- Stone Gate i Stone Circle z tego pliku to propozycja, której właściciel nie wybrał. W grze zostają stare.

-- KIT PROSTY: biblioteka (po uwagach Tomka: mniej zniszczen, nic nie wisi)
local SS=game:GetService("ServerStorage")
for _,n in {"_KitLib2","_KitWzory2"} do local s=SS:FindFirstChild(n) if s then s:Destroy() end end
for _,x in SS:GetChildren() do if x:IsA("WorldModel") and not x.Archivable and x.Name=="WorldModel" then x:Destroy() end end
local F=Instance.new("Folder") F.Name="_KitWzory2" F.Parent=SS
local M=Instance.new("ModuleScript") M.Name="_KitLib2"
M.Source=[==[
local SS=game:GetService("ServerStorage")
local D=Enum.CollisionFidelity.PreciseConvexDecomposition
local L={J=Color3.new(0.92,0.92,0.92),Z=Color3.new(0.8,0.8,0.82),C=Color3.new(0.38,0.38,0.42),PR=Color3.new(0.66,0.66,0.69),out={}}
local J,Z,C,PR=L.J,L.Z,L.C,L.PR
local function o(a,b,c) return CFrame.Angles(math.rad(a or 0),math.rad(b or 0),math.rad(c or 0)) end
L.o=o
local function ab(k) local c,s=k.cf,k.s/2 local r,u,l=c.RightVector,c.UpVector,c.LookVector local e=Vector3.new(math.abs(r.X)*s.X+math.abs(u.X)*s.Y+math.abs(l.X)*s.Z,math.abs(r.Y)*s.X+math.abs(u.Y)*s.Y+math.abs(l.Y)*s.Z,math.abs(r.Z)*s.X+math.abs(u.Z)*s.Y+math.abs(l.Z)*s.Z) return c.Position-e,c.Position+e end
-- siatka punktow co 0,2: kawalki bez polaczenia z ziemia
local function wiszace(B)
	local g=0.2 local mn,mx=Vector3.one*9e9,Vector3.one*-9e9
	for _,l in {B.b,B.g} do for _,k in l do local a,b=ab(k) mn=mn:Min(a) mx=mx:Max(b) end end
	mn-=Vector3.one*0.4 local n=(mx-mn)/g local nx,ny,nz=math.ceil(n.X)+2,math.ceil(n.Y)+2,math.ceil(n.Z)+2
	local G=buffer.create(nx*ny*nz)
	local function maluj(k,w)
		local a,b=ab(k) local h=k.s/2 local inv=k.cf:Inverse()
		local x0,y0,z0=math.max(0,math.floor((a.X-mn.X)/g)),math.max(0,math.floor((a.Y-mn.Y)/g)),math.max(0,math.floor((a.Z-mn.Z)/g))
		local x1,y1,z1=math.min(nx-1,math.ceil((b.X-mn.X)/g)),math.min(ny-1,math.ceil((b.Y-mn.Y)/g)),math.min(nz-1,math.ceil((b.Z-mn.Z)/g))
		for x=x0,x1 do for y=y0,y1 do for z=z0,z1 do local p=inv*Vector3.new(mn.X+x*g+0.013,mn.Y+y*g+0.017,mn.Z+z*g+0.011)
			if math.abs(p.X)<=h.X and math.abs(p.Y)<=h.Y and math.abs(p.Z)<=h.Z and (not k.k or p.Y*p.Y+p.Z*p.Z<=h.Y*h.Y) then buffer.writeu8(G,(x*ny+y)*nz+z,w) end end end end
	end
	for _,k in B.b do maluj(k,1) end task.wait() for _,k in B.c do maluj(k,0) end for _,k in B.g do maluj(k,1) end task.wait()
	local zle={}
	for i=0,nx*ny*nz-1 do if buffer.readu8(G,i)==1 then
		local q,dol,sx,sy,sz={i},9e9,0,0,0 buffer.writeu8(G,i,2) local a=1
		while a<=#q do local j=q[a] a+=1 local z=j%nz local y=(j//nz)%ny local x=j//(ny*nz) dol=math.min(dol,mn.Y+y*g) sx+=x sy+=y sz+=z
			local function idz(ok,w) if ok and buffer.readu8(G,w)==1 then buffer.writeu8(G,w,2) table.insert(q,w) end end
			idz(x>0,j-ny*nz) idz(x<nx-1,j+ny*nz) idz(y>0,j-nz) idz(y<ny-1,j+nz) idz(z>0,j-1) idz(z<nz-1,j+1)
		end
		if dol>0.25 then table.insert(zle,string.format("(%.1f %.1f %.1f, %d)",mn.X+sx/#q*g,mn.Y+sy/#q*g,mn.Z+sz/#q*g,#q)) end
	end end
	return zle
end
function L.zrob(nazwa,fn,skala)
	local F=SS._KitWzory2
	local B={f=CFrame.identity,b={},c={},g={},m={}}
	local function dop(l,kol) return function(x,y,z,sx,sy,sz,k,ob,ks) table.insert(l,{cf=B.f*CFrame.new(x,y,z)*(ob or CFrame.identity),s=Vector3.new(sx,sy,sz),kol=k or kol,k=ks}) end end
	B.d,B.t,B.o,B.m2=dop(B.b,Z),dop(B.c,PR),dop(B.g,Z),dop(B.m,Z)
	function B.w(cf,f) local s=B.f B.f=s*cf f() B.f=s end
	function B.stopnie(l) for _,q in l do B.t((q[1]+q[2])/2,q[3]+15,0,q[2]-q[1]+0.02,30,20) end end
	function B.pek(sc,x,y,znak) B.w(sc,function() for i,a in {28,-34,22} do local dl=1.5 a*=(znak or 1) local dx,dy=math.sin(math.rad(a))*dl,-math.cos(math.rad(a))*dl B.t(x+dx/2,y+dy/2,0,0.3-i*0.04,dl+0.2,0.5,C,o(0,0,a)) x+=dx y+=dy end end) end
	function B.rog(x,y,z,r) B.t(x,y,z,r,r,r,PR,o(35,45,0)) end
	function B.kamien(x,z,sx,sy,sz,kat,k) B.o(x,sy/2-0.15,z,sx,sy,sz,k,o(3,kat,4)) end
	function B.filar(w,H,zl)
		local s=w/5.6 local dol=2.8*s
		B.d(0,0.8*s,0,9*s,1.6*s,9*s) B.d(0,2.2*s,0,7.6*s,1.2*s,7.6*s,J)
		if zl then
			B.d(0,(dol+H+2)/2-0.05,0,w,H+2.1-dol,w) B.d(0,dol+(H-dol)*0.6,0,6.6*s,1.1*s,6.6*s,J) B.t(0,H+6,0,16*s,14,16*s,PR,o(0,0,-20))
		else local g=H-3*s
			B.d(0,(dol+g)/2,0,w,g-dol+0.2,w) B.d(0,(dol+g)/2,0,6.6*s,1.1*s,6.6*s,J) B.d(0,g+0.55*s,0,7.2*s,1.1*s,7.2*s) B.d(0,g+2.05*s,0,8.8*s,1.9*s,8.8*s,J)
		end
	end
	fn(B)
	local zle=wiszace(B)
	local rob=Instance.new("WorldModel") rob.Archivable=false rob.Parent=SS
	local ok,err=pcall(function()
		local function cz(l,d) local r={} for _,k in l do local p=Instance.new("Part") p.Anchored=true p.Material=Enum.Material.Brick p.Color=k.kol if k.k then p.Shape=k.k end p.Size=k.s+Vector3.one*2*(d or 0) p.CFrame=k.cf p.Parent=rob table.insert(r,p) end return r end
		local function suma(l) if #l==1 then return l[1] end local u=l[1]:UnionAsync({table.unpack(l,2)},D) u.Parent=rob return u end
		local u=suma(cz(if #B.b>0 then B.b else B.g))
		if #B.c>0 then u=u:SubtractAsync(cz(B.c),D) u.Parent=rob end
		if #B.g>0 and #B.b>0 then u=u:UnionAsync(cz(B.g),D) u.Parent=rob end
		local cz2={u}
		if #B.m>0 then local all={} for _,l in {B.b,B.g} do for _,k in l do table.insert(all,k) end end
			local me=suma(cz(all,0.18)):IntersectAsync({suma(cz(B.m))},Enum.CollisionFidelity.Box)
			me.Name="Mech" me.Material=Enum.Material.LeafyGrass me.MaterialVariant="LisciePixel" me.UsePartColor=true me.Color=Color3.new(1,1,0.96) me.CanCollide=false me.CanQuery=false me.CastShadow=false table.insert(cz2,me) end
		u.Name=if skala then "Skala" else "Cegla" u.Material=if skala then Enum.Material.Rock else Enum.Material.Brick u.MaterialVariant=if skala then "SkalaPixel" else "RuinyPixel" u.UsePartColor=false
		local st=F:FindFirstChild(nazwa) if st then st:Destroy() end
		local m=Instance.new("Model") m.Name=nazwa for _,p in cz2 do p.Anchored=true p.CanTouch=false p.SmoothingAngle=0 p.PivotOffset=p.CFrame:Inverse() p.Parent=m end m.PrimaryPart=u m.Parent=F
		table.insert(L.out,nazwa.." trojkaty "..u.TriangleCount)
	end)
	rob:Destroy()
	if not ok then table.insert(L.out,nazwa.." BLAD "..tostring(err)) end
	if #zle>0 then table.insert(L.out,"   WISI "..table.concat(zle," ")) end
	task.wait()
end
function L.zloz(n,l)
	local F=SS._KitWzory2 local s=F:FindFirstChild(n) if s then s:Destroy() end
	local m=Instance.new("Model") m.Name=n for _,e in l do local c=F[e[1]]:Clone() c:PivotTo(CFrame.new(e[2],0,e[3])*o(0,e[4],0)) c.Parent=m end m.WorldPivot=CFrame.identity m.Parent=F
	local t=0 for _,p in m:GetDescendants() do if p:IsA("BasePart") then t+=p.TriangleCount end end table.insert(L.out,n.." trojkaty "..t)
end
return L
]==]
M.Parent=SS
return type(require(M:Clone()))

-- ===== NASTEPNY BLOK (uruchamiac po kolei w Edit) =====

-- KIT PROSTY: elementy
local L=require(game:GetService("ServerStorage")._KitLib2:Clone()) local o,J,Z,C,PR,zrob=L.o,L.J,L.Z,L.C,L.PR,L.zrob local CYL=Enum.PartType.Cylinder
zrob("Rubble",function(B)
	B.o(-1.2,0.9,-0.3,2.8,2,2.6,Z,o(4,20,5)) B.o(1.4,0.65,-0.6,2.6,1.6,2,J,o(3,-25,-4)) B.o(0.2,0.45,1.6,2,1.2,1.5,Z,o(4,50,3)) B.o(-0.4,2.1,-0.4,2,0.9,1.7,J,o(6,48,3)) B.o(3,0.35,0.9,1.3,1,1.1,Z,o(5,15,6))
end)
zrob("Wall",function(B)
	B.d(0,0.7,0,11,1.4,4.2) B.d(0,1.8,0,10.4,0.9,3.4,J) B.d(0,8.4,0,9.8,13.2,2.4) B.d(0,8,0,10.4,0.9,3.2,J) B.d(0,15.2,0,10.6,1,3.5,J)
	for _,x in {-4,4} do B.d(x,4.9,0,1.8,5.6,3.4) end
	B.t(-1,11,0,1.7,2.8,8) B.t(-1,12.4,0,8,1.7,1.7,PR,o(0,90,0),CYL)
	B.stopnie({{2.6,4,13},{4,6,10.8}}) B.pek(CFrame.new(0,0,1.2),0.6,7,1) B.kamien(4.2,3.4,2,1.4,1.6,25)
end)
zrob("Gate",function(B)
	for _,s in {-1,1} do B.w(CFrame.new(5.6*s,0,0),function() B.filar(3.2,11.6) end) end
	B.d(0,12.5,0,15,1.9,3.6) B.d(0,13.8,0,16.4,0.9,4.8,J) B.d(0,12.6,0,2,2.3,4.3,J)
	B.rog(8.4,14.4,2.6,2.6) B.pek(CFrame.new(5.6,0,1.6),0.2,8.8,-1) B.kamien(8.6,3,1.8,1.2,1.4,30)
end)
zrob("Column",function(B)
	B.filar(3.9,16.4,true) B.pek(CFrame.new(0,0,1.95),-0.6,15,1)
	B.w(CFrame.new(5.6,1.55,3.4)*o(0,-32,0),function() B.o(0,0,0,4.4,3.4,3.4) B.o(2.5,0.15,0,1,4,4,J) end)
end)
for nr=1,2 do zrob(if nr==1 then "Aqueduct" else "Broken Aqueduct",function(B)
	B.d(0,6.2,0,14,12.4,3.6) B.d(0,12.7,0,14,0.9,4.8,J) B.d(0,13.4,0,14,0.6,4)
	for _,s in {-1,1} do B.d(0,14.3,1.55*s,14,1.4,0.9) B.d(5.55*s,0.7,0,2.9,1.4,5.2) B.d(5.6*s,1.8,0,2.8,0.8,4.4,J) B.d(5.55*s,7,0,2.9,0.9,4.6,J) end
	B.d(0,12.1,0,1.9,2.3,4.4,J)
	B.t(0,3,0,9.2,8,9) B.t(0,7,0,9,9.2,9.2,PR,o(0,90,0),CYL)
	B.pek(CFrame.new(-5.8,0,1.8),0.2,11.6,1)
	if nr==1 then B.t(3.6,15.2,1.6,2.2,1.6,2) else
		B.stopnie({{-2.2,2.6,6},{-3.6,-2.2,12},{-4.8,-3.6,13.7},{2.6,3.8,13.1}})
		B.o(0.2,0.95,0.6,3.4,2.2,3,J,o(3,24,5)) B.kamien(-2,2.6,1.8,1.3,1.5,50)
	end
end) end
for nr=1,2 do zrob(if nr==1 then "Castle Wall" else "Broken Castle Wall",function(B)
	B.d(0,0.7,0,13,1.4,4.2) B.d(0,1.8,0,13,0.8,3.4,J) B.d(0,5,0,13,6.6,2.4) B.d(0,8.6,0,13,0.9,4,J) B.d(0,9.4,1.3,13,0.8,1.3)
	for i=0,3 do local x=-4.9+i*3.27 B.d(x,10.3,1.3,1.9,1.4,1.3) B.d(x,11.2,1.3,2.2,0.5,1.7,J) for _,z in {1.5,-1.5} do B.d(x,7.8,z,0.9,0.9,1,J) end end
	for _,x in {-1.6,1.7} do B.t(x,5,0,0.6,2.4,8) end
	B.pek(CFrame.new(0,0,1.2),4,7,1)
	if nr==1 then B.kamien(4.8,3,1.8,1.2,1.4,20) else B.stopnie({{-2.9,0.1,9},{0.1,2.6,7.2},{2.6,4.6,5.2},{4.6,7,3.4}}) B.kamien(3.6,3.2,2.4,1.6,1.8,25) B.kamien(5.6,2.6,1.6,1.2,1.4,60,J) end
end) end
for nr=1,2 do zrob(if nr==1 then "Tower" else "Ruined Tower",function(B)
	B.d(0,0.7,0,11,1.4,11) B.d(0,1.8,0,10,0.9,10,J) B.d(0,8,0,8.4,12.4,8.4) B.d(0,8,0,9.3,0.9,9.3,J)
	for k=0,3 do B.w(o(0,k*90,0),function()
		B.d(3.7,4.9,3.7,2,5.6,2)
		if nr==1 then for i=-1,1 do B.d(i*3.2,13.4,4.5,1,1,1.3,J) end B.d(0,17.4,4.6,2.2,1.4,1.4) B.d(0,18.3,4.6,2.5,0.5,1.8,J) B.d(4.3,17.4,4.3,2.5,1.6,2.5) B.d(4.3,18.4,4.3,2.8,0.5,2.8,J) end
		B.d(0,9.5,4.2,2.1,0.6,1.2,J) B.t(0,11,4.2,0.9,2.4,if nr==2 then 4 else 1.6,C)
	end) end
	B.d(0,4.2,4.4,4.4,5.2,1.4) B.d(0,7.1,4.5,1.2,1,1.7,J)
	local gl=if nr==2 then 5 else 3 B.t(0,3.6,4.6,2.6,4,gl,C) B.t(0,5.5,4.6,gl,2.6,2.6,C,o(0,90,0),CYL)
	B.pek(CFrame.new(0,0,4.2),2.2,12.8,1)
	if nr==1 then B.d(0,14.4,0,10.8,1.1,10.8,J) B.d(0,15.9,0,10.2,2,10.2) B.t(0,20.5,0,7.4,11,7.4) B.kamien(6,5.4,1.8,1.2,1.4,30)
	else B.t(0,13.3,0,5.8,22,5.8) B.t(4.6,28.7,0,5.6,30,20) B.t(9.4,26.2,0,8.2,30,20) B.t(4,27.4,-5,8,30,8.2)
		B.kamien(6.4,3,2.6,1.7,2,25) B.kamien(6,5.4,1.8,1.3,1.5,60,J) B.o(0.9,2.7,-0.8,2.4,1.4,1.8,J,o(3,35,3)) end
end) end
zrob("FilarMaly",function(B) B.filar(3.2,14.6) B.rog(2.6,14.6,2.6,1.9) end)
zrob("FilarMalyPek",function(B) B.filar(3.2,13.6) B.pek(CFrame.new(0,0,1.6),0,11.4,1) end)
zrob("FilarMalyZlamany",function(B) B.filar(3.2,8.4,true) B.w(CFrame.new(4.4,1.25,2.6)*o(0,-32,0),function() B.o(0,0,0,3.4,2.8,2.8) B.o(1.9,0.15,0,0.9,3.4,3.4,J) end) end)
zrob("MurA",function(B)
	B.d(0,0.6,0,12,1.2,3.8) B.d(0,1.6,0,11.6,0.8,3.2,J) B.d(0,6.9,0,11.2,9.9,2.3) B.d(0,7.6,0,11.6,0.8,3,J) B.d(0,12.2,0,11.8,0.9,3.3,J)
	B.d(-4.8,4.6,0,1.7,5.4,3.2) B.t(-0.6,4.4,0,2.2,2.4,8) B.t(-0.6,5.6,0,8,2.2,2.2,PR,o(0,90,0),CYL)
	B.stopnie({{0.4,2.6,10.2},{2.6,4.6,8},{4.6,7,5.4}}) B.pek(CFrame.new(0,0,1.15),2.4,6.6,1) B.kamien(4.6,2.9,1.9,1.3,1.5,25)
end)
zrob("MurB",function(B)
	B.d(0,0.6,0,9,1.2,3.8) B.d(0,1.6,0,8.6,0.8,3.2,J) B.d(0,5,0,8.2,7,2.3) B.d(-3.2,3.9,0,1.7,4.2,3.2) B.d(0,6,0,8.6,0.8,3,J)
	B.stopnie({{-1.4,0.6,6.4},{0.6,2.6,4.6},{2.6,5,3}}) B.kamien(2.8,2.8,1.7,1.2,1.4,30)
end)
for i,q in {{},{{-6,-2.4,15.4},{-2.4,1.4,13.6},{1.4,6,12}},{{-6,-1.4,11.4},{-1.4,2.2,9.6},{2.2,6,7.8}},{{-6,-1.4,7.2},{-1.4,2.2,5.8},{2.2,6,4.6}},{{-6,0,4.2},{0,6,2.9}}} do zrob("Wycinek"..i,function(B)
	local hm=if i==1 then 14 else q[1][3]+0.5
	B.d(0,0.7,0,11,1.4,4.4) B.d(0,1.9,0,11,1,3.6,J) B.d(0,hm/2,0,11,hm,2.4)
	if i<=3 then B.d(0,6.6,0,11,0.8,3.2,J) end
	if i<=2 then B.d(0,7.7,0,2.8,0.7,3.4,J) B.t(0,9.3,0,1.6,2.6,8) B.t(0,10.6,0,8,1.6,1.6,PR,o(0,90,0),CYL) end
	if i==1 then B.d(0,14.2,0,11,0.9,3.8,J) for _,x in {-3.2,0,3.2} do B.d(x,15.3,0.9,1.9,1.5,1.4) B.d(x,16.2,0.9,2.2,0.5,1.8,J) end end
	B.stopnie(q) if i==2 or i==4 then B.kamien(1.6,3,1.9,1.3,1.5,30) end
	if i==3 then B.pek(CFrame.new(0,0,1.2),-2.6,10.6,1) end
	for _,s in {-1,1} do B.w(CFrame.new(0,0,-17)*o(0,15*s,0),function() B.t(5*s,10,17,10,40,14,Z) end) end
end) end
return table.concat(L.out,"\n")

-- ===== NASTEPNY BLOK (uruchamiac po kolei w Edit) =====

-- KIT PROSTY: Stone Gate i Stone Circle (propozycja w piaskowym kamieniu) oraz cale ruiny
local L=require(game:GetService("ServerStorage")._KitLib2:Clone()) local o,zrob=L.o,L.zrob
local A,S,E=Color3.new(0.95,0.95,0.95),Color3.new(0.85,0.85,0.85),Color3.new(0.9,0.9,0.9)
local function slup(B,h) -- ciosany slup: niska podstawa, scięte krawedzie, lekko wezszy u gory
	B.d(0,0.45,0,4.6,0.9,3.9,S) B.d(0,0.9+(h-0.9)/2,0,3.5,h-0.9,2.8,E)
	for k=0,3 do local c=o(0,k*90,0) local d=if k%2==0 then 1.4 else 1.75 B.w(c*CFrame.new(0,0.9,d)*o(-1.6,0,0),function() B.t(0,h/2,0.5,7,h+0.0,1,E) end) end
	for _,sx in {-1,1} do for _,sz in {-1,1} do B.t(1.72*sx,0.9+h/2,1.38*sz,0.7,h,0.7,S,o(0,45,0)) end end
end
local function belka(B) B.d(0,1.2,0,11.8,2.4,3.3,A) B.d(0,2.6,0,8.4,0.5,2.7,E)
	for _,s in {-1,1} do B.t(6*s,0,0,1.6,1.6,6,S,o(0,0,45)) B.t(6*s,2.5,0,1,1,6,S,o(0,0,45)) end end
local function brama(B,peln)
	for _,s in {-1,1} do B.w(CFrame.new(3.6*s,0,0),function() slup(B,if peln or s==-1 then 10.4 else 6.4) end) end
end
zrob("Stone Gate",function(B)
	brama(B,true) for i=1,#B.c do B.b,B.c=B.b,B.c end
	-- belka jako osobna bryla, zeby scięcia slupow jej nie ruszaly
	local b,c=B.b,B.c B.b,B.c={}, {}
	B.b,B.c=b,c
	B.o(0,11.3,0,11.6,2.2,3.3,A) B.o(0,12.6,0,8.4,0.6,2.7,E)
	B.pek(CFrame.new(-3.6,0,1.28),0.3,7.6,1)
	B.m2(-1.6,12.9,0.6,4.4,1.8,2.6,nil,o(4,18,3)) B.m2(-4.6,0.7,1.3,2.6,1.6,2.4,nil,o(5,25,4))
end,true)
zrob("KragZlamany",function(B)
	brama(B,false) B.w(CFrame.new(1.2,0,4.4)*o(0,12,0),function() B.o(0,0.95,0,11.6,2.2,3.3,A) B.o(0,2.2,0,8.4,0.6,2.7,E) B.m2(2,2.4,0.4,4,1.6,2.4,nil,o(3,20,3)) end)
	B.m2(-3.4,10.4,0,2.4,1.4,2.2,nil,o(5,20,3))
end,true)
zrob("KragMaly",function(B) slup(B,5.6) B.m2(0.3,5.6,0,2.4,1.4,2.2,nil,o(5,20,3)) end,true)
local s={} for k=0,4 do local a=36+72*k local r=math.rad(a) table.insert(s,{if k==0 then "KragZlamany" else "Stone Gate",math.sin(r)*17.5,math.cos(r)*17.5,a}) end
for _,a in {0,144} do local r=math.rad(a) table.insert(s,{"KragMaly",math.sin(r)*20.5,math.cos(r)*20.5,a}) end
L.zloz("Stone Circle",s)
local G={
["Ruins: House"]={{"FilarMaly",-17,-16.5,0},{"FilarMalyPek",17,-16.5,0},{"MurA",-8,-16.5,0},{"MurB",9.3,-16.5,180},{"MurA",-17,-7.3,-90},{"MurB",17,-8.8,-90},{"FilarMalyPek",-17,16.5,0},{"FilarMalyZlamany",17,16.5,-60},{"MurB",-9.3,16.5,0},{"Rubble",15,4,30}},
["Ruins: Colonnade"]={{"Gate",-11,-16.5,0},{"FilarMaly",5.2,-16.5,0},{"FilarMalyPek",16,-16.5,0},{"FilarMalyZlamany",-16.5,16.5,0},{"FilarMaly",-5.6,16.5,90},{"Gate",11,16.5,0},{"MurA",22,0,-90},{"Rubble",-19,1,60}},
["Ruins: Gate Wall"]={{"Gate",0,16,0},{"MurB",-12.9,16,0},{"MurB",12.9,16,180},{"FilarMaly",-20.2,16,0},{"FilarMalyPek",20.2,16,0},{"MurA",-20.2,6.9,90},{"MurB",20.2,8.4,90},{"FilarMaly",-9,-16.5,0},{"FilarMalyZlamany",10,-16.5,0},{"Rubble",16,-6,40}},
["Aqueduct Ruins"]={{"Aqueduct",-14,-15.6,0},{"Aqueduct",0,-15.6,0},{"Broken Aqueduct",14,-15.6,0},{"Broken Aqueduct",-13,15.6,0},{"FilarMaly",2,15.6,0},{"FilarMalyZlamany",13,15.6,-60},{"Rubble",19,-2,20}},
["Castle"]={{"Tower",-16.5,-16.5,0},{"Ruined Tower",16.5,-16.5,0},{"Castle Wall",-4.4,-17.5,180},{"Broken Castle Wall",-17.5,-4.4,-90},{"Castle Wall",17.5,-4.4,90},{"Gate",0,17.5,0},{"FilarMaly",-17,17,0},{"FilarMalyZlamany",17,16,-60},{"Rubble",-15,8,70}}}
local w={} for k,n in {"Wycinek1","Wycinek1","Wycinek1","Wycinek2","Wycinek3","Wycinek4",false,"Wycinek5","Wycinek5",false,"Wycinek5","Wycinek4"} do local a=150+(k-1)*30 local r=math.rad(a)
	if n then table.insert(w,{n,math.sin(r)*17,math.cos(r)*17,a}) elseif k==7 then for _,s in {-1,1} do local q=r+s*0.3 table.insert(w,{if s==1 then "FilarMaly" else "FilarMalyZlamany",math.sin(q)*23,math.cos(q)*23,a}) end end end
G["Ruins: Round Tower"]=w
for n,l in G do L.zloz(n,l) end
return table.concat(L.out,"\n")

-- ===== NASTEPNY BLOK (uruchamiac po kolei w Edit) =====

-- KIT PROSTY: poprawki 1 (proste ubytki rogow, bez mchu przy podstawie Stone Gate, bez uciętej rysy na Broken Castle Wall)
local SS=game:GetService("ServerStorage") local F=SS._KitWzory2
local L=require(SS._KitLib2:Clone()) local o,J,zrob=L.o,L.J,L.zrob
zrob("Gate",function(B)
	for _,s in {-1,1} do B.w(CFrame.new(5.6*s,0,0),function() B.filar(3.2,11.6) end) end
	B.d(0,12.5,0,15,1.9,3.6) B.d(0,13.8,0,16.4,0.9,4.8,J) B.d(0,12.6,0,2,2.3,4.3,J)
	B.t(8,14,2.2,2.2,1.2,1.8) B.pek(CFrame.new(5.6,0,1.6),0.2,10,-1) B.kamien(8.6,3,1.8,1.2,1.4,30)
end)
zrob("FilarMaly",function(B) B.filar(3.2,14.6) B.t(2.4,14.5,2.4,1.7,1.4,1.7) end)
zrob("Broken Castle Wall",function(B)
	B.d(0,0.7,0,13,1.4,4.2) B.d(0,1.8,0,13,0.8,3.4,J) B.d(0,5,0,13,6.6,2.4) B.d(0,8.6,0,13,0.9,4,J) B.d(0,9.4,1.3,13,0.8,1.3)
	for i=0,3 do local x=-4.9+i*3.27 B.d(x,10.3,1.3,1.9,1.4,1.3) B.d(x,11.2,1.3,2.2,0.5,1.7,J) for _,z in {1.5,-1.5} do B.d(x,7.8,z,0.9,0.9,1,J) end end
	B.t(-1.6,5,0,0.6,2.4,8) B.pek(CFrame.new(0,0,1.2),-4.6,7,1)
	B.stopnie({{-2.9,0.1,9},{0.1,2.6,7.2},{2.6,4.6,5.2},{4.6,7,3.4}}) B.kamien(3.6,3.2,2.4,1.6,1.8,25) B.kamien(5.6,2.6,1.6,1.2,1.4,60,J)
end)
F["Stone Gate"].Mech:Destroy()
local g=F["Stone Gate"]
-- mech tylko na belce
local rob=Instance.new("Model") rob.Parent=SS
local function k(cf,s) local p=Instance.new("Part") p.Anchored=true p.Material=Enum.Material.Brick p.Color=Color3.new(0.8,0.8,0.82) p.CFrame=cf p.Size=s p.Parent=rob return p end
local e=Vector3.one*0.36
local u=k(CFrame.new(0,11.3,0),Vector3.new(11.6,2.2,3.3)+e):UnionAsync({k(CFrame.new(0,12.6,0),Vector3.new(8.4,0.6,2.7)+e)}) u.Parent=rob
local m=u:IntersectAsync({k(CFrame.new(-1.6,12.9,0.6)*o(4,18,3),Vector3.new(4.4,1.8,2.6))},Enum.CollisionFidelity.Box)
m.Name="Mech" m.Material=Enum.Material.LeafyGrass m.MaterialVariant="LisciePixel" m.UsePartColor=true m.Color=Color3.new(1,1,0.96) m.CanCollide=false m.CanQuery=false m.CanTouch=false m.CastShadow=false m.Anchored=true m.SmoothingAngle=0 m.PivotOffset=m.CFrame:Inverse() m.Parent=g rob:Destroy()
-- podmiana we wszystkich calych ruinach
for _,n in {"Ruins: House","Ruins: Colonnade","Ruins: Round Tower","Ruins: Gate Wall","Stone Circle","Aqueduct Ruins","Castle"} do for _,c in F[n]:GetChildren() do if c.Name=="Gate" or c.Name=="FilarMaly" or c.Name=="Broken Castle Wall" or c.Name=="Stone Gate" then local d=F[c.Name]:Clone() d:PivotTo(c.PrimaryPart:GetPivot()) d.Parent=F[n] c:Destroy() end end end
local P=workspace._KitPodglad
for _,c in P:GetChildren() do local w=F:FindFirstChild(c.Name) if w and c:IsA("Model") and math.abs(c:GetPivot().Position.X-4000)<0.01 and c:GetPivot().Position.Z%400>200==false then
	local z=c:GetPivot().Position.Z local r=(z-600)%400 if math.abs(r-10.5)<0.01 or math.abs(r-29)<0.01 then local d=w:Clone() d:PivotTo(c:GetPivot()) d.Parent=P c:Destroy() table.insert(L.out,"podmieniono "..d.Name) end end end
return table.concat(L.out,"\n")

-- ===== NASTEPNY BLOK (uruchamiac po kolei w Edit) =====

-- KIT PROSTY: poprawki 2 (bez cienkich blaszek pod ubytkami)
local SS=game:GetService("ServerStorage") local F=SS._KitWzory2
local L=require(SS._KitLib2:Clone()) local J,zrob=L.J,L.zrob
zrob("Gate",function(B)
	for _,s in {-1,1} do B.w(CFrame.new(5.6*s,0,0),function() B.filar(3.2,11.6) end) end
	B.d(0,12.5,0,15,1.9,3.6) B.d(0,13.8,0,16.4,0.9,4.8,J) B.d(0,12.6,0,2,2.3,4.3,J)
	B.t(8.3,14,2.6,1.6,1.4,1.6) B.pek(CFrame.new(5.6,0,1.6),0.2,10,-1) B.kamien(8.6,3,1.8,1.2,1.4,30)
end)
zrob("FilarMaly",function(B) B.filar(3.2,14.6) B.t(2.4,14.3,2.4,1.7,1.6,1.7) end)
for _,n in {"Ruins: House","Ruins: Colonnade","Ruins: Round Tower","Ruins: Gate Wall","Aqueduct Ruins","Castle"} do for _,c in F[n]:GetChildren() do if c.Name=="Gate" or c.Name=="FilarMaly" then local d=F[c.Name]:Clone() d:PivotTo(c.PrimaryPart:GetPivot()) d.Parent=F[n] c:Destroy() end end end
for _,c in workspace._KitPodglad:GetChildren() do local w=F:FindFirstChild(c.Name) if w and c:IsA("Model") then local z=c:GetPivot().Position.Z local r=(z-600)%400
	if math.abs(c:GetPivot().Position.X-4000)<0.01 and (math.abs(r-10.5)<0.02 or math.abs(r-29)<0.02) then local d=w:Clone() d:PivotTo(CFrame.new(4000,0,z)*CFrame.Angles(0,-math.pi/2,0)) d.Parent=c.Parent c:Destroy() end end end
return table.concat(L.out,"\n")

-- ===== NASTEPNY BLOK (uruchamiac po kolei w Edit) =====

-- WGRANIE DO MAPY: przód robionych brył jest w stronę +Z, a wzorów mapy w stronę -Z, stąd obrót o 180 stopni.
-- Zrób najpierw kopię folderu Mapa.Wzory. Ten blok zastępuje tylko wzory z listy.
local source = game:GetService("ServerStorage")._KitWzory2
local target = game:GetService("ServerScriptService").Mapa.Wzory
local NAMES = {
	["Tower"] = "Wieza1", ["Ruined Tower"] = "Wieza2", ["Castle Wall"] = "MurObronny1", ["Broken Castle Wall"] = "MurObronny2",
	["Aqueduct"] = "Przeslo1", ["Broken Aqueduct"] = "Przeslo2", ["Gate"] = "RuinGate", ["Wall"] = "RuinWall",
	["Column"] = "RuinColumn", ["Rubble"] = "RuinRubble", ["FilarMaly"] = "RuinPillar", ["FilarMalyPek"] = "RuinPillarCracked",
	["FilarMalyZlamany"] = "RuinPillarBroken", ["MurA"] = "RuinWallTall", ["MurB"] = "RuinWallLow",
	["Wycinek1"] = "RuinRing1", ["Wycinek2"] = "RuinRing2", ["Wycinek3"] = "RuinRing3", ["Wycinek4"] = "RuinRing4", ["Wycinek5"] = "RuinRing5",
}
for from, to in NAMES do
	local part = source[from].Cegla:Clone()
	local cf = CFrame.Angles(0, math.pi, 0) * part.PivotOffset:Inverse()
	part.PivotOffset = CFrame.identity
	part.CFrame = cf
	part:SetAttribute("Srodek", cf)
	local old = target:FindFirstChild(to)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = to
	part.Parent = model
	model.Parent = target
end
