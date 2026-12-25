# 🧠 Brain Gym

Thirteen brain-training exercises that adapt to you, with a short daily workout. One self-contained
`index.html` — no build step, no dependencies, no network. Open it and play.

## Play

### ▶️ [ultrasmurf-clone.github.io/brain-gym](https://ultrasmurf-clone.github.io/brain-gym/)

- **On a phone:** open that link, then **Share → Add to Home Screen** to launch
  it fullscreen like a native app.
- **On Android:** build the APK (see [`android/README.md`](android/README.md)).
- **Anywhere else:** download `index.html` and open it in any browser.

> On an **iPhone**, opening a downloaded `.html` file directly does not work —
> every iOS browser is Safari underneath, and none of them can open local files.
> Use the Pages link instead.

## The drills

| Drill | What it trains | Scored on |
|---|---|---|
| 🎨 **Stroop Test** | **Inhibition** — tap the ink colour, not the word | points in 60s |
| 🧩 **Dual N-Back** | **Updating** — flag when position or letter repeats N back | corrected hit rate |
| 🔀 **Trail Making** | **Shifting** — alternate 1→A→2→B→3→C… | seconds per step |
| 🔁 **Sequence Memory** | Short-term span — repeat a growing pattern | longest sequence |
| 🔟 **Reverse Digits** | Verbal working memory — recall digits backwards | longest span |
| 🧑 **Names & Faces** | **Long-term memory** — hear a stranger's name once, chat, recall it later, and again 1, 3 and 7 days on | % remembered |
| 🚩 **Remember To** | **Prospective memory** — act on an instruction while busy with something else | % caught, less false flags |
| 💡 **Pattern Reasoning** | **Reasoning** — work out what comes next | % right of 10 |
| 🔄 **Mental Rotation** | Spatial reasoning — same object, or mirror image? | points in 60s |
| 👁️ **Field of View** | Divided attention — centre shape *and* where a target flashed | threshold in ms |
| ➗ **Math Sprint** | Processing speed — 60s of mental arithmetic | points in 60s |
| 🔢 **Schulte Table** | Visual search — tap 1→N in order | seconds per cell |
| ⚡ **Reaction Time** | Simple reaction — tap on green, ignore decoys | median of 5 trials |

### Why these

The first three map onto the [three core executive functions](https://www.semanticscholar.org/paper/The-Unity-and-Diversity-of-Executive-Functions-and-Miyake-Friedman/086a7d7e8315ce3d25e1a2a7a2602b1d2c60eb7a)
(Miyake et al. 2000) — inhibition, updating and shifting — which are correlated
but separable, so training one does not cover the others. Sequence Memory is
*storage*, not updating: you hold a list and reproduce it, whereas n-back forces
you to continuously discard and replace. Reverse Digits is the only verbal drill;
Mental Rotation the only spatial one. Names & Faces is the only one that tests
memory over minutes and days rather than seconds.

Implementation notes that matter for fairness:

- **N-Back is scored as corrected hit rate** (hit % − false-alarm %), the standard
  n-back measure, not raw points. A points total cannot work here: the ceiling is
  set by how many matches a block happens to contain, and that *shrinks* as N
  grows, so a rising points target becomes unreachable at high N. Corrected hit
  rate is also ungameable — pressing everything and pressing nothing both score 0.
- **Mental Rotation only generates chiral shapes.** If a shape's mirror image can
  be reached by rotating the original, "same or mirrored?" has no correct answer.
  Shapes are rejected and regenerated until they fail that test, marker cell
  included (a dotted 2×2 square is still achiral).
- **Field of View is scored as a threshold, not points.** A 2-down-1-up staircase
  drives the flash duration and the session reports the duration you can still
  do — the same measure the clinical test uses. Simulated against known
  thresholds, 24 trials keeps the estimate stable enough not to trigger spurious
  level changes; 20 was too noisy.

- **Pattern Reasoning rejects ambiguous series.** Each question is checked against
  every other simple rule that fits its terms. If one gives a different answer the
  question is redrawn.
- **Span tests allow two tries at each length**, so one slip is not read as a limit.

### Names & Faces: practising an introduction

The name is said once by the device's own voice (or shown for 2.5 seconds, if you
choose reading). A short chat with a question then takes your attention away, as it
would in real life. From level 3 there is no list to pick from: you recall the name,
check it, and mark yourself.

