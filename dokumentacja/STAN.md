# Stan gry (v0.1, 23.12.2026)

Aktualizuj ten plik, gdy coś sprawdzisz, dokończysz albo odłożysz.

## Niesprawdzone w Play

Sprawdzone najwyżej w edytorze. Nie zakładaj, że działają:

- [ ] start gry od razu na mapie po usunięciu lobby
- [ ] obrażenia wręcz tylko przy prawdziwym dotknięciu
- [ ] piramidy mobów i to, czy nie wspinają się na drzewa
- [ ] trzy kolory kryształków i ich łączenie
- [ ] zasięg zbierania 15 studsów
- [ ] poprawka kryształków, które czasem się nie pokazywały
- [ ] skały dwa razy większe, kłody i mszyste ruiny na mapie
- [ ] gra z kilkoma graczami naraz: pauza jednego gracza zatrzymuje wszystkich
- [ ] telefon i pad

Zmierzone w prawdziwej grze, przed ostatnimi zmianami: około 250 mobów, 35-51 FPS u gracza i około 60 KB/s. Przy 500 mobach klatka trwała 23-44 ms. Play w Studio liczy serwer i gracza na jednym komputerze, więc wynik na prawdziwym serwerze może być inny.

## Odłożone

- **Pełny restart po śmierci** (nowa mapa i nowe skrzynie). Właściciel powiedział, żeby jeszcze tego nie robić. Będzie wymagać budowania mapy w trakcie gry, nowych skrzyń w `Ataki` i odradzania sterowanego przez serwer. Nie ustalono, co z grą wieloosobową.
- Ikony przedmiotów w oknie skrzyni. Teraz są kolorowe kwadraty (pole `ikona` w `PRZEDMIOTY`).
- Balans statystyk wrogów, broni i przedmiotów.
- Zapisu postępu nie ma. Nie było o niego prośby.

## Beta: do usunięcia, gdy właściciel powie

- **Panel admina:** `StarterPlayerScripts.AdminPanel`, `ReplicatedStorage.Admin`, blok „BETA: panel admina” na końcu `Ataki` oraz `Moby.dodajCzas`. W kodzie są też odczyty atrybutów `Admin_*`. Panel działa w Studio dla każdego, a w grze tylko dla właściciela.
- **Wystawa modeli:** folder `workspace.WystawaBETA`, daleko za górami. Mapa go nie potrzebuje.

## Cudza lub niedokończona praca w Studio

Nie ruszaj bez zgody autora: Golem na wystawie (`WystawaBETA.GOLEMS`), `ServerStorage.Laka`, `ServerStorage.Laka_plaska`, `ServerStorage.KopiaLobby`, `ServerStorage.KopiaPrzedLobby`. Golema nie ma w grze i jego skryptu nie ma w repozytorium.
