# slop-game

Gra w Roblox (miejsce „tak”): przetrwanie na losowej mapie, moby, poziomy z kartami i skrzynie.

**Stan: wersja robocza ze Studio z 23.12.2026, zapisana na Robloksie jako wersja 163 miejsca.** Ostatnie zmiany (moby, przesyłanie ich ruchu, kryształki expa, kamienie i ruiny) nie są jeszcze sprawdzone w grze.

## Co gdzie jest

| Folder | Zawartość |
| --- | --- |
| `skrypty/` | Aktualne skrypty, pobrane prosto ze Studio. Foldery odpowiadają miejscom w Studio, np. `skrypty/ServerScriptService/Mapa/Gory.module.luau` to `ServerScriptService.Mapa.Gory`. |
| `budowanie/` | Skrypty uruchamiane ręcznie w edytorze, które budują modele (drzewa, szkielety, slime, kryształy, ruiny). |
| `tekstury/` | Tekstury, modele `.glb` i programy, które je generują. |
| `podglady/` | Obrazki i animacje poglądowe. |
| `kopie/ze-studia/` | Starsze wersje skryptów trzymane w `ServerStorage`. |
| `kopie/z-folderu/` | Starsze wersje skryptów i modeli z folderu na komputerze. |

Końcówki nazw: `.server.luau` to Script, `.client.luau` to LocalScript, `.module.luau` to ModuleScript.

## Czego tu nie ma

Same skrypty nie wystarczą, żeby odtworzyć grę. Tylko w miejscu na Robloksie są: gotowe modele i wzory, warianty materiałów z `MaterialService` (np. `TrawaPixel`) oraz obiekty RemoteEvent `LevelUp`, `Lup` i `Admin` w `ReplicatedStorage`.
