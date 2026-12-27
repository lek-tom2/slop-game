# Stan gry (v0.1, 23.12.2026)

Aktualizuj ten plik, gdy coś sprawdzisz, dokończysz albo odłożysz.

## Niesprawdzone w Play

Sprawdzone najwyżej w edytorze. Nie zakładaj, że działają:

- [ ] start gry od razu na mapie po usunięciu lobby
- [ ] mapa, przyciski i okno skrzyni po usunięciu nieużywanego kodu (skrypty się wczytują, nic nie używa usuniętych nazw)
- [ ] obrażenia wręcz tylko przy prawdziwym dotknięciu
- [ ] moby 2 razy większe i szybsze: czy chód pasuje do animacji, czy duże moby mieszczą się między drzewami i ruinami, ucieczka przed slime i wojownikiem (szybsze od gracza), zasięgi golema, FPS serwera przy 400 mobach
- [ ] liczby obrażeń nad mobami i nad graczem (`DamageNumbers`, `DamageNumbersView`): sprawdzone w edytorze na symulacji serwera i gracza (właściwa liczba nad właściwym mobem, zabijający cios, pancerz, pauza, limit na ekranie, koszt) i na nieruchomych zdjęciach. Niesprawdzone: Play, wygląd w ruchu, prawdziwa sieć, telefon i kilku graczy
- [ ] piramidy mobów i to, czy nie wspinają się na drzewa
- [ ] skok zielonego slime'a: w edytorze, na prawdziwych skryptach gracza i sztucznych pakietach z serwera, slime rusza się dokładnie według `SlimeHop`, a pozostałe moby co do klatki tak samo jak przed zmianą, także przy wychodzeniu z ziemi, staniu, trafieniu i zmianie rozmiaru z BALANCE. 200 skaczących slime'ów to około 0,5 ms skryptów na klatkę więcej niż bez skoku. Niesprawdzone: Play, telefon i skok slime'ów, które wchodzą na inne moby
- [ ] pisma za level (15 statystyk, cztery jakości, szczęście, kryty, tarcza, pancerz, trudność, przyciski pod kartami): w edytorze, na prawdziwych skryptach serwera z udawanymi graczami, sprawdzone wartości i opisy wszystkich kart, losowanie kart i przedmiotów ze szczęściem, sloty, limity i ceny przycisków, brak złota, kilka leveli naraz, tarcza, regeneracja, więcej kryształków i więcej mobów, a każdą liczbę w BALANCE da się zmienić i cofnąć bez błędu. HUD obejrzany w edytorze na udawanym graczu: sloty, paski, zakładka STATS. Niesprawdzone: Play, telefon, kilku prawdziwych graczy i to, czy wartości są dobre. Obrażenia, szybkość ataku, kryty, pociski i wampiryzm da się poczuć dopiero z bronią
- [ ] nowe okno kart (`CardWindow`) z animacjami, dźwiękami i przyciskami REMOVE, SKIP i SHUFFLE: skrypty uruchomione poza Robloxem, w programie, który udaje obiekty Robloxa, serwer i gracza. Sprawdzone tam: wszystkie mieszanki jakości, jedna, dwie i trzy karty, szybki i spóźniony serwer, odmowy, brak złota, zakupy, kilka leveli naraz, nowa postać, klawisze, mysz, pad, dotyk, osiem rozmiarów ekranu i opisy wszystkich pism na kartach. Niesprawdzone: Studio i Play, prawdziwy wygląd czcionki i obrazków, dźwięki (czy każdy gra od początku do końca swojego fragmentu i razem z ruchem), płynność na telefonie (okno to około 2600 obiektów, z których w klatce zmienia się 100-500), prawdziwa myszka, palec i pad
- [ ] kupowanie użyć REMOVE, SKIP i SHUFFLE: w edytorze, z udawanym zapisem, sklepem i graczami, sprawdzone: zapis, który nie działa, spóźnia się albo gubi odpowiedź, ten sam zakup kilka razy i na dwóch serwerach, wyjście gracza w trakcie, zamykany serwer, nowe życie, kraj bez płatnego losowania, a szanse z ODDS zgadzają się z prawdziwym losowaniem (około 700 tysięcy losowań w 14 sytuacjach). Niesprawdzone: prawdziwy zapis, okno zakupu Robloxa, Play i kilku prawdziwych graczy. Dopóki w `PurchaseConfig` są zera, w grze nic nie jest w sprzedaży
- [ ] gra bez broni: w edytorze, na symulacji serwera i gracza, działają levele, złoto, skrzynie, przedmioty, nowe życie, drugi gracz, wszystkie przyciski ADMIN i wszystkie liczby BALANCE, a moby chodzą tak samo jak przed zmianą. Niesprawdzone: Play, telefon i kilku prawdziwych graczy
- [ ] trzy kolory kryształków, łączenie po 3 minutach i znikanie od 576 studsów
- [ ] animacja łączenia kryształków: losowo skok albo magnes
- [ ] zasięg zbierania 15 studsów
- [ ] dźwięk zbierania kryształków: głośność, rosnący ton i to, jak brzmi zebranie wielu naraz
- [ ] poprawka kryształków, które czasem się nie pokazywały
- [ ] nowe wartości czterech przedmiotów (Lucky Pebble, Light Sandals, Bandage, Crown): policzone w edytorze na funkcjach z `Ataki`, bez grania. Obrażenia sprawdzi się dopiero z nową bronią
- [ ] skały dwa razy większe, kłody i mszyste ruiny na mapie
- [ ] mapa 20 na 20 kafelków po 64 studsy (`MapConfig`): 400 układów terenu z rampami bez błędów, a na 8 całych mapach podłoga, góry, ozdoby i 50 skrzyń sprawdzone w edytorze na prawdziwym kodzie. Czas klatki w edytorze przy 400 mobach taki sam jak na mapie 16 na 16 po 96 (około 17 ms). Niesprawdzone: Play, telefon i kilku graczy. Przy wyłączonej mgle kafelki dalej niż 1024 studsy od gracza mogą się nie wczytać, góry są wczytane zawsze
- [ ] mgła 384 studsy od gracza (`Fog`) i przycisk FOG w panelu admina: wygląd, logika i koszt sprawdzone w edytorze, telefon nie. Od 25.12.2026 błękitna, z łagodnym przejściem od 200 do 384 studsów: w edytorze sprawdzone zdjęcia z sześciu miejsc, prawdziwy kod na kopii `Atmosphere`, czas rysowania (bez zmian) i to, że znikania rzeczy od 480 studsów nie widać. Niesprawdzone: Play, telefon i niska jakość grafiki. Przy 400 mobach zysk jest mały (w edytorze około 40 FPS przed i 42 po), bo prawie cały czas zajmują moby
- [ ] liście drzew i krzaki bez kolizji: przechodzenie gracza i mobów, omijanie samych pni
- [ ] gra z kilkoma graczami naraz: pauza jednego gracza zatrzymuje wszystkich
- [ ] przyciski SPAWN MOB w panelu admina
- [ ] przycisk HITBOXES w panelu admina: w edytorze, na symulacji serwera i gracza, kształty zgadzają się z tym, co liczy serwer (trafienie bronią, dotyk, uderzenia golema, lecące żebro, mob wychodzący z ziemi), a przy 400 mobach liczba FPS się nie zmienia. Niesprawdzone: Play, telefon i kilku graczy
- [ ] golem jako wróg: chód, uderzenie w ziemię, skok z uderzeniem, pył, iskry i losowanie modelu. Sprawdzony w edytorze na symulacji serwera i gracza (uniki, tłum 120 mobów, ściana, urwisko, rampa, drzewo, pauza, śmierć i przeniesienie w trakcie ataku, 200 mobów naraz) i na nieruchomych zdjęciach. Niesprawdzone: Play, opóźnienia prawdziwej sieci, wczytywanie animacji, pył w wielkości z gry, telefon, kilku graczy i balans
- [ ] nowa animacja otwierania skrzyni (issue 19) z nowymi dźwiękami: sprawdzona klatka po klatce w edytorze, bez słuchania i bez klikania przycisków. W Play sprawdź, czy każdy fragment pliku z dźwiękami gra od swojego początku do końca, czy dźwięk przed OPEN powtarza się od 1/3 i czy po DROP / TAKE jest cisza
- [ ] nowe budowle z szarej cegły na mapie: przejścia sprawdzone tylko w edytorze, bez mobów i bez pomiaru wydajności
- [ ] ruch 1:1 z filmu z Megabonka (prototyp): sprawdzony w Play, ale na osobnym, pustym miejscu testowym ze sterowaniem ze skryptu: bieg, seria skoków, ślizg, rampy, krawędzie, ściany, strome zbocza, dodatkowy skok, okno kart w locie, śmierć, 15-60 FPS, a na symulowanym telefonie gałka, przyciski JUMP i SLIDE i obracanie kamery palcem, każde osobno. Na prawdziwej mapie sprawdź skały, ruiny, kłody i walkę z mobami przy dużej prędkości, a poza tym prawdziwy telefon (bieg, skok i ślizg kilkoma palcami naraz), pada i grę kilku osób. Wolniejsze nabieranie prędkości w locie, animacja ślizgu i cały ruch wolniejszy o 13% (`SPEED`) też są sprawdzone tylko na miejscu testowym, na jednym awatarze. Tak samo lądowanie w ślizgu na rampach zbudowanych przez `Mapa.Budowa` (32° i 17°)
- [ ] zderzenia gracza z mobami: sprawdzone w Play, ale na osobnym, pustym miejscu testowym ze sterowaniem ze skryptu, a moby były tam zwykłymi bryłami: bieg, ślizg i skok w każdego moba, hopy po głowach, rampy, tłum 400 mobów, ściana i róg, jeden i trzy golemy, skok golema na gracza, śmierć w tłumie i odrodzenie, sztuczne opóźnienie 120 i 300 ms. Hopy, rampy i ślizg bez mobów wyszły tak samo jak przed zmianą. Niesprawdzone: prawdziwa mapa i modele, prawdziwa sieć, telefon i kilku graczy
- [ ] odepchnięcie gracza po ciosie moba: sprawdzone w Play, ale na osobnym, pustym miejscu testowym ze sterowaniem ze skryptu i mobami jako zwykłymi bryłami: cios każdego moba, żebro szkieleta, golem, ciosy podczas biegu, skoku i ślizgu, rampy, ściana i róg, tłum 100 i 400 mobów, okno kart w trakcie, śmierć i odrodzenie, sztuczne opóźnienie 120 i 300 ms, 20-60 FPS. Seria hopów ma po ciosach tę samą prędkość co bez nich, a z tłumu wybiega się tak samo szybko. Niesprawdzone: prawdziwa mapa i modele, prawdziwa sieć, telefon i kilku graczy. Sprawdź też, czy siła jest dobra
- [ ] kamera na samą mysz (`MouseCamera`): na miejscu testowym działają kursor przy oknie, na czacie i po M, śmierć i odrodzenie, widok z pierwszej osoby, ugięcie przy lądowaniu i lekkie wygładzenie obrotu, ale bez prawdziwej myszy. Sprawdź też menu Robloxa i okno skrzyni
- [ ] wyciszony dźwięk chodzenia (`QuietFootsteps`): sprawdzony w edytorze na sztucznej postaci
- [ ] wychodzenie mobów z ziemi (wysuwanie, trzęsienie, pył) i przenoszenie dalekich mobów bliżej gracza zamiast znikania: sprawdzone w edytorze na symulacji serwera i gracza (czas, brak ciosów w trakcie, pakiety, pauza, 250 mobów) i na nieruchomym podglądzie wyglądu. Przesuw w bok zamiast przechyłu: sprawdzony w edytorze na symulacji gracza (przesuw, brak przechyłu, szkielet, mumia, wojownik i golem wtedy nie chodzą). Niesprawdzone: Play, wygląd w ruchu z kamery gracza, telefon i kilku graczy
- [ ] panel balansu (przycisk BALANCE): sprawdzony w Play, ale na osobnej lokalnej kopii miejsca (wersja ze Studio, z HUD-em ze slotami), z kliknięciami i klawiszami wysyłanymi przez narzędzie: wpisywanie, 2 razy większe żywe moby i golemy, pauza, karty nad panelem, wszystkie liczby razy 1,3, RESET ALL i UNDO, więcej i mniej skrzyń, nowe życie ze zmienionymi liczbami. W edytorze, na symulacji serwera i gracza: przy domyślnych liczbach gra liczy to samo co przed zmianą (także 120 mobów krok po kroku), każda liczba coś zmienia i da się ją przywrócić, zwykły gracz niczego nie zmieni. Niesprawdzone: zapis w prawdziwym DataStore (tylko w sztucznym), zwykły gracz na prawdziwym serwerze, telefon i kilku graczy
- [ ] przyciski NO SHOOTING i FREEZE MOBS w panelu admina oraz rozwijane kategorie w panelu BALANCE: sprawdzone w edytorze, na symulacji serwera i gracza. NO SHOOTING: po kliknięciu broń nie zaczyna nowych strzałów, drugi gracz strzela dalej, włącza się z powrotem. FREEZE MOBS: pojedyncze moby każdego rodzaju, tłum 300 mobów, skały, urwisko i rampa, zaczęty rzut i uderzenia golema, dotyk, popychanie, zabijanie podpory w kupie, dalekie moby. Przy wyłączonych przyciskach 120 mobów idzie krok po kroku tak samo jak przed zmianą. Zwykły gracz nie włączy żadnego z nich. Niesprawdzone: Play, telefon i kilku graczy
- [ ] LOD mobów u gracza (za mgłą schowane, w pełnej mgle bez animacji i z ruchem co 8. klatkę): sprawdzony w edytorze na prawdziwym kodzie `MobyWidok` i `MobyAnimacje` z udawanymi pakietami serwera i 400 mobami (chowanie, powrót zza mgły na miejsce, czasy klatek). Niesprawdzone: Play, wygląd na granicy mgły z kamery gracza, telefon i kilku graczy
- [ ] moby za mgłą: przenoszą się tylko te zza pełnej mgły (384 studsy) i dopiero, gdy jest ich tam 40%, a rysowane są, razem z golemami, najwyżej do 448. Sprawdzone w edytorze, na symulacji serwera i gracza: 39 ze 100 mobów za mgłą (żaden się nie przenosi) i 40 ze 100 (tylko najstarszy), ucieczka przed 120 mobami, powrót, drugi gracz obok nich, FREEZE MOBS, liczba w panelu BALANCE, golem wracający zza mgły. Na zdjęciach z mgłą z 10 miejsc golemów na granicy chowania nie widać. Skutek: gdy gracz szybko hopuje (30 studsów/s i więcej), ma blisko siebie około połowy mobów mniej niż wcześniej, a przy zwykłym biegu tyle samo. Niesprawdzone: Play, telefon i kilku prawdziwych graczy
- [ ] telefon i pad. Nowy HUD (issue 31: ramki „kryształy” i wysuwane statystyki) sprawdzony tylko na komputerze i w symulatorze telefonu w Studio, nie na prawdziwym telefonie; otwieranie statystyk padem, przewijanie panelu palcem i padem oraz zachowanie przy Shift Lock niesprawdzone
- [ ] HUD (issue 31) przy kilku graczach naraz i na telefonie pionowo
- [ ] limit 4 różnych pism (issue 31): w edytorze po czterech przychodzą tylko karty, które gracz już ma. W Play niesprawdzony

