# Decyzje właściciela gry

To są ustalenia, nie propozycje. Zmienia je tylko właściciel. Gdy nie podał powodu, jest to zaznaczone, więc nie dopowiadaj go sobie. Nową decyzję dopisz tutaj w tym samym commicie co zmianę.

## Ogólne

- **Roguelike.** Śmierć ma docelowo oznaczać zupełnie nową grę, razem z mapą. Tę część odłożono (patrz STAN.md).
- **8-bit i angielskie napisy** w całej grze.
- **Lobby jest osobną planszą** (właściciel, 29.12.2026, zmienia wcześniejszą decyzję o usunięciu lobby). Gracz wchodzi do komory, wybiera, ilu ma być graczy, i razem z nimi trafia do gry. Sama gra dalej startuje od razu na mapie z mobami.
- Wygląd lobby: dziedziniec zamku o nierównym, nie kwadratowym kształcie, z teleportami przy bramie (właściciel, 29.12.2026). Na razie tylko zamek, sklepy i teleporty, bez domków. Mapa używa modeli z gry, a nowe powstają tylko tam, gdzie gra nie ma nic podobnego. Odrzucone: latające wyspy (za małe) i miasteczko z fontanną, ławkami i słupami ze wstążkami. Miejsca na koło fortuny i klasy postaci dobrało AI.
- **W lobby stoi koło fortuny** (właściciel, 29.12.2026): raz na 3 godziny można zakręcić i dostać walutę premium do kupowania rzeczy na stałe: skinów, ulepszeń, broni i klas. Walutą premium jest srebro (właściciel, 29.12.2026; wcześniej roboczo klejnoty). Ikonka to ta sama moneta co złota, tylko srebrna (właściciel; odrzucone: sztabki). Nagrody 20-250 i szanse (średnio 49,7) dobrało AI, można je zmienić w `WheelConfig`. Kręcenie tylko darmowe. Wygląd: drewniane koło z jarmarku (właściciel wybrał z trzech, 29.12.2026; odrzucone: kryształy i kości). Potem właściciel poprosił, żeby koło wyglądało lepiej: jest teraz w stylu skrzyni z gry (deski, złote okucia, cegła), z polami w pikselach.
- **W lobby jest sklep za srebro** (właściciel, 29.12.2026): bronie, które na początku będą zablokowane, stałe ulepszenia i skiny. Co jest w sklepie, a co od razu, właściciel ustali później. Lista, ceny, liczby ulepszeń, układ okna i pytanie SURE? przed kupnem to propozycja AI, do zmiany w `ShopConfig`.
- **Sklep ma dwie części: za srebro i za Robuxy** (właściciel, 29.12.2026). Za Robuxy mają być skiny i paczki srebra, ale na razie to tylko projekt: ceny właściciel ustali sam, a nic z tej części nie wchodzi do gry ani na Robloksa.
- **Okna sklepu wyglądają jak otwarta księga** (właściciel wybrał z pięciu stylów, 29.12.2026; odrzucone: granatowe okno, stragan, karty, zbrojownia i kolorowe kafle). Ulepszenia mają osobne okno i przycisk, nie zakładkę w sklepie.
- **Okno EQUIPPED** (właściciel, 29.12.2026): gracz wybiera, co ma założone. Że broń zdjęta nie wypada na kartach, a co najmniej 4 zostają, to odczytanie AI. Klasy dojdą, gdy będzie ich lista.
- `SSS.Profile` nie ma blokady sesji, choć zasady zespołu jej wymagają (AI, 29.12.2026): każda zmiana sprawdza i zmienia aktualny zapis w jednym `UpdateAsync`, więc drugi serwer niczego nie nadpisze. Właściciel zgodził się na format zapisu 29.12.2026.
- W lobby gracz biega szybciej niż w grze, a kamery nie da się daleko oddalić (właściciel, 29.12.2026). Liczby dobrało AI: 32 studsy na sekundę (w grze 16,7) i najwyżej 30 studsów od gracza.
- U góry ekranu lobby są od lewej: EQUIPPED, UPGRADES, PLAY, SHOP i koło fortuny (właściciel, 29.12.2026). PLAY jest dokładnie na środku, jest napisem i jest dłuższe, a pozostałe są kwadratowe i mają ikonkę. PLAY od razu przenosi gracza do wolnego teleportu. Tam wybiera się liczbę graczy oraz FRIENDS, PRIVATE albo PUBLIC. W EQUIPPED gracz wybiera, co ma założone. Ulepszenia są osobno od sklepu, a sklep dzieli się na część za walutę premium i część za Robuxy. AI dobrało, że koło kręci się także z paska, z każdego miejsca lobby, że na początku jest PUBLIC i że PRIVATE zamyka teleport dla wszystkich, także znajomych.
- Okna i przyciski lobby są w stylu księgi kupca: papier, bordowa okładka, wstążki (właściciel wybrał go z 5 stylów, 29.12.2026; wcześniejszy granatowy mu się nie podobał). Kolory są w `LobbyUi`.
- Wokół lobby stoją takie same góry jak w grze, a niewidzialna ściana nie pozwala z niego wyjść (właściciel, 29.12.2026).
- W komorze jest najwyżej 4 graczy, bo właściciel podał cztery kolory graczy. Resztę dobrało AI, można to zmieniać w `LobbyConfig`: 8 komór (to w `LobbyMap`), liczbę wybiera ten, kto wszedł pierwszy, 45 s na wybór, 20 s czekania na brakujących (potem jadą ci, którzy są), 3 s odliczania przy komplecie i przycisk START, który nie czeka na resztę (bez wybranej liczby ruszają ci, którzy są w środku).
- **Jakość działania przed ozdobami**, chyba że prośba dotyczy wyglądu.
- **Gdy wygląd się podoba, nie przeprojektowuj go** przy dodawaniu funkcji. Raz tak się stało ze szkieletami i trzeba było wracać do starego wyglądu.
- **Własne grafiki i nazwy.** Można wzorować się na stylu innych gier, ale nie kopiować ich postaci, map ani obrazków.

