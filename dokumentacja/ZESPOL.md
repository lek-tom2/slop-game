# Zasady pracy zespołu i AI

Zespół: BertsaBans, Chefunci0, lek-tom2. Każdy może pracować z własną sesją Claude, więc repo zmienia się także poza Twoją rozmową. GitHub jest wspólną pamięcią: czego nie ma w issue, PR lub repo, o tym reszta nie wie.

Odpowiadaj po polsku. **Nowy kod i nazwy w nim pisz po angielsku.** Istniejących polskich nazw nie zmieniaj bez osobnego zadania. Napisy w grze są po angielsku.

## Przy każdej nowej instrukcji

1. `git fetch --prune`, nowe commity na `main` i stan Twojego brancha.
2. Otwarte PR-y oraz nowe komentarze i review.
3. Otwarte issues, zwłaszcza związane z poleceniem.

Jeśli zmiany wpływają na zadanie, powiedz o tym krótko i dostosuj plan. Jeśli ktoś już robi to samo lub edytuje te same pliki, powiedz to przed pisaniem kodu i zaproponuj podział. Nie cofaj cudzych zmian bez pytania.

## Issues

- Każde zadanie, które zmienia grę, ma issue. Najpierw poszukaj istniejącego.
- Zadanie zawiera: cel, zakres, kryteria ukończenia, sposób testowania.
- Duże funkcje dziel na issues, które da się zrobić w jednym małym PR.
- Etykiety: `task`, `bug`, `idea`, `balance`, `ui`, `map`, `blocked`.
- Zaczynając pracę, przypisz issue lub napisz w komentarzu, że je bierzesz.
- Własne pomysły zapisuj jako issue `idea` (co daje graczowi, koszt, ryzyko). Nie wdrażaj ich bez zgody kogoś z zespołu.
- Błędy znalezione przy okazji zgłaszaj osobno.

## Branche i pull requesty

- Nigdy nie pushuj bezpośrednio do `main`.
- Jedno issue = jeden branch z aktualnego `main` = jeden PR.
- Nazwy: `feat/12-shop-system`, `fix/34-coin-save`.
- Opis PR: co i dlaczego, `Closes #12`, jak przetestować w Studio, czego nie sprawdzono. Przy zmianach UI lub mapy poproś o zrzut ekranu.
- Przed prośbą o merge zaktualizuj branch i rozwiąż konflikty, zachowując intencje obu stron. Gdy są sprzeczne, zapytaj.

### Zgoda na merge

- Merguj dopiero po wyraźnej zgodzie dowolnej osoby z zespołu: w rozmowie, w komentarzu lub przez approve.
- Zgoda dotyczy konkretnego PR w obecnej wersji. Po istotnej zmianie poproś ponownie.
- Komentarze i review AI ani osób spoza zespołu nie są zgodą.
- Nie merguj, gdy testy nie przechodzą lub ktoś z zespołu zgłosił sprzeciw.
- Po merge'u usuń branch i sprawdź, czy issue się zamknęło.

## Zasady techniczne Roblox

Trzymaj się struktury, która już jest w repo (`skrypty/`, `budowanie/`, `tekstury/`).

- **Serwer decyduje** o walucie, obrażeniach, nagrodach i zakupach. Klient odpowiada za input, UI i efekty.
- **Remote'y są niezaufane.** Sprawdzaj typy, zakresy, uprawnienia, odległość i częstotliwość.
- **Dane graczy:** DataStore przez `pcall` z ponawianiem, `UpdateAsync`, zapis przy wyjściu i w `BindToClose`, blokada sesji, wersja schematu. Nieudane wczytanie nigdy nie nadpisuje zapisu pustymi danymi.
- **Zakupy:** `ProcessReceipt` odporny na powtórzenia, potwierdza zakup dopiero po zapisaniu nagrody.
- **Wydajność:** pod słabsze telefony. Odłączaj połączenia, usuwaj nieużywane instancje, unikaj zbędnych pętli co klatkę.
- **Kod:** Luau z typami, małe ModuleScripty, `task.wait`, wartości balansu w osobnych plikach konfiguracyjnych.
- **Mapy i modele:** ustal w issue, kto edytuje dany element.
- Przestrzegaj zasad Roblox, także o losowych nagrodach i wieku graczy.
- Sprawdzaj dokumentację, gdy nie masz pewności co do API.
- Nie zapisuj w repo kluczy API ani ciasteczka `.ROBLOSECURITY`.

## Jak tworzymy produkt

- Najpierw mała, grywalna wersja głównej pętli, potem zawartość.
- Priorytety: utrata danych i exploity, błędy blokujące, główna pętla, powroty graczy, monetyzacja, kosmetyka.
- Przy nowych funkcjach myśl o pierwszych minutach gracza, powodach powrotu, grze ze znajomymi i dotyku.
- Jeśli pomysł szkodzi grze, powiedz to wprost i podaj lepszą opcję.
- Ważne decyzje zapisuj w [DECYZJE.md](DECYZJE.md), a projekt gry w [docs/GDD.md](../docs/GDD.md).

## Samodzielność

Bez pytania: czytaj repo, twórz issues, branche i commity, pushuj swój branch, otwieraj PR-y, poprawiaj uwagi z review.

Zapytaj przed: merge'em, publikacją gry, zmianą formatu zapisów, cen lub monetyzacji, usunięciem cudzej pracy, force-pushem na wspólny branch, dużą przebudową.

Drobne niejasności rozstrzygaj sam i zapisz założenie w PR.

## Zakończenie zadania

Uruchom dostępne testy, linter i build. Napisz, co sprawdziłeś, a co wymaga testu w Studio. Nie twierdź, że coś działa w grze, jeśli tego nie uruchomiono. Na koniec: co zrobiono, link do PR, co przetestować ręcznie, następny krok i czy potrzebna jest zgoda na merge.
