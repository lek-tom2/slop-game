# Stan gry (v0.1, 23.12.2026)

Aktualizuj ten plik, gdy coś sprawdzisz, dokończysz albo odłożysz.

## Niesprawdzone w Play

Sprawdzone najwyżej w edytorze. Nie zakładaj, że działają:

- [ ] start gry od razu na mapie po usunięciu lobby
- [ ] mapa, przyciski i okno skrzyni po usunięciu nieużywanego kodu (skrypty się wczytują, nic nie używa usuniętych nazw)
- [ ] obrażenia wręcz tylko przy prawdziwym dotknięciu
- [ ] piramidy mobów i to, czy nie wspinają się na drzewa
- [ ] nowe bronie Spear, Boomerang, Orbit Stones i Acid Flask: w Play działają u jednego gracza na komputerze, także na rampach. Niesprawdzone: balans, FPS u gracza przy wielu mobach, telefon i kilku graczy
- [ ] trzy kolory kryształków, łączenie po 3 minutach i znikanie od 576 studsów
- [ ] animacja łączenia kryształków: losowo skok albo magnes
- [ ] zasięg zbierania 15 studsów
- [ ] dźwięk zbierania kryształków: głośność, rosnący ton i to, jak brzmi zebranie wielu naraz
- [ ] poprawka kryształków, które czasem się nie pokazywały
- [ ] nowe wartości karty Boots i czterech przedmiotów (Lucky Pebble, Light Sandals, Bandage, Crown): policzone w edytorze na funkcjach z `Ataki`, bez grania
- [ ] skały dwa razy większe, kłody i mszyste ruiny na mapie
- [ ] mapa 20 na 20 kafelków po 64 studsy (`MapConfig`): 400 układów terenu z rampami bez błędów, a na 8 całych mapach podłoga, góry, ozdoby i 50 skrzyń sprawdzone w edytorze na prawdziwym kodzie. Czas klatki w edytorze przy 400 mobach taki sam jak na mapie 16 na 16 po 96 (około 17 ms). Niesprawdzone: Play, telefon i kilku graczy. Przy wyłączonej mgle kafelki dalej niż 1024 studsy od gracza mogą się nie wczytać, góry są wczytane zawsze
- [ ] mgła 384 studsy od gracza (`Fog`) i przycisk FOG w panelu admina: wygląd, logika i koszt sprawdzone w edytorze, telefon nie. Od 25.12.2026 błękitna, z łagodnym przejściem od 200 do 384 studsów: w edytorze sprawdzone zdjęcia z sześciu miejsc, prawdziwy kod na kopii `Atmosphere`, czas rysowania (bez zmian) i to, że znikania rzeczy od 480 studsów nie widać. Niesprawdzone: Play, telefon i niska jakość grafiki. Przy 400 mobach zysk jest mały (w edytorze około 40 FPS przed i 42 po), bo prawie cały czas zajmują moby
- [ ] liście drzew i krzaki bez kolizji: przechodzenie gracza i mobów, omijanie samych pni
- [ ] gra z kilkoma graczami naraz: pauza jednego gracza zatrzymuje wszystkich
- [ ] przyciski SPAWN MOB w panelu admina i golem w grze (dotyk, wspinanie i omijanie sprawdzone tylko w edytorze)
- [ ] nowa animacja otwierania skrzyni (issue 19) z nowymi dźwiękami: sprawdzona klatka po klatce w edytorze, bez słuchania i bez klikania przycisków. W Play sprawdź, czy każdy fragment pliku z dźwiękami gra od swojego początku do końca, czy dźwięk przed OPEN powtarza się od 1/3 i czy po DROP / TAKE jest cisza
- [ ] nowe budowle z szarej cegły na mapie: przejścia sprawdzone tylko w edytorze, bez mobów i bez pomiaru wydajności
- [ ] wyciszony dźwięk chodzenia (`QuietFootsteps`): sprawdzony w edytorze na sztucznej postaci
- [ ] wychodzenie mobów z ziemi (wysuwanie, trzęsienie, pył) i przenoszenie dalekich mobów bliżej gracza zamiast znikania: sprawdzone w edytorze na symulacji serwera i gracza (czas, brak ciosów w trakcie, pakiety, pauza, 250 mobów) i na nieruchomym podglądzie wyglądu. Przesuw w bok zamiast przechyłu: sprawdzony w edytorze na symulacji gracza (przesuw, brak przechyłu, szkielet, mumia i wojownik wtedy nie chodzą). Niesprawdzone: Play, wygląd w ruchu z kamery gracza, telefon i kilku graczy
- [ ] LOD mobów u gracza (za mgłą schowane, w pełnej mgle bez animacji i z ruchem co 8. klatkę): sprawdzony w edytorze na prawdziwym kodzie `MobyWidok` i `MobyAnimacje` z udawanymi pakietami serwera i 400 mobami (chowanie, powrót zza mgły na miejsce, czasy klatek). Niesprawdzone: Play, wygląd na granicy mgły z kamery gracza, telefon i kilku graczy
- [ ] telefon i pad

Zmierzone w prawdziwej grze, przed ostatnimi zmianami: około 250 mobów, 35-51 FPS u gracza i około 60 KB/s. Przy 500 mobach klatka trwała 23-44 ms. Play w Studio liczy serwer i gracza na jednym komputerze, więc wynik na prawdziwym serwerze może być inny.

Zmierzone w edytorze 24.12.2026 na kodzie gracza (400 mobów, bez serwera): stojący mob prawie nic nie kosztuje, przesunięcie jednego moba to około 6 µs na klatkę, a nowa poza kości szkieletu, mumii albo wojownika około 15 µs. Najwięcej kosztują więc moby blisko gracza, które ruszają się i chodzą w każdej klatce. Dalekie już wcześniej były odświeżane rzadko, więc chowanie ich za mgłą oszczędza tylko około 0,15 ms na klatkę.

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
- **Wystawa modeli:** folder `workspace.WystawaBETA`, za górami, których najdalsze skały mogą zachodzić na jej początek (z gry go nie widać). Mapa go nie potrzebuje.

## Cudza lub niedokończona praca w Studio

Nie ruszaj bez zgody autora golemów czekających na ocenę: stoją na wystawie, ale na razie tylko w pamięci otwartego Studio. Skryptu golemów z wystawy nie ma w repozytorium.

Mob `Golem` ma własną kopię golema „Mossy Golem” w `ServerScriptService.Moby.Golem`, więc nie zależy od wystawy.

Za zgodą właściciela usunięto 23.12.2026 z `ServerStorage` stare kopie: `Laka`, `Laka_plaska`, `KopiaLobby`, `KopiaPrzedLobby`, `KopiaBudowle`, `KopiaGolemyZWystawy` i `KopiaFilar`. Są w wersji 192 z historii miejsca na Robloksie.