## Wrogowie

- Tylko zielony slime, szkielet w kapturze (właściciel wybrał go z sześciu propozycji, 28.12.2026, zastąpił klasyczny), mumia, czarna wdowa, zjawa, dwa mimiki (Łapacz i Pustelnik), wojownik i golem. Wdowę, zjawę i mimiki wprowadził do walki właściciel 28.12.2026; ich liczby i pory dobrało AI, można to zmieniać. Inne slime'y i boss zostały usunięte.
- Wojownik (szkielet z mieczem i tarczą) na razie nie pojawia się sam: ma `waga = 0` w `Moby.RODZAJE` (właściciel, 28.12.2026, nie wie jeszcze, czy zostanie). Model, kod i animacje zostają. Żeby wrócił, wpisz znowu `waga = 15`. Przycisk WARRIOR w panelu admina dalej go stawia.
- Golem walczy w grze razem z innymi wrogami. Są dwa modele, 1 (zwykły) i 5 (z mchem). W 3:00 przychodzi losowy z nich, a w 8:00 zawsze ten drugi (właściciel, 28.12.2026). Modele 1A, 1B, 1C, 1D i 5A zostały odrzucone 25.12.2026 i nie wracają. Ma swoje animacje chodu, uderzenia w ziemię i skoku z uderzeniem oraz pikselowy pył i iskry. Odłamki skał przy uderzeniu zostały odrzucone. Zastąpił ciemnoszarego, omszałego golema z panelu admina, który nie ma wracać do gry.
- Atak wręcz: bez animacji, obrażenia od razu, mob się nie zatrzymuje. Powód: właściciel chce natychmiastowych obrażeń. Dotyczy też przyszłych wrogów. Wyjątek: uderzenia golema w ziemię mają animacje i ranią dopiero, gdy pięści trafią w ziemię.
- Obrażenia wręcz tylko przy prawdziwym dotknięciu, nie z odległości.
- Szkielet rzuca połówką żebra, potem idzie dalej, a żebro odrasta w marszu. Następny rzut dopiero, gdy odrośnie.
- Moby jednego rodzaju idą równym krokiem. Powód: wygląd.
- Zielony slime porusza się skokami: spłaszcza się, skacze, w locie się rozciąga i ląduje (właściciel wybrał ten ruch z pięciu propozycji, 26.12.2026). Wysokość, długość i to, że skacze tylko obraz, dobrało AI, można to zmieniać.
- Moby nie znikają, gdy są daleko. Kiedy co najmniej 40% mobów jest za pełną mgłą (dalej niż 384 studsy od każdego gracza), najstarsze z nich przenoszą się w pobliże gracza i znów wychodzą z ziemi. Przy mniejszej części żaden się nie przenosi: moby żyją dalej i idą do gracza, więc gdy tam wróci, dalej tam są. Powody: ważny mob nie może po prostu zniknąć, a zarazem nie może być tak, że wszystkie są za mgłą. 40% i to, że liczą się tylko moby za mgłą, ustalił właściciel (26.12.2026). Wcześniej liczyły się już od 180 studsów.
- Każdy pojawiający się mob wychodzi z ziemi: wysuwa się, lekko się trzęsie i kurzy pikselowym pyłem. Powód: wygląd. Trzęsienie to delikatny przesuw całego modelu w lewo i w prawo, nie kołysanie (przechył). To, że w tym czasie stoi i nie rani, ale można go trafić, jest założeniem, nie decyzją właściciela.
- Gracz zderza się z każdym mobem, także z golemem (właściciel, 24.12.2026). Jak to działa, dobrało AI, można to zmieniać: zwykły mob zwalnia gracza i po chwili schodzi mu z drogi, bo twarde moby zamknęłyby go w hordzie. Golem zatrzymuje w miejscu. Na głowach mobów można wylądować i się od nich odbić, ale stanie na nich rani.
- Cios moba lekko odpycha gracza (właściciel, 24.12.2026). Resztę dobrało AI, można to zmieniać: około 2,5 studsa od moba, tak samo po dotyku, żebrze szkieleta i uderzeniu golema, najwyżej raz na 0,7 s, bez zabierania rozpędu z hopów. Powód przerwy: w hordzie ciosy spadają trzy razy na sekundę.
- U gracza moby, także golemy, są rysowane najwyżej jeden kafelek za pełną mgłą, czyli do 448 studsów (właściciel, 26.12.2026). Dalsze żyją tylko na serwerze i znów je widać, gdy gracz wróci. Ten kafelek to zapas, gdy ktoś szybko biegnie. W mgle moby nie mają animacji.
- Moby mają obchodzić drzewa, skały i ruiny albo na nie wchodzić, zależnie od tego, co szybsze.
- Niskie piramidy zamiast wież z mobów.
- Wszyscy wrogowie, także golem, są 2 razy więksi i chodzą 2 razy szybciej niż wcześniej (właściciel, 25.12.2026). Powód: chce większych mobów, a chód ma pasować do animacji. Zasięgi ciosów golema urosły razem z nim. HP i obrażenia zostały.
- Moby mają się pojawiać tak jak w Megabonku (właściciel, 28.12.2026). Powód: pojawiały się za szybko i w za dużych ilościach. Zasady i większość liczb są z Megabonka 1.0.69 (bonk.wiki, liczby z kodu gry; OpenBonk, odtworzony kod, mniej pewny). Oznaczenie [M] przy liczbie w `BalanceConfig.WAVES` to liczba z Megabonka.
- AI dobrało samo: rój ma 5,5 moba na sekundę zamiast 12, bo u nas żyje najwyżej 250 mobów, a tam 550; golem gra rolę minibossa; każdy następny gracz to +50% mobów (Megabonk jest dla jednego); pory rojów i golemów powtarzają się co 10 minut; moby pojawiają się w tej samej odległości co przedtem. Nie ma końcowego roju ani elit. HP mobów rośnie u nas szybciej niż w Megabonku (+100% na 3 minuty, tam +10% na minutę) i tego nie zmieniono.
- Statystyki wrogów to wartości na próbę, nie decyzja właściciela. Dotyczy to też wszystkich liczb w `GolemConfig`: siły, częstości, zasięgu ciosów, wielkości i prędkości golema.

