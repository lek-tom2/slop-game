# Szkielety i mumia z ruchomymi konczynami. Buduje kazdy model, sprawdza go i zapisuje:
#   szkieletN_dane.luau  opis dla Szkielety.build.luau (bryla, tekstura, kosci, chod i atak)
#   szkieletN.glb        ta sama siatka z koscmi do wgrania na Roblox (1 jednostka = 1 studs, stopy w zerze, twarz do -Z)
#   szkieletN.png        tekstura (12x wieksza, na kolorze kosci)
#   podglad_szkielety.gif  klasyczny, mumia i wojownik w ruchu: gora chod, dol atak
# Niczego nie wgrywa na Roblox. -BezPodgladu pomija GIF (z nim trwa ok. 25 s). Klasyczny i Glowka maja wyglad z wersji 1 (..\kopie\szkielety_v1), odrzucone przerobki sa w ..\kopie\szkielety_v2.
#   powershell -NoProfile -ExecutionPolicy Bypass -File generuj_szkielety.ps1 [-Wynik folder] [-BezPodgladu]
param([string]$Wynik = $PSScriptRoot, [switch]$BezPodgladu)
$ErrorActionPreference = 'Stop'
(Get-Process -Id $PID).PriorityClass = 'BelowNormal'
$modele = @(
    @{ Plik = 'szkielet1'; Zrodlo = 'szkielet1_klasyczny.cs'; Podpis = '1 Klasyczny' },
    @{ Plik = 'szkielet2'; Zrodlo = 'szkielet2_glowka.cs'; Podpis = '2 Wielka czaszka' },
    @{ Plik = 'szkielet3'; Zrodlo = 'szkielet3_wojownik.cs'; Podpis = '3 Wojownik' },
    @{ Plik = 'szkielet4'; Zrodlo = 'szkielet4_mumia.cs'; Podpis = '2 Mumia' }
)
$silnik = 'szkielety.cs', 'szkielety_podglad.cs', 'szkielety_kontrola.cs', 'szkielety_eksport.cs', 'szkielety_gif.cs'
$kod = (($silnik + $modele.Zrodlo) | ForEach-Object { [IO.File]::ReadAllText("$PSScriptRoot\$_") }) -join "`n"
Add-Type -ReferencedAssemblies System.Drawing, System.Core -TypeDefinition $kod
$skala = 0.17 # studsow na piksel tekstury
$utf = New-Object Text.UTF8Encoding($false)
$rzedem = 0, 3, 2 # kolejnosc w podgladzie: mumia zajela miejsce malego szkieleta
$gotowe = foreach ($i in $modele) {
    $klasa = [regex]::Match([IO.File]::ReadAllText("$PSScriptRoot\$($i.Zrodlo)"), 'class (Szkielet\w+)').Groups[1].Value
    $m = ([type]$klasa)::Zrob()
    '' | Out-Host
    $m.Info() | Out-Host
    "czlony ($($m.Cz.Count)): $(($m.Cz | ForEach-Object { $_.Nazwa }) -join ', ')" | Out-Host
    [Kontrola]::Zasieg($m, $skala) | Out-Host
    "bryly wiszace osobno (takze w ruchu): $([Kontrola]::Luzne($m))" | Out-Host
    "sciany w jednej plaszczyznie (migotanie): $([Kontrola]::Migotanie($m))" | Out-Host
    [IO.File]::WriteAllText("$Wynik\$($i.Plik)_dane.luau", [Eksport]::Luau($m), $utf)
    [Eksport]::Glb($m, "$Wynik\$($i.Plik).glb", $skala)
    $m.ZapiszPng("$Wynik\$($i.Plik).png", 12, $true)
    $m
}
if ($BezPodgladu) { return }

$klatek = 36; $petla = 1.8; $sz = 1200; $wys = 470; $odst = 6.1; $kat = 15.5; $lewo = 0.4 # studsow w lewo, zeby zmiescil sie miecz
$czcionka = New-Object Drawing.Font 'Consolas', ([single]($sz / 48)), ([Drawing.FontStyle]::Bold)
$obrazy = New-Object 'System.Collections.Generic.List[System.Drawing.Bitmap]'
for ($i = 0; $i -lt $klatek; $i++) {
    $sek = $i / $klatek * $petla
    $w = New-Object Drawing.Bitmap $sz, ($wys * 2)
    $gr = [Drawing.Graphics]::FromImage($w)
    foreach ($rzad in 0, 1) {
        $s = New-Object 'System.Collections.Generic.List[Tro]'
        for ($j = 0; $j -lt 3; $j++) {
            $gdzie = New-Object V3 ((1 - $j) * $odst + $lewo), 0, 0
            $m = $gotowe[$rzedem[$j]]
            # uwaga: [double] jest potrzebne, bo [Math]::Max(0, 0.4) w PowerShellu daje 0
            if ($rzad -eq 0) {
                $ile = [Math]::Max([double]1, [Math]::Round($petla / $m.Ruchy['chod'].Czas))
                [Podglad]::PostawRuch($s, $m, $skala, $gdzie, 28, 'chod', $i / $klatek * $ile)
            } else {
                $t = [Math]::Min([double]1, [Math]::Max([double]0, ($sek - 0.3) / $m.Ruchy['atak'].Czas))
                [Podglad]::PostawRuch($s, $m, $skala, $gdzie, 38, 'atak', $t)
            }
        }
        $b = [Podglad]::Render($s, $sz, $wys, (New-Object V3 0, 4.6, -30), (New-Object V3 0, 3.6, 0), $kat, "$PSScriptRoot\trawa_pixel.png", 26, 2)
        $gr.DrawImage($b, 0, $wys * $rzad, $sz, $wys)
        $b.Dispose()
    }
    for ($j = 0; $j -lt 3; $j++) {
        $t = $modele[$rzedem[$j]].Podpis
        $x = $sz / 2 + (($j - 1) * $odst - $lewo) * ($wys / 2 / [Math]::Tan($kat * [Math]::PI / 360) / 30) - $gr.MeasureString($t, $czcionka).Width / 2
        foreach ($d in @(@(2, 2), @(-1, -1), @(2, -1), @(-1, 2))) { $gr.DrawString($t, $czcionka, [Drawing.Brushes]::Black, [single]($x + $d[0]), [single](8 + $d[1])) }
        $gr.DrawString($t, $czcionka, [Drawing.Brushes]::White, [single]$x, [single]8)
    }
    $gr.Dispose()
    $obrazy.Add($w)
}
[Gif]::Zapisz("$Wynik\podglad_szkielety.gif", $obrazy, [int][Math]::Round($petla * 100 / $klatek))
"podglad: $([Gif]::Sprawdz("$Wynik\podglad_szkielety.gif"))"
