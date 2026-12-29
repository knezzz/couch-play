# CouchPlay: four new party games, design

Date: 2026-11-17. Status: **approved by the person 2026-11-17: build all four, with new packs for each** (answers below). These games are not part of v1 yet, because
`2026-11-13-couchplay-design.md` lists "other mini-games" as a non-goal. Once the person approves a game, the PM
moves its section into the main design spec and adds a plan task, as was done for Vukodlak and Uljez.

The four games, cheapest first in what they add: **Objasni** (explain the word in teams), **Blef** (bluff trivia),
**Tko bi?** (vote on who in the room fits a prompt) and **Koliko?** (guess the number). All names, words and prompts
are our own.

## What every game here shares

- Each game is one more card in the console carousel (Task 30), with its own background art, a one-line description
  and its settings. The host's phone and the remote pick it the same way as the other games. "Igraj" starts it.
- Croatian interface and content. Text sizes and colours follow the reference screens (TV text at least 40 px,
  phone buttons at least 56–64 px).
- Players are shown with their character and colour wherever they appear.
- When a game ends, its own points become session placement points (`placementPoints`), as in every other game.
- TV sounds come from the existing sound set: menu clicks, the quiz ticker for timers, the reveal and winner
  sounds. Phones stay silent.
- **Dropping out (Claude's call, same as Quiz):** a player who drops out misses what happens while they are gone
  and scores 0 for it, keeps their points, and comes back in at the next step. Votes and answers they miss count as
  "no answer". Anyone who joins late waits for the next game.
- **No bots** in these games: each one depends on real people talking, writing or voting.
- Content lives in pack files that the TV loads like the Uljez word packs (`apps/tv/assets/<game>/`). Each pack
  format is a small JSON file with a parser in `packages/core` that throws `FormatException`, like
  `UljezPack.fromJson`. Uploading packs from the phone, as Quiz allows, is left out for now.

---

## 1. Objasni (explain the word, in teams)

A team word game. One player explains a word without saying it, their team shouts guesses, and the clock runs.

- **Players:** 4–16, split into two teams (16 since 2026-12-07).
- **Teams (Claude's call):** the game splits the players into two random teams of as near equal size as possible.
  On the start screen the host can tap "Promiješaj" to draw again, then starts the game. Each team has a colour
  (the TV draws the two halves in those colours) and a name, "Tim 1" and "Tim 2".
- **A turn:**
  - The teams take turns, and the explainer rotates through each team so that everyone explains.
  - The explainer's phone shows one word in big type, with two large buttons: **Točno** (+1) and
    **Preskoči** (−1).
  - The next word appears at once after either button.
  - The explainer keeps the phone to themselves. The word stays on screen (no hold to reveal), because they need
    both hands free for the buttons.
- **Rules said out loud, not enforced by the app:** don't say the word or part of it, don't translate it, don't
  spell it, no gestures pointing at things in the room.
- **The other team's phones** show the same word, so they can catch a broken rule (Claude's call). They also get
  a **Prekršaj** button. It ends the current word as −1 and the next word comes up, so the explainer can't keep
  using a broken word. Phones on the explainer's team show only "Pogađaj naglas!" and the time left.
- **TV:**
  - the time left as the quiz's 20-segment ticker, with ticking and the speed-up in the last 5 seconds;
  - the explainer's character and name, big;
  - both team scores;
  - this turn's words, appearing as they are done: green if guessed, grey if skipped, red if called out as
    Prekršaj.
  - The word being explained never shows on the TV.
- **End of a turn:** when time runs out, the word on screen is lost with no points either way. The TV shows the
  turn's words and the score for 5 seconds, then the next explainer's name and "Spreman?". The next turn starts
  when that explainer taps **Kreni** on their phone.
- **End of the game:** when a team reaches the target score at the end of a full round (both teams have had the same
  number of turns). If both teams pass the target in the same round, the higher score wins. If the scores are
  equal, each team plays one more turn, and this repeats until one team leads.
- **Session points:** each player on the winning team scores 1 and each player on the other team scores 0. Those
  results go into `placementPoints`, as in Uljez.
- **Host settings:** time per turn (45 / 60 / 90 s, default 60), target score (20 / 30 / 50, default 30), the word
  packs (multi-select, all selected by default; see the main spec).
- **Words:** packs of single words or short phrases by theme (Općenito, Hrana, Životinje, Poznate osobe, Mjesta,
  Filmovi i serije, Međimurje…). A word does not come up twice in one game. Format:
  `{"id","title","words":[...]}`, with at least 100 words, none empty, no duplicates. The first pack can start from
  the words in the Uljez packs (both words of each pair).
- **Dropping out:** if the explainer drops out, their turn ends at once with the score it had, and the next turn
  starts. If a team has no connected players left, the game pauses, as Curve does: "Čekamo da se igrači vrate"
  for 30 s, then the game ends with the scores as they are.

## 2. Blef (bluff trivia)

The TV asks a strange question. Everyone writes a believable fake answer, then everyone tries to find the true
answer among the fakes.

- **Players:** 3–16 (16 since 2026-12-07).
- **A question:**
  1. **Writing (60 s):**
     - The TV shows the question, for example "Koliko dugo je trajao najkraći rat u povijesti?".
     - Each phone has a text field of at most 40 characters and a **Pošalji** button.
     - A player who sends the true answer, compared without case, spaces or Croatian diacritics, gets "To je točan
       odgovor! Smisli laž." and must write something else.
     - The TV shows which players have sent their answer (characters light up) but never the answers themselves.
     - Writing ends early when everyone has sent an answer.
  2. **Picking (20 s):**
     - The TV lists every fake plus the true answer, shuffled, in big type.
     - Each phone shows the same list without the player's own fake, and the player taps the one they believe.
     - Identical fakes appear as one entry and count for each of their writers.
  3. **Reveal:**
     - The TV goes through the entries one at a time: the answer, then who picked it.
     - For a fake, it also shows whose fake it was ("Ana je prevarila Marka i Ivu!").
     - The true answer comes last.
- **Points:** finding the true answer +1000; each player your fake fooled +500. Not sending a fake, or picking
  nothing, scores 0 for that part.
- **Game:** 7 questions (host setting 5 / 7 / 10). Results by points, then placement points.
- **Text entry:** the controller already has a text field on the join screen (the name). Blef uses the same kind of
  field. **Risk to check first:** typing in Flutter Web on iOS Safari (keyboard showing, č/ć/š/ž/đ, autocorrect)
  must work on real phones before the screens are built.
- **Content:** packs of strange but **true** facts, each with a short true answer and a source:
  `{"id","title","questions":[{"q","answer","source"}]}`. Answers are short (a number, a name, a few words), so that
  fakes can look like them. All facts are verified, as for the quiz packs. Rude fakes are not filtered: the game is
  played among friends.

## 3. Tko bi? (who in the room)

A warm-up voting game about the people in the room. There are no right answers, only laughs.

- **Players:** 3–16 (16 since 2026-12-07).
- **A prompt:**
  - The TV shows a prompt, for example "Tko bi najvjerojatnije zaspao na vlastitom rođendanu?".
  - Each phone shows every player's character and name, the player's own included. The player taps one: 15 s, one
    tap, no changing the vote (Claude's call: no lock-in screen is needed).
  - The TV shows only how many have voted.
- **Reveal:**
  - The TV shows the characters with the number of votes each got, in a bar chart that grows.
  - The player with the most votes gets a crown and the confetti effect on the TV and on their phone. A tie crowns
    everyone tied.
  - Nobody sees who voted for whom, as in Vukodlak.
- **Points (Claude's call, so that the game can count on the session board):** you score 1 point if your vote went
  to a crowned player, so you read the room right. Being crowned scores nothing. After the last prompt, players are
  placed by their points.
- **Game:** 10 prompts (host setting 5 / 10 / 15), drawn from the selected packs (all by default) without repeats.
- **Content:** prompts in Croatian, cheeky but kind. No prompts about looks, weight, health, money troubles,
  relationships or anything that would hurt someone in a mixed group. Packs: "Blago" and "Ljuto" (both ticked by default since 2026-11-18, as every pack)
  (spicier, still within those limits). Format: `{"id","title","prompts":[...]}`, at least 30 prompts.

## 4. Koliko? (guess the number)

Questions whose answer is a number. The closest guess wins. Like the number round of a pub quiz.

- **Players:** 2–16 (16 since 2026-12-07).
- **A question:**
  - The TV shows the question, with its unit, and an optional picture as in Quiz. For example "Koliko je visok
    Eiffelov toranj? (m)".
  - Each phone shows a number pad: digits, a decimal comma, delete and **Pošalji**. The phone groups digits as
    they are typed (1.234.567) so that large numbers can be read. There are no negative numbers. Years work, as
    long as no question asks for a year BC.
  - 30 s (host setting 20 / 30 / 45). The TV shows which players have answered, but not their numbers.
- **Reveal:**
  - The TV draws a number line wide enough to fit every guess and the answer.
  - Each guess slides in as a character marker, then the true answer drops in as a line.
  - The closest guess gets a highlight and confetti.
- **Points per question:** ranked by distance from the answer. Closest 1000, then 750, 500, 250; everyone else 0.
  Equal distances share the higher rank. An exact hit gets +500 on top. No answer scores 0.
- **Game:** 10 questions (host setting 5 / 10 / 15), then placement points.
- **Content:** Croatian packs of number questions with verified answers and a source per question:
  `{"id","title","questions":[{"q","answer","unit","image"?,"source"}]}`. `answer` is a number; `unit` can be
  empty. The pictures follow the quiz pack rules (Commons, credited). Many existing quiz questions are number
  questions with four choices. Those can be converted: the content seat checks each one against its source again.
  Nobody has counted yet how many such questions there are.

## 5. Kao svi (match the herd) (added 2026-11-17, person approved)

**Removed 2026-11-19 (person): "Lets remove 'Kao svi' game mode".** It is gone from the game; this section stays only as
history (git keeps the code).

Everyone answers the same open question; the goal is to give the SAME answer as most of the room. Our own name and
questions (no cow, no names or tokens from any existing game).

- **Players:** 3–8, no bots.
- **A question:** the TV shows an open question ("Navedi voće.", "Najbolji film svih vremena?", "Koliko jaja u
  omletu?"). Each phone has the Blef text field (≤ 30 characters) and **Pošalji**, 30 s. The TV shows who has
  answered, never the answers.
- **Grouping:** answers are grouped when they match after lower-casing, trimming and removing Croatian diacritics
  ("Jabuka" = "jabuka" = "JABUKA "). The host's phone then shows the groups for 15 s and may merge obvious synonyms
  or plurals by tapping two groups ("jabuka" + "jabuke"); everyone sees the merged result on the TV.
- **Reveal:** the TV shows the groups as stacks of player characters, largest first, with the answer text.
- **Points:** every player in the single largest group scores 1. If two or more groups tie for largest, nobody
  scores. If exactly one player is alone with a unique answer while everyone else is in groups of two or more, that
  player loses 1 point (not below 0).
- **Game:** first to 8 points, or 12 questions (host setting 8 / 12 / 16 questions; target 5 / 8 / 10); then
  placement points.
- **Content:** packs of open questions in Croatian with many plausible answers (`{"id","title","questions":[...]}`,
  ≥ 60 each): Općenito, Hrana, Hrvatska, Međimurje, Pop kultura.

---

## 6. Ideja za milijun (pitch game) (added 2026-12-07, person approved)

Like the card game the person named (Everyone's an Expert), but our own game: our name, problems, words, rules and
look; nothing copied from it. "Ideja za milijun" is a working name the person accepted. Whole flow drawn in
https://claude.ai/artifact/Nprw77678qrj2JCMAEMCEJ (overview + 5 phase boards, TV and phones); the person said it
"looks good", so the builder follows it.

- **Players:** 3–8. Fewer than 3: Igraj says "Treba barem 3 igrača". Stays at 8 when the rest went to 16
  (person, 2026-12-07): with 16 a krug would be about 3 hours.
- **Investors:** a random order, shown on the TV for ~5 s at the start. Each player is the investor once per krug
  (host setting Krugovi 1 / 2, default 1). The investor doesn't pitch that round.
- **A round:**
  1. **Thinking (host setting 60 / 90 / 120 s, default 90):** the TV shows a problem ("Djeca neće jesti povrće.")
     with the quiz ticker, the investor, and who has sent (characters light up). Each pitcher's phone privately shows
     the problem and 2 random words (different for each player); once per game a player may swap one of their two
     words (Zamijeni jednu riječ). The player types an idea name (≤ 40 characters, Blef's text field) and taps
     Pošalji; it then hides behind the hold card. The investor's phone shows the problem and their 3 cheques. Ends
     early when every pitcher has sent. A pitcher who sent nothing pitches with the name "(bez imena)".
  2. **Pitches (host setting 30 / 45 / 60 s, default 45):** one at a time in random order, spoken out loud. The TV
     shows the pitcher, the idea name and their two words (the words appear on the TV only now) with the ticker. The
     pitcher's phone shows their name, words, time left and **Gotovo** (ends early). Other phones: "Marko predstavlja"
     and the time. Between pitches 3 s "Sljedeći: Iva". Using both words is judged by the room, not by the app.
  3. **Investing (no timer):** the TV shows "Ana ulaže…" and every idea (name, player, words), no money. The
     investor's phone has cheques 3 M€, 2 M€, 1 M€: tap a cheque, then an idea; each cheque to a different idea; tap
     again to move one; **Potvrdi** when all are placed. With 2 pitchers: cheques 3 M€ and 1 M€.
  4. **Reveal:** the TV shows the cheques smallest first, the 3 M€ last with the winner sound; each pitcher's phone
     shows what they got and their total (shared confetti effect on the 3 M€). Then standings (~6 s) and "Sljedeći
     investitor: …"; the next round starts when the new investor taps **Kreni** on their phone.
- **End:** after every player has been investor (per krug): ranking by total money, ties share a place; money
  becomes session placement points as in the other games; back to the home.
- **Dropping out:** a pitcher who is gone skips their pitch and gets nothing that round. If the investor drops out,
  the round waits for them up to 60 s ("Čekamo investitora"; a phone that locked while thinking comes back with
  its cheques as they were), then is skipped and the next investor goes (PM, 2026-12-07). A pitch under way
  continues if the pitcher's phone drops. Late joiners wait for the next game.
- **Content:** two kinds of packs, both multi-select and all on by default (Task 46): problems
  `{"id","title","problems":[...]}` (everyday and world problems, funny, kind; ≥ 60 per pack) and words
  `{"id","title","words":[...]}` (concrete nouns, easy to picture; ≥ 150 per pack). Croatian, checked against HJP. A
  problem doesn't repeat in a game; a player's two words differ and don't repeat for that player in a game.
- **Sounds:** existing set (ticker, reveal, winner).
- Left out: bots, an audience vote, a Q&A phase after pitches, typed full pitches.

---

## 7–10. Four games from the Revansh ideas (added 2026-12-29, person approved)

The person read the ideas in `docs/research/2026-12-29-revansh.md` and said "i like the new games only. dont change
anything": these four are new cards; no existing game's rules change. They are our own versions of party genres,
with our names, rules and look. Starter content is adapted from Revansh (CC BY 4.0, credited in each pack's
`.sources.md`), verified and rewritten by the content rig. Working names; the person may rename. All follow "What
every game here shares" above (no bots, packs in `apps/tv/assets/<game>/`, placement points, late joiners wait).
Players 3–16 unless stated.

### 7. Postotak (what share of people)

- **A round:** one player is the setter, in a random order, each once per game (16+ players: 12 rounds max). The TV
  shows a survey question with who was asked and when ("Koliko od 100 Amerikanaca jede pizzu nožem i vilicom?
  (YouGov, 2025)"). The setter's phone has a 0–100 slider and **Potvrdi** (30 s). The TV needle then moves to the
  setter's number; every other phone shows **Više** / **Manje** (15 s).
- **Reveal:** 100 small figures on the TV fill to the true percent, then the source line.
- **Points:** setter: 3 if within 5, 2 within 10, 1 within 20. Others: 1 for the right direction; nobody else
  scores if the setter is within 2 (exact).
- **Content:** `{"id","title","surveys":[{"q","percent","who","year","source"}]}`; percent whole 0–100; real
  published surveys only, the question names the country and year.

### 8. Skala (a clue on a scale)

- **A round:** the clue-giver rotates (each once; 12 rounds max). The TV shows a scale with two ends ("Hladno" –
  "Vruće"). Only the clue-giver's phone shows a hidden target spot (random 5–95) and types one clue (≤ 30 characters,
  Blef's field, 45 s), shown on the TV. A clue with a digit is refused on the phone ("Bez brojeva"); numbers
  written as words are left to the room (PM, 2026-12-29). Every other phone has a slider for the same scale and **Potvrdi** (30 s);
  the TV shows who has sent, not where.
- **Reveal:** all guesses as the players' characters on the scale, then the target zone.
- **Points:** each guesser 3 within 5, 2 within 10, 1 within 15. The clue-giver gets the guessers' average, rounded.
- **Content:** `{"id","title","scales":[{"left","right"}]}`; opposites that anything can sit between.

### 9. Fora (the funnier answer)

- **A round:** players are paired at random; each pair gets the same prompt ("Najgore ime za zubara"). Each writes an
  answer (≤ 60 characters, 60 s); nobody knows their pair. With an odd count, one prompt goes to three players.
  **Players 4–16** (with 3 nobody is left to vote; PM, 2026-12-29).
- **Votes:** pair by pair, the TV shows the prompt and the answers without names; everyone not in the pair votes on
  their phone (15 s). Then the names appear. Points: 1 per vote; the whole room for one answer also earns +2.
- **Game:** 2 rounds (host setting 2 / 3), new pairs each round; then placement points.
- **Content:** `{"id","title","prompts":[...]}`; kind humour, no jokes about groups of people or real private people.
- Left out: a final round with one prompt for all, an audience.

### 10. Jeka (one clue each)

- **A round:** the guesser rotates (each once; 12 rounds max). Every other phone shows the secret word; the TV does
  not. Each of them writes one clue word (≤ 20 characters, 45 s). A clue that matches the secret word (same matching
  as below) is refused on the phone: "To je tajna riječ" (PM, 2026-12-29).
- **Cancelling:** clues that match after lower-casing, trimming and removing diacritics are all crossed out; the
  host's phone (the next player's when the host guesses) may also cross out near-matches by tapping two clues (15 s,
  like Kao svi did). Until then the TV shows only who has written.
- **Guess:** the TV shows the surviving clues; the guesser types one guess (30 s). Right (same matching): the guesser
  +2 and each player whose clue survived +1. Wrong: nobody scores.
- **Players:** 4–16. **Content:** `{"id","title","words":[...]}`, concrete nouns; reuses the Objasni/Uljez word
  lists where they fit.

## Questions for the person (answered 2026-11-17)

Answers: build all four (order: Objasni, Koliko?, Blef, Tko bi?; PM); skip costs −1; the other team sees the word
with Prekršaj; Tko bi? counts on the session board as written.


1. Which of the four do you want built, and in what order? (Claude's recommendation: Objasni, then Koliko? or
   Blef.)
2. Objasni: should a skipped word cost a point (−1), as written above, or should skipping cost nothing?
3. Objasni: may the other team's phones show the word, with the Prekršaj button?
4. Tko bi?: are points for voting with the majority all right, or should this game stay out of the session
   scoreboard?

## Left out on purpose

Pack upload for these games, custom team names, typing guesses on phones in Objasni, a profanity filter in Blef,
and negative numbers in Koliko?.
