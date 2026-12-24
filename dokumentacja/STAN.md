# Stan gry (v0.1, 23.12.2026)

Aktualizuj ten plik, gdy coś sprawdzisz, dokończysz albo odłożysz.

## Niesprawdzone w Play

Sprawdzone najwyżej w edytorze. Nie zakładaj, że działają:

- [ ] start gry od razu na mapie po usunięciu lobby
- [ ] mapa, przyciski i okno skrzyni po usunięciu nieużywanego kodu (skrypty się wczytują, nic nie używa usuniętych nazw)
- [ ] obrażenia wręcz tylko przy prawdziwym dotknięciu
- [ ] piramidy mobów i to, czy nie wspinają się na drzewa
- [ ] nowe bronie Spear, Boomerang, Orbit Stones i Acid Flask: w Play działają u jednego gracza na komputerze, także na rampach. Niesprawdzone: balans, FPS u gracza przy wielu mobach, telefon i kilku graczy
- [ ] trzy kolory kryształków, łączenie po 3 minutach i znikanie od 6. kafelka
- [ ] animacja łączenia kryształków: losowo skok albo magnes
- [ ] zasięg zbierania 15 studsów
- [ ] dźwięk zbierania kryształków: głośność, rosnący ton i to, jak brzmi zebranie wielu naraz
- [ ] poprawka kryształków, które czasem się nie pokazywały
- [ ] nowe wartości karty Boots i czterech przedmiotów (Lucky Pebble, Light Sandals, Bandage, Crown): policzone w edytorze na funkcjach z `Ataki`, bez grania
- [ ] skały dwa razy większe, kłody i mszyste ruiny na mapie
- [ ] liście drzew i krzaki bez kolizji: przechodzenie gracza i mobów, omijanie samych pni
- [ ] gra z kilkoma graczami naraz: pauza jednego gracza zatrzymuje wszystkich
- [ ] przyciski SPAWN MOB w panelu admina i golem w grze (dotyk, wspinanie i omijanie sprawdzone tylko w edytorze)
- [ ] nowa animacja otwierania skrzyni (issue 19) z nowymi dźwiękami: sprawdzona klatka po klatce w edytorze, bez słuchania i bez klikania przycisków. W Play sprawdź, czy każdy fragment pliku z dźwiękami gra od swojego początku do końca, czy dźwięk przed OPEN powtarza się od 1/3 i czy po DROP / TAKE jest cisza
- [ ] nowe budowle z szarej cegły na mapie: przejścia sprawdzone tylko w edytorze, bez mobów i bez pomiaru wydajności
- [ ] ruch 1:1 z filmu z Megabonka (prototyp): sprawdzony w Play, ale na osobnym, pustym miejscu testowym ze sterowaniem ze skryptu: bieg, seria skoków, ślizg, rampy, krawędzie, ściany, strome zbocza, dodatkowy skok, okno kart w locie, śmierć, 15-60 FPS, a na symulowanym telefonie gałka, przyciski JUMP i SLIDE i obracanie kamery palcem, każde osobno. Na prawdziwej mapie sprawdź skały, ruiny, kłody i walkę z mobami przy dużej prędkości, a poza tym prawdziwy telefon (bieg, skok i ślizg kilkoma palcami naraz), pada i grę kilku osób. Wolniejsze nabieranie prędkości w locie, animacja ślizgu i cały ruch wolniejszy o 13% (`SPEED`) też są sprawdzone tylko na miejscu testowym, na jednym awatarze. Tak samo lądowanie w ślizgu na rampach zbudowanych przez `Mapa.Budowa` (32° i 17°)
- [ ] kamera na samą mysz (`MouseCamera`): na miejscu testowym działają kursor przy oknie, na czacie i po M, śmierć i odrodzenie, widok z pierwszej osoby, ugięcie przy lądowaniu i lekkie wygładzenie obrotu, ale bez prawdziwej myszy. Sprawdź też menu Robloxa i okno skrzyni
- [ ] wyciszony dźwięk chodzenia (`QuietFootsteps`): sprawdzony w edytorze na sztucznej postaci
- [ ] telefon i pad

Zmierzone w prawdziwej grze, przed ostatnimi zmianami: około 250 mobów, 35-51 FPS u gracza i około 60 KB/s. Przy 500 mobach klatka trwała 23-44 ms. Play w Studio liczy serwer i gracza na jednym komputerze, więc wynik na prawdziwym serwerze może być inny.

## Odłożone

- **Bolt, Aura i Slash** są na razie wyjęte z gry (issue 37). Ich kod został w `Ataki`, wracają po dopisaniu do `WEAPONS_IN_GAME`.
- **Modele nowych broni.** Spear, Boomerang, Orbit Stones i Acid Flask są na razie prostymi klockami z `WeaponsView`.
- **Sześć kolejnych broni** (Scatter Shot, Seeker, Spark Chain, Spike Mine, Meteor, Turret) ma w `Weapons` samo działanie, bez wyglądu, i nie jest w grze.
- **Pełny restart po śmierci** (nowa mapa i nowe skrzynie). Właściciel powiedział, żeby jeszcze tego nie robić. Będzie wymagać budowania mapy w trakcie gry, nowych skrzyń w `Ataki` i odradzania sterowanego przez serwer. Nie ustalono, co z grą wieloosobową.
- Grafiki przedmiotów w oknie skrzyni (pole `ikona` w `PRZEDMIOTY`). Teraz są emotki z `ReplicatedStorage.ItemIcons`.
- Balans statystyk wrogów, broni i przedmiotów.
- Zapisu postępu nie ma. Nie było o niego prośby.

## Beta: do usunięcia, gdy właściciel powie

- **Panel admina:** `StarterPlayerScripts.AdminPanel`, `ReplicatedStorage.Admin`, blok „BETA: panel admina” na końcu `Ataki` oraz `Moby.dodajCzas` i `Moby.spawnNear`. Golem jest tylko w panelu: bez panelu usuń też rodzaj `Golem` albo daj mu wagę. W kodzie są też odczyty atrybutów `Admin_*`. Panel działa w Studio dla każdego, a w grze tylko dla właściciela.
- **Emotki przedmiotów:** `ReplicatedStorage.ItemIcons`, używane w `OknoSkrzyni`. Zastąpią je grafiki.
- **Dźwięki skrzyni:** `M.DZWIEKI` w `OknoSkrzyni`. Dźwięk przed OPEN i cztery dźwięki otwierania są już od właściciela. Tymczasowy jest jeszcze `itemLoop` (przy pokazanym przedmiocie).
- **Wystawa modeli:** folder `workspace.WystawaBETA`, daleko za górami. Mapa go nie potrzebuje.

## Cudza lub niedokończona praca w Studio

Nie ruszaj bez zgody autora golemów czekających na ocenę: stoją na wystawie, ale na razie tylko w pamięci otwartego Studio. Skryptu golemów z wystawy nie ma w repozytorium.

Mob `Golem` ma własną kopię golema „Mossy Golem” w `ServerScriptService.Moby.Golem`, więc nie zależy od wystawy.

Za zgodą właściciela usunięto 23.12.2026 z `ServerStorage` stare kopie: `Laka`, `Laka_plaska`, `KopiaLobby`, `KopiaPrzedLobby`, `KopiaBudowle`, `KopiaGolemyZWystawy` i `KopiaFilar`. Są w wersji 192 z historii miejsca na Robloksie.
