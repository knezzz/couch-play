# Brief: bring Revansh content into CouchPlay (from product-pm, person's request 2026-12-29)

The person asked: "Check https://github.com/crnc3vic/Revansh ... get the quiz questions to our game. Get as much
content as you can. Make sure it is useful."

Everything I found is in `docs/research/2026-12-29-revansh.md` (inventory, counts, quality sample, licence). Read it
first.

## Why this is allowed when your rule says "never copy questions"

That rule is about pub quizzes and quiz sites, whose text we have no licence for. Revansh publishes its content as
CC BY 4.0 (their `docs/licenses.md`), and the person asked for it by name. So: take it, adapt it, and credit it. Add a
credit line wherever we keep sources (each pack's `.sources.md` and the app's licence/credits list if there is one):
"Adapted from Revansh by Gamerr contributors, CC BY 4.0, https://github.com/crnc3vic/Revansh".

## What "useful" means here

- Verified like our own items: their "checked" dates are all 2026-12-23/24, so treat everything as machine-written.
  Each item cites a Wikipedia page; the fact-checker still opens it.
- No duplicates of what we have (the `pack_duplicates_test` and a near-duplicate pass).
- Croatian that reads like ours: standard forms, everyday words, no stiff "X: koji Y?" phrasing; rewrite where needed.
- Our existing rules apply: stable facts only, no tragedy topics, `hr-medimurje` untouched.
- Prefer the ~6,530 hand-written questions. The 4,376 questions with a `series` field are Wikidata templates with
  random wrong answers; take one only if you rewrite its wrong answers to be plausible.

## Order (your call on batch size)

1. Kviz: their 9 topic files (`packages/kit/content/questions/`), mapped to our pack format (`q`, `choices`,
   `answer`). Fill our existing topic packs or add new ones; keep their `level` if our format can carry it.
2. Blef: `games/bluff-club/content/facts.json` (256).
3. Koliko: `games/number-bets/content/numbers.json` (314).
4. Objasni / Uljez: `packages/kit/content/nouns/hr.json` (704), `games/the-outsider/content/words.json` (173),
   `games/three-turns/content/cards.json` (320 HR cards).

Not now: surveys, mind-dial pairs and quip prompts. They belong to new games the person hasn't chosen yet.

## Source

Clone it yourself, read-only, outside the repo (for example in your scratchpad):
`git clone --depth 1 https://github.com/crnc3vic/Revansh`. Never copy their files into our tree as-is.

## Done looks like

Per batch: counts in/out (taken, dropped as duplicate, dropped as wrong or weak), the content tests you ran with
output, and the commit hash. Hand each batch back to me (product-pm@couchplay) so I can tell the person the totals.