## Balans

- Właściciel sam ustawia statystyki potworów i przedmiotów w trakcie gry (25.12.2026). Powód: chce balansować po swojemu, zamiast podawać komuś liczby na wyczucie. W panelu BALANCE mają być wszystkie statystyki, więc każda nowa też musi się w nim znaleźć.
- W panelu BALANCE liczby są w rozwijanych kategoriach, na przykład moby i bronie, a po rozwinięciu widać wszystkie moby albo wszystkie bronie (właściciel, 26.12.2026). Które jeszcze kategorie są i co w nich leży, dobrało AI.
- Wygląd panelu, jego zakresy i to, że zmiany zapisują się same, ale tylko w Studio, dobrało AI. Można to zmieniać.
- W panelu admina można wyłączyć strzelanie broni i ruch przeciwników (właściciel, 26.12.2026). Szczegóły dobrało AI, można je zmieniać: zatrzymane moby nie atakują, ale dotknięcie ich rani, nowe dalej się pojawiają, a strzelanie wyłącza się tylko temu, kto kliknął.

## Exp i kryształki

- Exp zostaje w miejscu śmierci moba i trzeba go zebrać.
- Kryształek jest płaski, pikselowy i zwrócony do kamery. Wersja 3D i okrągła ikona zostały odrzucone.
- Jeden mob to jeden kryształek. Mob za 3 expa nie może zostawić trzech. Wyjątek: pismo Exp daje więcej kryształków (właściciel, 27.12.2026).
- Kolory: 1-4 niebieski, 5-24 fioletowy, od 25 czerwony.
- Zasięg zbierania 15 studsów.
- Exp dolicza się dopiero, gdy kryształek doleci.
- Dźwięk zbierania („Sopel”) i jego głośność (`M.VOLUME` 0,025) wybrał właściciel.
- Kryształek łączy się z najbliższym, gdy poleży 3 minuty. Może to być wszędzie, także tuż przy graczu.
- Od 576 studsów od gracza kryształki nie wczytują się i nie wyświetlają.
- Przy łączeniu jeden kryształek wlatuje w drugi, za każdym razem losowo jedną z dwóch animacji: HOP albo MAGNET. ORBIT, PIXELS i CLASH zostały odrzucone.
- AI dobrało: połączony liczy 3 minuty od nowa, na mapie może leżeć najwyżej 1000, a ta sama animacja trafia się najwyżej dwa razy z rzędu. Można to zmieniać.

## Bronie i karty

- Wszystkie bronie i wszystkie karty za level są usunięte z gry (właściciel, 26.12.2026). Powód: trzeba je zrobić od nowa. Dotyczy to broni Boomerang, Spear, Orbit Stones, Acid Flask, Bolt, Aura i Slash, sześciu niedokończonych (Scatter Shot, Seeker, Spark Chain, Spike Mine, Meteor, Turret) oraz kart Boots, Heart, Power, Clock i Air Jump. Wcześniejszy wybór broni (Szymon, 23.12.2026) już nie obowiązuje.
- Bronie miały zniknąć tylko z grywalnej gry. Cztery ich modele (Spear, Boomerang, Orbit Stones, Acid Flask) zostają na razie na wystawie w `workspace.WystawaBETA.WEAPONS` (właściciel, 26.12.2026).
- Pierwsze pięć nowych broni właściciel wybrał z propozycji AI i powiedział, jak mają działać (26 i 27.12.2026):
  - kosa: jedno szybkie cięcie przed siebie albo w stronę wroga, nie krąży wokół gracza. Liczba pocisków nic jej nie daje, liczą się rozmiar, obrażenia, kryty i podobne rzeczy;
  - zegar: pojawia się w losowym miejscu, tam gdzie są przeciwnicy, od razu tnie, raz, i znika. Ulepszenia: rozmiar, obrażenia, szybkość cięcia i liczba zegarów. Moby nigdy nie idą do zegara, zawsze na gracza;
  - dzida: dźga z gracza przez kilka mobów i wraca, nikt jej nie rzuca. Ma być mniejsza niż na pierwszym podglądzie. Liczba pocisków to liczba dzid naraz, a każda może iść w innego moba;
  - shuriken: zwykły, nie dzieli się na mniejsze. Więcej pocisków to więcej shurikenów. Ma mieć ulepszenie, dzięki któremu odbija się między przeciwnikami;
  - karty: zwykły rzut. Na początku nikogo nie przebijają, a ulepszenie daje coraz więcej przebitych przeciwników. Każda karta może lecieć w innego przeciwnika. Wróg zabity kartą rozdziela się na pół.
