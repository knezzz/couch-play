# Picture audit (person, 2026-12-07)

The person: "Image should be absolutely necessary for the question if you are showing the image. Don't put images just
to satisfy the quota." The old quotas (~50% per pack, memeovi ≥ 90%) are void. A pack with 0 pictures is fine.

## The test

Cover the picture. If someone who knows the fact can still answer from the text alone, the picture fails.

Passes: "Čija je ovo zastava?", "Tko je na fotografiji?" (face, no caption), "Koja je ovo građevina?", counting or
reading something in the picture.

Fails: "Koje je godine napisan Vinodolski zakonik?" with a photo of the document; "Ovaj je izumitelj rođen 1856. u
Smiljanu. Tko je na fotografiji?" (the text gives Tesla); a stand-in picture (memeovi's mug of tea, bonfire, mouse).

## Per picture question, one verdict

- **keep**: passes as it is. Open the picture (Read the .webp/.svg) and confirm it shows what the question needs and has
  no caption, name or label that gives the answer.
- **reword**: the existing picture can carry the question. Rewrite the text so the answer comes from the picture
  alone, e.g. Rick Astley photo -> "Po kojem je internetskom štosu najpoznatiji ovaj pjevač?". Only with a picture a
  living-room crowd can actually recognise; don't make an impossible question. Same answer-choice rules as always
  (plausible, same kind), no repeat of another question in any pack, source line updated if the fact changes.
  Only the picture already in the pack: no new pictures.
- **drop**: remove `"image"`. The text question stays if it is good on its own; say so if it is weak without the
  picture (then I decide: keep text-only or delete). Delete the photo file if no other question uses it, and its
  credit line in the pack's `.sources.md` / `.pictures.md`.

## Lead's calls so far (apply them without asking)

- A face nobody in a living room knows (Leonov, von Braun, Mehmed II...) makes "Tko je na slici?" a 1-in-4 guess:
  turn it into a sourced text question without the picture.
- When a reword would lose a good fact, ask the fact about the thing in the picture ("Gdje je rođen izumitelj s
  fotografije?").
- A picture question that repeats another question in the pack: delete one. A text question that states the answer
  of a picture question (Q284 giving Sputnik's year to Q283): reword the text question.

- A reword whose text still points to only one thing fails the cover test ("izazov sa slike" + 2014 + charity =
  only the ALS Ice Bucket Challenge): drop the picture instead.

- "Na ovoj fotografiji": every wrong choice must have lived when photographs existed and be one person if the photo
  shows one (Perrault, Elizabeth I or "Braća Grimm" can be struck out). A picture that could also show a wrong
  choice (a holey cheese = Emmental or Maasdam) fails: drop it.

- Text inside a picture (signature, monogram "MK 1910", old inscription) can give the answer or point to a wrong one;
  open the full-size file, and crop it off (sips, keep WebP) instead of keeping it.
- A text question that teaches another question's answer (a "triptih" in one text, "what is this kind of painting
  called?" in another): reword the text question.

## Hand back

1. A table in `tool/packs/<pack>.picture-audit.md`: Q number, verdict, new text for rewords, one-line reason.
2. Counts: questions and pictures before and after.
3. Tests from `apps/tv`: `fvm flutter test test/bundled_packs_test.dart test/pack_duplicates_test.dart`.
4. Rebuild only this pack's zip, the way `tool/pack_zip.sh` does (delete the old zip; in `tool/packs/<pack>/` run
   `zip -qrX <repo>/apps/tv/assets/packs/<pack>.zip .`). Don't run pack_zip.sh: it rewrites every zip.
5. Don't commit. The fact-checker reads every reword and keep against its picture, then I commit.
