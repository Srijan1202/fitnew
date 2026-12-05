# Beta 6.9 plan — Motion and polish

**Status:** RELEASED (2026-12-03). GO came on 2026-12-02, when the owner took every recommendation:

| # | Answer |
|---|---|
| Q1 | **Patch 2 on 6.7** (+40); the package updates stay a separate full APK. |
| Q2 | Confetti for **records, badges and streak milestones** only. |
| Q3 | Haptics **follow the phone**, with no FITOS switch. |
| Q4 | **Subtle.** |

**Built (2026-12-03), on phase-19, one commit per step:**

| Step | Commit |
|---|---|
| FitMotion + Motion rules | 1d1826d |
| M3 + M4 switch fade, page transitions | c42694b |
| M1 + M2 count-ups and fills | ba24991 |
| M5 staggered entrance | 1c70a4f |
| M6 + M7 pops, haptics, confetti | c860cb6 |
| M8 loading shapes | 1e9e495 |
| M9 press-in, calmer boxes | 496c7c1 |
| M10 server (core, contract, API; no migration) | 933bdfb |
| M10 app row | e0949d2 |

**Released (2026-12-03)** on the owner's go:
- API cfa619c on api.tryfitos.me (no migration; snapshot fitos-beta-pre-cfa619c-20261203-2337).
- Shorebird Patch 2 on 1.0.0-beta.6.7+40, from cfa619c, on the stable track.
- Website post "Beta 6.9 — Motion" (fitos-website 83b0736), with no announcement.

Still to do: the S24 check. main isn't merged yet.

**Asked by the owner (2026-12-02):** "6.9 animations all", meaning all ten suggestions made after the 6.8 walk-through.

**Where the app is today:** almost no motion.
- `AnimatedSwitcher` is in 0 files, `AnimatedContainer` in 1, `Hero` in 3, `TweenAnimationBuilder` in 2 and `AnimationController` in 1.
- Haptics are in 2 files.
- 33 files show a bare `CircularProgressIndicator` while loading.
- Only the exercise demo respects the phone's "remove animations" setting.

## 1. Rules for all motion

- **One set of timings,** in a new `FitMotion` (`core/theme/motion.dart`):
  - `quick` is 150 ms, for taps and ticks;
  - `standard` is 250 ms, for switches and fades;
  - `emphasis` is 400 ms, for fills and count-ups.
  - Curves are `easeOutCubic` to arrive and `easeInCubic` to leave.
  - A screen never builds its own `Duration(...)`.
- **Subtle by default.** Moves are at most 8 px, fades are short, and nothing bounces past where it ends, except Q4 if the owner picks "lively".
- **Reduced motion.** When the phone's "Remove animations" is on (`MediaQuery.disableAnimations`), every `FitMotion` duration is zero and every effect is skipped. Numbers, rings and pages simply appear.
- **Nothing loops forever.** Shimmer stops after 8 s and the flame flickers 3 times. This keeps the battery calm and lets `pumpAndSettle` finish in tests.
- **Only Dart.** There is no new package (a dependency would force a full APK) and no new icon (`patch-icon-font`). Confetti and shimmer are drawn by hand with `CustomPainter`.
- `docs/UI-RULES.md` gets a **Motion** section with these rules.

## 2. What moves (M1–M10)

