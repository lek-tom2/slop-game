# Jak działa gra

Opis powstał z kodu w `skrypty/` w wersji v0.1. Gdy opis i kod się różnią, rację ma kod. Zmieniasz system, to popraw też ten plik.

## Przebieg gry

1. Serwer buduje losową mapę (`Mapa`) i stawia 50 skrzyń (`Ataki`).
2. Gracz pojawia się na środku losowego płaskiego kafelka.
3. Moby pojawiają się wokół graczy coraz szybciej i liczniej (`Moby`).
4. Bronie atakują same (`Ataki`). Zabity mob daje od razu złoto i licznik zabitych, a exp zostaje w kryształku (`Kulki`).
5. Level albo otwarta skrzynia **zatrzymuje grę wszystkim graczom**, aż gracz wybierze.
6. Śmierć zeruje graczowi level, bronie, przedmioty, złoto i cenę skrzyni. Gdy nikt nie żyje, znikają też moby i kryształki, a czas gry rusza od zera. Mapa i otwarte skrzynie zostają.

## Serwer (`ServerScriptService`)

### Mapa i moduły w środku

`Mapa` buduje teren przy pierwszym `require`. 20x20 kafelków po 64 studsy (1280x1280, od -640 do 640), poziomy od -2 do +2 co 40 studsów. Bok kafelka (`TILE`) i ich liczba (`TILES`) są tylko w `ReplicatedStorage.MapConfig`, wysokość poziomu w `Mapa` (`KROK`). Teren, rampy i góry dopasowują się same, a drzew, ruin, skał i trawy jest tyle, ile wychodzi na kafelek. Skrzyń jest zawsze 50. Odległości mgły, chowania, szybszych mobów i kryształków są w `MapConfig` w studsach od gracza, więc nie zmieniają się razem z kafelkiem.

| Moduł | Rola |
| --- | --- |
| `UkladBloby`, `UkladSzum` | Dwa generatory terenu, losowany jeden. Atrybut `Uklad` na `Mapa` (`Bloby` albo `Szum`) wymusza konkretny. |
| `Rampy` | Rampy tak, by na każdy kafelek dało się dojść. Poziom w górę na jednym kafelku (32 stopnie) albo na dwóch (17,4). `Rampy.sprawdz` zwraca listę błędów. |
| `Budowa` | Składa teren z dużych połączonych części. |
| `Ozdoby` | Drzewa, krzaki, kłody, skały, trawa i 8 grup ruin. Klonuje bryły z folderu `Mapa.Wzory`. |
| `Struktury` | 11 rodzajów ruin: House, Colonnade, Round Tower, Gate Wall, Stone Circle, Aqueduct, Castle, Sanctuary, Obelisk Court, Mossy Gate, Pillar Hall. Wszystkie z gotowych brył z `Mapa.Wzory`. |
| `Gory` | Góry dookoła mapy i niewidzialna ściana na jej brzegu. |

Dla innych skryptów:
- `Mapa.wysokosc(x, z)`: wysokość podłogi. Poza mapą zwraca 0.
- `Mapa.czyWolne(x, z, promien)`: czy można tu coś postawić.
- `Mapa.punktStartu()`: losowe miejsce startu.

Ważne: środek każdego kafelka (10 studsów) i wejścia na rampy muszą zostać puste. Liście drzew i krzaków nie mają kolizji (gracz, moby i kamera przez nie przechodzą), twardy jest tylko pień z gałęziami.

### Moby

Moby to zakotwiczone części bez Humanoida, przesuwane przez serwer. Dzięki temu może ich być kilkaset. Uruchamia je `MobyStart`.

