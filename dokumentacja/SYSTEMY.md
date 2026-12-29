# Jak działa gra

Opis powstał z kodu w `skrypty/` w wersji v0.1. Gdy opis i kod się różnią, rację ma kod. Zmieniasz system, to popraw też ten plik.

## Przebieg gry

1. Serwer buduje losową mapę (`Mapa`) i stawia 50 skrzyń (`Ataki`).
2. Gracz pojawia się na środku losowego płaskiego kafelka.
3. Moby pojawiają się wokół graczy tak jak w Megabonku: spokojny początek, co minutę szybciej, roje i golemy o stałych porach (`MobSpawner`, `Moby`).
4. Gracz zaczyna z kosą, a następne bronie bierze z kart. Bronie atakują same (`Weapons`). Zabity mob daje od razu złoto i licznik zabitych, a exp zostaje w kryształku (`Kulki`).
5. Po levelu gracz wybiera 1 z 3 kart. Karty i otwarta skrzynia **zatrzymują grę wszystkim graczom**, aż gracz wybierze.
6. Śmierć zeruje graczowi level, karty, przedmioty, złoto, cenę skrzyni i użycia przycisków REMOVE, SKIP i SHUFFLE, a to, co wyrzucił, może przyjść znowu. Użycia kupione za Robuxy zostają. Gdy nikt nie żyje, znikają też moby i kryształki, a czas gry rusza od zera. Mapa i otwarte skrzynie zostają.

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

Wszystkie moby są 2 razy większe od swoich brył i chodzą 2 razy szybciej (`MOB_SCALE`, `MOB_SPEED` w `Moby`; golem: `SCALE`, `BODY`, `SPEED` w `GolemConfig`). Prędkości w tabeli są już razy 2. Serwer powiększa kopie brył razem z kośćmi (`Model:ScaleTo`), a wzór dostaje atrybut `Scale`, z którego `MobyAnimacje` wydłuża krok. Zasięgi przeszkód i siatek (`POLE_ZASIEG`, `SIATKA_ZAPAS`) liczą się z największego moba.