- Następne cztery bronie właściciel zamówił i wybrał ich wygląd z propozycji AI 27.12.2026: potkę 31, kamienie 35, rewolwer 39 i bumerang 44. Potki i kamienie to dawne bronie Acid Flask i Orbit Stones (PR 83), przerobione od nowa razem z modelami i animacjami. Jak mają działać:
  - potki (Acid Flask): zielone, rzuca się nimi i się rozbijają. Ulepszenia: liczba potek, rozmiar i podobne rzeczy;
  - kamienie: krążą wokół gracza;
  - rewolwer: zawsze jeden, zwykły, dwa razy mniejszy niż na podglądzie. Każdy nabój leci w innego wroga, a potem odbija się do następnych. Ulepszenia: odbicia, prędkość i liczba pocisków. Wymyślne wersje (z czaszki, smok i magiczny) właściciel odrzucił;
  - bumerang: zawsze przelatuje przez wszystkich wrogów. Ulepszenia: rozmiar, prędkość i liczba pocisków.
- Kosę i zegar właściciel przyjął i kazał dodać do gry pierwsze (27.12.2026). Wygląd ma zostać taki jak na przyjętym podglądzie: modele, smugi, pył, iskry i wrogowie rozcinani na pół. Wygląd dzidy, shurikena i kart przyjął tego samego dnia i też kazał je dodać.
- Rozmiar wydłuża zasięg kosy, a kąt cięcia zostaje zawsze ten sam (właściciel, 27.12.2026). W trafieniach kąt był stały od początku, ale narysowana kosa przelatywała po ciosie za plecy gracza, a większa robiła to coraz bardziej widocznie. Dlatego cała kosa mieści się teraz w kącie, w którym trafia, także bez ulepszeń.
- Bronie widać tylko wtedy, gdy atakują (właściciel, 27.12.2026). AI odczytało to tak: między atakami przy graczu nic nie wisi, a broń pojawia się dopiero z początkiem ciosu, bez zamachu przed nim.
- AI dobrało przy broniach, można to zmieniać w panelu BALANCE: wszystkie liczby broni, wartości ich kart i najwyżej 10 kart na broń. Naraz może być najwyżej 10 zegarów, a dzid, shurikenów i kart po 5. Wybór AI jest też to, że bieg zaczyna się z kosą. Shuriken odbija się do najbliższego wroga, którego sam jeszcze nie trafił. Zabity dzidą albo shurikenem leci do tyłu w całości i rozsypuje się.
- AI dobrało przy potkach, można to zmieniać w panelu BALANCE: potka leci tam, gdzie wrogów jest najwięcej, kałuża leży 2,5 s i rani co 0,3 s, a naraz leci najwyżej 5 potek. Mob zabity kwasem zielenieje i rozpływa się.
- AI dobrało przy kamieniach, też do zmiany w panelu BALANCE: na początku są dwa kamienie, a najwyżej osiem, krążą 2,35 s, potem jest 0,4 s przerwy i wychodzą następne. Przy szybkim ataku przerwy nie ma. Kamień zadaje 12 obrażeń (na podglądzie było 15) i krąży 7,2 studa od gracza (na podglądzie 7,6), żeby trafiał także moby, które już przy nim stoją. Zabity mob wylatuje w powietrze.
- AI dobrało przy rewolwerze, też do zmiany w panelu BALANCE: na początku jeden nabój, a najwyżej sześć, co 0,1 s, a cały atak co 0,85 s. Nabój zadaje 10 obrażeń i już bez kart odbija się raz, żeby odbijanie było widać od początku. Karty dają więcej odbić, prędkość i liczbę pocisków, obrażenia, szybkość ataku i kryty. Rewolwer jest teraz długi na około 3,7 studa. Zabity nabojem leci do tyłu tak jak po shurikenie.
- AI dobrało przy bumerangu, też do zmiany w panelu BALANCE: na początku jeden bumerang, a najwyżej pięć, rzut co 1,3 s, a lot tam i z powrotem trwa 1,15 s i sięga 22 studów. Jednego wroga bumerang rani raz w drodze tam i raz z powrotem, za każdym razem za 10 obrażeń. Wraca tam, gdzie gracz jest w tej chwili. Poza rozmiarem, prędkością i liczbą bumerangów karty dają też obrażenia, szybkość ataku i kryty. Zabity bumerangiem jest przecięty w pasie tak jak kosą.
- Exp, levele, moby, skrzynie i przedmioty ze skrzyń zostały. Tak AI odczytało tę prośbę. Zasady niżej dotyczą też nowych broni i kart.
- Pisma (w grze scrolls) to karty z czystymi statystykami, które dostaje się tylko za levele. To nie bronie i nie przedmioty ze skrzyń (właściciel, 27.12.2026). Jest ich 15: obrażenia, szybkość ataku, szansa na kryt, obrażenia z kryta, szybkość biegu, liczba pocisków, wampiryzm, tarcza, pancerz, maksymalne HP, regeneracja HP, więcej złota, więcej expa, trudność i szczęście. Każde ma swoją ikonkę: zwój papieru ze znakiem statystyki, który zawsze cały mieści się na papierze (właściciel, 27.12.2026).
- Ikonki pism: cały zwój jest przechylony w prawo, a na piśmie Exp leży kupka niebieskich kryształków takich jak w grze (właściciel, 27.12.2026, wybrane z propozycji: papier 1, znak B). Znak zawsze mieści się na papierze.
- Szesnaste pismo, Size, powiększa wszystkie bronie i pociski gracza (właściciel, 27.12.2026). AI dobrało liczby: 8, 12, 16 i 24%. Można to zmieniać.
- Wszystkie procenty w grze liczą się tak: 15% i +10% daje 16,5%. Nie ma punktów procentowych, a procenty tylko się do siebie dodają (właściciel, 27.12.2026, najpierw o zwojach, potem o wszystkich). AI odczytało to tak: każdy procent liczy się od wartości bazowej, także drugi i następny, więc po drugim +10% jest 18%. Dla jednej statystyki sumują się zwoje, przedmioty ze skrzyń i karty tej broni.
- Przez tę zasadę AI zmieniło liczby, ale pojedyncza karta jest praktycznie tak samo mocna jak przedtem. Crit Damage na zwojach ma 10, 15, 20 i 30% zamiast 20, 30, 40 i 60, a na kartach broni 13, 20, 25 i 38% zamiast 25, 40, 50 i 75 (połowa, zaokrąglona do pełnych procentów, żeby napis mieścił się w jednej linii karty). Lifesteal na start ma 0, więc daje zwykłą liczbę: 5, 7, 10 i 15 HP na 100 trafień. Hourglass daje 9% szybkości ataku, prawie tyle co dawne 8% krótszej przerwy.
- Jedyny wyjątek to szansa na kryta (właściciel, 27.12.2026): na start jest 0%, a karty pokazują i dodają zwykłe punkty, na przykład „+7% crit chance”. Dwa takie zwoje dają 14%. Zwoje dają 5, 7, 10 i 15%, a karty broni 5, 8, 12 i 20%, czyli tyle co przed tą zasadą. Skutek: bez 5% kryta na start gracz zadaje średnio o 5-6% mniej obrażeń przez cały bieg, a samo Crit Damage nic nie daje, dopóki gracz nie ma szansy na kryta.
- Skutek tej zasady: premie z różnych źródeł już się nie mnożą. Gracz z wieloma ulepszeniami jest więc słabszy niż przedtem, w symulacji losowych biegów średnio o 3-7% obrażeń na 20. levelu i o 6-12% na 30. Pancerz jest za to trochę mocniejszy: 10 zwojów po 5% to 50% zamiast 40%.
- Karty mają jakości jak przedmioty ze skrzyń: uncommon, rare, epic i legendary. Lepsza daje większe liczby albo więcej statystyk naraz (właściciel, 26.12.2026). Więcej pocisków na karcie broni może trafić się już na uncommon, to jego własny przykład.
- Szczęście daje częściej legendarne rzeczy i ze skrzyń, i z kart. Trudność daje więcej mobów i szybciej. Procent expa daje więcej kryształków (właściciel, 27.12.2026). „Szybciej” AI odczytało tak, że moby częściej się pojawiają, a nie że szybciej chodzą.
- Pod kartami są trzy przyciski: wyrzucenie karty na stałe, pominięcie i przetasowanie. Każdego można użyć 5 razy, najpierw za darmo, potem za coraz więcej złota. Po wyrzuceniu karty nic się już nie wybiera i gra idzie dalej. Bez napisu FREE i z liczbą użyć, które zostały (właściciel, 27.12.2026).
- Karta, którą gracz już wcześniej wybrał, po REMOVE nie znika z biegu: dalej można ją dostać, a REMOVE działa wtedy jak SKIP (właściciel, 27.12.2026). AI dobrało, że zużywa się użycie REMOVE. Przedmiotów ze skrzyń to nie dotyczy.
- Gdy użycia się skończą, można dokupić 3 następne za 5 Robuxów, każdy przycisk osobno. Właściciel zgodził się też na zapis kupionych użyć i na trzy produkty w grze (27.12.2026).
- AI dobrało przy zakupach: niewykorzystane użycia zostają na następne biegi, kupione użycie idzie dopiero po użyciach z biegu albo gdy brakuje złota, i nie kosztuje złota. Tego, że przy SHUFFLE i REMOVE są szanse w procentach (ODDS) i że w części krajów nie da się ich kupić, wymagają zasady Robloxa o płatnym losowaniu. Nie usuwaj tego.
- Kupione użycia nie mają blokady sesji, choć zasady zespołu wymagają jej przy zapisie (AI, 27.12.2026). Blokada chroni przed tym, że drugi serwer nadpisze zapis starymi danymi, a tu serwer nigdy nie zapisuje tego, co pamięta: każdy zakup i każde użycie to osobna zmiana ze swoim numerem. Zostaje jeden przypadek: gracz użyje kupionego przycisku, wyjdzie i zdąży wejść na inny serwer, zanim pierwszy zapisze to użycie. Zwykle trwa to ułamek sekundy, dłużej tylko przy awarii zapisu u Robloxa. Gracz zyska wtedy jedno użycie, a nikt niczego nie straci. Blokada miałaby gorszy skutek: po awarii serwera gracz przez kilka minut nie mógłby użyć tego, za co zapłacił. Gdy w tym zapisie znajdzie się coś cenniejszego, trzeba to ocenić od nowa.
- AI dobrało, można to zmieniać w panelu BALANCE: wszystkie wartości pism, szanse na jakości (60, 28, 10 i 2), 2 razy większe obrażenia z kryta na start, wampiryzm jako HP na 100 trafień, czas powrotu tarczy, 2 użycia przycisku za darmo i ceny 20, 40 i 80 złota. Wybór AI jest też to, że pancerz działa przed tarczą, a tarcza przed HP, że „na stałe” znaczy do końca biegu i że przetasowanie daje inne karty niż te na stole.
- Pociski celują także w górę i w dół.
- Nic rzuconego ani wystrzelonego nie przechodzi przez ziemię.
- Karty można wybierać klawiszami 1, 2, 3.
- Okno kart ma animację „Wachlarz”: talia rozłożona w wachlarz na dole ekranu rozdaje trzy karty, a te się odwracają. Właściciel wybrał ją z sześciu pomysłów, a potem z pięciu wersji, i 27.12.2026 przyjął cały podgląd: wygląd kart i przycisków, animacje REMOVE, SKIP i SHUFFLE, lot karty do slotu i dźwięk 5.2 (orkiestra ze smyczkami, które narastają przy wyborze karty). Nie zmieniaj tego przy okazji.
- Szarpane smyczki na końcu dźwięku się nie podobały. Wersji 4 („Magia”), 5.1 (uderzenie) i 5.3 (dzwoneczki) właściciel nie wybrał.
- AI dobrało w oknie kart: napisy, dwa kliknięcia przy REMOVE i CANCEL, spokojniejszą animację przy wyłączonych animacjach w ustawieniach Robloxa, większe karty na telefonie i to, że na karcie nie ma jej levelu, bo nie było go na przyjętym podglądzie. Można to zmieniać.
- Te liczby ustalił właściciel (powodu nie podał): Lucky Pebble +10% obrażeń, Light Sandals +10% szybkości, Bandage +20 max HP, Crown +60% obrażeń i +60% złota. Opis i działanie mają się zgadzać: opis tworzy się z liczb w `BalanceConfig`.