Zmierzone w prawdziwej grze, przed ostatnimi zmianami: około 250 mobów, 35-51 FPS u gracza i około 60 KB/s. Przy 500 mobach klatka trwała 23-44 ms. Play w Studio liczy serwer i gracza na jednym komputerze, więc wynik na prawdziwym serwerze może być inny.

Zmierzone w edytorze 24.12.2026 na kodzie gracza (400 mobów, bez serwera): stojący mob prawie nic nie kosztuje, przesunięcie jednego moba to około 6 µs na klatkę, a nowa poza kości szkieletu, mumii albo wojownika około 15 µs. Najwięcej kosztują więc moby blisko gracza, które ruszają się i chodzą w każdej klatce. Dalekie już wcześniej były odświeżane rzadko, więc chowanie ich za mgłą oszczędza tylko około 0,15 ms na klatkę.

## Odłożone

- **Bronie** powstaną od nowa, stare są usunięte (właściciel, 26.12.2026). Do tego czasu gracz nie zabija mobów, więc nie ma z nich złota, expa ani leveli. Karty z pismami można brać po przyciskach leveli w panelu admina. Jak dodać nową broń i kartę: SYSTEMY.md, „Nowa broń i nowa karta”.
- **Ikonki broni** są narysowane, ale nie wgrane do Robloksa. Po wgraniu wystarczy wpisać numer obrazka w `GameIcons.SHEETS`. Do tego czasu w slotach są dwie litery nazwy, a na kartach sama nazwa. Ikonki pism są już wgrane.
- **Pełny restart po śmierci** (nowa mapa i nowe skrzynie). Właściciel powiedział, żeby jeszcze tego nie robić. Będzie wymagać budowania mapy w trakcie gry, nowych skrzyń w `Ataki` i odradzania sterowanego przez serwer. Nie ustalono, co z grą wieloosobową.
- Grafiki przedmiotów w oknie skrzyni (pole `icon` w `BalanceConfig.ITEMS`). Teraz są emotki z `ReplicatedStorage.ItemIcons`.
- Balans statystyk wrogów, broni i przedmiotów. Właściciel ustawia je w panelu BALANCE, a jego liczby trzeba potem wpisać do plików.
- Zapisu postępu nie ma. Nie było o niego prośby. Zapisują się tylko użycia przycisków kupione za Robuxy (DataStore `Purchases`) i liczby z testów w Studio (`BalancePanel`).