| Rodzaj w kodzie | Kto to | HP | Prędkość | Obrażenia | Waga losowania | Exp | Złoto |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Kulak` | zielony slime | 10 | 9 | 5 | 50 | 1 | 1 |
| `Szkielet` | klasyczny szkielet, rzuca połówką żebra (8 obrażeń, 9-45 studsów) | 15 | 8 | 6 | 20 | 2 | 2 |
| `Mumia` | mumia | 30 | 6.5 | 10 | 15 | 3 | 3 |
| `Wojownik` | szkielet wojownik | 45 | 10 | 12 | 15 | 4 | 4 |
| `Golem` | golem, tylko z panelu admina (beta) | 200 | 5 | 25 | brak | 25 | 25 |

Statystyki są w `Moby.RODZAJE`, exp i złoto w `EXP_ZA` i `ZLOTO_ZA` w `Ataki`. Wszystkie rodzaje z wagą pojawiają się od początku. HP rośnie z czasem: `hp * (1 + sekundy / 180)`.

- **Limit:** 250 mobów (`MAX_MOBOW`), w panelu admina 1-500.
- **Pojawianie:** zwykle 100-120 studsów od gracza, nigdy bliżej niż 70, przed biegnącym do 40% dalej. Nie przy krawędzi wyższego kafelka, bo wychodzący z ziemi mob wystawałby ze ściany.
- **Wychodzenie z ziemi:** każdy nowy i przeniesiony mob przez 1,2 s wysuwa się z ziemi, lekko drgając w lewo i w prawo (cały model, bez przechyłu), w pikselowym pyle. W tym czasie stoi i patrzy na gracza, nie rani i nie rzuca, ale można go trafić. Czas, głębokość, siła drgania i ilość pyłu są w `ReplicatedStorage.MobyWychodzenie`.
- **Daleko od graczy:** powyżej 180 studsów mob rzadziej sprawdza kierunek i nie zderza się z innymi, powyżej 384 (`MapConfig.HURRY_FROM`) idzie 1,5 raza szybciej. Gdy co najmniej 40% mobów jest dalej niż 180 (`PROG_ZGUBIONYCH`), najstarszy z nich (po jednym na klatkę) przenosi się w pobliże gracza, w zwykłą odległość pojawiania się, i znów wychodzi z ziemi. Nic nie znika: zdrowie, rodzaj i exp zostają.
- **Ruch w pionie:** spadają z normalną grawitacją, wspinają się 12 studsów na sekundę.
- **Stosy:** szybszy mob wchodzi na wolniejszego tylko wtedy, gdy ten stoi na ziemi albo na co najmniej dwóch innych. Z tego wychodzą niskie piramidy, nie wieże.
- **Przeszkody:** ozdoby mapy są po starcie zamieniane na siatkę co 1 stud. Mob wybiera, co szybsze: obejść czy wejść. Na przeszkody wyższe niż 8 studsów się nie wspina. Drzewo liczy się na wysokość całego pnia, więc moby je obchodzą, a przez liście i krzaki przechodzą.
- **Dotyk:** bryła moba musi stykać się z postacią w poziomie i w pionie przez 0,1 s. Potem mob bije co 0,8 s (slime) albo 1,2-1,25 s (reszta), golem co 1,5 s. Po ciosie gracz jest nietykalny przez 0,3 s.

Dla innych skryptów: `Moby.obrazenia(mob, ile, gracz)`, `Moby.wPromieniu(pozycja, promien)`, `Moby.Zabity.Event` (mob, rodzaj, pozycja, zabojca), `Moby.pauza`, `Moby.czas()`, `Moby.liczba()`, `Moby.wyczysc()`, `Moby.wychodzi(mob)` (czy mob jeszcze wychodzi z ziemi).

**Golem** ma kilka części: serwer rusza jedną niewidoczną bryłą (8 x 10,5 x 8), a `MobyWidok` dosuwa do niej 21 widocznych części. Inne moby nie wchodzą mu na głowę (`bezWchodzenia`), a naraz może żyć najwyżej 10 (`maxNaraz`). Nie ma animacji chodu. Moby obok gracza stawia `Moby.spawnNear(rodzaj, pozycja, kierunek, ile)`.

**Sieć:** części mobów leżą na serwerze w `ServerStorage.MobySerwer` i nie trafiają do graczy. Serwer wysyła 20 razy na sekundę skrót ruchu (10 bajtów na moba), a klient rysuje własne kopie. **Zmiana wyglądu części na serwerze nie będzie widoczna u graczy.** Błysk, rzut i zniknięcie idą przez `MobyZdarzenia`. Bajt rodzaju w pakiecie to numer rodzaju (1-63) + 64, gdy mob wychodzi z ziemi, + 128, gdy jest daleko. Wychodzenie liczy się od czasu pierwszego pakietu z tym mobem, tak samo u serwera i u gracza. Przeniesiony mob ma ten sam numer, a gracz robi mu nową kopię w nowym miejscu.

### Ataki

Bronie, levele, karty, przedmioty i skrzynie. Na końcu pliku jest blok panelu admina (beta).

- **Bronie w grze** (`WEAPONS_IN_GAME`): Spear (na start, `START_WEAPON`), Boomerang, Orbit Stones i Acid Flask. Ich działanie jest w module `Weapons`, opisanym niżej. Do 5 poziomu, każdy poziom to +30% obrażeń i 10% krótszy odstęp.
- **Na razie wyjęte z gry:** `Pocisk` (Bolt, celuje w 3D w najbliższego widocznego moba), `Aura` i `Ciecie` (Slash). Ich kod został w `Ataki`, a dopisanie nazwy do `WEAPONS_IN_GAME` przywraca broń.
- **Ulepszenia:** Boots, Heart, Power, Clock, do 5 poziomu.
- **Exp na kolejny level:** `5 + level * 5`.
- **Skrzynie:** 50 na mapę, ustawiane raz na starcie. Otwarte nie wracają. Pierwsza kosztuje 10 złota, każda następna gracza dwa razy więcej.
- **Przedmioty:** 11 sztuk, szanse: Common 60%, Rare 28%, Epic 10%, Legendary 2%.
- Pociski zatrzymuje ziemia (`podZiemia`), a celowanie pomija moby zasłonięte ziemią (`czystyStrzal`). Użyj obu w każdej nowej broni strzelającej (w `Weapons` to samo robią `underground` i `clearShot`). Drzewa, skały i ruiny pocisków nie zatrzymują.

### Weapons

Działanie nowych broni. `Ataki` decyduje, kto ma którą broń i kiedy strzela, a `Weapons` liczy loty i trafienia. Liczby, nazwy i opisy na karty są w `Weapons.Config`. Kod jest po angielsku.

| Id | Nazwa | Co robi | Odstęp | Obrażenia | W grze |
| --- | --- | --- | --- | --- | --- |
| `Spear` | Spear | przebija kilka mobów w linii | 1,8 s | 18 | tak, na start |
| `Boomerang` | Boomerang | przecina moby w locie i drugi raz, gdy wraca | 1,6 s | 7 | tak |
| `OrbitStones` | Orbit Stones | kamienie krążą wokół gracza przez 3 s | 5 s | 7 za trafienie | tak |
| `AcidFlask` | Acid Flask | kałuża kwasu rani przez 3 s | 4 s | 4 co 0,5 s | tak |
| `ScatterShot` | Scatter Shot | wachlarz 5 pocisków na krótki dystans | 1,4 s | 5 za pocisk | nie |
| `Seeker` | Seeker | goni najdalszego moba, bliższe omija | 1,2 s | 14 | nie |
| `SparkChain` | Spark Chain | piorun skacze po 4 mobach, coraz słabszy | 1,6 s | 10 | nie |
| `SpikeMine` | Spike Mine | zostawia miny, które wybuchają pod mobami | 2,5 s | 20 | nie |
| `Meteor` | Meteor | po 1 s spada na największy tłum | 5 s | 30 | nie |
| `Turret` | Turret | wieżyczka stoi 6 s i strzela sama | 8 s | 8 za strzał | nie |

- `weapons:fire(id, gracz, hrp, obrażenia, poziom, dodatkowe)`: jeden atak. `false` oznacza brak celu, wtedy `Ataki` próbuje znowu po 0,2 s. `dodatkowe` to liczba przedmiotów Quiver: każdy dokłada włócznię, bumerang i butelkę kwasu.
- `weapons:update(dt)` co klatkę, ale nie w pauzie. `weapons:clear(gracz)` na początku biegu i gdy gracz wychodzi z gry.
- **Rysowanie:** serwer nie tworzy żadnych części. Mówi tylko, co się pojawiło, zmieniło albo zniknęło (`show` i `hide`, dalej przez `WeaponEvents`), a lot rysuje u siebie każdy gracz w `WeaponsView`. Na razie są to proste klocki.
- **Kolejna broń z tabeli do gry:** dodaj jej kształt w `LOOKS` w `WeaponsView`, w `Weapons` wywołaj dla niej `show` (pociski `Shot` już to robią) i dopisz jej id do `WEAPONS_IN_GAME` w `Ataki`.
- **Testy bez Robloksa:** `testy/run.sh` (potrzebny program `luau`).

### Kulki (kryształki expa)

Serwer trzyma tylko pozycje i exp, rysuje klient (`KulkiWidok`).

- Kolor zależy od ilości expa w środku: 1-4 niebieski, 5-24 fioletowy, od 25 czerwony. Losowane moby dają 1-4, więc u nich fioletowe i czerwone powstają tylko z łączenia. Golem daje 25, czyli od razu czerwony.
- Zbieranie: 15 studsów w poziomie, 21 w pionie. Kryształek leci 0,3 s i dopiero wtedy exp się dolicza. Śmierć w trakcie lotu oznacza utratę tego expa.
- Łączenie: kryształek, który poleży 3 minuty gry (w pauzie czas stoi), wlatuje w najbliższy i oddaje mu swój exp, wszędzie, także tuż przy graczu. Ten drugi zostaje na swoim miejscu i liczy 3 minuty od nowa. Kryształek lecący do gracza już się nie łączy. Łączy się najwyżej jeden co 0,1 s, więc nie ma skoków czasu klatki. Exp się sumuje i nie przepada.
- Animacja łączenia: za każdym razem losowo HOP (skok z saltem) albo MAGNET (cofa się i wpada prosto w drugi), ale nigdy trzy razy z rzędu ta sama. To sam wygląd, exp jest połączony od razu. Każdy gracz losuje i rysuje ją u siebie, tylko wtedy, gdy widzi któryś z tych dwóch kryształków, najwyżej 16 naraz. W pauzie stoi. Gdy gracz zbierze cel w trakcie, lecą do niego oba.
- Limit: powyżej 1000 kryształków na mapie najstarszy łączy się od razu, bez czekania 3 minut. Dzieje się to dopiero, gdy na sekundę zostaje więcej niż około 4 niezebranych.
- Wczytywanie: od 576 studsów w poziomie od gracza (`MapConfig.CRYSTALS_FROM`) kryształek nie ma u niego modelu. Klient pamięta tylko miejsce i kolor, a model tworzy, gdy gracz podejdzie. Każdy gracz ma to osobno.
- Exp dostaje ten, kto zebrał, a nie ten, kto zabił.

## Klient (`StarterPlayerScripts`)

| Skrypt | Rola |
| --- | --- |
| `MobyWidok` | Rysuje moby z pakietów serwera, 0,1 s za serwerem, i ich wychodzenie z ziemi. Przesunięcie w dół i w bok dostaje główna część moba, więc wszystko, co jedzie za nią, wychodzi razem z nią. Trzęsienie to przesuw całego moba w lewo i w prawo, bez przechyłu. Póki mob wychodzi, kopia ma atrybut `Wychodzi`, a `MobyAnimacje` i `GolemView` nie biorą wtedy przesuwu za chód. Pył: jedna niewidoczna część `workspace.PylWychodzenia`, najwyżej `PYL_NA_SEKUNDE` cząstek na sekundę. Za mgłą (dalej niż atrybut `FogHideFrom` od gracza, czyli od `camera.Focus`, jak w `Fog`) kopia jest schowana (`LocalTransparencyModifier = 1`) i stoi, ale zostaje w `workspace.Moby`. W pełnej mgle, do 96 studsów bliżej, przesuwa się co 8. klatkę. Golema to nie dotyczy, a bez mgły nic się nie chowa. |
| `WeaponsView` | Rysuje bronie z modułu `Weapons`: włócznie, bumerangi, kamienie i kwas. |
| `MobyAnimacje` | Rusza kośćmi szkieletów i mumii. Wszystkie moby jednego rodzaju są w tej samej chwili kroku. Kopia z atrybutem `Wychodzi` (wychodzi z ziemi) nie chodzi. W pełnej mgle i za nią (od `MapConfig.FOG_FULL` studsów od gracza) kończyny stoją. **Po zmianie prędkości moba popraw tu `TEMPO`.** |
| `KulkiWidok` | Rysuje kryształki i ich łączenie (`CrystalMerge`). Gdy kryształek doleci do tego gracza, gra dźwięk (`CrystalSound`). |
| `MobyHUD` | Górny pasek, lista przedmiotów i wybór kart (mysz albo klawisze 1, 2, 3). |
| `OknoSkrzyni` | Otwiera okno skrzyni i odsyła wybór gracza. Dopóki okno jest otwarte, gracz nie skacze, a spacja pomija animację. |
| `Fog` | Mgła wokół gracza, na testach. Do około 200 studsów jest czysto, potem błękitna mgła stopniowo gęstnieje, a od 384 (`FOG_FULL`) nic nie widać. Od 480 (`HIDE_FROM`) ozdoby i skrzynki nie są rysowane i nie rzucają cienia, a kolizje zostają. Włącza ją i wyłącza atrybut `Fog` na `workspace` (przycisk FOG w panelu admina), a stan na start ustawia `ON` w skrypcie. Inne skrypty czytają z `FogHideFrom`, ile studsów od gracza nic już nie widać (brak atrybutu: mgły nie ma). Oba atrybuty są tylko u klienta. Odległości są w `MapConfig`. Lekka mgła zaczyna się `FADE` studsów przed pełną; `FADE` pasuje do gęstości (`LOOK.Density`), więc zmieniaj je razem. Rzadka mgła na długim odcinku daje miękkie przejście, a gęsta na krótkim (0,82 i 90) robi na ziemi i klifach ciemną, ostrą krawędź. `LOOK.Offset` większy od 0 zostawia góry jako blade kształty na tle nieba. |
| `PikselPrompt` | Rysuje pikselowy przycisk dla ProximityPrompt ze stylem Custom. |
| `QuietFootsteps` | Wycisza domyślny dźwięk chodzenia Robloxa u każdej postaci. Skok, lądowanie i reszta grają dalej. |
| `AdminPanel` | Panel admina, część bety. |

## Wspólne (`ReplicatedStorage`)

- `MapConfig`: bok kafelka w studsach (`TILE`), liczba kafelków wzdłuż mapy (`TILES`) i odległości od gracza w studsach (`FOG_FULL`, `HIDE_FROM`, `HURRY_FROM`, `CRYSTALS_FROM`), jedyne miejsce, w którym się je zmienia. Czytają go `Mapa`, `Moby` i `Kulki` na serwerze oraz `Fog`, `MobyWidok` i `MobyAnimacje` u gracza. `TILE * TILES` najwyżej 2046, bo w pakietach pozycje mobów i kryształków mieszczą się do 1023 studsów od środka mapy.
- `Piksele`: klocki pikselowego UI i czcionka Arcade (najostrzejsza w rozmiarach 8, 16, 24, 32).
- `PasekHUD`: wygląd górnego paska.
- `ModelSkrzyni`: model skrzyni, ten sam na mapie i w oknie.
- `OknoSkrzyni`: okno otwierania skrzyni z animacją: trzęsienie, wybuch wieka, awans rzadkości od Common do wylosowanej, odsłona. Czasy faz są w tabeli `TIMES` na górze pliku, zmierzone w dźwiękach otwierania (każda rzadkość ma inne), więc zmieniaj je razem z dźwiękami. Kliknięcie, dotyk i `ster.skip()` od razu pokazują przedmiot. Zdarzenia po OPEN są dodawane przez `at(czas, funkcja)`. Dźwięki są w tabeli `M.DZWIEKI`: `beforeOpen` od pokazania okna do OPEN (raz w całości, potem w pętli od `loopFrom`), `open1`-`open4` od OPEN, `itemLoop` w pętli, dopóki widać przedmiot. Po DROP / TAKE wszystko milknie w `CLOSE_FADE`, a same przyciski nie mają dźwięku. `beforeOpen` i `open1`-`open4` to fragmenty jednego wgranego pliku (`region`, w sekundach), bo Roblox ogranicza liczbę wgrań. Fragment musi mieć ustawione `TimePosition` na swój początek, inaczej dźwięk, który się jeszcze wczytuje, rusza od początku pliku. `M.preload()` zostawia w `SoundService` po jednym dźwięku z każdego pliku, bez tego każdy nowy spóźnia się o około 0,4 s.
- `ItemIcons` (beta): emotki zamiast grafik przedmiotów i ich pikselowe sylwetki, z których powstaje obwódka w kolorze rzadkości (`UIStroke` nie rysuje się wokół emotek). Nowa emotka wymaga też wpisu w `SILHOUETTES`, inaczej nie ma obwódki. Przedmiot z ustawioną `ikona` w `Ataki` pokazuje obrazek po wylosowaniu, bez obwódki.
- `CrystalSound`: dźwięk zbierania kryształków, słyszy go tylko zbierający. Przy zbieraniu pod rząd ton rośnie, a po 0,8 s przerwy zaczyna od początku. Fioletowy kryształek gra dwoma głosami, czerwony czterema. Najwyżej około 20 kryształków na sekundę ma dźwięk, nadmiar czeka do 0,58 s albo milczy (exp liczy się zawsze). Głośność: `M.VOLUME`.
- `CrystalMerge`: dwie animacje, w których jeden kryształek wlatuje w drugi, i losowanie między nimi. Każda to jeden wpis w `ANIMATIONS`: ile trwa i jak rysować oba kryształki oraz piksele w danej chwili. Piksele widać do 120 studsów od kamery.
- `RuchMobow`: dane animacji. Plik tworzy `tekstury/generuj_ruch.pl`, nie poprawiaj go ręcznie.
- `MobyWychodzenie`: liczby wychodzenia mobów z ziemi, wspólne dla `Moby` i `MobyWidok` (`CZAS`, `GLEBOKOSC`, `PRZESUW`, `TRZESIENIE_HZ`, ilość pyłu) i funkcja `przesuniecie(wiek, wysokosc, rozmiar, los)`: o ile mob jest pod ziemią i o ile w bok. Wzór może mieć atrybut `WysokoscWidoku`, gdy widoczny model jest wyższy niż bryła do zderzeń: wtedy chowa się na tę wysokość.

## Połączenia

| Nazwa | Kierunek | Do czego |
| --- | --- | --- |
| `LevelUp` | w obie strony | karty do wyboru i numer wybranej |
| `Lup` | w obie strony | łup ze skrzyni i `zabierz` albo `wyrzuc` |
| `Admin` | klient do serwera | panel admina (beta) |
| `MobyRuch` (Unreliable), `MobyZdarzenia` | serwer do klienta | moby, tworzone przy starcie gry |
| `KulkiZdarzenia` | w obie strony | kryształki, tworzone przy starcie gry |
| `WeaponEvents` | serwer do klienta | co rysuje `WeaponsView`, tworzone przy starcie gry |

Atrybuty gracza: `Exp`, `ExpMax`, `Level`, `Zabite`, `Zloto`, `Pancerz`, `KosztSkrzynki`, `Przedmioty`. Atrybuty `workspace`: `SurvCzas`, `SurvMoby`, `MobyPauza`. Atrybuty `Admin_*` należą do panelu admina.

## Czego nie ma w repozytorium

Te rzeczy są tylko w miejscu na Robloksie i skrypty na nie czekają:

- `ServerScriptService.Moby`: MeshParty `Slime`, `Szkielet`, `Mumia`, `Wojownik`, `Zebro` oraz Part `Golem` z 21 częściami w środku (robi go `budowanie/MobGolem.build.luau` z golema na wystawie).
- `ServerScriptService.Mapa.Wzory`: 65 wzorów (drzewa, krzaki, trawa, skały, kłody, elementy ruin). Bez wzorów `Ruin*` skrypt `Struktury` nie działa. Jak powstały: `budowanie/Budowle.build.luau`. Stare budowle są w wersji 192 z historii miejsca, w `ServerStorage.KopiaBudowle` (później usuniętym).
- `ReplicatedStorage`: RemoteEventy `LevelUp`, `Lup`, `Admin` oraz bryły `KrysztalExp`, `KrysztalExp5`, `KrysztalExp25`.
- `ReplicatedStorage.MobyWychodzenie.Pyl`: ParticleEmitter z pikselowym pyłem (obrazek 136726216905675, ten sam co przy golemach z animacjami, tylko mniejszy, Lifetime 0,3-0,55 s). Bez niego moby wychodzą z ziemi bez pyłu.
- `MaterialService`: warianty materiałów poniżej.

| Wariant | Materiał bazowy | Obrazek | Studsów na kafelek |
| --- | --- | --- | --- |
| `TrawaPixel` | Grass | 108136778369740 | 24 |
| `KamienPixel` | Rock | 110222288632304 | 24 |
| `SkalaPixel` | Rock | 110222288632304 | 9 |
| `RuinyPixel` | Brick | 96261790282079 | 8 |
| `GoryPixel` | Cobblestone | 88048461927597 | 64 |
| `ZelazoPixel` | Metal | 88048461927597 | 8 |
| `DrewnoPixel` | Wood | 138317124032494 | 8 |
| `ZlotoPixel` | Metal | 124744493643389 | 8 |
| `KoraPixel` | Wood | 110222288632304 | 9 |
| `LisciePixel` | LeafyGrass | 117946388884755 | 14 |
| `PedyPixel` | LeafyGrass | 102784071057168 | 8 |
| `MurPixel`, `LiscPixel` | Cobblestone, LeafyGrass | 88048461927597, 110222288632304 | 48, 14 |

`MurPixel` i `LiscPixel` są potrzebne tylko starej mapie z murem w `ServerStorage.MapaZMurem`.

## Pułapki

- **Nie uruchamiaj całego `budowanie/Wzory.build.luau` na prawdziwym folderze.** Kasuje on `Mapa.Wzory` i nie odtwarza wszystkich 65 wzorów (brakuje m.in. kłód, mszystych ruin i budowli z szarej cegły). Najpierw buduj w osobnym folderze.
- **Nie uruchamiaj `budowanie/WystawaBETA.build.luau`**, bo usunie z wystawy kłody i mszyste ruiny, a nowe budowle zamieni na stare.
- `budowanie/Filar.build.luau` i `budowanie/MobGolem.build.luau` same nie zadziałają: ich wzorów (`ServerStorage.KopiaFilar` i golema „Mossy Golem” z wystawy) nie ma już w miejscu, ale są w wersji 192 z historii na Robloksie. Gotowy mob to `ServerScriptService.Moby.Golem`.
- Slime ma twarz po stronie +Z, dlatego `Moby` ustawia bryły tyłem do kierunku ruchu.
- `Neon` mocno rozjaśnia kolory, więc wybieraj ciemniejsze niż na podglądzie.
- Świeżo wgrana tekstura może być przez chwilę biała.
- Miejsce ma włączone StreamingEnabled: dalekie części mogą nie istnieć u gracza.
