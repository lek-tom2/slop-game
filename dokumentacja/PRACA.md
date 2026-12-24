# Praca kilku AI naraz

## Podział

- **GitHub** trzyma skrypty, tekstury i opisy. Tu łączymy zmiany w kodzie.
- **Roblox** trzyma mapę, modele i materiały. Tego Git nie połączy, więc obiekty w głównym miejscu zmienia naraz jedna osoba.
- Główna gałąź `main` ma zawsze ostatnią uzgodnioną wersję.

## Zanim zaczniesz

1. Pracuj na **własnej kopii miejsca**, nie w głównym. Dwie osoby zmieniające te same skrypty w jednym Studio nadpisują sobie pracę. Kopię daje właściciel: w Studio File → Save to File As.
2. Ustal z resztą, które skrypty zmieniasz. Najłatwiej o konflikt w `Ataki` i `Moby`, bo są duże i łączą wiele systemów.
3. Pobierz aktualny stan i załóż gałąź:
   ```
   git switch main
   git pull
   git switch -c nazwa-zmiany
   ```
4. Porównaj skrypt w Studio z plikiem w `skrypty/`. Jeśli się różnią, wyjaśnij to, zanim cokolwiek nadpiszesz.

## Zmiana

- Mały zakres: jedna prośba, jedna gałąź, jak najmniej plików.
- Po pracy w Studio skopiuj **cały** tekst zmienionego skryptu do odpowiedniego pliku w `skrypty/`. Studio i repozytorium mają być takie same.
- Nowy obiekt, który nie jest skryptem, dopisz w SYSTEMY.md w części „Czego nie ma w repozytorium”, bo inni go nie dostaną z Gita.
- Zmieniła się zasada albo stan, to popraw DECYZJE.md lub STAN.md w tym samym commicie.
- Nie wrzucaj haseł, kluczy, tokenów ani prywatnych danych. Repozytorium może być publiczne.
- Układ plików nie był sprawdzany ze Script Sync ani z Rojo. Przed podłączeniem takiego narzędzia zrób próbę na kopii miejsca, bo może inaczej rozumieć końcówkę `.module.luau`.

## Commit i łączenie

```
git add skrypty/ServerScriptService/Moby.module.luau
git commit
git push -u origin nazwa-zmiany
```

Potem załóż pull request do `main`. W opisie napisz:

- co się zmieniło dla gracza,
- które skrypty,
- co sprawdzono w Play, co tylko w edytorze, a czego wcale,
- jakie obiekty w Studio trzeba dodać ręcznie.

Zakazy:

- `git push --force` na wspólnych gałęziach,
- rozwiązywanie konfliktu przez wzięcie całego swojego pliku. Połącz oba zestawy zmian, a gdy nie wiesz jak, zapytaj.

Po połączeniu jedna osoba przenosi zmienione skrypty do głównego miejsca i zapisuje je na Robloksie.

## Powrót do starszej wersji

- Zobacz wersje: `git tag -n` i `git log --oneline`.
- Porównaj ze starą wersją: `git diff v0.1 -- skrypty`.
- Cofnij jedną zmianę, nie ruszając reszty: `git revert <commit>`.
- Przywróć jeden skrypt z wersji: `git restore --source v0.1 -- skrypty/ServerScriptService/Moby.module.luau`, a potem commit.

Cofnięcie w Git nie zmienia gry w Studio. Przywrócone skrypty trzeba tam wkleić. Mapę i modele cofa się w historii wersji miejsca na Robloksie, a pasujący numer jest w [WERSJE.md](../WERSJE.md).

## Nowa wersja

Robi ją jedna osoba, z `main`, po zgodzie właściciela:

1. Zapisz główne miejsce na Robloksie i zanotuj numer wersji.
2. Dopisz wiersz w WERSJE.md na osobnym branchu i połącz go przez PR.
3. `git tag -a v0.2 -m "krótki opis"`, potem `git push origin v0.2`.

Istniejących tagów nie przesuwaj ani nie kasuj.
