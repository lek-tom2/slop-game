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

`Mapa` buduje teren przy pierwszym `require`. 16x16 kafelków po 64 studsy (1024x1024, od -512 do 512), poziomy od -2 do +2 co 40 studsów.

| Moduł | Rola |
| --- | --- |
| `UkladBloby`, `UkladSzum` | Dwa generatory terenu, losowany jeden. Atrybut `Uklad` na `Mapa` (`Bloby` albo `Szum`) wymusza konkretny. |
| `Rampy` | Rampy tak, by na każdy kafelek dało się dojść. `Rampy.sprawdz` zwraca listę błędów. |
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

Wszystkie moby są 2 razy większe od swoich brył i chodzą 2 razy szybciej (`MOB_SCALE`, `MOB_SPEED` w `Moby`; golem: `SCALE`, `BODY`, `SPEED` w `GolemConfig`). Prędkości w tabeli są już razy 2. Serwer powiększa kopie brył razem z kośćmi (`Model:ScaleTo`), a wzór dostaje atrybut `Scale`, z którego `MobyAnimacje` wydłuża krok. Zasięgi przeszkód i siatek (`POLE_ZASIEG`, `SIATKA_ZAPAS`) liczą się z największego moba.

| Rodzaj w kodzie | Kto to | HP | Prędkość | Obrażenia | Waga losowania | Exp | Złoto |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Kulak` | zielony slime | 10 | 18 | 5 | 50 | 1 | 1 |
| `Szkielet` | klasyczny szkielet, rzuca połówką żebra (8 obrażeń, 9-45 studsów) | 15 | 16 | 6 | 20 | 2 | 2 |
| `Mumia` | mumia | 30 | 13 | 10 | 15 | 3 | 3 |
| `Wojownik` | szkielet wojownik | 45 | 20 | 12 | 15 | 4 | 4 |
| `Golem` | golem, jeden z dwóch modeli | 200 | 6 | 10 za dotyk, 35 i 40 za uderzenia | 2 | 25 | 25 |

Statystyki są w `Moby.RODZAJE`, exp i złoto w `EXP` i `GOLD` w `BalanceConfig`, a wszystkie liczby golema w `ReplicatedStorage.GolemConfig`. Golem pojawia się od 60 sekundy, pozostałe rodzaje od początku. HP rośnie z czasem: `hp * (1 + sekundy / 180)`. Ta liczba i tempo fal są w `BalanceConfig.WAVES`.

- **Limit:** 250 mobów (`MAX_MOBOW`), w panelu admina 1-500.
- **Pojawianie:** zwykle 100-120 studsów od gracza, nigdy bliżej niż 70, przed biegnącym do 40% dalej. Nie przy krawędzi wyższego kafelka, bo wychodzący z ziemi mob wystawałby ze ściany.
- **Wychodzenie z ziemi:** każdy nowy i przeniesiony mob przez 1,2 s wysuwa się z ziemi, lekko drgając w lewo i w prawo (cały model, bez przechyłu), w pikselowym pyle. W tym czasie stoi i patrzy na gracza, nie rani i nie rzuca, ale można go trafić. Czas, głębokość, siła drgania i ilość pyłu są w `ReplicatedStorage.MobyWychodzenie`.
- **Daleko od graczy:** powyżej 180 studsów mob rzadziej sprawdza kierunek i nie zderza się z innymi, powyżej 256 idzie 1,5 raza szybciej. Gdy co najmniej 40% mobów jest dalej niż 180 (`PROG_ZGUBIONYCH`), najstarszy z nich (po jednym na klatkę) przenosi się w pobliże gracza, w zwykłą odległość pojawiania się, i znów wychodzi z ziemi. Nic nie znika: zdrowie, rodzaj i exp zostają.
- **Ruch w pionie:** spadają z normalną grawitacją, wspinają się 12 studsów na sekundę.
- **Stosy:** szybszy mob wchodzi na wolniejszego tylko wtedy, gdy ten stoi na ziemi albo na co najmniej dwóch innych. Z tego wychodzą niskie piramidy, nie wieże.
- **Przeszkody:** ozdoby mapy są po starcie zamieniane na siatkę co 1 stud. Mob wybiera, co szybsze: obejść czy wejść. Na przeszkody wyższe niż 8 studsów się nie wspina. Drzewo liczy się na wysokość całego pnia, więc moby je obchodzą, a przez liście i krzaki przechodzą.
- **Dotyk:** bryła moba musi stykać się z postacią w poziomie i w pionie przez 0,1 s. Potem mob bije co 0,8 s (slime) albo 1,2-1,25 s (reszta), golem co 1,5 s. Po ciosie gracz jest nietykalny przez 0,3 s, ale uderzenie golema w ziemię rani mimo to. Stanie na głowie moba to też dotyk.
- **Odepchnięcie:** każdy cios moba (dotyk, żebro, uderzenie golema) lekko odpycha trafionego gracza. `zran` wysyła mu przez `Knockback` punkt, od którego ma odepchnąć: miejsce moba albo miejsce, z którego poleciało żebro. Resztę liczy `Movement`. Nieśmiertelność z panelu admina wyłącza tylko obrażenia, nie odepchnięcie.
- **Zderzenia z graczem:** moby nie mają fizyki, więc gracza zatrzymuje na nich jego własny skrypt (`Movement` z `MobCollision`, opis przy ruchu). Serwer na końcu kroku odsuwa lekkie moby poza koło gracza (pół szerokości moba + `MOB_GAP`), a gdy gracz idzie, mob ucieka też na bok. Golema (`ciezki`) gracz nie ruszy.
- **FREEZE MOBS** (panel admina, beta, atrybut `Admin_FreezeMobs` na `workspace`): moby stają tak, jak były w chwili kliknięcia, także w połowie ściany albo na grzbiecie innego, i nie zaczynają ataków. Zaczęty rzut albo uderzenie golema się kończy. Nowe moby dalej się pojawiają (to wyłącza NO SPAWN), da się je trafić, zabić i odepchnąć, a dotknięcie dalej rani. Mob bez podpory spada. Zatrzymane nie rozsuwają się same, robi to tylko mob, którego coś ruszyło: wyszedł z ziemi, popchnął go gracz albo golem kończy skok.

Dla innych skryptów: `Moby.obrazenia(mob, ile, gracz)`, `Moby.wPromieniu(pozycja, promien)`, `Moby.Zabity.Event` (mob, rodzaj, pozycja, zabojca), `Moby.pauza`, `Moby.czas()`, `Moby.liczba()`, `Moby.wyczysc()`, `Moby.wychodzi(mob)` (czy mob jeszcze wychodzi z ziemi), `Moby.HITBOX` (wymiary gracza przy dotyku i zderzeniu oraz zasięg żebra, dla przycisku HITBOXES).

Moby obok gracza stawia `Moby.spawnNear(rodzaj, pozycja, kierunek, ile)`.

**Golem** jest wolny, ciężki i rzadki. Serwer rusza jedną niewidoczną bryłą do zderzeń, a model dokłada do niej u gracza `GolemView`. Są dwa modele (Golem 1 i 5) i każdy golem dostaje losowy. Liczy go `GolemConfig.look(id)` z numeru moba, więc serwer i wszyscy gracze widzą ten sam.

- **Ataki** prowadzi `ServerScriptService.GolemBrain`, wołany z `Moby` co klatkę. GROUND SLAM to uderzenie pięściami w ziemię z bliska, a LEAP SLAM to skok w stronę gracza i uderzenie. W czasie ataku golem nie idzie.
- **Obrażenia** z uderzenia padają raz, w kole przed golemem, w chwili, gdy gracz widzi pięści trafiające w ziemię. Da się z tego koła uciec albo przeskoczyć falę. Sam dotyk rani słabiej, tak jak u innych mobów.
- **Bez ataku:** na rampie, na skale i na ruinie oraz gdy gracz stoi dużo wyżej albo niżej. Golem nie skacze też przez ścianę, urwisko ani drzewo, tylko idzie dalej.
- **Liczba:** sam pojawia się, gdy żyją mniej niż trzy (`maxLosowo`), a z panelu admina może ich być do dziesięciu (`maxNaraz`).
- Inne moby go nie przepychają (`ciezki`) i nie wchodzą mu na głowę (`bezWchodzenia`). Przeniesiony bliżej gracza przerywa atak, a w pauzie czekają atak i animacja.

**Sieć:** części mobów leżą na serwerze w `ServerStorage.MobySerwer` i nie trafiają do graczy. Serwer wysyła 20 razy na sekundę skrót ruchu (10 bajtów na moba), a klient rysuje własne kopie. **Zmiana wyglądu części na serwerze nie będzie widoczna u graczy.** Błysk, rzut i zniknięcie idą przez `MobyZdarzenia`. Bajt rodzaju w pakiecie to numer rodzaju (1-63) + 64, gdy mob wychodzi z ziemi, + 128, gdy jest daleko. Wychodzenie liczy się od czasu pierwszego pakietu z tym mobem, tak samo u serwera i u gracza. Przeniesiony mob ma ten sam numer, a gracz robi mu nową kopię w nowym miejscu.

### Ataki

Bronie, levele, karty, przedmioty i skrzynie. Liczby i opisy są w `BalanceConfig`, a bronie w `Weapons.Config`. Na końcu pliku jest blok panelu admina i panelu balansu (beta).

- **Bronie w grze** (`WEAPONS_IN_GAME`): Spear (na start, `LEVELS.startWeapon`), Boomerang, Orbit Stones i Acid Flask. Ich działanie jest w module `Weapons`, opisanym niżej. Do 5 poziomu, każdy poziom to +30% obrażeń i 10% krótszy odstęp.
- **Na razie wyjęte z gry:** `Pocisk` (Bolt, celuje w 3D w najbliższego widocznego moba), `Aura` i `Ciecie` (Slash). Ich kod został w `Ataki`, a dopisanie nazwy do `WEAPONS_IN_GAME` przywraca broń.
- **Ulepszenia:** Boots, Heart, Power, Clock do 5 poziomu i Air Jump do 2 (pole `max`).
- **Exp na kolejny level:** `5 + level * 5`.
- **Skrzynie:** 50 na mapę, ustawiane raz na starcie. Otwarte nie wracają. Pierwsza kosztuje 10 złota, każda następna gracza dwa razy więcej.
- **Przedmioty:** 12 sztuk, szanse: Common 60%, Rare 28%, Epic 10%, Legendary 2%.
- **Co daje karta albo przedmiot,** mówią pola wpisu w `BalanceConfig` (`damage`, `speed`, `gold`, `cooldown`, `armor`, `health`, `jumps`, `healPerKill`, `projectiles`). `Ataki` dodaje je do siebie (`fromAll`), więc nowy przedmiot z takich pól nie potrzebuje kodu.
- Pociski zatrzymuje ziemia (`podZiemia`), a celowanie pomija moby zasłonięte ziemią (`czystyStrzal`). Użyj obu w każdej nowej broni strzelającej (w `Weapons` to samo robią `underground` i `clearShot`). Drzewa, skały i ruiny pocisków nie zatrzymują.

### BalanceConfig

Liczby gracza, leveli, kart, przedmiotów, skrzyń, expa, złota i fal mobów. Opisy kart i przedmiotów tworzą się z tych liczb (`describe`), więc zawsze się z nimi zgadzają. Gra czyta te tabele na bieżąco, dlatego nie kopiuj z nich liczb do zmiennych na górze skryptu: taka kopia nie zmieniłaby się w trakcie gry.

### Balance (beta)

Panel balansu: przycisk BALANCE obok ADMIN, dla tych samych osób co panel admina. Każdą liczbę balansu można zmienić w trakcie gry i od razu widać skutek, także na żywych mobach, stojących skrzyniach i zdobytych już przedmiotach.

- **Liczby zostają na swoich miejscach** (`BalanceConfig`, `Weapons.Config`, `GolemConfig`, `Moby`, `Kulki`, `MovementConfig`). `Balance` ma tylko ich listę: gdzie liczba leży, jaki ma zakres i co po zmianie odświeżyć (`Moby.refresh`, `Moby.resize` i funkcje podane w `Balance.start` na końcu `Ataki`).
- **Nowy rodzaj moba, przedmiot, karta albo broń** wchodzi na listę sam, tak samo nowe pole w istniejącym wpisie. Nową liczbę spoza tych tabel dopisz w `describeEnemies`, `describeWeapons`, `describeItems` albo `describePlayer`.
- **Kategorie:** po lewej stronie okna są MOBS, WEAPONS, ITEMS & CARDS i PLAYER & EXP. Kliknięcie rozwija albo zwija strony kategorii, a na początku otwarta jest tylko pierwsza. Kategorię i stronę liczby ustala to, co przed `add` wpisano do `category` i `page`. Każda broń ma swoją stronę; tych, których nie ma w `WEAPONS_IN_GAME`, nazwy są szare. Żółta nazwa znaczy, że coś w środku jest zmienione.
- **Serwer nie ufa panelowi:** sprawdza, czy to admin, czy zna liczbę, jej typ i zakres, i przyjmuje najwyżej 30 wiadomości na sekundę. Graczom bez uprawnień nie odpowiada, więc nie widzą nawet przycisku.
- **Liczby, które czytają też skrypty graczy,** idą do nich przez atrybuty `ReplicatedStorage.BalanceShared`, a `BalanceSync` wpisuje je do tych samych modułów u gracza.
- **Zapis:** tylko w Studio. Zmiany z testu zapisują się same co 7 s i na koniec Play w DataStore `BalancePanel`, dla każdego twórcy osobno, a następny test od nich zaczyna. Wymaga to włączenia Studio Access to API Services (File > Experience Settings > Security). Bez tego panel pokazuje NOT SAVED i wypisuje zmienione liczby w Output, najwyżej raz na minutę i tylko po zmianie, bo silnik przy każdej próbie zapisu dopisuje tam swój błąd. Gdy ktoś wpisze w pliki nową wartość domyślną, wygrywa ona ze starym zapisem. Na prawdziwym serwerze nic się samo nie wczytuje ani nie zapisuje.
- **Zmiana na stałe, dla wszystkich,** to wpisanie liczby do pliku. Panel sam tego nie robi.
- **Czego w nim nie ma:** czucia ruchu gracza i kamery (`MovementConfig`), chwil w animacjach (na przykład `lock` i `hit` golema) i wyglądu.
- PAUSE w panelu zatrzymuje moby i bronie (`Balance.paused`), a gracz może chodzić.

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

- Kolor zależy od ilości expa w środku: 1-4 niebieski, 5-24 fioletowy, od 25 czerwony. Pozostałe moby dają 1-4, więc u nich fioletowe i czerwone powstają tylko z łączenia. Golem daje 25, czyli od razu czerwony.
- Zbieranie: 15 studsów w poziomie, 21 w pionie. Kryształek leci 0,3 s i dopiero wtedy exp się dolicza. Śmierć w trakcie lotu oznacza utratę tego expa.
- Łączenie: kryształek, który poleży 3 minuty gry (w pauzie czas stoi), wlatuje w najbliższy i oddaje mu swój exp, wszędzie, także tuż przy graczu. Ten drugi zostaje na swoim miejscu i liczy 3 minuty od nowa. Kryształek lecący do gracza już się nie łączy. Łączy się najwyżej jeden co 0,1 s, więc nie ma skoków czasu klatki. Exp się sumuje i nie przepada.
- Animacja łączenia: za każdym razem losowo HOP (skok z saltem) albo MAGNET (cofa się i wpada prosto w drugi), ale nigdy trzy razy z rzędu ta sama. To sam wygląd, exp jest połączony od razu. Każdy gracz losuje i rysuje ją u siebie, tylko wtedy, gdy widzi któryś z tych dwóch kryształków, najwyżej 16 naraz. W pauzie stoi. Gdy gracz zbierze cel w trakcie, lecą do niego oba.
- Limit: powyżej 1000 kryształków na mapie najstarszy łączy się od razu, bez czekania 3 minut. Dzieje się to dopiero, gdy na sekundę zostaje więcej niż około 4 niezebranych.
- Wczytywanie: od 6 kafli (384 studsy w poziomie) od gracza kryształek nie ma u niego modelu. Klient pamięta tylko miejsce i kolor, a model tworzy, gdy gracz podejdzie. Każdy gracz ma to osobno.
- Exp dostaje ten, kto zebrał, a nie ten, kto zabił.

## Klient (`StarterPlayerScripts`)

| Skrypt | Rola |
| --- | --- |
| `MobyWidok` | Rysuje moby z pakietów serwera, 0,1 s za serwerem, i ich wychodzenie z ziemi. Przesunięcie w dół i w bok dostaje główna część moba, więc wszystko, co jedzie za nią, wychodzi razem z nią. Trzęsienie to przesuw całego moba w lewo i w prawo, bez przechyłu. Póki mob wychodzi, kopia ma atrybut `Wychodzi`, a `MobyAnimacje` i `GolemView` nie biorą wtedy przesuwu za chód. Pył: jedna niewidoczna część `workspace.PylWychodzenia`, najwyżej `PYL_NA_SEKUNDE` cząstek na sekundę. Moba, na którego napiera gracz, rysuje odsuniętego o `pushed` z `MobCollision`. Kopia moba ma w atrybucie `Id` jego numer. |
| `GolemView` | Dokłada golemom model, animacje, pył, iskry i biały błysk po trafieniu. Tempo chodu wynika z prawdziwej prędkości golema, a atak rusza 0,1 s po serwerze, tak jak cały widok mobów. Pył i iskry wychodzą przy znaczniku `Uderzenie` w animacji. |
| `WeaponsView` | Rysuje bronie z modułu `Weapons`: włócznie, bumerangi, kamienie i kwas. |
| `MobyAnimacje` | Rusza kośćmi szkieletów i mumii. Wszystkie moby jednego rodzaju są w tej samej chwili kroku. Kopia z atrybutem `Wychodzi` (wychodzi z ziemi) nie chodzi. Tempo kroku liczy się samo z atrybutów wzoru `Predkosc` i `Scale` oraz z długości kroku (`KROK`), więc zmiana prędkości albo rozmiaru moba niczego tu nie wymaga. |
| `KulkiWidok` | Rysuje kryształki i ich łączenie (`CrystalMerge`). Gdy kryształek doleci do tego gracza, gra dźwięk (`CrystalSound`). |
| `Movement` | Ruch gracza: ślizg (Ctrl albo C), bunnyhop na wyczucie, lot, dodatkowe skoki, własna grawitacja gracza. Opis niżej. |
| `MouseCamera` | Mysz obraca kamerę cały czas, bez prawego przycisku. Kursor wraca przy kartach i oknie skrzyni (atrybut `Choosing`), podczas pisania na czacie oraz po naciśnięciu M, na przykład żeby kliknąć ADMIN. Ustawia też widok z Megabonka: pole widzenia 85°, 21 studsów odległości na start, punkt patrzenia 7,5 studsa nad stopami i krótkie ugięcie przy lądowaniu. Obrót jest bardzo lekko wygładzony: widok jest za myszą o `CAMERA_DELAY` (0,03 s), tak samo przy każdej liczbie klatek. Wymaga ustawień miejsca, których skrypt nie może zmienić: w `StarterPlayer` wyłączone `EnableMouseLockOption`, a `DevTouchCameraMovementMode` i `DevComputerCameraMovementMode` na `Classic` (tryb Follow sam obraca kamerę, a to dawałoby prędkość za darmo; wygładzanie też jest zrobione pod Classic). |
| `MobyHUD` | Górny pasek, lista przedmiotów i wybór kart (mysz albo klawisze 1, 2, 3). |
| `OknoSkrzyni` | Otwiera okno skrzyni i odsyła wybór gracza. Dopóki okno jest otwarte, gracz nie skacze, a spacja pomija animację. |
| `Fog` | Mgła wokół gracza, na testach. Do 3 kafelków jest czysto, od 4 (`TILES`) nic nie widać. Kafelek dalej ozdoby i skrzynki nie są rysowane i nie rzucają cienia, a kolizje zostają. Włącza ją i wyłącza atrybut `Fog` na `workspace` (przycisk FOG w panelu admina), a stan na start ustawia `ON` w skrypcie. Inne skrypty czytają z `FogHideFrom`, ile studsów od gracza nic już nie widać (brak atrybutu: mgły nie ma). Oba atrybuty są tylko u klienta. |
| `PikselPrompt` | Rysuje pikselowy przycisk dla ProximityPrompt ze stylem Custom. |
| `QuietFootsteps` | Wycisza domyślny dźwięk chodzenia Robloxa u każdej postaci. Skok, lądowanie i reszta grają dalej. |
| `AdminPanel` | Panel admina, część bety. NO SHOOTING (atrybut gracza `Admin_NoShooting`) wstrzymuje nowe strzały broni tylko tego gracza, a to, co już leci albo leży, działa do końca. FREEZE MOBS zatrzymuje wszystkie moby (opis przy Moby). |
| `AdminHitboxes` | Przycisk HITBOXES w panelu admina, część bety. Pokazuje liczby, którymi liczy serwer, a nie wygląd modeli. Zielona kula: tu trafiają bronie. Żółty walec: ciało moba, którego dotyk rani. Czerwone: ataki, czyli koło uderzenia golema w chwili, gdy serwer sprawdza, kto w nim stoi, i lecące żebro. Biały walec: gracz. Rani to, co żółte albo czerwone styka się z białym. Mob wychodzący z ziemi ma tylko zieloną kulę, tam, gdzie stanie. Niebieskie obręcze: tu gracz nie przejdzie, zatrzymuje się tam, gdzie jego obręcze stykają się z obręczami moba (`MobCollision`). Kształty stoją na kopiach mobów, czyli 0,1 s za serwerem. Rysowanych jest najwyżej 80 najbliższych mobów, do 60 studsów od gracza. Wyłączony przycisk niczego nie rysuje i nie liczy. |
| `BalancePanel` | Przycisk BALANCE i okno panelu balansu z rozwijanymi kategoriami, część bety. Listę liczb dostaje z serwera. Gdy gracz wybiera kartę, okno chowa się pod karty. |
| `BalanceSync` | Wpisuje liczby zmienione w panelu balansu do modułów u gracza, część bety. Działa u każdego, nie tylko u admina. |

W `StarterCharacterScripts` jest jeszcze `Health`, zwykły Script (serwer): oddaje 1% maksymalnego zdrowia na sekundę (`PLAYER.regen`). Nazwa jest ważna, bo skrypt o tej nazwie zastępuje taki sam, który Roblox dokłada każdej postaci.

### Movement (prototyp)

Zasady są w `ReplicatedStorage.MovementModel` (same liczby, bez obiektów), a wszystkie wartości w `ReplicatedStorage.MovementConfig`. `Movement` co klatkę wpisuje postaci własną prędkość (`AssemblyLinearVelocity`) i podaje Humanoidowi tę samą, żeby niczego nie poprawiał. Dlatego **`WalkSpeed` ustawiony przez serwer nie zmienia prędkości gracza**. Humanoid pilnuje już tylko wysokości nad ziemią, stanów, animacji i dźwięków. Serwer steruje ruchem przez atrybuty `MoveSpeed`, `ExtraJumps` i `Choosing`.

Bieg to 1,2 × `SPEED` × `MoveSpeed`, czyli 16,7 studsa/s bez ulepszeń. Niżej „bieg” znaczy tę prędkość. `SPEED` na górze `MovementConfig` (teraz 0,87; 1 to prędkości z filmu) zmienia naraz bieg, lot i ślizg po płaskim. Wysokość i czas skoku oraz rozpędzanie na rampach w ślizgu (`SLIDE_PULL`, `SLIDE_LANDING`) zostają jak na filmie.

- Klawisze działają osobno na dwóch osiach kamery: przód-tył i bok. Klawisz pcha tylko wtedy, gdy prędkość wzdłuż jego osi jest mniejsza od biegu. Dwa klawisze naraz dają 1,09 biegu. Siła pchania jest stała, więc z butami i innymi bonusami gracz biega szybciej, ale trochę dłużej się rozpędza.
- Bunnyhop: każdy skok to osobne naciśnięcie, przytrzymana spacja daje tylko jeden. Naciśnięcie od 0,1 s przed lądowaniem do 0,07 s po nim (na dotyku po 0,05 s więcej) zachowuje całą prędkość. Później ziemia w ułamku sekundy hamuje do biegu. Za wczesne naciśnięcie przepada. Kolejne do 0,3 s po nietrafionym to klepanie na oślep: skok jest, ale zabiera połowę prędkości ponad bieg.
- Lot: tu rośnie prędkość. Trzeba trzymać klawisz w bok (na przykład W+D) i obracać kamerę w tę samą stronę. Oś klawisza odwraca się wtedy od kierunku lotu i klawisz znów może pchać. Najmocniej pcha przez pierwsze 0,09 s po odbiciu, ale nie po skoku ze ślizgu. Na osi, na której nic nie pcha, prędkość spada o 13% na sekundę. Ile z tego zysku zostaje, mówi `AIR_GAIN` (teraz 0,88; 1 to tempo z filmu): po jednym skoku około 35 studsów/s, po dziesięciu około 62. Skręcanie działa w pełni. Im szybciej gracz leci, tym wolniej trzeba obracać kamerę: od około 80° na sekundę przy prędkości biegu do około 50° przy najwyższej. Za szybki obrót zabiera prędkość. Z wciśniętym Ctrl klawisze pchają w locie tylko do połowy prędkości biegu.
- Ślizg: nie da się nim skręcać. W dół zbocza przyspiesza bez końca, pod górę zwalnia, na płaskim powoli hamuje. Lądowanie z wciśniętym Ctrl na opadającym zboczu zamienia spadanie na prędkość w przód, prawie dwa razy mocniej niż lądowanie bez Ctrl.
- Skok: 11 studsów i 1,26 s w powietrzu. Pod górę dodaje 73% prędkości wznoszenia, w dół zabiera całą prędkość opadania. Skrypt ustawia u siebie `workspace.Gravity` 55,7 zamiast 196,2. To dotyczy tylko klienta: jego postaci i luźnych obiektów, które sam symuluje. Serwer i moby mają zwykłą grawitację.
- Moby: gracz przez nie nie przechodzi (`ReplicatedStorage.MobCollision`, liczby `MOB_...` w `MovementConfig`). Mob jest tu kołem z wysokością. W lekkiego gracz wbiega z 70% prędkości biegu i dalej zwalnia, a po około 0,3 s mob schodzi mu z drogi. Tyle trwa, zanim odsunięcie z serwera dotrze na ekran, dlatego do tej chwili `MobyWidok` rysuje moba odsuniętego (`pushed`). Głowa lekkiego moba jest ziemią (niewidoczna część `MobHead`, tylko u tego gracza): można na niej wylądować i się od niej odbić, ale stanie na niej rani. Golem zatrzymuje w miejscu. Gdy skoczy na gracza, odsuwa go najwyżej 14 studsów na sekundę, a z jego grzbietu gracz się zsuwa. Zamknięty przez golemy, na przykład w rogu, po 0,4 s bez ruchu może przez nie przechodzić przez 2 s.
- Odepchnięcie po ciosie moba (liczby `KNOCK_...` w `MovementConfig`): 25 studsów/s, w 0,2 s spada do zera, razem około 2,5 studsa w poziomie, także w locie. To osobna prędkość obok własnej, więc seria hopów ani nie traci, ani nie zyskuje. Następne odepchnięcie jest najwcześniej po 0,7 s, a odepchnięcia nigdy się nie sumują, żeby horda nie wystrzeliła gracza ani go nie zatrzymała. Przez moby i ściany nie przepycha.
- Szczyt rampy: powyżej 1,5 biegu gracz z niego wylatuje, wolniejszy trzyma się ziemi. Zbocza ponad 50° są ścianą.
- Granica prędkości: 7 prędkości biegu i 122 studsy/s.
- Stan `Landed`: Humanoid ląduje za wcześnie, jeszcze nad ziemią, i zmienia wtedy prędkość. Dlatego `Movement` wyłącza ten stan tuż nad ziemią i sam go ustawia w chwili lądowania.
- `JumpHeight` to 0,01. Prędkość w górę wpisuje skrypt, a przy zerze Roblox chowa przycisk skoku na telefonie.
- Dodatkowe skoki: karta Air Jump (najwyżej 2 poziomy) i przedmiot Spring Socks (bez limitu). Tuż przed lądowaniem spacja jest bunnyhopem i nie zużywa dodatkowego skoku.
- Ślizg ma własną animację (`SLIDE_ANIMATION`, robi ją `budowanie/SlideAnimation.build.luau`), tylko dla postaci R15. Widzą ją wszyscy. Nie ma przejścia: postać od razu leży i od razu stoi. Pochylenie ciała razem ze zboczem dokłada skrypt i widzi je tylko sam gracz.
- Prędkość liczy klient, jak przy zwykłym chodzeniu. Serwer jej nie sprawdza.

## Wspólne (`ReplicatedStorage`)

- `Piksele`: klocki pikselowego UI i czcionka Arcade (najostrzejsza w rozmiarach 8, 16, 24, 32).
- `PasekHUD`: wygląd górnego paska.
- `ModelSkrzyni`: model skrzyni, ten sam na mapie i w oknie.
- `OknoSkrzyni`: okno otwierania skrzyni z animacją: trzęsienie, wybuch wieka, awans rzadkości od Common do wylosowanej, odsłona. Czasy faz są w tabeli `TIMES` na górze pliku, zmierzone w dźwiękach otwierania (każda rzadkość ma inne), więc zmieniaj je razem z dźwiękami. Kliknięcie, dotyk i `ster.skip()` od razu pokazują przedmiot. Zdarzenia po OPEN są dodawane przez `at(czas, funkcja)`. Dźwięki są w tabeli `M.DZWIEKI`: `beforeOpen` od pokazania okna do OPEN (raz w całości, potem w pętli od `loopFrom`), `open1`-`open4` od OPEN, `itemLoop` w pętli, dopóki widać przedmiot. Po DROP / TAKE wszystko milknie w `CLOSE_FADE`, a same przyciski nie mają dźwięku. `beforeOpen` i `open1`-`open4` to fragmenty jednego wgranego pliku (`region`, w sekundach), bo Roblox ogranicza liczbę wgrań. Fragment musi mieć ustawione `TimePosition` na swój początek, inaczej dźwięk, który się jeszcze wczytuje, rusza od początku pliku. `M.preload()` zostawia w `SoundService` po jednym dźwięku z każdego pliku, bez tego każdy nowy spóźnia się o około 0,4 s.
- `ItemIcons` (beta): emotki zamiast grafik przedmiotów i ich pikselowe sylwetki, z których powstaje obwódka w kolorze rzadkości (`UIStroke` nie rysuje się wokół emotek). Nowa emotka wymaga też wpisu w `SILHOUETTES`, inaczej nie ma obwódki. Przedmiot z ustawionym `icon` w `BalanceConfig.ITEMS` pokazuje obrazek po wylosowaniu, bez obwódki.
- `CrystalSound`: dźwięk zbierania kryształków, słyszy go tylko zbierający. Przy zbieraniu pod rząd ton rośnie, a po 0,8 s przerwy zaczyna od początku. Fioletowy kryształek gra dwoma głosami, czerwony czterema. Najwyżej około 20 kryształków na sekundę ma dźwięk, nadmiar czeka do 0,58 s albo milczy (exp liczy się zawsze). Głośność: `M.VOLUME`.
- `CrystalMerge`: dwie animacje, w których jeden kryształek wlatuje w drugi, i losowanie między nimi. Każda to jeden wpis w `ANIMATIONS`: ile trwa i jak rysować oba kryształki oraz piksele w danej chwili. Piksele widać do 120 studsów od kamery.
- `RuchMobow`: dane animacji. Plik tworzy `tekstury/generuj_ruch.pl`, nie poprawiaj go ręcznie.
- `MobyWychodzenie`: liczby wychodzenia mobów z ziemi, wspólne dla `Moby` i `MobyWidok` (`CZAS`, `GLEBOKOSC`, `PRZESUW`, `TRZESIENIE_HZ`, ilość pyłu) i funkcja `przesuniecie(wiek, wysokosc, rozmiar, los)`: o ile mob jest pod ziemią i o ile w bok. Wzór może mieć atrybut `WysokoscWidoku`, gdy widoczny model jest wyższy niż bryła do zderzeń: wtedy chowa się na tę wysokość.
- `MobCollision`: zderzenia gracza z mobami, opis przy `Movement`. Listę mobów daje mu `MobyWidok`. Kształty czyta z wzorów w `MobyWzory`: szerokość i ciężar z atrybutów `Promien` i `Ciezki`, które wpisuje `Moby`, a wysokość z `WysokoscWidoku` albo z wielkości bryły.
- `GolemConfig`: wszystkie liczby golema (siła, częstość, ataki, wielkość, prędkość i lista modeli), wspólne dla serwera i gracza. Po zmianie `SCALE` popraw też `BODY` i odległości ataków. Chwile ataku (`lock`, `hit`, `finish` i podobne) są zmierzone w animacjach, więc zmieniaj je tylko razem z nimi.

## Połączenia

| Nazwa | Kierunek | Do czego |
| --- | --- | --- |
| `LevelUp` | w obie strony | karty do wyboru i numer wybranej |
| `Lup` | w obie strony | łup ze skrzyni i `zabierz` albo `wyrzuc` |
| `Admin` | w obie strony | panel admina (beta): przyciski do serwera, a do gracza wymiary hitboxów i koła uderzeń golema |
| `MobyRuch` (Unreliable), `MobyZdarzenia` | serwer do klienta | moby, tworzone przy starcie gry |
| `GolemAttacks` | serwer do klienta | który golem zaczął który atak, tworzone przy starcie gry |
| `Knockback` | serwer do klienta | cios moba: punkt, od którego odepchnąć gracza, tworzone przy starcie gry |
| `KulkiZdarzenia` | w obie strony | kryształki, tworzone przy starcie gry |
| `WeaponEvents` | serwer do klienta | co rysuje `WeaponsView`, tworzone przy starcie gry |
| `BalanceEvents` | w obie strony | panel balansu (beta): lista liczb i zmiany, tworzone przy starcie gry |

Atrybuty gracza: `Exp`, `ExpMax`, `Level`, `Zabite`, `Zloto`, `Pancerz`, `MoveSpeed`, `ExtraJumps`, `Choosing`, `KosztSkrzynki`, `Przedmioty`. Atrybuty `workspace`: `SurvCzas`, `SurvMoby`, `MobyPauza`. Atrybuty `Admin_*` należą do panelu admina. `ReplicatedStorage.BalanceShared` (Configuration, tworzona przy starcie gry) ma po jednym atrybucie na każdą zmienioną liczbę, którą czytają też skrypty graczy.

## Czego nie ma w repozytorium

Te rzeczy są tylko w miejscu na Robloksie i skrypty na nie czekają:

- `ServerScriptService.Moby`: MeshParty `Slime`, `Szkielet`, `Mumia`, `Wojownik`, `Zebro` oraz Part `Golem`, niewidoczna bryła do zderzeń.
- `ReplicatedStorage.GolemModels`: dwa modele golema z kośćmi, animacjami, pyłem i iskrami. Razem z bryłą `Moby.Golem` robi je `budowanie/GolemEnemy.build.luau` z pełnowymiarowych modeli w `ServerStorage.GolemyAnimowane`. Animacje WALK, GROUND SLAM i LEAP SLAM: Golem 1 ma 129699941194720, 100088740420972 i 119180710498843, a Golem 5 ma 102321797328613, 81245853920282 i 132419030944408.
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
- `budowanie/Filar.build.luau` sam nie zadziała: jego wzoru (`ServerStorage.KopiaFilar`) nie ma już w miejscu, ale jest w wersji 192 z historii na Robloksie.
- Slime ma twarz po stronie +Z, dlatego `Moby` ustawia bryły tyłem do kierunku ruchu.
- `Neon` mocno rozjaśnia kolory, więc wybieraj ciemniejsze niż na podglądzie.
- Świeżo wgrana tekstura może być przez chwilę biała.
- Miejsce ma włączone StreamingEnabled: dalekie części mogą nie istnieć u gracza.