The 104 faces are computer-made, so nobody's likeness is used. They were picked and
cropped from SFHQ-T2I (MIT, see [THIRD-PARTY.md](THIRD-PARTY.md)), using only the
pictures made with FLUX.1 schnell (Apache 2.0). They are stored in `index.html` as
340 px WebP and make up about 1.35 MB of it. There is one picture per person, so the
exercise links a name to a face; it does not teach recognising someone from a new
angle.

### Field of View and screen size

This is adapted from the task used in the ACTIVE trial, and it is an adaptation,
not the clinical test. The real UFOV places targets at 10°, 20° and 30° of visual
angle; a phone at arm's length can present roughly **7°**, because a circular
ring is capped by the shorter screen axis. **Portrait is the better orientation**
— in landscape the short axis is height minus chrome, which drops the field to
about 4° — and a laptop via the web link is better still. The app measures and
tells you what it is actually showing.

What survives the shrink is the part that matters: the adaptive variable in the
real test is **flash duration**, not eccentricity, and the age-related narrowing
of the useful field is attentional rather than optical. The mask is what keeps it
honest on any screen — a saccade takes ~200 ms to begin, so a sub-200 ms flash
followed by a mask cannot be looked at directly.

Each has ten levels. Beat the level's target and it steps up; miss it three times
in a row, or miss it badly, and it eases off. (Without the three-miss rule levels
only ratcheted upward: simulated, a steady player ended up on a level they beat 1%
of the time. With it, about 22%.)

Every drill opens with the same intro card — what it is, what you do, and what
you're aiming for at your current level — and **nothing starts until you press
Start**. The card is level-aware: Dual N-Back tells you the actual N, Stroop
shows the colours in play, Schulte names the grid size, Field of View reports
the visual angle your screen can present.

## Today's workout

One exercise from each area (Focus, Speed, Memory, Reasoning), with Names & Faces
wrapped around them: you meet people first and recall them last. It takes about
eight minutes, has a clear finish, and keeps a streak. Doing an exercise from the
menu ticks it off too.

## 🎯 Coach

For training beyond the workout. The coach aims to bring every exercise to the
same level, weighing how far behind one is against how long since you did it, and
never repeats an exercise until three others have been done. Ranking on the gap
alone got stuck: simulated, an exercise the player had plateaued on was served in
114 of 150 sessions.

## Progress is measured against the level, not the raw score

Raw scores are **not comparable across levels** — a 7×7 Schulte table and a 4×4
are different tasks, and Stroop adds colours as you climb. Charting raw numbers
made a player who levelled up look like they were regressing.

So every session is charted as a **percentage of the target for the level it was
played at**: 100% means you hit that level's target exactly. The result is a
sawtooth you can actually read — promotion, then climb again.

Scores live in the browser's `localStorage`. There is no account and no server.
The **💾 Backup** screen exports everything as text and restores from it, which
is the only way to move progress between devices.

## Why it works this way

The design follows the "progressive overload" idea from the plasticity
literature: the brain adapts when there is a sustained mismatch between demand
and current capacity, so a drill that never gets harder stops producing benefit.

- [Lövdén et al. 2010](https://www.semanticscholar.org/paper/A-theoretical-framework-for-the-study-of-adult-L%C3%B6vd%C3%A9n-B%C3%A4ckman/e5f2589e424ddee4cd4bb5bfb441c2e1f028481d) — the demand/capacity mismatch framework
- [Jaeggi et al. 2008](https://www.pnas.org/doi/10.1073/pnas.0801268105) — adaptive training, dose-dependent gains
- [Rebok et al. 2014](https://agsjournals.onlinelibrary.wiley.com/doi/abs/10.1111/jgs.12607) — ACTIVE trial, benefits at 10 years
- [Thompson et al. 2013](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0063614) — the sceptical counterweight

**Honest caveat:** whether gains transfer beyond the trained skills is still
debated. What is reliable is that you improve at what you train, and that
consistency beats intensity. Short daily sessions win.

## Accessibility

The Stroop palette was chosen by maximising the minimum perceptual (OKLab)
distance between all 28 colour pairs, with a chroma floor so each stays
recognisable. The worst pair sits at ΔE 16.5 (11.9 simulated for red-green
colour blindness); the naïve palette it replaced had pairs as close as 11.4 —
and 3.6 under colour-blind simulation. A colour key is shown before each drill
and can be reopened mid-drill, which pauses the clock.

## Repository layout

```
index.html          the entire web app — inline CSS and JS, no dependencies
android/            Gradle-free APK build (aapt2 → javac → d8 → apksigner)
android/artwork/    launcher icon sources
```

The Android build copies `index.html` into the APK on every run, so the web app
stays the single source of truth.