| # | What | Where |
|---|---|---|
| M1 | **Numbers count up** to their value: from 0 on first view, from the old value on a change. They use fixed-width digits (`FontFeature.tabularFigures`) so the width doesn't jitter. A shared `FitCountUp`. | Streak ring count, kcal left and target, protein, water ml, trend weight, the session's sets done, board scores, the month in numbers |
| M2 | **Fills sweep** in from empty on first view and slide on a change. | Streak ring, water bar, macro bars, challenge and club-goal bars, Training volume bars, run plan progress |
| M3 | **The sliding switch.** The highlight in `FitModeSwitch` slides to the chosen half, and the content cross-fades with a 8 px shift towards the side you chose. | Home (Today · Progress · Recovery), Training (Gym · Running), Community (Feed · Boards · Clubs) and every other `FitModeSwitch` |
| M4 | **Page transitions.** A pushed page slides 30 px from the right while it fades in; going back reverses that. Tabs in the bottom bar fade through (old out, new in), with no slide. | `FitPageTransitions` (one place) and the tab shell |
| M5 | **Staggered entrance.** Blocks fade in and rise 8 px, 40 ms apart. Only on the first open of a screen in a session, never on a tab switch back or a refresh. | Home Today, Progress, the Feed's first 8 posts, History's first 8 sessions |
| M6 | **Small rewards.** A haptic follows the phone's own touch-feedback setting (Q3). | A logged set's tick pops (scale 1 → 1.15 → 1) with a light haptic. A record's star bursts with a medium haptic. A cheer's heart pops and sends out 6 small hearts. The streak flame flickers when the streak goes up. A podium's steps rise one by one. |
| M7 | **Confetti** (Q2): a short burst over the screen in the palette's colours, at most 1.2 s, and never twice for the same thing. | A new record, a new badge, a streak milestone (7, 30, 100 days) |
| M8 | **Loading placeholders.** Grey shapes like the content, with a soft sweep, instead of a spinner. A shared `FitSkeleton`. A button's own small spinner stays. | First load of Home, Feed, Boards, Clubs, History, Progress, Food, Exercise library |
| M9 | **Calmer surfaces.** Corners use only `FitRadius` small, medium and large (audit the one-off radii). Only the lead block glows. Glass palettes lose their last bare outlines. A tapped block presses in slightly (scale 0.98, `quick`). | `FitBlock`, `FitRow` and the screens found in the audit |
| M10 | **Reminder back-off says so.** When a reminder has been slowed, its row shows an amber mark and, for example, "Slowed to weekly: the last 6 went unanswered. It speeds up again when you train on a reminder day." | Notification settings |

## 3. Server

Only M10 needs the server.
- The notification plan response gains `backoff` per kind: `null`, `'every-2-days'` or `'weekly'`, with `ignored` (the count).
- It comes from the existing `ignoredInARow` in `packages/core/src/notify/planner.ts`.
- It needs no migration and no new table. Contracts and `openapi.json` are updated, and the API needs a deploy.

## 4. Tests and checks

- `FitMotion`: zero durations under reduced motion; a widget test per shared piece (`FitCountUp`, `FitSkeleton`, the confetti painter, the switch).
- Existing tests settle on finished animations. A test that reads a number straight after `pump()` gets a `settle`.
- Core: the back-off field at 0, 3 and 6 ignored, kept at the 100% branch gate.
- Look at every changed screen in Dark and Cobalt Light, at 360 px, at 200% text, and with "Remove animations" on.
- On the emulator, scroll Home and the Feed and look for jank (`flutter run --profile`, frame times under 16 ms on the Pixel 8 image).

## 5. Release

Everything in the app is Dart and uses no new icon or package, so 6.9 can be **Shorebird Patch 2 on 1.0.0-beta.6.7+40**, like 6.8. The API deploy is for M10.

The A7 package updates need a full APK. They stay a separate release.

## 6. Questions for the owner

| # | Question | Recommended |
|---|---|---|
| Q1 | Release as **Patch 2 on 6.7** (no reinstall), or wait and put 6.9 in the next full APK with the package updates? | Patch 2 |
| Q2 | Confetti: **records, badges and streak milestones only**; also every finished session; or none? | Records, badges, milestones |
| Q3 | Haptics: **on, following the phone's touch-feedback setting**; or also a FITOS switch in Settings; or none? | Follow the phone |
| Q4 | Feel: **subtle** (short, no overshoot) or **lively** (springy, a small bounce)? | Subtle |

## 7. Order of work (one commit each, pushed)

1. `FitMotion` and reduced motion, plus the Motion section in UI-RULES.
2. M3, the sliding switch, and M4, page transitions: the two everyone sees first.
3. M1 and M2, count-ups and fills.
4. M5, the staggered entrance.
5. M6 and M7, rewards, haptics and confetti.
6. M8, loading placeholders.
7. M9, calmer surfaces.
8. M10: core and API, then the app row.
9. Checks (§4), screenshots, the full app, core and API suites, then the release on the owner's go.

## 8. Not in 6.9

- No new screens or features, and no palette changes.
- No sound.
- No Lottie or Rive files (packages, so a full APK).
- The A7 package updates.
