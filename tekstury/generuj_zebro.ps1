# Polowka zebra szkieleta w kapturze jako osobna bryla (pocisk): szkielet5_zebro.glb. Uzywa tej samej tekstury co szkielet5.
# Zapisuje tez tekstury z przezroczystoscia (szkieletN_wgraj.png), zeby w grze Part.Color barwil kosc i blysk po trafieniu.
$ErrorActionPreference = 'Stop'
$pliki = 'szkielety.cs','szkielety_eksport.cs','szkielet5_kaptur.cs','szkielet3_wojownik.cs','szkielet4_mumia.cs'
Add-Type -ReferencedAssemblies System.Drawing, System.Core -TypeDefinition (($pliki | ForEach-Object { [IO.File]::ReadAllText("$PSScriptRoot\$_") }) -join "`n")
[SzkieletKaptur]::Zrob().ZapiszPng("$PSScriptRoot\szkielet5_wgraj.png", 8, $false)
[SzkieletWojownik]::Zrob().ZapiszPng("$PSScriptRoot\szkielet3_wgraj.png", 12, $false)
[SzkieletMumia]::Zrob().ZapiszPng("$PSScriptRoot\szkielet4_wgraj.png", 12, $false)
$m = [SzkieletKaptur]::Zrob()
for ($i = $m.T.Count - 1; $i -ge 0; $i--) { if ($m.T[$i].Br.Nazwa -notmatch '^zebro2.P$') { $m.T.RemoveAt($i) } else { $m.T[$i].Br.Cz = -1 } }
$m.Cz.Clear(); $m.Nazwa = 'Zebro'
[Eksport]::Glb($m, "$PSScriptRoot\szkielet5_zebro.glb", 0.17)
"zebro: $($m.T.Count) trojkatow"
$b = New-Object Drawing.Bitmap "$PSScriptRoot\szkielet5_wgraj.png"; $a = @{}; for ($x = 4; $x -lt $b.Width; $x += 8) { for ($y = 4; $y -lt $b.Height; $y += 8) { $a[$b.GetPixel($x, $y).A] = 1 + $a[$b.GetPixel($x, $y).A] } }; "alfa: $(($a.Keys | sort | % { "$_=$($a[$_])" }) -join ' ')  $($b.Width)x$($b.Height)"