## Przed wydaniem gry

To może zrobić tylko właściciel albo osoba z uprawnieniami w grupie, na create.roblox.com:

- **Ankieta o treści gry** (Content ratings): zaznaczyć zakupy za Robuxy i płatne losowe przedmioty, bo kupuje się użycia SHUFFLE.
- **Usuwanie danych gracza na jego prośbę** (Data Stores Manager, RTBF Deletion): dodać DataStore `Purchases` z kluczem `User_{UserId}` i zakresem `global`. Da się to zrobić dopiero po pierwszym zapisie.

## Beta: do usunięcia, gdy właściciel powie

- **Panel admina:** `StarterPlayerScripts.AdminPanel`, `ReplicatedStorage.Admin`, blok „BETA: panel admina” na końcu `Ataki` oraz `Moby.dodajCzas` i `Moby.spawnNear`. Do przycisku HITBOXES należą jeszcze `StarterPlayerScripts.AdminHitboxes`, `Moby.HITBOX` i `onStrike` w `GolemBrain`. Do FREEZE MOBS należą w `Moby` `frozen`, `still` i `wasFar`. W kodzie są też odczyty atrybutów `Admin_*`. Panel działa w Studio dla każdego, a w grze tylko dla właściciela.
- **Panel balansu:** `ServerScriptService.Balance`, `StarterPlayerScripts.BalancePanel` i `BalanceSync`, linie z `Balance` w `Ataki` oraz `Moby.resize` i `Moby.refresh`. `BalanceConfig` i `StarterCharacterScripts.Health` zostają, bo z nich działa gra. Panel działa w Studio dla każdego, a w grze tylko dla właściciela.
- **Emotki przedmiotów:** `ReplicatedStorage.ItemIcons`, używane w `OknoSkrzyni`. Zastąpią je grafiki.
- **Dźwięki skrzyni:** `M.DZWIEKI` w `OknoSkrzyni`. Dźwięk przed OPEN i cztery dźwięki otwierania są już od właściciela. Tymczasowy jest jeszcze `itemLoop` (przy pokazanym przedmiocie).
- **Wystawa modeli:** folder `workspace.WystawaBETA`, za górami, których najdalsze skały mogą zachodzić na jej początek (z gry go nie widać). Mapa go nie potrzebuje. Modele starych broni w `WEAPONS` też na razie zostają, choć broni nie ma już w grze.

## Cudza lub niedokończona praca w Studio

Na wystawie stoją dwa golemy, 1 i 5, te same co w grze. Modele 1A, 1B, 1C, 1D i 5A usunięto 25.12.2026 na prośbę właściciela z wystawy, z gry i z `ServerStorage.GolemyAnimowane`. Są w wersji 264 z historii miejsca na Robloksie. Skryptu, który je zrobił, nie ma w repozytorium.

Mob `Golem` nie zależy od wystawy. Jego modele są w `ReplicatedStorage.GolemModels`, a robi je `budowanie/GolemEnemy.build.luau` z `ServerStorage.GolemyAnimowane`, więc tego folderu też nie usuwaj. Skrypty i wzór moba sprzed tej zmiany są w `ServerStorage.KopiaMobyPrzedGolemem`.

Za zgodą właściciela usunięto 23.12.2026 z `ServerStorage` stare kopie: `Laka`, `Laka_plaska`, `KopiaLobby`, `KopiaPrzedLobby`, `KopiaBudowle`, `KopiaGolemyZWystawy` i `KopiaFilar`. Są w wersji 192 z historii miejsca na Robloksie.