## Ruch

- Wzorem ma być ruch z Megabonka: ślizg pod Ctrl, bunnyhop, dodatkowy skok z karty i ze skrzynki (właściciel, 23.12.2026). Na razie prototyp do oceny. Nazwę Spring Socks i rzadkość Rare dobrało AI, można je zmieniać. Karta z dodatkowym skokiem (Air Jump) jest usunięta razem z innymi kartami.
- Ruch ma być „jeden do 1” jak na nagraniu z Megabonka, które przysłał właściciel (24.12.2026). Film jest ważniejszy od poradników i od wyczucia AI. Odtwarzamy zasady i tempo własnym kodem, bez plików z tamtej gry.
- Liczby z oznaczeniem [F] w `MovementConfig` AI zmierzyło na tym nagraniu klatka po klatce. Pierwsza postać z filmu liczy się za 7 studsów wzrostu, a jej zwykły bieg to wtedy 19,2 studsa/s, czyli 1,2 × `MoveSpeed`.
- Trzymanie spacji nie daje bunnyhopu, każdy skok trzeba dobrze wyczuć (właściciel, 23.12.2026). W Megabonku każdy skok to też osobne naciśnięcie, ale klepanie na oślep, na przykład kółkiem myszy, tam działa. U nas kosztuje prędkość.
- Mysz obraca kamerę cały czas, bez prawego przycisku (właściciel, 24.12.2026). Klawisz M do kursora dobrało AI. Obrót ma być bardzo lekko wygładzony (właściciel, 24.12.2026), siłę `CAMERA_DELAY` = 0,03 s dobrało AI.
- Kamera wpływa na lot: gdy obraca się w stronę wciśniętego klawisza, lot skręca i przyspiesza, i stąd bierze się prędkość bunnyhopu. Właściciel chciał najpierw, żeby kamera nie miała wpływu na ruch, ale po porównaniu z filmem zdecydował: „Niech kamera skręca, tak jak na filmie” (24.12.2026).
- Zanim był film, zasady Megabonka znaliśmy tylko od graczy, opisu od twórcy nie znaleźliśmy:
  - [How To Go Fast](https://steamcommunity.com/sharedfiles/filedetails/?id=3580446535), pomiary na liczniku prędkości z gry: kąty w locie, bieg na skos, tarcie, lądowanie bez ślizgu i ze ślizgiem;
  - [Bunny Hopping](https://steamcommunity.com/sharedfiles/filedetails/?id=3575226808): W+A albo W+D z obrotem kamery, skręcanie w ślizgu, odpychanie od zbocza;
  - [How to go Fast](https://steamcommunity.com/sharedfiles/filedetails/?id=3573527777), komentarze: ślizg na płaskim tylko zwalnia;
  - [Use of Bunnyhop](https://steamcommunity.com/app/3405340/discussions/0/685242695859467969/): osobne naciśnięcie na każdy skok;
  - [Movement Guide](https://gamer-guides.com/megabonk/movement-guide/): prędkości i czas lotu.
- Z filmu nie dało się odczytać i dobrało to AI, można zmieniać w `MovementConfig`: długość okna na skok przed lądowaniem, karę za klepanie, hamowanie ślizgu na płaskim, granice prędkości, prędkość, od której gracz wylatuje ze szczytu rampy, i najbardziej strome zbocze, po którym się chodzi.
- Postać ma być trochę wolniejsza ogółem (właściciel po teście, 24.12.2026). `SPEED` = 0,87 zmniejsza bieg, lot i ślizg po płaskim o 13%, wartość dobrało AI. Ślizg z rampy rozpędzał za wolno (właściciel po następnym teście, 24.12.2026), więc rampy znów rozpędzają tak jak na filmie, bez `SPEED`.
- W locie prędkość ma rosnąć wolniej niż na filmie (właściciel po teście, 24.12.2026: za szybko i za dużo). Po następnych testach właściciel chciał 62 studsów/s zamiast 52, więc `AIR_GAIN` to teraz 0,88 (było 0,4). AI przyjęło, że chodzi o serię 10 dobrych skoków. Ślizg ma mieć własną animację, bez płynnego przejścia: postać od razu leży i od razu stoi (właściciel, 24.12.2026).
- Skok ma 11 studsów i trwa 1,26 s, bo tyle wychodzi z filmu (1,57 wzrostu postaci). Moby wspinają się najwyżej na 8 studsów, więc gracz wskoczy na rzeczy, na które mob nie wejdzie. Co z tym zrobić, właściciel jeszcze nie zdecydował.

## Skrzynie

- 50 na całą mapę, ustawione raz na początku, nie wokół gracza.
- Okno otwiera się od razu po naciśnięciu E i ma przycisk OPEN. Długość animacji wynika z dźwięków otwierania, a spacja, kliknięcie albo dotyk ją pomija. Przy otwartym oknie nie da się skakać.
- Sama skrzynia w oknie zostaje modelem 3D, reszta okna jest 8-bitowa.
- Animacja awansuje przez rzadkości od Common do wylosowanej, a nazwa przedmiotu pojawia się dopiero na końcu. Poprzedni przedmiot rozpada się na piksele.
- Wokół przedmiotu nie ma kwadratu, tylko obwódka w kolorze rzadkości. Common jest zielony.
- Nad skrzynią nie ma ceny, jest na górnym pasku.
- Dźwięki wybiera właściciel. Nie dobieraj własnych.
- Dźwięk przed OPEN gra raz w całości, a potem powtarza się bez przerwy od 1/3. TAKE i REMOVE (dawniej DROP) nie mają dźwięku i od razu ucinają muzykę. Dźwięki skrzyni grają na 70% pierwszej głośności (0,245, a `itemLoop` 0,084).
- W oknie skrzyni są tylko dwa przyciski, REMOVE i TAKE, takie same jak pod kartami. REMOVE działa jak przy kartach: przedmiot nie wypadnie już do końca biegu. Użycia REMOVE są wspólne, więc użyte przy kartach ubywa też w skrzyni i odwrotnie (właściciel, 27.12.2026).
- Tego, że REMOVE najpierw pokazuje listę szans, gdy jego następne użycie jest kupione albo trzeba je kupić, wymagają zasady Robloxa o płatnym losowaniu. Nie usuwaj tego.
- AI dobrało przy REMOVE w skrzyni: przedmioty, które gracz już ma, zostają, ostatniego możliwego przedmiotu nie da się wyrzucić, a przed zamknięciem okna przedmiot dostaje krzyżyk i rozpada się na piksele. Można to zmieniać.
- Zabity golem z 3:00 i 8:00, a potem też boss, zostawia darmową skrzynkę, z modelem na podstawie tej, która już jest (właściciel, 28.12.2026). Wygląd (kamień, zielony klejnot, słup światła, FREE) dobrało AI, można go zmieniać.

## Wazy

- Klika się je jak skrzynki, a po rozbiciu wylatują monety albo exp (właściciel, 28.12.2026).
- Wyglądy: gliniana i omszała, wymieszane (jego wybór z sześciu). 75 na mapę, rozstawiane jak skrzynki (jego słowa).
- Pierwsze były za duże, mają być co najmniej 2 razy mniejsze (jego słowa): 1,8 i 1,5 studsa wysokości zamiast 3,9 i 3,4 (`SCALE` w `VaseMeshes.build`). Przycisk jest nad wazą, żeby jej nie zasłaniał.
- AI dobrało: rozbicie za darmo, 5-10 złota albo ćwierć levelu w expie, po połowie szans, bez dźwięku. Można to zmieniać.

## Totemy bossów

- Każdy kliknięty totem to dokładnie o jednego bossa więcej w 3:00, w 8:00 i przy późniejszym bossie (właściciel, 28.12.2026).
- Wygląd: obelisk z runami, piąty z pięciu (jego wybór, 28.12.2026). Po kliknięciu ma mieć fajną animację i dźwięk (jego słowa). Dźwięk wybierze z pięciu propozycji; do tego czasu jest cisza.
- Runy to tylko proste figury: trójkąt, romb i strzałka. Nie dodawać prawdziwych znaków runicznych.
- AI dobrało: 4 totemy, kliknięcie za darmo i raz na bieg, wspólny licznik, nowe miejsca po śmierci wszystkich, 250 studsów między totemami. Można to zmieniać.

## Król Kości (boss)

- Wygląd: wersja 1, Królewski. Ruch: ciągnie się po ziemi na lewej dłoni. Bić go można zawsze, bez chwil słabości (właściciel, 28.12.2026).
- Najpierw stoi na wystawie. Walka zacznie się od kliknięcia przywołajki, nie pojawia się sam (właściciel, 28.12.2026).
- Cieplejsze kolory tekstur i ciemniejsza zieleń świecących części to nasza poprawka: światło w grze jest niebieskie i kości wychodziły białe.
- Wszystkie liczby walki dobrało AI i można je zmieniać (`FIGHT` w `BoneKingConfig`): 600 HP (trzy golemy), rosnące z czasem jak u innych, dotyk 10, cięcie mieczem 35 w łuku 130° do 35 studsów, uderzenie dłonią 40 w kole 15 studsów, przyzwanie 5 szkieletów najwyżej co 20 s, 2-3 s przerwy między atakami, 75 expa i 75 złota.
- AI dobrało też: przed ciosem widać czerwone pole, uderzenie dłonią da się przeskoczyć, a cięcia nie. Król wstaje 5,2 s i w tym czasie nie atakuje, ale można go już bić. Zostawia darmową skrzynkę.

## Przywołajka bossa

- Wygląd: miecz w skale, drugi z pięciu, 1,5 raza większy (właściciel, 29.12.2026). Przed kliknięciem świeci, po kliknięciu gaśnie, jakby został zużyty, z animacją aktywacji (jego słowa).
- AI dobrało: jedno użycie na bieg, za darmo, przebieg animacji, bez dźwięku. Można to zmieniać.

## Liczby obrażeń

- Gdy mob dostaje obrażenia, nad nim wyskakuje liczba, ile ich dostał. Tak samo wyskakuje liczba nad graczem, gdy coś go zrani.
- AI dobrało: białe liczby nad mobami i czerwone nad graczem, ich wielkość, czas i limit na ekranie oraz to, że liczbę nad mobem widzi tylko gracz, który go trafił. Od 27.12.2026 także złota, większa liczba z wykrzyknikiem przy krycie i niebieska przy tarczy. Można to zmieniać.

## Górny pasek

- Cienki pasek expa, pod nim z lewej czas, złoto i zabici, z prawej cena skrzyni i level. Środek ma zostać pusty.

## Ekwipunek na ekranie

- Właściciel wybrał z 5 makiet wariant C: duże sloty broni, pod nimi mniejsze sloty ulepszeń, pod nimi grube paski HP i tarczy.
- Po 4 sloty na bronie i na ulepszenia statystyk z leveli.
- Przedmioty ze skrzyń są na samym dole i nie mają limitu.
- Statystyki są w menu, a na początek mogą być rozwijanym panelem w grze.
- Czcionka zostaje Arcade, wszędzie (wybrana z 6 propozycji). W HUD-ie napisy są odrobinę większe (18).
- HUD ma być mniejszy niż w pierwszej wersji wariantu C.
- Bez dużego serca przy pasku HP i bez procentu na pasku tarczy. Liczby HP zostają, procent tarczy jest w zakładce STATS. Od 27.12.2026 tarcza to osobne punkty, które biorą obrażenia przed HP, a dawny procent nazywa się tam Armor.
- Ramki w lewym górnym rogu: „kryształy” (nr 4 z 5 makiet) z poziomem w tabliczce pod ramką (opcja B z 5). Zastępują płaskie ramki z wariantu C, układ zostaje.
- Przycisk „[C] STATS” usunięty. Statystyki otwiera zakładka przy prawej krawędzi po najechaniu myszką.

## Mapa

- Od 25.12.2026 mapa ma 20 na 20 kafelków po 64 studsy. Przez jeden dzień było 16 na 16 po 96. Mgła, chowanie i kryształki zostały w tych samych odległościach w studsach co przy kafelku 96. Poziom ma dalej 40 studsów, a skrzyń jest dalej 50.
- AI dobrało: drzew, ruin, skał i trawy jest tyle, ile wychodzi na liczbę kafelków, więc stoją tak gęsto jak na mapie 16 na 16 po 64 studsy, a na 20 na 20 jest ich około 1,56 raza więcej (drzew około 250 zamiast 160). Grup ruin jest 13, a rodzajów 11, więc dwa rodzaje stoją na mapie dwa razy. Można to zmieniać.
- Drzewa rozłożone równo po całej mapie, bez skupisk, około 160.
- Liście drzew i krzaki nie mają kolizji, można przez nie przechodzić. Pnie drzew są twarde. (Wcześniej było odwrotnie, właściciel zmienił zdanie 23.12.2026.)
- Krzak z czerwonymi owocami usunięty. Bez owoców na krzakach.
- Trawa pikselowa, zróżnicowana i rzadka. Ilość zmniejszano dwa razy na prośbę.
- Skały dwa razy większe niż na początku.
- Ruiny tylko w większych grupach.
- Żadna struktura nie ma pęknięć (ciemnych łamanych linii), także ruiny z mchem, Stone Gate i Stone Circle. Nie dodawaj ich.
- Budowle z szarej cegły są proste: mało zniszczeń, nic nie lewituje. Bardziej zniszczona wersja została odrzucona jako przekombinowana.
- Stone Gate i Stone Circle zostają w starej wersji, tylko bez pęknięć.
- Wioska i cmentarz usunięte, bo nie pasują. Nie proponuj ich ponownie. Podobają się Stone Circle i konstrukcje z mchem.
- Zamiast muru na brzegu są góry i niewidzialna ściana. Poprzednia mapa jest zachowana w `ServerStorage.MapaZMurem` i ma tam zostać.
- Mgła wokół gracza, na testach od 24.12.2026: do około 200 studsów czysto, potem stopniowo gęstnieje, od 384 nic nie widać. Od 480 ozdoby i skrzynki nie są rysowane i nie rzucają cienia; te 96 studsów zapasu jest na szybki bieg. Mgłę da się wyłączyć w panelu admina.
- Mgła jest błękitna od 25.12.2026. Właściciel wybrał ją z pięciu pokazanych wersji (pozostałe: poranna, lawendowa, nocna i pikselowe chmury na błękitnej) i chciał ładniejszego przejścia między lekką a pełną mgłą. Dlatego lekka zaczyna się wcześniej, od 200 studsów zamiast 290; ta liczba to propozycja, jeszcze nie zatwierdzona.

## Złote monety

- Z zabitego moba wylatuje złoto i leci do gracza (właściciel, 28.12.2026). Z pięciu propozycji wybrał fontannę, z monetami o połowę mniejszymi niż na podglądzie. Odrzucone: wężyk, wybuch, orbita i duża moneta.
- Monety są tylko obrazem. Ile ich wylatuje z którego moba, że widzi je tylko zabijający i że nie mają dźwięku, to nasze założenia.

## Odrzucone wcześniej

- Paczki z kartami i ich kolekcja: usunięte, nie są częścią tej gry.
