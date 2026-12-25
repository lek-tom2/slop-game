# Decyzje właściciela gry

To są ustalenia, nie propozycje. Zmienia je tylko właściciel. Gdy nie podał powodu, jest to zaznaczone, więc nie dopowiadaj go sobie. Nową decyzję dopisz tutaj w tym samym commicie co zmianę.

## Ogólne

- **Roguelike.** Śmierć ma docelowo oznaczać zupełnie nową grę, razem z mapą. Tę część odłożono (patrz STAN.md).
- **8-bit i angielskie napisy** w całej grze.
- **Gra startuje od razu na mapie z mobami.** Lobby z portalami, wyborem trudności i teleportem usunięto w całości. Nie buduj go ponownie bez prośby.
- **Jakość działania przed ozdobami**, chyba że prośba dotyczy wyglądu.
- **Gdy wygląd się podoba, nie przeprojektowuj go** przy dodawaniu funkcji. Raz tak się stało ze szkieletami i trzeba było wracać do starego wyglądu.
- **Własne grafiki i nazwy.** Można wzorować się na stylu innych gier, ale nie kopiować ich postaci, map ani obrazków.

## Wrogowie

- Tylko zielony slime, klasyczny szkielet, mumia i wojownik. Inne slime'y i boss zostały usunięte.
- Golem (ciemnoszary, omszały) na razie tylko z panelu admina, do testów. Nie dodawaj go do losowania bez prośby.
- Atak wręcz: bez animacji, obrażenia od razu, mob się nie zatrzymuje. Powód: właściciel chce natychmiastowych obrażeń. Dotyczy też przyszłych wrogów.
- Obrażenia wręcz tylko przy prawdziwym dotknięciu, nie z odległości.
- Szkielet rzuca połówką żebra, potem idzie dalej, a żebro odrasta w marszu. Następny rzut dopiero, gdy odrośnie.
- Moby jednego rodzaju idą równym krokiem. Powód: wygląd.
- Moby nie znikają, gdy są daleko. Kiedy co najmniej 40% mobów jest dalej niż 180 studsów, najstarsze z dalekich przenoszą się w pobliże gracza i znów wychodzą z ziemi. Powód: ważny mob nie może po prostu zniknąć. 40% ustalił właściciel.
- Każdy pojawiający się mob wychodzi z ziemi: wysuwa się, lekko się trzęsie i kurzy pikselowym pyłem. Powód: wygląd. Trzęsienie to delikatny przesuw całego modelu w lewo i w prawo, nie kołysanie (przechył). To, że w tym czasie stoi i nie rani, ale można go trafić, jest założeniem, nie decyzją właściciela.
- U gracza moby dalej niż 480 studsów są schowane, choć mgła jest pełna już od 384. Powód: zapas, gdy ktoś szybko biegnie. W mgle moby nie mają animacji. Oba ustalił właściciel.
- Moby mają obchodzić drzewa, skały i ruiny albo na nie wchodzić, zależnie od tego, co szybsze.
- Niskie piramidy zamiast wież z mobów.
- Statystyki czterech wrogów to wartości na próbę, nie decyzja właściciela.

## Exp i kryształki

- Exp zostaje w miejscu śmierci moba i trzeba go zebrać.
- Kryształek jest płaski, pikselowy i zwrócony do kamery. Wersja 3D i okrągła ikona zostały odrzucone.
- Jeden mob to jeden kryształek. Mob za 3 expa nie może zostawić trzech.
- Kolory: 1-4 niebieski, 5-24 fioletowy, od 25 czerwony.
- Zasięg zbierania 15 studsów.
- Exp dolicza się dopiero, gdy kryształek doleci.
- Dźwięk zbierania („Sopel”) i jego głośność (`M.VOLUME` 0,025) wybrał właściciel.
- Kryształek łączy się z najbliższym, gdy poleży 3 minuty. Może to być wszędzie, także tuż przy graczu.
- Od 576 studsów od gracza kryształki nie wczytują się i nie wyświetlają.
- Przy łączeniu jeden kryształek wlatuje w drugi, za każdym razem losowo jedną z dwóch animacji: HOP albo MAGNET. ORBIT, PIXELS i CLASH zostały odrzucone.
- AI dobrało: połączony liczy 3 minuty od nowa, na mapie może leżeć najwyżej 1000, a ta sama animacja trafia się najwyżej dwa razy z rzędu. Można to zmieniać.

## Bronie i karty

- W grze są teraz Boomerang, Spear, Orbit Stones i Acid Flask, a Bolt, Aura i Slash są na razie wyjęte (Szymon, 23.12.2026). Spear jako broń na start i liczby nowych broni dobrało AI, można je zmieniać.
- Pociski celują także w górę i w dół.
- Nic rzuconego ani wystrzelonego nie przechodzi przez ziemię.
- Karty można wybierać klawiszami 1, 2, 3.
- Te liczby ustalił właściciel (powodu nie podał): Boots +10% szybkości, Lucky Pebble +10% obrażeń, Light Sandals +10% szybkości, Bandage +20 max HP, Crown +60% obrażeń i +60% złota. Opis i działanie w `Ataki` mają się zgadzać, więc zmieniaj je razem.

## Skrzynie

- 50 na całą mapę, ustawione raz na początku, nie wokół gracza.
- Okno otwiera się od razu po naciśnięciu E i ma przycisk OPEN. Długość animacji wynika z dźwięków otwierania, a spacja, kliknięcie albo dotyk ją pomija. Przy otwartym oknie nie da się skakać.
- Sama skrzynia w oknie zostaje modelem 3D, reszta okna jest 8-bitowa.
- Animacja awansuje przez rzadkości od Common do wylosowanej, a nazwa przedmiotu pojawia się dopiero na końcu. Poprzedni przedmiot rozpada się na piksele.
- Wokół przedmiotu nie ma kwadratu, tylko obwódka w kolorze rzadkości. Common jest zielony.
- Nad skrzynią nie ma ceny, jest na górnym pasku.
- Dźwięki wybiera właściciel. Nie dobieraj własnych.
- Dźwięk przed OPEN gra raz w całości, a potem powtarza się bez przerwy od 1/3. TAKE i DROP nie mają dźwięku i od razu ucinają muzykę. Dźwięki skrzyni grają na 70% pierwszej głośności (0,245, a `itemLoop` 0,084).

## Górny pasek

- Cienki pasek expa, pod nim z lewej czas, złoto i zabici, z prawej cena skrzyni i level. Środek ma zostać pusty.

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

## Odrzucone wcześniej

- Paczki z kartami i ich kolekcja: usunięte, nie są częścią tej gry.