| Rodzaj w kodzie | Kto to | HP | Prędkość | Obrażenia | Waga losowania | Exp | Złoto |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Kulak` | zielony slime | 10 | 18 | 5 | 50 | 1 | 1 |
| `Szkielet` | szkielet w fioletowym kapturze, rzuca połówką żebra (8 obrażeń, 9-45 studsów) | 15 | 16 | 6 | 20 | 2 | 2 |
| `Mumia` | mumia | 30 | 13 | 10 | 15 | 3 | 3 |
| `Spider` | czarna wdowa | 12 | 20 | 6 | 15 | 2 | 2 |
| `Ghost` | zjawa | 20 | 15 | 8 | 12 | 3 | 3 |
| `Grabber` | mimik z długimi rękami (Łapacz) | 45 | 15 | 12 | 10 | 4 | 4 |
| `Hermit` | mimik z nogami i szczypcami (Pustelnik) | 70 | 11 | 14 | 8 | 5 | 5 |
| `Wojownik` | szkielet wojownik | 45 | 20 | 12 | 0 (wyłączony, było 15) | 4 | 4 |
| `Golem` | golem, jeden z dwóch modeli | 200 | 6 | 10 za dotyk, 35 i 40 za uderzenia | 0 (przychodzi o stałych porach) | 25 | 25 |
| `BoneKing` | boss Król Kości | 600 | 8,7 średnio, szarpnięciami | 10 za dotyk, 35 za cięcie, 40 za dłoń | 0 (tylko z przywołajki) | 75 | 75 |

Statystyki są w `Moby.RODZAJE`, exp i złoto w `EXP` i `GOLD` w `BalanceConfig`, a wszystkie liczby golema w `ReplicatedStorage.GolemConfig`. Slime przychodzi od początku, szkielet od 1:00, mumia od 2:00, pająk od 2:30, duch od 4:30, Łapacz od 5:30, Pustelnik od 6:30 (`od`), a golem w 3:00 i 8:00. HP rośnie z czasem: `hp * (1 + sekundy / 180)`. Ta liczba i całe tempo są w `BalanceConfig.WAVES`.

- **Ile ich przychodzi** (`MobSpawner`, zasady z Megabonka 1.0.69): co sekundę przybywa punktów, na początku 1, a z każdą minutą o 0,5 więcej. Co 2 sekundy wszystkie punkty idą na grupę mobów. Slime kosztuje 1, szkielet 1,25, pająk 1,25, mumia i duch 1,5, Łapacz i wojownik 2, Pustelnik 2,5 (`koszt`). Jest też liczba mobów, które powinny żyć: 5 na początku i równo coraz więcej, do 205 w 10. minucie. Gdy tyle żyje, przybywa tylko 25% punktów. Kto szybko zabija, ma więc ciągle nowych, a kto nie zabija, nie jest zalany.
- **Nowy rodzaj** przez pierwsze 30 sekund przychodzi sam, bez innych.
- **Roje:** w 4:00 same slime'y, w 7:00 same mumie, 30 sekund, 5,5 moba na sekundę. **Golem** przychodzi w 3:00 (losowy: zwykły albo z mchem) i w 8:00 (zawsze ten drugi), a przez 20 sekund jest wtedy tylko 25% innych mobów. Po 10 minutach pory liczą się od nowa.
- **Kilku graczy:** każdy następny to o 50% więcej mobów.

- **Limit:** 250 mobów (`MAX_MOBOW`), w panelu admina 1-500. Pismo trudności go podnosi, ale najwyżej do 400 (`WAVES.mostWithDifficulty`).
- **Trudność z pism** (atrybut gracza `Difficulty`, 0,3 to 30%): o średnią z graczy więcej mobów i o tyle krótsze przerwy między grupami, a nowy mob częściej pojawia się przy tym, kto wziął pismo. Moby nie chodzą przez to szybciej. 30% na karcie to 1,3 raza więcej mobów (przed zmianą na MobSpawner wychodziło 1,7 raza).
- **Pojawianie:** zwykle 100-120 studsów, nigdy bliżej niż 70, a co minutę o 4% dalej, najwyżej 1,5 raza. Liczy się to od miejsca, do którego gracz dobiegnie, zanim mob wyjdzie z ziemi (1,2 s). Gdy gracz biegnie w jedną stronę, ok. 85% mobów pojawia się przed nim (`SPAWN_AHEAD_BIAS`). Nie przy krawędzi wyższego kafelka, bo wychodzący z ziemi mob wystawałby ze ściany.
- **Wychodzenie z ziemi:** każdy nowy i przeniesiony mob przez 1,2 s wysuwa się z ziemi, lekko drgając w lewo i w prawo (cały model, bez przechyłu), w pikselowym pyle. W tym czasie stoi i patrzy na gracza, nie rani i nie rzuca, ale można go trafić. Czas, głębokość, siła drgania i ilość pyłu są w `ReplicatedStorage.MobyWychodzenie`.
- **Daleko od graczy:** powyżej 180 studsów (`ZASIEG_BLISKO`) mob rzadziej sprawdza kierunek i nie zderza się z innymi, powyżej 384 (`MapConfig.HURRY_FROM`) idzie 1,5 raza szybciej. Gdy co najmniej 40% mobów (`PROG_ZGUBIONYCH`) jest za pełną mgłą każdego gracza, czyli dalej niż 384 (`RELOCATE_FROM`, z `MapConfig.FOG_FULL`), najstarszy z nich (po jednym na klatkę) przenosi się w pobliże gracza, w zwykłą odległość pojawiania się, i znów wychodzi z ziemi. Przy mniejszej części nikt się nie przenosi. Nic nie znika: zdrowie, rodzaj i exp zostają. Te liczby są też w panelu BALANCE, w „FAR FROM THE PLAYER”. `RELOCATE_FROM` musi być większe niż najdalsze miejsce pojawiania się (180 i to, co gracz przebiegnie w 1,2 s), inaczej wciąż przenosiłyby się te same moby.
- **Ruch w pionie:** spadają z normalną grawitacją, wspinają się 12 studsów na sekundę.
- **Stosy:** szybszy mob wchodzi na wolniejszego tylko wtedy, gdy ten stoi na ziemi albo na co najmniej dwóch innych. Z tego wychodzą niskie piramidy, nie wieże.
- **Przeszkody:** ozdoby mapy są po starcie zamieniane na siatkę co 1 stud. Mob wybiera, co szybsze: obejść czy wejść. Na przeszkody wyższe niż 8 studsów się nie wspina. Drzewo liczy się na wysokość całego pnia, więc moby je obchodzą, a przez liście i krzaki przechodzą.
- **Dotyk:** bryła moba musi stykać się z postacią w poziomie i w pionie przez 0,1 s. Potem mob bije co 0,8 s (slime) albo 1,2-1,25 s (reszta), golem co 1,5 s. Po ciosie gracz jest nietykalny przez 0,3 s, ale uderzenie golema w ziemię rani mimo to. Stanie na głowie moba to też dotyk.
- **Odepchnięcie:** każdy cios moba (dotyk, żebro, uderzenie golema) lekko odpycha trafionego gracza. `zran` wysyła mu przez `Knockback` punkt, od którego ma odepchnąć: miejsce moba albo miejsce, z którego poleciało żebro. Resztę liczy `Movement`. Nieśmiertelność z panelu admina wyłącza tylko obrażenia, nie odepchnięcie.
- **Kolejność:** obrażenia gracza najpierw zmniejsza pancerz (atrybut `Pancerz`), potem bierze je tarcza (`PlayerShield`), a HP traci tylko to, co zostało.
- **Zderzenia z graczem:** moby nie mają fizyki, więc gracza zatrzymuje na nich jego własny skrypt (`Movement` z `MobCollision`, opis przy ruchu). Serwer na końcu kroku odsuwa lekkie moby poza koło gracza (pół szerokości moba + `MOB_GAP`), a gdy gracz idzie, mob ucieka też na bok. Golema (`ciezki`) gracz nie ruszy.
- **FREEZE MOBS** (panel admina, beta, atrybut `Admin_FreezeMobs` na `workspace`): moby stają tak, jak były w chwili kliknięcia, także w połowie ściany albo na grzbiecie innego, i nie zaczynają ataków. Zaczęty rzut albo uderzenie golema się kończy. Nowe moby dalej się pojawiają (to wyłącza NO SPAWN), da się je trafić, zabić i odepchnąć, a dotknięcie dalej rani. Mob bez podpory spada. Zatrzymane nie rozsuwają się same, robi to tylko mob, którego coś ruszyło: wyszedł z ziemi, popchnął go gracz albo golem kończy skok.

Dla innych skryptów: `Moby.obrazenia(mob, ile, gracz, crit)` (dokładnie tyle obrażeń; broń trafia przez `PlayerStats.hit`), `Moby.wPromieniu(pozycja, promien)`, `Moby.Zabity.Event` (mob, rodzaj, pozycja, zabojca), `Moby.pauza`, `Moby.czas()`, `Moby.liczba()`, `Moby.wyczysc()`, `Moby.wychodzi(mob)` (czy mob jeszcze wychodzi z ziemi), `Moby.HITBOX` (wymiary gracza przy dotyku i zderzeniu oraz zasięg żebra, dla przycisku HITBOXES).

Moby obok gracza stawia `Moby.spawnNear(rodzaj, pozycja, kierunek, ile)`.

**Golem** jest wolny, ciężki i rzadki. Serwer rusza jedną niewidoczną bryłą do zderzeń, a model dokłada do niej u gracza `GolemView`. Są dwa modele: Golem 1 (zwykły) i Golem 5 (z mchem). Pierwszy golem o stałej porze jest losowy, a każdy następny jest inny niż poprzedni (`MobSpawner.nextLook`), od nowa po śmierci wszystkich graczy. `Moby.extraGolems` (ustawia go `BossTotems`, po jednym za każdy kliknięty totem) dodaje tyle golemów do każdej pory, wszystkie z jednej pory wyglądają tak samo. Golem z panelu admina jest losowy i nie zmienia tej kolejności. Wygląd liczy `GolemConfig.look(id)` z numeru moba, więc serwer i wszyscy gracze widzą ten sam, a `Moby` daje golemowi najbliższy numer z potrzebnym wyglądem.

- **Ataki** prowadzi `ServerScriptService.GolemBrain`, wołany z `Moby` co klatkę. GROUND SLAM to uderzenie pięściami w ziemię z bliska, a LEAP SLAM to skok w stronę gracza i uderzenie. SHOCKWAVES to trzy uderzenia, z których każde puszcza po ziemi pierścień (rani raz, gdy przechodzi pod graczem, skok ratuje). BOULDER TOSS to głaz wyrwany z ziemi i rzucony w gracza: czerwone koło idzie za nim, staje i po 1,2 s spada w nie głaz. STONE SPIKES to dwa uderzenia, po każdym kolce biegną po ziemi trzema zygzakami (`ReplicatedStorage.GolemSpikes`), a bezpiecznie jest między czerwonymi śladami. SPIKE SLAMS to cztery uderzenia: 0,6 s przed każdym czerwone koło pojawia się tam, gdzie stoi każdy gracz, a w chwili uderzenia wyrastają z niego kolce. Przed kolcami skok nie ratuje (`over`). Gdy pasuje kilka ataków, golem losuje, ale nie ten sam dwa razy z rzędu. W czasie ataku golem nie idzie.
- **Ataki bez wgranej animacji** (`scripted` w `GolemConfig`): `GolemView` sam ustawia stawy modelu w `PreSimulation` (`GolemView.Poses`), z pozami zapisanymi w `Golem1Poses` i `Golem5Poses` (robi je narzędzie, nie pisz w nich ręcznie). Pierścienie rysuje `GolemView.Waves`, głaz i czerwone koło `GolemView.Boulder`, kolce `GolemView.Spikes` (bryłę `ReplicatedStorage.GolemSpike` robi `budowanie/GolemSpike.build.luau`). Chwile ataku w `GolemConfig` muszą pasować do póz.
- **Obrażenia** z uderzenia padają raz, w kole przed golemem, w chwili, gdy gracz widzi pięści trafiające w ziemię. Da się z tego koła uciec albo przeskoczyć falę. Sam dotyk rani słabiej, tak jak u innych mobów.
- **Bez ataku:** na rampie, na skale i na ruinie oraz gdy gracz stoi dużo wyżej albo niżej. Golem nie skacze też przez ścianę, urwisko ani drzewo, tylko idzie dalej.
- **Liczba:** jeden w 3:00 i jeden w 8:00 (`WAVES.golems`), razem żyje najwyżej dziesięć (`maxNaraz`). Między zwykłymi mobami nie przychodzi, dopóki jego waga to 0; po jej zmianie losuje się, gdy żyją mniej niż trzy (`maxLosowo`).
- Inne moby go nie przepychają (`ciezki`) i nie wchodzą mu na głowę (`bezWchodzenia`). Przeniesiony bliżej gracza przerywa atak, a w pauzie czekają atak i animacja.

**Król Kości** to boss z przywołajki. `BoneKing.spawn(pozycja, numer, ile)` stawia jednego króla i zwraca `true`, gdy się udało (nikt nie żyje, miejsce poza mapą albo jest ich już `MAX_ALIVE`: `false`). Totemów nie liczy, robi to przywołajka. Każdy następny wstaje 0,8 s po poprzednim.

- **Ruch i ataki** prowadzi `ServerScriptService.BoneKingBrain`, wołany z `Moby` co klatkę. Król przesuwa się dokładnie tyle, ile w animacji ciągnie go dłoń (`BoneKingMotion.crawled`). SWORD SLASH to cięcie w łuku przed nim, HAND SLAM to uderzenie dłonią w koło (skok ratuje), SUMMON SKELETONS stawia wokół niego zwykłe szkielety. Obrażenia padają raz, gdy gracz widzi cios. Nie atakuje, gdy gracz stoi dużo wyżej albo niżej.
- **Zawsze można go bić**, także gdy wstaje. Ginie w `Moby.obrazenia` jak każdy mob i zostawia darmową skrzynkę (`dropsFreeChest`). Nowy bieg sprząta go razem z innymi mobami.
- **U gracza** rysuje go `BoneKings`: model, czerwone pola, falę, pył i śmierć. Liczby są w `FIGHT` w `BoneKingConfig` i na stronie BONE KING w panelu BALANCE, a przycisk BONE KING w panelu admina stawia go obok gracza.

**Sieć:** części mobów leżą na serwerze w `ServerStorage.MobySerwer` i nie trafiają do graczy. Serwer wysyła 20 razy na sekundę skrót ruchu (10 bajtów na moba), a klient rysuje własne kopie. **Zmiana wyglądu części na serwerze nie będzie widoczna u graczy.** Błysk, rzut i zniknięcie idą przez `MobyZdarzenia`. Bajt rodzaju w pakiecie to numer rodzaju (1-63) + 64, gdy mob wychodzi z ziemi, + 128, gdy jest daleko. Wychodzenie liczy się od czasu pierwszego pakietu z tym mobem, tak samo u serwera i u gracza. Przeniesiony mob ma ten sam numer, a gracz robi mu nową kopię w nowym miejscu.

### Ataki

Levele, karty, złoto, przedmioty i skrzynie. Liczby i opisy są w `BalanceConfig`. Co gracz ma i ile mu to daje, liczy `PlayerStats`, a co wypada, losuje `Loot`. Na końcu pliku jest blok panelu admina i panelu balansu (beta).

- **Bronie:** kosa (Scythe), zegar (Clock), dzida (Spear), shuriken (Shuriken), karty do rzucania (Cards), potki z kwasem (Flask), kamienie (Boulders), rewolwer (Revolver) i bumerang (Boomerang). Bieg zaczyna się z kosą (`LEVELS.startWeapon`), a każdą następną broń daje jej pierwsza karta. `Ataki` woła w każdej klatce `weapons:fire` i `weapons:update`, resztę robi `Weapons` (niżej).
- **Karty za level** są w `BalanceConfig.UPGRADES`. To 16 pism (scrolls), z których każde daje jedną statystykę wszystkim broniom gracza naraz, i karty broni: pierwsza daje broń, a następne ulepszają tylko ją. Tę samą kartę można brać wiele razy, każde wzięcie to jeden jej level.
- **Jakość karty:** Uncommon, Rare, Epic albo Legendary (`CARD_RARITIES`, szanse 60, 28, 10 i 2). Lepsza daje większe liczby. Karta broni w lepszej jakości daje też więcej różnych statystyk naraz.
- **Przyciski pod kartami:** REMOVE (ta karta nie przyjdzie już do końca biegu, a wybór się kończy; karty, którą gracz już ma, nie wyrzuca i działa wtedy jak SKIP, ale zużywa użycie REMOVE), SKIP (koniec wyboru bez karty) i SHUFFLE (inne karty). Każdy działa 5 razy na bieg: 2 razy za darmo, potem za 20, 40 i 80 złota (`LEVELS.buttons`). Gdy użycia się skończą, można dokupić następne za Robuxy (niżej, „Zakupy”). Kupione użycie idzie dopiero wtedy, gdy nie ma już użyć z tego biegu albo gdy brakuje złota, i nic wtedy nie kosztuje. REMOVE jest też w oknie skrzyni i ma z tym spod kart jeden wspólny licznik.
- **Sloty:** 4 na bronie i 4 na pisma (`LEVELS.slots`). Gdy sloty są pełne, przychodzą tylko karty, które gracz już ma. Przedmioty ze skrzyń nie mają limitu.
- **Szczęście** (pismo Luck) działa tak samo na karty i na skrzynie: każda następna rzadkość staje się (1 + szczęście) razy częstsza względem poprzedniej. Przy 100% druga jest 2 razy, trzecia 4 razy, a Legendary 8 razy częstsza względem najgorszej.
- **Więcej expa** (pismo Exp): mob zostawia więcej kryształków, każdy z całym swoim expem. 30% to w 30% przypadków drugi kryształek, a 130% to zawsze drugi i czasem trzeci.
- **Ekwipunek u gracza:** serwer wysyła go atrybutem `Loadout` (JSON: bronie, przedmioty, pisma, statystyki). Po każdej zmianie tego, co gracz ma, wywołaj `refreshStats`: ustawia też zdrowie, tarczę i atrybuty dla innych skryptów.
- **Exp na kolejny level:** `5 + level * 5`.
- **Skrzynie:** 50 na mapę, ustawiane raz na starcie. Otwarte nie wracają. Pierwsza kosztuje 10 złota, każda następna gracza dwa razy więcej. Karty za level, który wpadł przy otwartej skrzyni, czekają, aż gracz zamknie jej okno.
- **Darmowa skrzynia po bossie:** każdy zabity wróg, którego rodzaj w `Moby.RODZAJE` ma `dropsFreeChest = true` (teraz golem), zostawia jedną. Nowy boss dostaje ją przez samo to pole, o ile ginie w `Moby.obrazenia`. Zniknięcie bez zabicia (CLEAR, przeniesienie, nowa gra) nic nie zostawia. Stoi na najbliższym dobrym miejscu, zwykle 5-10 studsów od miejsca śmierci, i otwiera ją ten, kto pierwszy podejdzie. Nie kosztuje złota, nie podnosi ceny następnych i nie liczy się do 50. Okno, losowanie i animacja są te same. Znika po otwarciu albo gdy nikt nie żyje. Serwer pamięta, które są darmowe (`freeChests` w `Ataki`), i sprawdza odległość gracza przy każdej skrzyni.
- **Wazy (`Vases`):** 75 na mapę, rozstawiane tak samo jak skrzynki (co najmniej 40 studsów od siebie, 8 od skrzynek), dwa wyglądy losowo: gliniana i omszała. Rozbicie jest za darmo, tym samym przyciskiem co skrzynka, i daje po połowie szans 5-10 złota (tyle samo monet leci z fontanny `GoldCoins`) albo exp: około ćwierć tego, co brakuje od początku levelu do następnego, w najwyżej 4 kryształkach. Złoto z wazy nie rośnie od pisma Gold, bo ono dotyczy wrogów. Rozbite nie wracają. Liczby: `BalanceConfig.VASES`, w panelu balansu na stronie CHESTS. Serwer sprawdza odległość, życie i pauzę, a rozbicie (`VaseEvents`) rysuje każdemu `VasesView`. Modele: `ReplicatedStorage.VaseMeshes` z `budowanie/VaseMeshes.build.luau`, każdy to jedna bryła złożona w Studio, nic nie jest wgrywane do grupy.
- **Totemy bossów (`BossTotems`):** 4 na mapę, co najmniej 250 studsów od siebie, 8 od skrzynek i waz. Każdy klika się raz na bieg, za darmo, tym samym przyciskiem co skrzynkę, a licznik jest wspólny dla wszystkich graczy. O każdej porze golemów (3:00, 8:00 i dalej) przychodzi o tyle golemów więcej, ile totemów kliknięto do tej chwili, wszystkie tego samego rodzaju. Nowy boss ma się pojawiać w liczbie `1 + BossTotems.extraBosses()`; graczom liczbę klikniętych pokazuje atrybut `BossTotems` na `workspace`. Gdy nikt nie żyje (`Moby.NewRun`), licznik wraca do 0, a totemy stają w nowych miejscach. Serwer sprawdza odległość, życie, pauzę i to, czy totem nie był już kliknięty. Liczby: `BalanceConfig.TOTEMS`, w panelu balansu na stronie CHESTS. Na serwerze totem to niewidoczna bryła z przyciskiem i atrybutem `Clicked` (czas serwera). Obelisk rysuje u każdego gracza `BossTotemsView` z brył `RS.TotemMeshes` (`budowanie/TotemMeshes.build.luau`); wymiary, ruch, chwile i miejsce na dźwięk (`SOUND_ID`) są w `RS.TotemMotion`. Animacja po kliknięciu trwa około 2 s, potem kamienie się unoszą, ale tylko gdy gracz jest bliżej niż 160 studsów. Na dotyku odłamków i iskier jest o połowę mniej. Moby przechodzą przez totem tak jak przez skrzynki.
- **Przywołajka bossa (`BossSummon`):** jedna na mapie, klikana tym samym przyciskiem co totemy, raz na bieg. Po kliknięciu miecz wbija się w skałę i 1,1 s później (`bossAfter`) serwer woła `BoneKing.spawn(pozycja, numer, ile)` dla `1 + BossTotems.extraBosses()` bossów, liczonych w chwili kliknięcia. Gdy modułu `BoneKing` nie ma albo żaden boss nie wstał, przywołajka znowu jest gotowa. Atrybut `State` jej bryły: `ready`, `summoning`, `used`. Serwer sprawdza życie, pauzę, odległość i odstęp między próbami gracza. Bossowie wychodzą co najmniej 30 studsów od siebie i 26 od środka przywołajki, każdy na płaskim i wolnym miejscu (12 studsów wokół). Po `Moby.NewRun` staje w nowym miejscu, po totemach. Bossów z poprzedniego biegu musi sprzątnąć sam `BoneKing`. Liczby: `BossSummonConfig` (nie ma ich w panelu balansu), wygląd to miecz w skale: na serwerze jest tylko niewidoczna bryła z przyciskiem, a miecz rysuje u każdego gracza `BossSummonView` z brył `RS.BossSummonModel` (robionych w grze, bez wgrywania), według atrybutów `State` i `ClickedAt`. Ruch, światła i wymiary są w `RS.BossSummonMotion`. Przed kliknięciem świeci, po nim gaśnie do końca biegu; gdy żaden boss nie wstał, znowu świeci. Dalej niż 160 studsów i po zużyciu nic się nie liczy.
- **Golemy bez miejsca:** golem nie wychodzi z ziemi bliżej niż 6 studsów od bryły innego. Gdy nie ma miejsca albo żyje ich już `GolemConfig.MAX_ALIVE` (10), `MobSpawner` próbuje dalej, aż przyjdą wszystkie albo nadejdzie następna pora.
- **REMOVE i TAKE w skrzyni:** TAKE daje przedmiot, a REMOVE go wyrzuca i do końca biegu nie wypadnie on już temu graczowi z żadnej skrzyni. Takie same przedmioty, które gracz już ma, zostają. Gdy wyrzuci wszystkie przedmioty jednej rzadkości, jej szansę przejmują pozostałe. Ostatniego przedmiotu, jaki może wypaść, wyrzucić nie można.
- **Przedmioty:** 12 sztuk, szanse: Common 60%, Rare 28%, Epic 10%, Legendary 2%.
- **Co daje karta albo przedmiot,** mówią pola wpisu w `BalanceConfig`, u obu te same (`damage`, `attackSpeed`, `critChance`, `speed`, `armor` i reszta, lista jest tam w komentarzu). Nowy przedmiot albo pismo z takich pól nie potrzebuje kodu.
- Pisma Damage, Attack Speed, Crit Chance, Crit Damage, Projectiles i Lifesteal oraz przedmioty Lucky Pebble, Blade, Hourglass, Quiver i obrażenia z Crown działają tylko na bronie. Liczba pocisków (Projectiles i Quiver) nic nie daje kosie, a pozostałych broni jest dzięki niej więcej naraz.

#### Okno kart (`LevelUp`)

Serwer wysyła `(cards, level, buttons, note, odds)`:

- `cards[i]` to `{ id, typ, icon, tytul, opis, level, rarity, color }`. `typ` to `"bron"` albo `"ulepszenie"`, `opis` ma po jednej linii na statystykę, a `level` mówi, który raz gracz weźmie tę kartę (1: jeszcze jej nie ma). Karta, która dopiero daje broń, nie ma `rarity` ani `color`. Kart może być mniej niż 3.
- `buttons.remove`, `buttons.skip` i `buttons.shuffle` to `{ left, price, buy }`. `left` to użycia z tego biegu razem z kupionymi, a `price` to złoto za następne (0: za darmo). `buy` to `{ robux, uses }`, czyli za ile i ile użyć można teraz kupić. Jest tylko przy `left` 0, a gdy go wtedy nie ma, nie ma też przycisku.
- `note` mówi, dlaczego przyszły te same karty: `"limit"` albo `"poor"` (za mało złota), gdy serwer odmówił przycisku, `"bought"`, gdy zakup jest zapisany, i `"cancelled"`, gdy nic nie kupiono. Zwykle to `nil`, czyli nowe karty.
- `odds` to lista szans dla przycisku ODDS (`LootOdds`): grupy `{ name, color, chance, cards }`, a w nich `{ name, chance, text }`, wszystko jako gotowe napisy. Razem dają 100% i dotyczą każdej z kart w oknie. Za nimi jest jeszcze grupa `Chests`, bez `chance`: szanse na przedmioty z następnej skrzyni, bo ten sam REMOVE zmienia i karty, i skrzynie. Lista przychodzi tylko wtedy, gdy REMOVE albo SHUFFLE można kupić, gdy gracz ma ich kupione użycia albo gdy w tym biegu wyrzucił już coś kupionym REMOVE.

Gracz odsyła numer karty, którą bierze, albo `("remove", numer)`, `("skip")`, `("shuffle")`, a `("buy", nazwa przycisku)` prosi o okno zakupu Robloxa. Okno zamyka się po wzięciu karty, REMOVE i SKIP, a gdy gracz dostał kilka leveli naraz, następne karty przychodzą od razu. Po SHUFFLE przychodzą nowe karty z tym samym `level`.

Miejsca, do których karta trafia na ekranie: `PlayerGui.LoadoutHUD.Left`, w nim `Weapon1`-`Weapon4` i `Upgrade1`-`Upgrade4`. Atrybut `Card` to `id` tego, co jest w slocie, a pusty go nie ma.

#### Okno skrzyni (`Lup`)

Serwer wysyła `(item, note)`:

- `item` to `{ nazwa, rzadkosc, opis, kolor, poziom, kolory, ikona, remove, odds }`. `poziom` to numer rzadkości, a `kolory` to kolory wszystkich rzadkości po kolei.
- `remove` to przycisk REMOVE, z tymi samymi polami co `buttons.remove` pod kartami. Nie ma go przy ostatnim przedmiocie, jaki może wypaść. Bez niego, albo gdy nie ma użyć i nie można ich kupić, w oknie jest samo TAKE.
- `odds` to ta sama lista szans co pod kartami. Przychodzi tylko wtedy, gdy następne użycie REMOVE jest kupione albo trzeba je dopiero kupić, bo gracz musi je najpierw zobaczyć (niżej, „Zakupy”).
- `note` znaczy to samo co przy kartach: `"limit"`, `"poor"`, `"bought"` albo `"cancelled"`, a przedmiot jest ten sam co przedtem. `nil` to nowa skrzynia.

Gracz odsyła `"zabierz"` (TAKE), `"remove"` albo `"buy"`, czyli prośbę o okno zakupu Robloxa. Innych odpowiedzi serwer nie słucha.

#### Nowa broń i nowa karta

- **Broń** to liczby w `Weapons.Config`, `FIRE` i `UPDATE` w `Weapons`, wygląd w `WeaponsView` (jego modele i obrazki dopisz do `budowanie/WeaponMeshes.build.luau`), karta w `BalanceConfig.UPGRADES` i testy w `testy/Weapons.test.luau`.
- **Pismo:** jeden wpis w `BalanceConfig.UPGRADES`, na przykład `Id = { name = "Name", icon = "Name", max = 99, stats = { speed = { 0.05, 0.07, 0.1, 0.15 } } }`. Liczby są po kolei dla czterech jakości, a 0 znaczy, że w tej jakości karta nie przychodzi. Opis powstaje sam z `CARD_TEXT`, ikonka to nazwa z `GameIcons`, a okno kart, HUD i panel BALANCE biorą resztę z wpisu.
- **Karta broni:** tak samo, z `weapon = true` i `text`, czyli opisem pierwszej karty, która daje broń. Następne ulepszają tylko tę broń. O to, co dają tylko karty broni, na przykład przebicia (`pierce`), odbicia (`bounces`) i prędkość pocisku (`projectileSpeed`), pyta `PlayerStats.card(gracz, id, "pierce")`.
- **Nowa statystyka:** nazwa w `CARD_TEXT` (i w `PERCENT`, gdy to część wartości, którą gracz ma od startu), etykieta w `GIVES` w `Balance`, a skrypt, który jej używa, pyta o `PlayerStats.total(gracz, "nazwa")`, dla jednej broni z jej nazwą na końcu.
- **Broń trafia** przez `PlayerStats.hit(gracz, mob, obrazenia, id)`: `obrazenia` to liczba z `Weapons.Config` bez ulepszeń, a `id` to nazwa broni. Moby w zasięgu daje `Moby.wPromieniu`. Wtedy działają pisma i przedmioty gracza, kryty, wampiryzm, liczby obrażeń, złoto, exp i ONE HIT KILL z panelu admina.
- **Tempo, rozmiar i pociski:** odstęp między atakami to `PlayerStats.cooldown(gracz, sekundy, id)`, rozmiar `PlayerStats.size(gracz, id)`, a dodatkowe pociski `PlayerStats.projectiles(gracz, id)`. Z nazwą broni te funkcje doliczają jej karty, a bez niej mówią, co gracz ma dla wszystkich broni. Rozmiar powiększa zasięg, obszar i wygląd ataku. Gracz ma broń, gdy `PlayerStats.cardLevel(gracz, id) > 0`.
- **Stoi,** gdy `Moby.pauza`, i nie zaczyna strzału, gdy gracz ma atrybut `Admin_NoShooting`.
- **Pociski zatrzymuje ziemia,** a celowanie pomija moby zasłonięte ziemią (wysokość ziemi daje `Mapa.wysokosc`). Drzewa, skały i ruiny pocisków nie zatrzymują.
- **Panel BALANCE** sam robi stronę dla każdej broni z `Weapons.Config`. Tylko liczba o nowej nazwie potrzebuje wpisu (etykieta i zakres) w tabeli `WEAPON` w `Balance`.
- Stare bronie i stare karty są w commicie 680ae4e i w wersji 275 z historii miejsca. Moduły `Weapons`, `Weapons.Config` i `WeaponsView` mają te same nazwy, ale są napisane od nowa.

### Weapons (bronie)

Liczy, kiedy broń atakuje i kogo trafia. Liczby bez ulepszeń są w module `Config` w środku, ulepszenia pochodzą z `PlayerStats`, a wygląd robi u każdego gracza `WeaponsView`. Moduł nie wczytuje `Moby`, `Mapa` ani `PlayerStats`, tylko dostaje ich funkcje w `Weapons.new`, dlatego da się go testować osobno.

- **Kosa:** jedno szybkie cięcie łukiem (156°) w stronę najbliższego wroga, na zmianę z prawej i z lewej. Każdy obrywa raz, w chwili, gdy ostrze minie jego środek. Cięcie idzie za graczem i pochyla się na rampie. Rozmiar tylko wydłuża kosę: kąt jest zawsze ten sam i nic z niej nie wychodzi poza obszar, w którym trafia.
- **Zegar:** otwiera się w losowym miejscu wśród wrogów, wskazówka robi jeden obrót i tnie każdego w środku raz, a potem zegar znika. Kilka zegarów staje w różnych miejscach, dopóki jest tyle miejsc. Moby na niego nie patrzą, zawsze idą na gracza, dlatego otwiera się tam, gdzie wróg za chwilę będzie (`lead`). Na rampie leży równo z ziemią.
- **Dzida:** dźga od gracza przez wszystkich w jednej linii i wraca. Więcej pocisków to więcej dzid naraz, każda w stronę innego wroga. Dopiero gdy dzid jest więcej niż wrogów, kilka dźga obok siebie.
- **Shuriken:** leci prosto w wroga i trafia jednego. Ulepszenie `bounces` każe mu potem skakać do następnych, najwyżej na `jump` studów, i nigdy drugi raz do tego samego. Skok zawsze trafia, bo shuriken leci za swoim wrogiem.
- **Karty:** karta leci prosto i zatrzymuje się na pierwszym wrogu. Ulepszenie `pierce` mówi, przez ilu wrogów przeleci, zanim się zatrzyma. Shurikeny i karty też lecą każda w innego wroga.
- **Potki (Acid Flask):** rzut łukiem w miejsce, gdzie jest najwięcej wrogów naraz. Potka rozbija się i zostawia kałużę kwasu, a ta rani każdego, kto w niej stoi, co `tick` sekund. Wrogowie idą za graczem, więc potka leci trochę przed nich (`flightTime` i jeszcze 0,2 s), a do `nearest` studów od gracza nie spada. Więcej potek leci w różne grupy wrogów, a dopiero gdy grup jest mniej niż potek, dwie lądują obok siebie. Kałuża leży równo z ziemią, także na rampie, i nie rani wrogów, którzy stoją dużo wyżej albo niżej.
- **Kamienie (Boulders):** wychodzą z ziemi przy graczu, toczą się wokół niego przez `duration` sekund i rozpadają się, a po przerwie przychodzą następne. Kamień rani raz każdego, po kim się przetoczy, a znowu rani go dopiero następny kamień. Więcej pocisków to więcej kamieni w równych odstępach, a szybszy atak to szybsze toczenie i krótsza przerwa. Gdy zostaje z niej mniej niż 0,25 s, przerwy nie ma i te same kamienie toczą się dalej. Większe kamienie toczą się dalej od gracza, ale od środka sięgają tak samo blisko, więc trafiają też moby, które stoją tuż przy nim. Kamienie trzymają się ziemi, na rampie i wtedy, gdy gracz skacze, a przy urwisku zostają na jego poziomie i nie ranią nikogo wyżej ani niżej. Po śmierci gracza znikają.
- **Rewolwer (Revolver):** zawsze jeden, także przy wielu nabojach. Pojawia się przy graczu, po `drawTime` sekundach strzela pierwszy raz, a potem co `gap` sekund, każdym nabojem w innego wroga: zaczyna od najbliższego i obraca się raz dookoła. Dopiero gdy nabojów jest więcej niż wrogów, kilka leci w tego samego. Gdy wróg zginie przed strzałem, nabój leci w innego. Trafiony nabój odbija się do następnego wroga tak samo jak shuriken (`bounces` z `Config` i z kart), a naboje z jednego ataku w miarę możliwości wybierają różnych. Karta `projectileSpeed` przyspiesza naboje, także przy odbiciach. Przy bardzo szybkim ataku odstępy między strzałami się skracają, więc wszystkie naboje wylatują przed następnym atakiem.
- **Bumerang (Boomerang):** leci w najbliższego wroga i dalej, aż będzie `reach` studów od gracza, przez chwilę wiruje tam w miejscu i wraca. Zawsze przelatuje przez wszystkich, a każdego może zranić dwa razy: raz w drodze tam i raz z powrotem. Wraca tam, gdzie gracz jest teraz, a nie skąd go rzucił, więc w biegu trafia po drodze także innych. Więcej pocisków to więcej bumerangów naraz, każdy w innego wroga, a gdy wrogów jest mniej, lecą obok siebie. Rozmiar robi bumerang szerszym, ale nie wydłuża jego drogi. Karta `projectileSpeed` skraca cały lot (`flightTime`), a szybkość ataku tylko odstęp między rzutami. Przed ścianą bumerang zawraca wcześniej, a po śmierci gracza znika.
- **Bez wroga w zasięgu** broń nie atakuje i nie czeka całego odstępu, tylko próbuje znowu co 0,1 s. Wroga zasłoniętego ziemią nie wybiera, a kosa też go nie trafia.
- **Szybkość ataku** skraca odstęp (najmniej 0,2 s) i sam atak: obrót wskazówki tak samo, a cięcie kosy słabiej, żeby było je widać.
- **Ruch jest wspólny:** gdzie w danej chwili jest ostrze, wskazówka albo bumerang, mówi serwerowi i graczom ten sam moduł `WeaponMotion`. Do graczy idzie tylko początek ataku (`WeaponEvents`), resztę każdy liczy u siebie. O tym, co leci, serwer dosyła wiadomość `Flying`: gdzie shuriken, karta albo nabój się zatrzymuje i do kogo skacze. O każdym strzale rewolweru idzie osobna wiadomość, bo cel wybiera się dopiero wtedy.
- **Pauza:** wystarczy nie wołać `fire` i `update`, bo czas broni płynie tylko z `update`.
- **Testy:** `testy/Weapons.test.luau` sprawdza same bronie, `testy/Ataki.test.luau` cały `Ataki` z kartami, statystykami i panelem balansu, a `testy/WeaponsView.test.luau` to, że broń widać tylko podczas ataku. `sh testy/studio.sh Weapons > testy.luau` skleja kod, który uruchamia się w Studio, w trybie edycji, w pasku poleceń. Moby, ziemia, gracze i zakupy są tam udawane, więc miejsce się nie zmienia.

### PlayerStats, Loot i PlayerShield

- **`PlayerStats`** pamięta karty i przedmioty gracza z tego biegu i liczy, co razem dają. Nie trzyma gotowych sum: przy każdym pytaniu liczy je od nowa z `BalanceConfig`, więc liczba zmieniona w panelu BALANCE działa od razu, także w kartach, które gracz już ma.
- **Każdy procent** liczy się od wartości bazowej, nigdy jako punkty procentowe, a wszystkie procenty jednej statystyki tylko się sumują: baza razy (1 + pisma + przedmioty + karty tej broni). Przy 15% +10% daje 16,5%, a drugie +10% daje 18%. Karty broni liczą się tylko dla swojej broni, więc STATS ich nie pokazuje.
- **Pancerz** liczy się od obrażeń, które gracz dostaje: dwa pisma po 5% to o 10% mniej, najwyżej o 80% (`PLAYER.maxArmor`).
- **Statystyka, która na start ma 0,** nie ma od czego liczyć procentu, więc pismo daje zwykłą liczbę, jak Shield i Lifesteal.
- **Szansa na kryta** też zaczyna się od 0% (`PLAYER.critChance`), więc jako jedyny procent po prostu się dodaje: dwa pisma „+7% crit chance” dają 14%. Tak samo dodają się przedmioty i karty broni.
- **Obrażenia z kryta** na start są 2 razy większe (`PLAYER.critDamage`). Bez żadnej szansy na kryta pismo Crit Damage nic nie daje.
- **Wampiryzm** (pismo Lifesteal) to liczba HP na 100 trafień. O każdym trafieniu decyduje los: przy 5 ma 5% szansy oddać 1 HP, a przy 130 zawsze oddaje 1 HP i czasem drugie.
- **`PlayerShield`** to tarcza, czyli punkty, które biorą obrażenia przed HP. Gdy przez 5 s nic nie trafi gracza, wraca sama, cała w 4 s (`PLAYER.shieldDelay`, `PLAYER.shieldTime`). W pauzie czas stoi. Punkty są w atrybutach gracza `Shield` i `MaxShield`.
- **`Loot`** losuje karty i przedmioty: najpierw rzadkość, ze szczęściem gracza, potem jedną z rzeczy, które ją mają. Dokładne szanse tego, co przyniosą `Loot.cards` i `Loot.item`, liczą z tych samych wzorów `Loot.odds` i `Loot.itemOdds`, a `LootOdds` robi z nich napisy dla okien. Gdy zmienisz losowanie, zmień też liczenie szans, bo Roblox wymaga prawdziwych.

### Zakupy (`Purchases`)

Gdy skończą się użycia REMOVE, SKIP albo SHUFFLE, gracz może kupić 3 następne za 5 Robuxów, każdy przycisk osobno. Co jest w sprzedaży, mówi `PurchaseConfig`: ile użyć daje jeden zakup i numery trzech produktów z Robloxa. Numer 0 znaczy, że tego nie ma w sprzedaży, a przy trzech zerach cały moduł nic nie robi. Cenę gra czyta z produktu na Robloksie, więc w kodzie jej nie ma.

- **Zapis:** DataStore `Purchases` (w Studio `PurchasesTest`, bo tam zakup nic nie kosztuje), klucz `User_<numer gracza>`, wartość `{ version = 1, uses = { remove, skip, shuffle }, done = { numery ostatnich 200 zmian } }`. Niewykorzystane użycia zostają po śmierci i po wyjściu z gry.
- **Nic nie liczy się dwa razy i nic nie ginie.** Serwer nigdy nie zapisuje tego, co sam pamięta. Każdy zakup i każde użycie to osobna zmiana ze swoim numerem, dodawana przez `UpdateAsync` do tego, co jest akurat zapisane, a zmiana, której numer już jest w `done`, przepada. Dlatego nie szkodzi powtórzony zakup, ten sam zakup na dwóch serwerach, zgubiona odpowiedź ani nieudane wczytanie, i dlatego nie ma tu blokady sesji.
- **Kolejność:** Roblox dostaje potwierdzenie zakupu dopiero po zapisie. Gdy zapis się nie udaje, serwer próbuje dalej, coraz rzadziej, najwyżej co 10 s. Zamykany serwer czeka do 25 s, a czego nie zdąży, to Roblox zgłosi przy następnym wejściu gracza.
- **Kto może kupować:** gracz, którego zapis się wczytał. Tam, gdzie prawo zabrania płatnego losowania (`PolicyService`), nie ma sprzedaży SHUFFLE i REMOVE, a kupione wcześniej użycia czekają. SKIP można kupić wszędzie.
- **Szanse:** Roblox uznaje kupione przetasowanie za płatny losowy przedmiot, więc przed zakupem i przed użyciem gracz musi móc zobaczyć szanse w procentach. Pod kartami robi to przycisk ODDS. W oknie skrzyni właściciel chce tylko dwóch przycisków, więc REMOVE, którego następne użycie jest kupione albo trzeba je kupić, najpierw pokazuje listę szans, a zużywa je albo kupuje dopiero przycisk pod nią. Użycia z biegu, darmowe i za złoto, działają od razu.
- **Nowa wersja zapisu** wymaga podniesienia `VERSION` i przepisania starych wpisów w `read`. Wpisu, którego gra nie zna, nie rusza.
- **Inne produkty** mogą mieć własną funkcję: `MarketplaceService:BindReceiptHandler` z listą ich numerów.
- **Test w Studio** nie kosztuje Robuxów. Bez włączonego Studio Access to API Services kupione użycia działają do końca testu.

### BalanceConfig

Liczby gracza, leveli, kart, przedmiotów, skrzyń, expa, złota i fal mobów. Opisy kart i przedmiotów tworzą się z tych liczb (`describe`, `describeCard`), więc zawsze się z nimi zgadzają. Gra czyta te tabele na bieżąco, dlatego nie kopiuj z nich liczb do zmiennych na górze skryptu: taka kopia nie zmieniłaby się w trakcie gry.

### Balance (beta)

Panel balansu: przycisk BALANCE obok ADMIN, dla tych samych osób co panel admina. Każdą liczbę balansu można zmienić w trakcie gry i od razu widać skutek, także na żywych mobach, stojących skrzyniach i zdobytych już przedmiotach.

- **Liczby zostają na swoich miejscach** (`BalanceConfig`, `Weapons.Config`, `GolemConfig`, `Moby`, `Kulki`, `MovementConfig`). `Balance` ma tylko ich listę: gdzie liczba leży, jaki ma zakres i co po zmianie odświeżyć (`Moby.refresh`, `Moby.resize` i funkcje podane w `Balance.start` na końcu `Ataki`).
- **Nowy rodzaj moba, broń, przedmiot albo karta** wchodzi na listę sam, tak samo nowe pole w istniejącym wpisie. Nową liczbę spoza tych tabel dopisz w `describeEnemies`, `describeWeapons`, `describeItems`, `describePlayer` albo w nowej funkcji obok nich.
- **Kategorie:** po lewej stronie okna są MOBS, WEAPONS, ITEMS & CARDS i PLAYER & EXP. Kliknięcie rozwija albo zwija strony kategorii, a na początku otwarta jest tylko pierwsza. Kategorię i stronę liczby ustala to, co przed `add` wpisano do `category` i `page`. Pusta strona i pusta kategoria się nie pokazują. Każda broń ma swoją stronę w WEAPONS, a jej karty stronę WEAPON CARDS w ITEMS & CARDS. Tam są też pisma (SCROLLS) oraz szanse na jakość kart i przyciski pod nimi (LEVEL CARDS). Żółta nazwa znaczy, że coś w środku jest zmienione.
- **Serwer nie ufa panelowi:** sprawdza, czy to admin, czy zna liczbę, jej typ i zakres, i przyjmuje najwyżej 30 wiadomości na sekundę. Graczom bez uprawnień nie odpowiada, więc nie widzą nawet przycisku.
- **Liczby, które czytają też skrypty graczy,** idą do nich przez atrybuty `ReplicatedStorage.BalanceShared`, a `BalanceSync` wpisuje je do tych samych modułów u gracza.
- **Zapis:** tylko w Studio. Zmiany z testu zapisują się same co 7 s i na koniec Play w DataStore `BalancePanel`, dla każdego twórcy osobno, a następny test od nich zaczyna. Wymaga to włączenia Studio Access to API Services (File > Experience Settings > Security). Bez tego panel pokazuje NOT SAVED i wypisuje zmienione liczby w Output, najwyżej raz na minutę i tylko po zmianie, bo silnik przy każdej próbie zapisu dopisuje tam swój błąd. Gdy ktoś wpisze w pliki nową wartość domyślną, wygrywa ona ze starym zapisem. Na prawdziwym serwerze nic się samo nie wczytuje ani nie zapisuje.
- **Zmiana na stałe, dla wszystkich,** to wpisanie liczby do pliku. Panel sam tego nie robi.
- **Czego w nim nie ma:** czucia ruchu gracza i kamery (`MovementConfig`), chwil w animacjach (na przykład `lock` i `hit` golema) i wyglądu.
- PAUSE w panelu zatrzymuje moby i bronie (`Balance.paused`, dalej przez `Moby.pauza`), a gracz może chodzić.

### Kulki (kryształki expa)

Serwer trzyma tylko pozycje i exp, rysuje klient (`KulkiWidok`).

- Kolor zależy od ilości expa w środku: 1-4 niebieski, 5-24 fioletowy, od 25 czerwony. Pozostałe moby dają 1-4, więc u nich fioletowe i czerwone powstają tylko z łączenia. Golem daje 25, czyli od razu czerwony.
- Zbieranie: 15 studsów w poziomie, 21 w pionie. Kryształek leci 0,3 s i dopiero wtedy exp się dolicza. Śmierć w trakcie lotu oznacza utratę tego expa.
- Łączenie: kryształek, który poleży 3 minuty gry (w pauzie czas stoi), wlatuje w najbliższy i oddaje mu swój exp, wszędzie, także tuż przy graczu. Ten drugi zostaje na swoim miejscu i liczy 3 minuty od nowa. Kryształek lecący do gracza już się nie łączy. Łączy się najwyżej jeden co 0,1 s, więc nie ma skoków czasu klatki. Exp się sumuje i nie przepada.
- Animacja łączenia: za każdym razem losowo HOP (skok z saltem) albo MAGNET (cofa się i wpada prosto w drugi), ale nigdy trzy razy z rzędu ta sama. To sam wygląd, exp jest połączony od razu. Każdy gracz losuje i rysuje ją u siebie, tylko wtedy, gdy widzi któryś z tych dwóch kryształków, najwyżej 16 naraz. W pauzie stoi. Gdy gracz zbierze cel w trakcie, lecą do niego oba.
- Limit: powyżej 1000 kryształków na mapie najstarszy łączy się od razu, bez czekania 3 minut. Dzieje się to dopiero, gdy na sekundę zostaje więcej niż około 4 niezebranych.
- Wczytywanie: od 576 studsów w poziomie od gracza (`MapConfig.CRYSTALS_FROM`) kryształek nie ma u niego modelu. Klient pamięta tylko miejsce i kolor, a model tworzy, gdy gracz podejdzie. Każdy gracz ma to osobno.
- Exp dostaje ten, kto zebrał, a nie ten, kto zabił.
- Gdy mob zostawia kilka kryształków (pismo Exp zabójcy), każdy ma cały exp moba, a następne leżą 2 studsy od pierwszego.

### GoldCoins (złote monety)

Z zabitego moba wyskakują monety, odbijają się raz od ziemi i lecą do gracza, który go zabił. To sam obraz: złoto dolicza `Ataki` od razu przy zabiciu, a liczba monet nie jest liczbą złota.

- `GoldCoins.drop(gracz, miejsce, ile)` wypuszcza monety z dowolnego miejsca, nie tylko z moba. Czwarty argument to wysokość, od której się odbijają, gdy nie jest to ziemia mapy. Złoto dodaje ten, kto to woła.
- Widzi je tylko ten gracz. Serwer wysyła wszystkie wyrzuty z klatki w jednej wiadomości, po 9 bajtów na wyrzut. Zgubiony pakiet to tylko kilka monet, których nie widać.
- Najwyżej 60 monet naraz, na dotyku 30. Od połowy limitu z każdego miejsca wylatuje połowa. Bez cieni i bez dźwięku.
- Wszystkie liczby są w `GoldCoinsConfig`, ruch w `CoinFountain`, a rysuje je `GoldCoinsView`. W pauzie monety stoją.

### DamageNumbers (liczby obrażeń)

Liczba wyskakuje nad trafionym mobem i nad graczem, którego coś zraniło. Moduł sam nic nie liczy. Mówi mu o tym `Moby` w dwóch miejscach, przez które przechodzą wszystkie obrażenia: w `Moby.obrazenia` i w `zran`. Nowa broń ani nowy atak moba nie potrzebują więc nic dodatkowego.

- **Nad mobem** pokazuje się całe trafienie, także gdy mob miał mniej HP. Przy zabijaniu na 1 hita z panelu admina pokazuje się HP, które mu zostało.
- **Kryt** ma złotą, większą liczbę z wykrzyknikiem.
- **Nad graczem** na czerwono pokazuje się to, co straciło HP, a na niebiesko to, co wzięła tarcza, w obu po odjęciu pancerza. Przy nieśmiertelności i ochronie po odrodzeniu nie ma nic.
- Serwer zbiera obrażenia przez 0,05 s (`SEND_EVERY`) i wysyła je tylko temu graczowi, którego dotyczą, po 6 bajtów na moba (liczba poniżej zera znaczy kryt). Kilka trafień w jednego moba w tym czasie daje jedną liczbę. Zgubiony pakiet to tylko kilka liczb, których nie widać.

## Klient (`StarterPlayerScripts`)

| Skrypt | Rola |
| --- | --- |
| `MobyWidok` | Rysuje moby z pakietów serwera, 0,1 s za serwerem, i ich wychodzenie z ziemi. Przesunięcie w dół i w bok dostaje główna część moba, więc wszystko, co jedzie za nią, wychodzi razem z nią. Trzęsienie to przesuw całego moba w lewo i w prawo, bez przechyłu. Póki mob wychodzi, kopia ma atrybut `Wychodzi`, a `MobyAnimacje` i `GolemView` nie biorą wtedy przesuwu za chód. Pył: jedna niewidoczna część `workspace.PylWychodzenia`, najwyżej `PYL_NA_SEKUNDE` cząstek na sekundę. Kafelek za pełną mgłą (dalej niż `MapConfig.MOBS_FROM` od gracza, czyli od `camera.Focus`, jak w `Fog`) kopia jest schowana (`LocalTransparencyModifier = 1`) i stoi, ale zostaje w `workspace.Moby`, a na serwerze mob żyje dalej. Bliżej, ale już w pełnej mgle (od `FOG_FULL`), przesuwa się co 8. klatkę. Bez mgły (brak atrybutu `FogHideFrom`) nic się nie chowa. Moba, na którego napiera gracz, rysuje odsuniętego o `pushed` z `MobCollision`. Kopia moba ma w atrybucie `Id` jego numer. O trafionym i zabitym mobie mówi przez `MobSignals`, a ciała, które weźmie `WeaponsView`, nie kasuje. |
| `GolemView` | Dokłada golemom model, animacje, pył, iskry i biały błysk po trafieniu. Tempo chodu wynika z prawdziwej prędkości golema, a atak rusza 0,1 s po serwerze, tak jak cały widok mobów. Pył i iskry wychodzą przy znaczniku `Uderzenie` w animacji. Gdy `MobyWidok` schowa bryłę golema za mgłą, `GolemView` chowa z nią cały model, a chód stoi. Nowy mob z własnym modelem musi robić tak samo. |
| `MobyAnimacje` | Rusza kośćmi szkieletów i mumii oraz zielonego slime'a, który zamiast chodzić skacze (pozy z `SlimeHop`). Wszystkie moby jednego rodzaju są w tej samej chwili kroku. Kopia z atrybutem `Wychodzi` (wychodzi z ziemi) nie chodzi. W pełnej mgle i za nią (od `MapConfig.FOG_FULL` studsów od gracza) kończyny stoją. Tempo kroku liczy się samo z atrybutów wzoru `Predkosc` i `Scale` oraz z długości kroku (`KROK`), więc zmiana prędkości albo rozmiaru moba niczego tu nie wymaga. |
| `KulkiWidok` | Rysuje kryształki i ich łączenie (`CrystalMerge`). Gdy kryształek doleci do tego gracza, gra dźwięk (`CrystalSound`). |
| `GoldCoinsView` | Rysuje złote monety, które lecą do tego gracza (`GoldCoins`), i złote piksele, gdy dolecą. Monety wracają do użycia. |
| `Movement` | Ruch gracza: ślizg (Ctrl albo C), bunnyhop na wyczucie, lot, dodatkowe skoki, własna grawitacja gracza. Opis niżej. |
| `MouseCamera` | Mysz obraca kamerę cały czas, bez prawego przycisku. Kursor wraca przy kartach i oknie skrzyni (atrybut `Choosing`), podczas pisania na czacie oraz po naciśnięciu M, na przykład żeby kliknąć ADMIN. Ustawia też widok z Megabonka: pole widzenia 85°, 21 studsów odległości na start, punkt patrzenia 7,5 studsa nad stopami i krótkie ugięcie przy lądowaniu. Obrót jest bardzo lekko wygładzony: widok jest za myszą o `CAMERA_DELAY` (0,03 s), tak samo przy każdej liczbie klatek. Wymaga ustawień miejsca, których skrypt nie może zmienić: w `StarterPlayer` wyłączone `EnableMouseLockOption`, a `DevTouchCameraMovementMode` i `DevComputerCameraMovementMode` na `Classic` (tryb Follow sam obraca kamerę, a to dawałoby prędkość za darmo; wygładzanie też jest zrobione pod Classic). |
| `MobyHUD` | Górny pasek: czas, złoto, zabite moby, cena następnej skrzyni, level i exp. |
| `BoneKings` | Rysuje Króla Kości w miejscu niewidocznej bryły z `MobyWidok`, 0,1 s za serwerem: pozę z `BoneKingMotion`, czerwone pola przed ciosem, falę, pył, biały błysk i rozpadanie się po śmierci. `MobyWidok` przesuwa jego bryłę co klatkę także z daleka, bo inaczej dłoń drgała na ziemi. |
| `WeaponsView` | Rysuje bronie wszystkich graczy, każdą tylko podczas ataku: kosa i dzidy wyrastają z gracza i zaraz po ciosie znikają, shurikeny, karty i potki widać w locie, zegary, gdy tną, kałużę kwasu tak długo, jak rani, kamienie, gdy się toczą, rewolwer od pierwszego do ostatniego strzału, a bumerang od rzutu, aż wróci do gracza. Tam, gdzie bumerang zawraca, po ziemi rozchodzi się krąg światła. Nabój wylatuje u gracza z lufy i dolatuje do wroga w tej samej chwili co na serwerze. Do tego smugi, piksele, pył i iskry. Między atakami przy graczu nie ma nic. Kto ma jaką broń, czyta z atrybutu `Loadout`, początek ataku dostaje z `WeaponEvents`, a ruch liczy z `WeaponMotion`. Od której broni jest trafienie, mówi `MobSignals`. Zabitych rysuje `Halves`: kosa, zegar i bumerang przecinają w pasie, karta rozdziela z góry na dół, dzida, shuriken i nabój odrzucają do tyłu, kamień wyrzuca w powietrze, a kwas topi: mob zielenieje, rozpłaszcza się i zapada w ziemię. Golem tylko rozsypuje się na piksele. Naraz rysuje najwyżej 14 zegarów, 24 lecące shurikeny, karty i naboje (na dotyku 12), 24 potki z kałużami (na dotyku 12), 24 bumerangi (na dotyku 12) i 12 zabitych (na dotyku 5), nadmiar rani tak samo, ale go nie widać. W środku są `Scythe`, `Spear`, `Boulders`, `Boomerang`, `Clock`, `Revolver`, `Flying` (lecące shurikeny, karty i naboje), `Flask`, `Halves`, `Effects` (cząstki) i `Art` (kopie modeli z `WeaponMeshes`). |
| `CardWindow` | Okno, w którym po levelu wybiera się kartę: myszą, palcem, klawiszami 1, 2, 3 albo padem. Słucha serwera i gracza, a rysuje je `CardShow`. Opis niżej. |
| `LoadoutHUD` | Lewy górny róg: 4 sloty broni, 4 sloty pism, pod nimi HP i tarcza. Na dole przedmioty ze skrzyń bez limitu (kolejne rzędy rosną w górę). Statystyki są w wysuwanej zakładce przy prawej krawędzi: otwiera ją najechanie myszką (na dotyku tapnięcie, na padzie krzyżak w górę), bez przycisku i bez pauzy. Wyłącza domyślny pasek życia Robloksa. Pasek tarczy pokazuje, ile punktów z `MaxShield` zostało (`Shield`), bez liczby: punkty tarczy i procent pancerza są w statystykach. Ikonki bierze z `GameIcons`, a gdy obrazka jeszcze nie ma, w slocie są dwie litery nazwy. |
| `OknoSkrzyni` | Otwiera okno skrzyni i odsyła wybór gracza. Dopóki okno jest otwarte, gracz nie skacze, a spacja pomija animację. Gdy serwer odmówi REMOVE, a okno już się zamknęło, pokazuje ten sam przedmiot jeszcze raz. Nowa postać zamyka okno. |
| `Fog` | Mgła wokół gracza, na testach. Do około 200 studsów jest czysto, potem błękitna mgła stopniowo gęstnieje, a od 384 (`FOG_FULL`) nic nie widać. Od 480 (`HIDE_FROM`) ozdoby i skrzynki nie są rysowane i nie rzucają cienia, a kolizje zostają. Włącza ją i wyłącza atrybut `Fog` na `workspace` (przycisk FOG w panelu admina), a stan na start ustawia `ON` w skrypcie. Inne skrypty czytają z `FogHideFrom`, ile studsów od gracza nic już nie widać (brak atrybutu: mgły nie ma). Oba atrybuty są tylko u klienta. Odległości są w `MapConfig`. Lekka mgła zaczyna się `FADE` studsów przed pełną; `FADE` pasuje do gęstości (`LOOK.Density`), więc zmieniaj je razem. Rzadka mgła na długim odcinku daje miękkie przejście, a gęsta na krótkim (0,82 i 90) robi na ziemi i klifach ciemną, ostrą krawędź. `LOOK.Offset` większy od 0 zostawia góry jako blade kształty na tle nieba. |
| `PikselPrompt` | Rysuje pikselowy przycisk dla ProximityPrompt ze stylem Custom. |
| `DamageNumbersView` | Rysuje liczby obrażeń: białe nad mobami, złote przy krycie, nad graczem czerwone (HP) i niebieskie (tarcza). Moba znajduje po atrybucie `Id` na kopii z `MobyWidok`, a liczba zabijającego ciosu zostaje tam, gdzie mob zginął. Napisy są w jednym ScreenGui, stoją na całych pikselach i wracają do użycia. Naraz jest ich nad mobami najwyżej 60 (`MAX`), na dotyku 30. |
| `QuietFootsteps` | Wycisza domyślny dźwięk chodzenia Robloxa u każdej postaci. Skok, lądowanie i reszta grają dalej. |
| `AdminPanel` | Panel admina, część bety. NO SHOOTING (atrybut gracza `Admin_NoShooting`) wstrzymuje nowe ataki broni tego gracza, a zaczęte się kończą. FREEZE MOBS zatrzymuje wszystkie moby (opis przy Moby). |
| `AdminHitboxes` | Przycisk HITBOXES w panelu admina, część bety. Pokazuje liczby, którymi liczy serwer, a nie wygląd modeli. Zielona kula: tu trafiają bronie. Żółty walec: ciało moba, którego dotyk rani. Czerwone: ataki, czyli koło uderzenia golema w chwili, gdy serwer sprawdza, kto w nim stoi, i lecące żebro. Biały walec: gracz. Rani to, co żółte albo czerwone styka się z białym. Mob wychodzący z ziemi ma tylko zieloną kulę, tam, gdzie stanie. Niebieskie obręcze: tu gracz nie przejdzie, zatrzymuje się tam, gdzie jego obręcze stykają się z obręczami moba (`MobCollision`). Kształty stoją na kopiach mobów, czyli 0,1 s za serwerem. Rysowanych jest najwyżej 80 najbliższych mobów, do 60 studsów od gracza. Wyłączony przycisk niczego nie rysuje i nie liczy. |
| `BalancePanel` | Przycisk BALANCE i okno panelu balansu z rozwijanymi kategoriami, część bety. Listę liczb dostaje z serwera. Gdy gracz wybiera kartę, okno chowa się pod karty. |
| `BalanceSync` | Wpisuje liczby zmienione w panelu balansu do modułów u gracza, część bety. Działa u każdego, nie tylko u admina. |

W `StarterCharacterScripts` jest jeszcze `Health`, zwykły Script (serwer): oddaje 1% maksymalnego zdrowia na sekundę (`PLAYER.regen`) i do tego HP z pisma Regeneration. W pauzie nic nie oddaje. Nazwa jest ważna, bo skrypt o tej nazwie zastępuje taki sam, który Roblox dokłada każdej postaci.

### Okno kart (`CardWindow`)

Talia wachluje się na dole ekranu i rozdaje karty, a te odwracają się od najgorszej do najlepszej. Potem gracz bierze kartę albo używa przycisku. Karta leci do swojego slotu w `LoadoutHUD`, wyrzucona przez REMOVE rozrywa się i rozsypuje na piksele, przy SKIP i przy REMOVE na karcie, którą gracz już ma, karty zwiewa wiatr, a przy SHUFFLE wracają do talii, która się tasuje i rozdaje nowe.

- **Podział:** `CardWindow` otwiera i zamyka okno, słucha serwera, klawiszy, myszy i pada, i mówi serwerowi, co gracz wybrał. Reszta to moduły w `ReplicatedStorage`: `CardShow` (przebieg animacji), `CardArt` (karty i przyciski z klocków `Piksele`), `CardFx` (piksele, promienie, blask, smugi, trzęsienie), `CardSounds` (dźwięki) i `CardOdds` (lista szans). Przyciski z `CardArt` i listę z `CardOdds` ma też okno skrzyni, więc zmiana ich wyglądu widoczna jest w obu.
- **Każda chwila wynika z samego czasu:** `CardShow` pamięta, kiedy okno się otworzyło i kiedy gracz coś wybrał, a `draw()` rysuje chwilę `t`. Nie ma tweenów ani osobnych pętli, a gdy okno jest zamknięte, nic nie działa. Zmiana czasu fazy to zmiana liczby na górze pliku.
- **Czasy i dźwięki należą do siebie.** Dźwięki są zrobione pod czasy z `CardShow`, a `CardSounds` mówi, gdzie w pliku jest każdy z nich i o ile wcześniej musi ruszyć. Zmieniaj jedno razem z drugim. Dźwięki, które mogą zagrać szybko po sobie (najechanie, kliknięcie, odmowa), mają po kilka obiektów `Sound` na zmianę, bo jeden zaczynałby się od nowa i ucinał sam siebie.
- **Klawiatura:** A i D idą w bok, W i S między kartami a przyciskami, Enter zatwierdza (też zamyka listę szans), a 1, 2 i 3 biorą kartę od razu. Ruch myszy przejmuje wskazywanie. Klawisz trzymany od przed otwarcia okna nic nie robi, dopóki gracz go nie puści. Kontekst `CardWindowWalk` nie ma `Sink`, żeby chodzenie Robloxa usłyszało puszczenie klawisza.
- **Serwer dowiaduje się o wyborze chwilę po kliknięciu** (`TELL`: karta 0,48 s, SKIP 0,22 s, REMOVE 0,72 s), bo od tego momentu gra rusza dalej, a animacja ma być wtedy prawie skończona. SHUFFLE idzie od razu, a gdy karty z serwera się spóźniają, potasowana talia na nie czeka.
- **Przyciski:** z prawej strony jest liczba użyć, które zostały, a pod nazwą cena w złocie, gdy użycie nie jest za darmo. REMOVE działa w dwóch krokach: przycisk (zmienia się w CANCEL), potem karta. Czerwone i drżące są wtedy tylko karty, których gracz jeszcze nie ma, a napis pod tytułem mówi, co stanie się z pozostałymi. Za mało złota to czerwona cena i dźwięk odmowy, bez pytania serwera.
- **Zakupy za Robuxy:** przycisk bez użyć pokazuje cenę w Robuxach i ile użyć daje, a kliknięty prosi serwer o okno zakupu. Obok jest wtedy ODDS z listą szans. Kiedy serwer to wysyła, jest w „Okno kart (`LevelUp`)” przy `buy` i `odds`. Gdy nic nie jest w sprzedaży, przycisk bez użyć znika.
- **Karta broni:** `typ = "bron"` bez `rarity` ma pomarańczowy kolor i napis WEAPON. Dopóki nie ma ikonki, na karcie jest kryształek expa.
- **Rozmiar:** wszystko jest narysowane dla ekranu 1280 na 720, a `CardShow.resize` skaluje całość. Na telefonie karty i przyciski są tak duże, jak się da (przy ekranie 844 na 390 przycisk ma 168 na 59 pikseli). Dla dotyku i pada znikają cyfry klawiszy na kartach, a przy wyłączonych animacjach w ustawieniach Robloxa karty nie falują i ekran się nie trzęsie.
- **Litery:** rozmiar napisu to w tych modułach szerokość jednej litery, a nie `TextSize`. Roblox rysuje czcionkę Arcade dużo mniejszą niż jej `TextSize`: litera z odstępem ma około 0,55 tej liczby szerokości, wielka litera połowę wysokości i stoi trochę pod środkiem linii (zmierzone w Studio). Przelicza to `CardArt.seat`. Każdy wiersz ma osobną etykietę, bo w jednej wiersze Arcade stoją za daleko od siebie. Najostrzejsze są litery szerokie na 16, 24, 32 i 40.
- **Nowa postać zamyka okno,** tak samo jak chwila, w której serwer przestaje czekać na wybór (`Choosing`).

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
- Dodatkowe skoki: przedmiot Spring Socks (bez limitu) i każda karta ze statystyką `jumps` (na razie żadna jej nie ma). Tuż przed lądowaniem spacja jest bunnyhopem i nie zużywa dodatkowego skoku.
- Ślizg ma własną animację (`SLIDE_ANIMATION`, robi ją `budowanie/SlideAnimation.build.luau`), tylko dla postaci R15. Widzą ją wszyscy. Nie ma przejścia: postać od razu leży i od razu stoi. Pochylenie ciała razem ze zboczem dokłada skrypt i widzi je tylko sam gracz.
- Prędkość liczy klient, jak przy zwykłym chodzeniu. Serwer jej nie sprawdza.

## Wspólne (`ReplicatedStorage`)

- `MapConfig`: bok kafelka w studsach (`TILE`), liczba kafelków wzdłuż mapy (`TILES`) i odległości od gracza w studsach (`FOG_FULL`, `HIDE_FROM` dla ozdób i skrzynek, `MOBS_FROM` dla mobów, `HURRY_FROM`, `CRYSTALS_FROM`), jedyne miejsce, w którym się je zmienia. Czytają go `Mapa`, `Moby` i `Kulki` na serwerze oraz `Fog`, `MobyWidok` i `MobyAnimacje` u gracza. `TILE * TILES` najwyżej 2046, bo w pakietach pozycje mobów i kryształków mieszczą się do 1023 studsów od środka mapy.
- `Piksele`: klocki pikselowego UI i czcionka Arcade (najostrzejsza w rozmiarach 8, 16, 24, 32).
- `PasekHUD`: wygląd górnego paska.
- `DamageNumbersConfig`: kolory, wielkość, czas, ruch i limity liczb obrażeń.
- `GameIcons`: ikonki broni i pism dla HUD-u i kart, wycięte z dużych obrazków (`SHEETS`: numer obrazka i nazwy po kolei). `GameIcons.apply(imageLabel, nazwa)` zwraca `false`, gdy takiej nie ma. Obrazki są w grupie: `WeaponIcons` (pierwsze pięć broni), `WeaponIcons2` (cztery następne, także te, których jeszcze nie ma w grze) i `ScrollIcons` (pisma).
- `WeaponMotion`: gdzie w danej chwili jest ostrze kosy, wskazówka zegara, czubek dzidy, kamień i bumerang, to samo dla `Weapons` i `WeaponsView`.
- `MobSignals`: dwa miejsca na funkcje, `hit(mob, broń)` i `killed(mob, broń)`. Woła je `MobyWidok`, a wpisuje się w nie `WeaponsView`. Serwer wysyła z trafieniem numer broni na liście `WEAPONS`, więc nową broń dopisz na jej końcu. `killed` zwraca `true`, gdy zabrał ciało moba i sam je usunie.
- `CardShow`, `CardArt`, `CardFx`, `CardSounds`, `CardOdds`: okno kart, opis przy „Okno kart (`CardWindow`)”.
- `CardWindowConfig`: numer pliku `CardWindowSounds`, czyli wszystkich 43 dźwięków okna kart, jeden po drugim.
- `ModelSkrzyni`: model skrzyni, ten sam na mapie i w oknie. `zbuduj(baza, true)` to darmowa po bossie: kamienne deski, zielony klejnot zamiast zamka, słup światła i napis FREE (folder `Signs`). W oknie jest zawsze zwykła.
- `OknoSkrzyni`: okno otwierania skrzyni z animacją: trzęsienie, wybuch wieka, awans rzadkości od Common do wylosowanej, odsłona. Czasy faz są w tabeli `TIMES` na górze pliku, zmierzone w dźwiękach otwierania (każda rzadkość ma inne), więc zmieniaj je razem z dźwiękami. Kliknięcie, dotyk i `ster.skip()` od razu pokazują przedmiot. Pod nim są REMOVE i TAKE, takie jak pod kartami. Po REMOVE przedmiot dostaje czerwony krzyżyk i rozpada się na piksele, a wybór idzie do serwera dopiero wtedy (`REMOVED`), bo od tej chwili gra rusza dalej. `ster.update(item, note)` pokazuje nowy stan przycisku przy tym samym przedmiocie, na przykład po zakupie. Zdarzenia po OPEN są dodawane przez `at(czas, funkcja)`. Dźwięki są w tabeli `M.DZWIEKI`: `beforeOpen` od pokazania okna do OPEN (raz w całości, potem w pętli od `loopFrom`), `open1`-`open4` od OPEN, `itemLoop` w pętli, dopóki widać przedmiot. Po REMOVE / TAKE wszystko milknie w `CLOSE_FADE`, a same przyciski nie mają dźwięku. `beforeOpen` i `open1`-`open4` to fragmenty jednego wgranego pliku (`region`, w sekundach), bo Roblox ogranicza liczbę wgrań. Fragment musi mieć ustawione `TimePosition` na swój początek, inaczej dźwięk, który się jeszcze wczytuje, rusza od początku pliku. `M.preload()` zostawia w `SoundService` po jednym dźwięku z każdego pliku, bez tego każdy nowy spóźnia się o około 0,4 s.
- `ItemIcons` (beta): emotki zamiast grafik przedmiotów i ich pikselowe sylwetki, z których powstaje obwódka w kolorze rzadkości (`UIStroke` nie rysuje się wokół emotek). Nowa emotka wymaga też wpisu w `SILHOUETTES`, inaczej nie ma obwódki. Przedmiot z ustawionym `icon` w `BalanceConfig.ITEMS` pokazuje obrazek po wylosowaniu, bez obwódki.
- `CrystalSound`: dźwięk zbierania kryształków, słyszy go tylko zbierający. Przy zbieraniu pod rząd ton rośnie, a po 0,8 s przerwy zaczyna od początku. Fioletowy kryształek gra dwoma głosami, czerwony czterema. Najwyżej około 20 kryształków na sekundę ma dźwięk, nadmiar czeka do 0,58 s albo milczy (exp liczy się zawsze). Głośność: `M.VOLUME`.
- `GoldCoinsConfig`: ile monet z którego moba, limity i wszystkie liczby ich ruchu.
- `CoinFountain`: sam ruch monet, bez wiedzy, skąd są i kto je rysuje.
- `CrystalMerge`: dwie animacje, w których jeden kryształek wlatuje w drugi, i losowanie między nimi. Każda to jeden wpis w `ANIMATIONS`: ile trwa i jak rysować oba kryształki oraz piksele w danej chwili. Piksele widać do 120 studsów od kamery.
- `RuchMobow`: dane animacji. Plik tworzy `tekstury/generuj_ruch.pl`, nie poprawiaj go ręcznie.
- `MobMoves`: chód pająka, ducha i obu mimików: 32 chwile jednego cyklu dla każdej kości (te same dane co na wystawie) i długość kroku (`step`). `MobyAnimacje` odtwarza je tak jak `SlimeHop`. Ci wrogowie nie mają połówek w `WeaponMeshes`, więc kosa, zegar i karty odrzucają ich w całości (`WHOLE` w `WeaponsView.Halves`).
- `SlimeHop`: skok zielonego slime'a, czyli wysokość, spłaszczenie, pochylenie i długość jednego skoku (`STEP`; tempo wychodzi z niej i z prędkości moba). Skacze tylko obraz: dla serwera, zderzeń i hitboxów slime cały czas stoi na ziemi. Każdy punkt siatki wisi naraz na czterech kościach, rogach ostrosłupa `CORNERS`, dlatego cztery kości wystarczają na rozciąganie i pochylanie całego ciała. Liczby można zmieniać od razu, ale po zmianie `CORNERS` trzeba zrobić nową siatkę (`budowanie/SlimeBones.build.luau`).
- `MobyWychodzenie`: liczby wychodzenia mobów z ziemi, wspólne dla `Moby` i `MobyWidok` (`CZAS`, `GLEBOKOSC`, `PRZESUW`, `TRZESIENIE_HZ`, ilość pyłu) i funkcja `przesuniecie(wiek, wysokosc, rozmiar, los)`: o ile mob jest pod ziemią i o ile w bok. Wzór może mieć atrybut `WysokoscWidoku`, gdy widoczny model jest wyższy niż bryła do zderzeń: wtedy chowa się na tę wysokość.
- `MobCollision`: zderzenia gracza z mobami, opis przy `Movement`. Listę mobów daje mu `MobyWidok`. Kształty czyta z wzorów w `MobyWzory`: szerokość i ciężar z atrybutów `Promien` i `Ciezki`, które wpisuje `Moby`, a wysokość z `WysokoscWidoku` albo z wielkości bryły.
- `GolemConfig`: wszystkie liczby golema (siła, częstość, ataki, wielkość, prędkość i lista modeli), wspólne dla serwera i gracza. Po zmianie `SCALE` popraw też `BODY` i odległości ataków. Chwile ataku (`lock`, `hit`, `finish` i podobne) są zmierzone w animacjach, więc zmieniaj je tylko razem z nimi.
- `BoneKingConfig`, `BoneKingMotion`, `BoneKingView` i model `BoneKing`: boss Król Kości. `FIGHT` w `BoneKingConfig` to liczby walki. `BoneKingMotion` liczy z nazwy animacji (Emerge, Idle, Slash, Slam, Summon, Crawl, Death) i sekundy miejsce każdej kości, bez obiektów gry, w jednostkach projektu. `BoneKingView` zamienia to na studsy i ustawia model. Oczy, serce i runy to osobne części, bo kość nie umie zmieniać rozmiaru. Model i kopię na wystawie robi `budowanie/BoneKing.build.luau`, pokaz puszcza `WystawaBETA.MOBS.BoneKingShow`.

## Połączenia

| Nazwa | Kierunek | Do czego |
| --- | --- | --- |
| `LevelUp` | w obie strony | karty do wyboru i przyciski pod nimi, a z powrotem to, co wybrał gracz (opis w „Okno kart”) |
| `Lup` | w obie strony | łup ze skrzyni i przycisk REMOVE, a z powrotem to, co wybrał gracz (opis w „Okno skrzyni”) |
| `Admin` | w obie strony | panel admina (beta): przyciski do serwera, a do gracza wymiary hitboxów i koła uderzeń golema |
| `MobyRuch` (Unreliable), `MobyZdarzenia` | serwer do klienta | moby, tworzone przy starcie gry |
| `BoneKingMoves` | serwer do klienta | który Król Kości zaczął którą animację i kiedy, tworzone przy starcie gry |
| `GolemAttacks` | serwer do klienta | który golem zaczął który atak, tworzone przy starcie gry |
| `Knockback` | serwer do klienta | cios moba: punkt, od którego odepchnąć gracza, tworzone przy starcie gry |
| `KulkiZdarzenia` | w obie strony | kryształki, tworzone przy starcie gry |
| `BalanceEvents` | w obie strony | panel balansu (beta): lista liczb i zmiany, tworzone przy starcie gry |
| `WeaponEvents` | serwer do klienta | początek ataku broni, który trzeba narysować: czyj, gdzie, w którą stronę, jak duży i jak długi, oraz dalszy los shurikenów, kart i naboi w locie (`Flying`), tworzone przy starcie gry |
| `DamageNumbers` (Unreliable) | serwer do klienta | ile obrażeń zadał i dostał ten gracz, tworzone przy starcie gry |
| `GoldCoins` (Unreliable) | serwer do klienta | skąd i ile monet wylatuje do tego gracza, tworzone przy starcie gry |

Atrybuty gracza: `Exp`, `ExpMax`, `Level`, `Zabite`, `Zloto`, `Pancerz`, `Shield`, `MaxShield`, `Difficulty`, `MoveSpeed`, `ExtraJumps`, `Choosing`, `KosztSkrzynki`, `Loadout`. Atrybuty `workspace`: `SurvCzas`, `SurvMoby`, `MobyPauza`. Atrybuty `Admin_*` należą do panelu admina. `ReplicatedStorage.BalanceShared` (Configuration, tworzona przy starcie gry) ma po jednym atrybucie na każdą zmienioną liczbę, którą czytają też skrypty graczy.

## Lobby (osobne miejsce)

Folder `lobby/` to drugie miejsce tej samej gry na Robloksie: dziedziniec zamku. Start jest na schodach głównego budynku (południe). Naprzeciwko stoi brama z dwiema wieżami, a po jej bokach po 4 teleporty (w kodzie `Chamber1`-`Chamber8`). Na zachodzie są sklep i koło fortuny, na wschodzie trawnik na klasy postaci. Niewidzialne `WheelSpot`, `ShopSpot` i `ClassSpot` w `workspace.Lobby` wskazują te trzy miejsca (poziom podłogi, przód do graczy).

Mapę robi `lobby/budowanie/LobbyMap.luau` z modeli gry: drzewa, krzaki, skały, trawa, mury, kwadratowe wieże, łuki, bronie, wazy i szkielet. Tych modeli nie ma w repozytorium, więc budowa ma dwa kroki:

1. `lune run lobby/zbuduj.luau Lobby.rbxl` (lune 0.11) robi plik miejsca: tekstury, światło (`Light.luau`), góry, skrypty i mapę. `Piksele` i `GameIcons` bierze z gry. W miejscach modeli są tylko niewidzialne znaczniki z atrybutami `Model` i `Scale`.
2. W Studio skopiuj z miejsca gry `Wzory`, `WeaponMeshes`, `VaseMeshes` i `Moby` do `ServerStorage.GameModels` i uruchom `lobby/budowanie/Studio.luau` (opis na górze pliku). Zbuduje mapę jeszcze raz, z modelami. Przed publikacją usuń `GameModels`.

Własne kształty (okrągłe wieże, dachy, schody, stragan, chorągwie, światło w teleportach) są tylko tam, gdzie gra nie ma nic podobnego. Góry dookoła robi `lobby/budowanie/Mountains.luau` kodem gry (`SSS.Mapa.Gory`), pomniejszone do 40%, więc zmiana gór w grze zmieni je też w lobby. Niewidzialna ściana (`InvisibleWall` w `LobbyMap`, wysoka na 220 studsów) zamyka cały dziedziniec. Po zmianie mapy uruchom `lune run lobby/testy/Walls.test.luau`, bo szuka w niej dziur.

| Skrypt | Rola |
| --- | --- |
| `RS.LobbyConfig` | Wszystkie liczby i `GAME_PLACE`, numer miejsca gry. Przy 0 komory działają, ale nikogo nie wysyłają. `WALK_SPEED` i `CAMERA_DISTANCE` (najdalsze oddalenie kamery) wpisuje do `StarterPlayer` dopiero `zbuduj.luau`. |
| `RS.LobbyUi` | Wygląd okien i przycisków lobby w jednym miejscu, w stylu księgi kupca: `panel` (kartka w okładce), `button`, `ribbon` (wstążka u góry ekranu), `label` i `shadowed`. Przycisk dostaje znaczenie (`main`, `danger`, `choice`, `chosen`, `off`), a kolory i kształty są tylko tutaj. Wszystko z ramek, bez wgrywanych obrazków. |
| `RS.BarIcons` | Obrazki kwadratowych przycisków paska. EQUIPPED i UPGRADES biorą je z `GameIcons`, a SHOP i koło są narysowane z ramek w literach (litera to kolor). |
| `SSS.Parties` | Zasady komór: kto jest w środku, kto wybiera, kto może dojść, kiedy komora rusza. Nie zna mapy ani sieci. |
| `SSS.Lobby` | Wpuszcza gracza, który podejdzie do drzwi, przenosi go do środka, zmienia tablice i kolory, sprawdza wiadomości od graczy. |
| `SSS.PartyTeleport` | Wysyła grupę razem na nowy zarezerwowany serwer (`ReservedServerId`). Ponawia z tym samym numerem, więc spóźniony trafia do swoich. |
| `StarterPlayerScripts.ChamberWindow` | Okno komory: 1-4, PUBLIC, FRIENDS, PRIVATE, START (bez wybranej liczby ruszają ci, którzy są), gracze, odliczanie i X, który wypuszcza z komory. Kto jest w środku, nie widzi światła w drzwiach. |
| `StarterPlayerScripts.LobbyBar` | Wstążki u góry ekranu: EQUIPPED, UPGRADES, PLAY, SHOP i koło fortuny. PLAY jest szerokie i stoi dokładnie na środku, pozostałe są kwadratowe z obrazkiem. Pasek mieści się między przyciskami Robloksa a licznikiem srebra; na wąskim ekranie schodzi pod nie. PLAY prosi `SSS.Lobby` o pierwszą wolną komorę, koło ustawia `Window` = `Wheel`. EQUIPPED, UPGRADES i SHOP są przygaszone z karteczką SOON, dopóki sklep jest zamknięty (`ShopConfig.OPEN`; w Studio działają od razu, gdy `ShopConfig` jest w miejscu). |
| `StarterPlayerScripts.LobbyMotion` | Kręci światłem w teleportach (`Swirl`) i macha chorągwiami (`Flag`), tylko u gracza. |

Komora to w grze teleport: na tablicy i w oknie jest napis TELEPORT i jego numer. Kto wszedł do komory, wychodzi z niej tylko przez X w oknie, śmierć, koniec czasu na wybór albo teleport. Każdy gracz dostaje w `TeleportData` tabelę `{ partySize = 1..4 }`. Gra jej teraz nie czyta.

Kto wszedł pierwszy, wybiera też, kto może dojść. PUBLIC (na początku) to każdy, FRIENDS to tylko znajomi tego gracza z Robloksa, a PRIVATE to nikt więcej: komora rusza od razu z tymi, którzy są w środku. Po wyborze FRIENDS albo PRIVATE obcy, którzy już weszli, są wypuszczani. Gdy ten gracz wyjdzie z prywatnej komory, następny wybiera od nowa, a wchodzić mogą tylko jego znajomi. Znajomych sprawdza serwer (`Player:IsFriendsWithAsync`).

W lobby otwarte jest najwyżej jedno okno. Jego nazwę trzyma atrybut `Window` gracza, ustawiany tylko u niego na komputerze: `Play`, `Wheel`, `Shop`, `Equipped`, `Upgrades` albo brak. Okno otwiera się na swoją nazwę, zamyka na inną, a przy własnym zamknięciu usuwa atrybut. Dopóki atrybut jest, pasek u góry się chowa.

W miejscu gry jest `SSS.LobbyGate`: kto wejdzie na publiczny serwer gry, trafia do lobby. Grupy z lobby są na serwerach zarezerwowanych, więc zostają. Lobby znajduje sam: to drugie miejsce tej gry, które ma w nazwie „lobby”. Można też wpisać jego numer w `LOBBY_PLACE`, a `ON = false` wyłącza przenoszenie. Gdy lobby nie ma albo teleport trzy razy się nie uda, gracz zostaje w grze.

**Podłączenie:** wgraj plik jako nowe miejsce „Lobby” w tej samej grze (File > Publish As, Add as a new place), wpisz numer gry w `LobbyConfig` i opublikuj oba miejsca.

Testy, z głównego folderu: `lune run lobby/testy/Parties.test.luau`, `Lobby.test.luau`, `Walls.test.luau` i `Gate.test.luau` (`LobbyGate`).

### Koło fortuny

Stoi w lobby na niewidzialnym Parcie `workspace.Lobby.WheelSpot` (środek na poziomie podłogi, przód do graczy). Bez niego staje w stałym miejscu z `zbuduj.luau`. Model buduje `lobby/budowanie/WheelModel.luau`. Ma ok. 130 części, 18 studsów szerokości i 20 wysokości. Pola, liczby i monety to jeden SurfaceGui na `Rotor.Disc` (`Screen.Prize1`, `Prize2` itd.). Przyciski dotykowe wyłączone na czas okna wracają, gdy atrybut `Window` jest znowu pusty.

| Skrypt | Rola |
| --- | --- |
| `RS.WheelConfig` | Nagrody, szanse, 3 godziny czekania (w Studio 20 s), czas kręcenia. |
| `RS.WheelMotion` | Obliczenia: losowanie, na jakim kącie koło staje, które pole jest pod wskaźnikiem. |
| `SSS.Wheel` | Sprawdza czas (nie miejsce, bo koło otwiera też pasek u góry), losuje i zapisuje nagrodę, dopiero potem mówi graczowi, co wygrał. |
| `StarterPlayerScripts.WheelWindow` | Okno z szansami, kręcenie koła (każdy widzi tylko swoje) i licznik srebra. Otwiera się przy kole albo gdy `Window` zmieni się na `Wheel`; otwarte przy kole zamyka się, gdy gracz odejdzie. |

RemoteEvent `Wheel`: od gracza `"spin"`, do gracza numer nagrody albo nil i tekst. Ikonkę srebra rysuje `RS.SilverIcon`, wspólna dla lobby i gry. Atrybuty gracza `Gems` (srebro) i `NextSpin` są tylko do pokazywania. Kręcenie jest darmowe. Gdyby koło albo srebro wydawane na losowanie były za Robuxy, dochodzą zasady Robloxa o płatnych losowych przedmiotach.

Test: `lune run lobby/testy/Wheel.test.luau`.

### Sklep, UPGRADES i EQUIPPED

Okna otwiera się z każdego miejsca lobby: atrybut `Window` lokalnego gracza (ustawiany tylko u niego) to `"Shop"`, `"Upgrades"`, `"Equipped"` albo nil. Ustawia go górny pasek albo przycisk przy niewidzialnym Parcie `workspace.Lobby.ShopSpot`; stragan jest częścią mapy (`LobbyMap`).

| Skrypt | Rola |
| --- | --- |
| `RS.ShopConfig` | Jedyne miejsce z listą towarów i cenami, wspólne dla lobby i gry. Cena 0: każdy to ma od startu. Usunięta linia: nie ma tego w sklepie i nic tego nie blokuje. `OPEN = false`: poza Studio nic nie można kupić. |
| `SSS.Shop` | Sprawdza cenę i to, czy gracz może kupić; kupuje przez `Profile`. Stawia przycisk przy sklepie. |
| `StarterPlayerScripts.ShopWindow` | Trzy okna w jednej otwartej księdze: SHOP (WEAPONS, SKINS, ROBUX), UPGRADES i EQUIPPED. Na pierwszej stronie jest lista, na drugiej wybrana rzecz i przycisk, a w EQUIPPED skiny wybranej broni. Na telefonie trzymanym pionowo strony leżą jedna pod drugą. Pusta lista w konfiguracji to brak zakładki. |
| `RS.BookUi` | Klocki księgi i jej kolory: strona, okładka, wstążka, pole, przycisk. Same ramki, bez obrazków. |

RemoteEvent `Shop`: od gracza `"buy"` (`weapon` albo `skin` i id, `upgrade`, id i poziom) `"equip"` (broń i skin albo nil) i `"weapon"` (id i czy ma wypadać na kartach), do gracza `"state"` z tym, co ma, i `"answer"` z nil albo powodem odmowy.

**Robuxy to na razie projekt:** `ROBUX_OPEN = false`, a numery w `pass` i `product` to 0, więc nic nie jest na sprzedaż, a tę część widać tylko w Studio. Skiny za Robuxy to passy: nie ma ich w zapisie, gra też musi pytać `UserOwnsGamePassAsync`. Srebro to developer products: `Profile.addSilver` liczy każdy zakup raz. Srebra nie wolno wydawać na losowanie, bo da się je kupić.

**EQUIPPED:** broń zdjęta (`equipped.off`) nie ma wypadać na kartach. Startowej nie da się zdjąć, a co najmniej 4 muszą zostać.

**Gra jeszcze z tego nie korzysta:** żadna broń nie jest zablokowana, a ulepszenia i skiny nic nie dają w biegu. Zanim `OPEN` będzie `true`, gra musi pytać `ShopConfig.hasWeapon` i `equipped.off` przy losowaniu kart, dodawać ulepszenia w `PlayerStats` i kolorować bronie w `WeaponsView`.

Test: `lune run lobby/testy/Shop.test.luau`.

## Zapis gracza (`SSS.Profile`)

Jeden moduł dla lobby i gry (`zbuduj.luau` kopiuje go do lobby). Trzyma srebro (waluta premium, w grze SILVER, w kodzie i w zapisie nadal `gems`) i to, co gracz ma na stałe. Opis funkcji jest na początku pliku. DataStore `Profiles` (w Studio `ProfilesTest`), klucz `User_<id>`:

```lua
{
	version = 1,
	gems = 120,
	spunAt = 1798507800, -- czas ostatniego kręcenia
	owned = { weapon = { Katana = true }, skin = { ScytheGold = true }, class = { Knight = true } },
	upgrades = { MaxHP = 3 }, -- poziomy
	equipped = { class = "Knight", skin = { Scythe = "ScytheGold" }, off = { Spear = true } }, -- off: broń zdjęta z kart
	done = { ... }, -- numery ostatnich 20 zmian i 200 zakupów za Robuxy (zaczynają się od R$), żeby powtórzona nie policzyła się dwa razy
}
```

- Rzeczy startowych nie ma w zapisie: o nich decyduje konfiguracja sklepu, broni i klas.
- Nieznane pola i id zostają nietknięte. Zapisu z inną `version` ta wersja gry nie czyta i nie rusza.
- Każda zmiana to jedno `UpdateAsync`, które sprawdza i zmienia to, co jest zapisane w tej chwili. Dlatego nie ma blokady sesji: serwer nigdy nie zapisuje tego, co pamięta.
- Gdy zapis się nie wczytał, `Profile.get` daje nil: wtedy nic nie sprzedawaj i dawaj tylko rzeczy startowe.

## Czego nie ma w repozytorium

Te rzeczy są tylko w miejscu na Robloksie i skrypty na nie czekają:

- `ServerScriptService.Moby`: MeshParty `Slime`, `Szkielet`, `Mumia`, `Wojownik`, `Zebro` oraz Party `Golem` i `BoneKing`, niewidoczne bryły do zderzeń (`BoneKing` robi `budowanie/BoneKing.build.luau`). `Spider`, `Ghost`, `Grabber` i `Hermit` robi `budowanie/FourEnemies.build.luau` z modeli na wystawie (siatki 76337204113022, 90970304410439, 81335157414837, 127951917255959). `Szkielet` i `Zebro` robi `budowanie/HoodedSkeleton.build.luau` z plików `tekstury/szkielet5*`. `Slime` robi `budowanie/SlimeBones.build.luau`: to siatka 135729340252293, czyli dawna 82173984265647 z dodanymi kośćmi do skoku.
- `ReplicatedStorage.GolemModels`: dwa modele golema z kośćmi, animacjami, pyłem i iskrami. Razem z bryłą `Moby.Golem` robi je `budowanie/GolemEnemy.build.luau` z pełnowymiarowych modeli w `ServerStorage.GolemyAnimowane`. Animacje WALK, GROUND SLAM i LEAP SLAM: Golem 1 ma 129699941194720, 100088740420972 i 119180710498843, a Golem 5 ma 102321797328613, 81245853920282 i 132419030944408.
- `ReplicatedStorage.WeaponMeshes`: kosa, tarcza i wskazówki zegara, dzida, shuriken i karta ze swoimi smugami (`Trail`), potka i jej szkło, kamień i jego ślad na ziemi, rewolwer z osobnym bębenkiem i kurkiem, nabój ze smugą, bumerang ze smugą, połówki czterech mobów i płaskie obrazki smug i kałuży. Robi je `budowanie/WeaponMeshes.build.luau` z siatek i obrazków z grupy (numery są w tym skrypcie), można go uruchamiać ponownie.
- `ServerScriptService.Mapa.Wzory`: 65 wzorów (drzewa, krzaki, trawa, skały, kłody, elementy ruin). Bez wzorów `Ruin*` skrypt `Struktury` nie działa. Jak powstały: `budowanie/Budowle.build.luau`. Stare budowle są w wersji 192 z historii miejsca, w `ServerStorage.KopiaBudowle` (później usuniętym).
- `ReplicatedStorage`: RemoteEventy `LevelUp`, `Lup`, `Admin` oraz bryły `KrysztalExp`, `KrysztalExp5`, `KrysztalExp25` i `GoldCoin` (robi ją `budowanie/GoldCoin.build.luau`, nic nie jest wgrywane).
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
- Świecenie z wgranego obrazka (`EmissiveMaskContent` w `SurfaceAppearance`) da się założyć tylko w edytorze, działająca gra tego nie umie. Dlatego świecące modele stoją gotowe w `WeaponMeshes`, a gra je kopiuje.
- `Decal` z wgranym obrazkiem i wgranym świeceniem naraz nie rysuje się w edytorze. Płaskie obrazki, które mają świecić, rób na `SurfaceGui` z `LightInfluence` 0, tak jak smugi broni. Mgła ich nie zasłania, więc ustaw `MaxDistance`.
- `ContentProvider:PreloadAsync` pomija obrazki z `SurfaceAppearance`: przychodzą, dopiero gdy model pierwszy raz się narysuje. Dlatego `WeaponsView.Art` trzyma głęboko pod ziemią małe kopie modeli broni.
- `Trail` nie pokazuje obrazka zrobionego w edytorze (`EditableImage`), jest wtedy biały. Potrzebuje wgranego. Góra obrazka jest tam, gdzie część jest teraz, a dół na końcu smugi.
- Zminimalizowane okno Studio rysuje ciemny obraz. Do zdjęć okno musi być otwarte, może stać za innymi.
- Miejsce ma włączone StreamingEnabled: dalekie części mogą nie istnieć u gracza.
