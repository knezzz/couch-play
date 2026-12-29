# Nagrade na ekranu rezultata (Task 73, stavka 7): tekstovi za PM

Do 3 nagrade po igri, iz brojeva te igre. Naziv je imenica u nominativu, bez roda. Razlog je imenska fraza i broj
("Točnih pogodaka: 3"), pa je točan za svaki broj. Nagradu ne dobije nitko s 0, nitko ne dobije dvije, a igra s malo
podataka pokaže manje nagrada. Pri izjednačenju pobjeđuje igrač s više bodova u igri, zatim niži broj igrača.
Redoslijed u tablici je prioritet: prvo se dijeli gornja nagrada.

Izvor teksta je `packages/core/lib/src/awards.dart` (`awardDefs`); test provjerava da je svaka nagrada ovdje.

## Gotovo (brojači postoje)

| Igra | Id | Naziv | Razlog | Brojač |
|---|---|---|---|---|
| Koliko? | koliko-exact | Snajper | Točnih pogodaka: {n} | točan pogodak |
| Koliko? | koliko-closest | Preciznost | Najbližih odgovora: {n} | pitanja gdje je odgovor bio najbliži |
| Blef | blef-truth | Detektiv | Pronađenih pravih odgovora: {n} | pronađen pravi odgovor |
| Blef | blef-fooled | Iluzija | Uspjelih nasamarivanja: {n} | koliko je puta netko odabrao njegov lažni odgovor |
| Postotak | postotak-right | Njuh | Ispravnih smjerova: {n} | točan Više/Manje |
| Postotak | postotak-setter | Procjena | Bodova za pogođene postotke: {n} | bodovi kao postavljač |
| Fora | fora-room | Cijela soba | Odgovora koje bira cijela soba: {n} | odgovor za koji je glasala cijela soba (+2) |
| Fora | fora-votes | Duhovitost | Dobivenih glasova: {n} | glasovi za njegove odgovore |
| Skala | skala-bullseye | Meta | Pogodaka u metu: {n} | pogodak unutar 5 od cilja |
| Skala | skala-giver | Jasnoća | Bodova za natuknice: {n} | bodovi kao zadavatelj natuknice |
| Jeka | jeka-guess | Telepatija | Pogođenih riječi: {n} | pogođena riječ kao pogađač |
| Jeka | jeka-trail | Trag | Natuknica koje vode do riječi: {n} | natuknica koja je preživjela i dovela do točnog pogotka |

## Predloženo, još bez brojača (igra još ne pokaže nagrade)

| Igra | Naziv | Razlog | Treba brojati |
|---|---|---|---|
| Kviz | Munja | Najbržih točnih odgovora: {n} | tko je prvi točno odgovorio |
| Kviz | Enciklopedija | Točnih odgovora: {n} | točni odgovori |
| Curve | Žilavost | Preživljenih rundi: {n} | runde do kraja |
| Sumo | Potiskivanje | Izbačenih protivnika: {n} | tko je koga izbacio |
| Tenkovi | Snajper | Pogodaka: {n} | pogoci protivnika |
| Vukodlak | Njuh | Točnih glasova: {n} | glas za stvarnog vukodlaka |
| Uljez | Detektiv | Glasova za pravog uljeza: {n} | glas za uljeza |
| Tko bi? | Miljenik | Dobivenih glasova: {n} | primljeni glasovi |
| Objasni, Ideja za milijun | (nema prijedloga) | | |
