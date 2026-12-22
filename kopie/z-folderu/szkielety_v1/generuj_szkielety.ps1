# Trzy propozycje szkieleta: buduje bryly i pikselowe tekstury (szkielety.cs), zapisuje PNG i podglady.
# Niczego nie wgrywa na Roblox. -Szkic = szybszy, mniej gladki podglad.
param([string]$Podglady = $PSScriptRoot, [switch]$Szkic)
$ErrorActionPreference = 'Stop'
$kod = [IO.File]::ReadAllText("$PSScriptRoot\szkielety.cs") + "`n" + [IO.File]::ReadAllText("$PSScriptRoot\szkielety_podglad.cs")
Add-Type -ReferencedAssemblies System.Drawing, System.Core -TypeDefinition $kod
$aa = if ($Szkic) { 2 } else { 3 }
function P($x, $y, $z) { New-Object V3 $x, $y, $z }
$m = [Szkielety]::Klasyczny(), [Szkielety]::Glowka(), [Szkielety]::Wojownik()
foreach ($i in $m) { $i.Info(); $i.ZapiszPng("$Podglady\$($i.Plik)_na_kosci.png", 12, $true) }
$trawa = "$PSScriptRoot\trawa_pixel.png"
$s = New-Object 'System.Collections.Generic.List[Tro]'
$k = 0.17
[Podglad]::Postaw($s, $m[0], $k, (P 5.6 0 0), 18)
[Podglad]::Postaw($s, $m[1], $k, (P 0 0 0), 0)
[Podglad]::Postaw($s, $m[2], $k, (P -5.8 0 0), -14)
[Podglad]::Slime($s, "$PSScriptRoot\slime.glb", "$PSScriptRoot\slime_pixel.png", 2.5, (P 2.7 0 -2.2), 5, [System.Drawing.Color]::FromArgb(110, 200, 90))
$b = [Podglad]::Render($s, 1500, 760, (P 0 5.2 -15.5), (P 0 2.5 0), 34, $trawa, 22, $aa); $b.Save("$Podglady\szkielety_przod.png"); $b.Dispose()
$s = New-Object 'System.Collections.Generic.List[Tro]'
$x = 9.6
foreach ($i in 0..2) { [Podglad]::Postaw($s, $m[$i], $k, (P $x 0 0), 90); [Podglad]::Postaw($s, $m[$i], $k, (P ($x - 3.6) 0 0), 180); $x -= 7.4 }
$b = [Podglad]::Render($s, 1500, 620, (P 0 5.2 -21), (P 0 2.5 0), 27, $trawa, 28, $aa); $b.Save("$Podglady\szkielety_bok_tyl.png"); $b.Dispose()
