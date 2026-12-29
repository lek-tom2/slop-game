# slop-game: kontekst dla AI

Roblox, język Luau. Gra typu survivors z zasadami roguelike: gracz biega po losowej mapie, bronie strzelają same, moby zostawiają kryształki expa, po levelu wybiera się 1 z 3 kart, a za złoto otwiera skrzynie z przedmiotami. Śmierć kończy bieg. Karty za level to pisma, czyli czyste statystyki, i karty broni. Bronie są zrobione od nowa: kosa, zegar, dzida, shuriken i karty do rzucania.

Nad grą pracuje kilka osób i kilka AI naraz. Przeczytaj ten plik w całości, a szczegóły w miarę potrzeby:

| Plik | Kiedy czytać |
| --- | --- |
| [dokumentacja/SYSTEMY.md](dokumentacja/SYSTEMY.md) | zanim zmienisz jakikolwiek skrypt: jak działa i z czym się łączy |
| [dokumentacja/DECYZJE.md](dokumentacja/DECYZJE.md) | zanim coś zaproponujesz albo przeprojektujesz: co właściciel ustalił i odrzucił |
| [dokumentacja/STAN.md](dokumentacja/STAN.md) | co jest niesprawdzone, odłożone i co należy do bety |
| [dokumentacja/PRACA.md](dokumentacja/PRACA.md) | przed pierwszym commitem: jak pracować równolegle i jak cofać zmiany |
| [WERSJE.md](WERSJE.md) | lista wersji gry |

## Zasady, których nie wolno złamać

1. **Napisy w grze są po angielsku.** Nazwy w kodzie, komentarze i dokumentacja są po polsku.
2. **Styl 8-bit / pikselowy.** UI składaj z `ReplicatedStorage.Piksele`, tekstury mają duże piksele i spokojne kolory.
3. **Wrogowie to tylko:** zielony slime, szkielet w kapturze, mumia, czarna wdowa, zjawa, dwa mimiki (Łapacz, Pustelnik), wojownik (na razie wyłączony, nie pojawia się sam), golem (modele 1 zwykły i 5 z mchem, na zmianę) i boss Król Kości (tylko z przywołajki).
4. **Atak wręcz nie ma animacji.** Rani od razu, ale tylko przy prawdziwym dotknięciu, i mob się przy nim nie zatrzymuje. Dotyczy też przyszłych wrogów. Animację mają tylko atak z dystansu, uderzenia golema w ziemię i ataki Króla Kości.
5. **Jeden mob zostawia jeden kryształek** z całym swoim expem. Więcej daje tylko pismo expa.
6. **Ruiny stoją tylko w grupach**, nigdy samotny filar ani mur.
7. **Pociski nie przechodzą przez ziemię.**
8. **Lobby to osobne miejsce** (folder `lobby/`), a miejsce gry dalej startuje od razu na mapie. W skryptach gry nie buduj lobby.
9. **Nie zmieniaj wyglądu, który już się podoba**, przy okazji innej zmiany.

## Zanim coś zmienisz

- Pracuj na **własnej kopii miejsca**, a zmiany łącz przez GitHuba, na osobnej gałęzi.
- Zrób `git pull` i porównaj skrypt w swoim Studio z plikiem w `skrypty/`. Ktoś mógł go zmienić.
- Zmieniaj tylko to, o co poproszono. Popraw potrzebny fragment, nie wklejaj całego starego pliku.
- Nigdy `git push --force`. Nie kasuj cudzych obiektów w Studio.
- W opisie commita napisz, co sprawdzono w Play, a czego nie.

## Gdzie co jest

- `skrypty/`: aktualny kod gry. Folder odpowiada miejscu w Studio, np. `skrypty/ServerScriptService/Mapa/Gory.module.luau` to `ServerScriptService.Mapa.Gory`.
- `.server.luau` to Script, `.client.luau` to LocalScript, `.module.luau` to ModuleScript.
- `lobby/`: osobne miejsce z lobby: skrypty, mapa, testy i `zbuduj.luau`, który robi z nich plik miejsca.
- `budowanie/`: skrypty uruchamiane ręcznie w edytorze, budują modele. Część jest stara, patrz SYSTEMY.md.
- `tekstury/`: obrazki, modele `.glb` i programy, które je tworzą.
- `testy/`: testy broni, ich rysowania i skryptu `Ataki` na udawanym świecie, a także pojawiania się mobów. Skleja je `testy/studio.sh`, uruchamia się je w Studio.
- `kopie/`: stare wersje, tylko do wglądu. **Nie instaluj ich i nie ucz się z nich, jak gra działa.**

**Z samego repozytorium nie da się uruchomić gry.** Modele, wzory mobów i ozdób, warianty materiałów i część RemoteEventów są tylko w miejscu na Robloksie (lista w SYSTEMY.md).

Skróty w komentarzach: SSS = ServerScriptService, RS = ReplicatedStorage, SPS = StarterPlayerScripts.
