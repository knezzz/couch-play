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
| Skala | skala-giver | Jasnoća | Bodova za tragove: {n} | bodovi kao zadavatelj traga |
| Jeka | jeka-guess | Telepatija | Pogođenih riječi: {n} | pogođena riječ kao pogađač |
| Jeka | jeka-trail | Trag | Tragova koji su doveli do riječi: {n} | natuknica koja je preživjela i dovela do točnog pogotka |
| Kviz | quiz-fast | Munja | Najbržih točnih odgovora: {n} | pitanja gdje je prvi točno odgovorio |
| Kviz | quiz-right | Enciklopedija | Točnih odgovora: {n} | točni odgovori |
| Curve | curve-survival | Žilavost | Najdulji opstanak u rundi: {n} s | najdulje vrijeme života u jednoj rundi, cijele sekunde, bez odbrojavanja |
| Sumo | sumo-knock | Buldožer | Izbačenih protivnika: {n} | protivnik koji je izletio iz ringa nakon njegova dodira |
| Tenkovi | tenkovi-hits | Snajper | Pogodaka: {n} | pogodak tuđeg tenka |
| Tenkovi | tenkovi-taken | Živi zid | Izdržanih pogodaka: {n} | pogodak koji je tenk primio od tuđeg metka |
| Uljez | uljez-right | Detektiv | Glasova za pravog uljeza: {n} | glas za uljeza |
| Tko bi? | tkobi-votes | Miljenik | Dobivenih glasova: {n} | primljeni glasovi |
| Objasni | objasni-explained | Govornik | Objašnjenih riječi: {n} | riječ označena kao točna dok je objašnjavao |
| Ideja za milijun | ideja-millions | Zlatna ideja | Najviše milijuna u jednoj rundi: {n} | najveći ulog u njegovu ideju u jednoj rundi |

## Čeka

| Igra | Naziv | Razlog | Zašto čeka |
|---|---|---|---|
| Vukodlak | Njuh | Točnih glasova: {n} | igra nakon kraja vraća u predvorje bez ekrana rezultata, pa se nagrada nigdje ne bi vidjela |
| Tenkovi | Fair play | (nema) | u Tenkovima nema timova, pa "0 pogodaka u svoj tim" nema smisla; ispušteno |
