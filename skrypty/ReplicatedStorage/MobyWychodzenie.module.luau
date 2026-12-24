-- ReplicatedStorage.MobyWychodzenie: jak moby wychodzą z ziemi (każdy nowy mob i daleki mob przeniesiony bliżej gracza).
-- Wspólne dla serwera (SSS.Moby: jak długo mob stoi, nie rani i nie rzuca, choć można go trafić) i gracza
-- (StarterPlayerScripts.MobyWidok: wysuwanie z ziemi, trzęsienie i pył). Dziecko Pyl to ParticleEmitter
-- z pikselowym pyłem (ten sam obrazek co przy golemach); jego wygląd zmienia się w Studio, ilość tutaj.
local W = {}

W.CZAS = 1.2 -- sekund wychodzenia z ziemi
W.GLEBOKOSC = 1.05 -- na początku spód moba jest tyle jego wysokości pod ziemią (1 = cały schowany)
W.TRZESIENIE = 7 -- stopni przechyłu w każdą stronę (0 = bez trzęsienia)
W.TRZESIENIE_HZ = 9 -- drgnięć na sekundę

W.PYL_CO = 0.15 -- sekund między porcjami pyłu przy jednym mobie
W.PYL_ILE = 1 -- cząstek w porcji (więcej przy szerokich mobach), na początku trzy razy tyle
W.PYL_ZASIEG = 150 -- dalej od kamery pyłu nie ma (i tak go nie widać)
W.PYL_NA_SEKUNDE = 100 -- najwięcej cząstek na sekundę u gracza ze wszystkich mobów; razy najdłuższe życie cząstki
-- (Lifetime w Pyl, 0,55 s) daje najwięcej cząstek naraz: ok. 55 (słabsze telefony)

W.pyl = script:FindFirstChild("Pyl")

-- po wiek sekundach od początku: o ile spód moba jest pod swoim miejscem (dy <= 0) i przechył w radianach
-- (wokół osi X i Z środka bryły, bez ruchu w poziomie). los = liczba moba, żeby nie trzęsły się równo.
function W.przesuniecie(wiek, wysokosc, los)
	local u = math.clamp(wiek / W.CZAS, 0, 1)
	local wysuniecie = u * u * (3 - 2 * u) -- łagodnie rusza i łagodnie staje
	local sila = math.rad(W.TRZESIENIE) * math.min(1, (1 - u) * 5) -- pod koniec się uspokaja
	local w = wiek * W.TRZESIENIE_HZ * 2 * math.pi + (los or 0)
	return -W.GLEBOKOSC * wysokosc * (1 - wysuniecie), sila * math.sin(w), sila * math.sin(w * 1.37 + 1.7)
end

return W
