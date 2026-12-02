# FITOS UI rules

The rules every screen follows. Each line names where it lives in code, so a new screen uses the shared piece rather than restyling one. Gathered on 2026-12-01 (beta 6.7.1) from the emulator walk-through of every screen. They build on ADR-029 (glass blocks), ADR-046 (one header and canvas), ADR-047 and ADR-050 (themes) and ADR-066 (6.7).

## Structure

| Rule | How |
|---|---|
| **A tab** opens with its switch on top (Home: Today · Progress · Recovery; Training: Gym · Running; Community: Feed · Boards · Clubs). There is no app bar. | `FitModeSwitch` |
| **A page title** is sentence case in the top bar, in one style set in the theme. Never caps, never a second title in the body. | `appBarTheme.titleTextStyle` (`titleLarge`). Just `title: const Text('Send feedback')`. |
| **An item page** (a session, a day's log, a mess) may put a small caps context line above its name. | `title: Column(labelSmall context, titleMedium name)` |
| **Section labels** inside a page are small caps (`labelSmall`): ABOUT YOU, THIS WEEK. | `textTheme.labelSmall` |
| **The body** starts with content or one intro sentence. It never repeats the title as a large display heading. | |

## Surfaces

| Rule | How |
|---|---|
| **Every card** is a block on the glass palettes: a sheen, a hairline border, a soft shadow. A bare outline is the flat palette only. | `FitBlock` or `FitBlock.decoration()` |
| **The one card a screen leads with** may glow. | `FitBlock(glow: true)` |
| **A list of settings** is `FitGroup` of `FitRow`. The value ends right before the chevron on every row. A row you can't tap keeps the chevron's room. | `FitRow` |
| **Space between blocks** is `FitSpacing.md`. Text under a block starts at least `md` below it (the shadow needs room). Never two blocks touching. | `FitSpacing` |

## Colour

| Colour | Means | Never |
|---|---|---|
| **Accent** (palette) | What you can do, and what you chose: filled buttons, text buttons, chosen chips, selected switch halves, choice checks | done or good |
| **Pine** (green) | Done, on track, a record, a "Next:" time that's set | a choice or a selection |
| **Amber** | Needs a look: a missing weight, an inferred menu, a reminder. One small mark beside grey words, not a wall of amber text. | errors |
| **Oxide** (red) | Destructive: discard, delete, leave, remove. The confirm is a red filled button; the entry is red text. | warnings |
| **Ink / ink60 / ink35** | Words, quiet words, hints and chevrons | |

Colours are getters (`FitColors.accent`, …) read at build time. Never keep one in a `final` or `const`, or it keeps the first palette's colour.

## Controls

| Rule | How |
|---|---|
| **A chosen chip** is the accent with a white tick and Barlow. Never ink, never pine. | The theme's `chipTheme`. Don't set `selectedColor` or `labelStyle`. |
| **Outlined buttons** use the theme's colours (accent words, quiet border). Only size and shape may change. The Google sign-in button is the one ink exception. | `OutlinedButton.styleFrom(minimumSize: …)` |
| **A card's actions** sit on one line: two as buttons, the rest in ⋯. A card never ends in a stack of links. Destructive ones are red. One that isn't available yet is greyed, not hidden. | `FitActionRow`, `FitAction(onPressed: null)` |
| **A choice in a list** (sex, diet, mess) is marked with the accent check on the right. | `ChoiceList` / accent `Icons.check` |

## Words

| Rule | Example |
|---|---|
| **Dates** | "Mon 9 Nov", with the year only outside this year. Today and Yesterday where it reads better. `FitFormat.date`, `FitFormat.isoDate`. Never "2026-11-09" or "09.11.2026". |
| **Lengths of time** | "44 min", "1 h 05 min". `FitFormat.duration`. A running clock stays "4:37". |
| **Numbers** | Thousands with a comma: "2,893 kcal". `FitFormat.grouped`. The server's words do the same. |
| **Plural muscles** | "Quads are behind", "Not trained yet: Back, Quads and Calves." Group lists into one line rather than one line per item. |
| **Tone** | Short, plain, second person, no blame. Say what to do next. |

## Motion

Added in beta 6.9. The owner chose subtle motion.

| Rule | How |
|---|---|
| **One set of timings:** `quick` 150 ms (taps, ticks), `standard` 250 ms (switches, fades, pages), `emphasis` 400 ms (fills, count-ups). Arrive with `enter` (easeOutCubic), leave with `exit`. | `FitMotion`. Never a screen's own `Duration(...)`. |
| **Small moves:** at most 8 px, no bounce past the end. | `FitMotion.shift` |
| **Reduced motion:** with the phone's "Remove animations" on, everything appears without moving. | `FitMotion.of(context, …)` is zero |
| **Nothing loops forever.** A shimmer stops after 8 s; a flicker plays a few times. | |
| **Haptics** follow the phone's touch-feedback setting: light for a logged set, medium for a record or milestone, a tick for a switch. | `FitMotion.light()`, `.medium()`, `.tick()` |
| **Confetti** is only for a record, a new badge or a streak milestone, once each. | |
| **Numbers** that change count up, in fixed-width digits. | `FitCountUp` |
| **Loading** shows grey shapes like the content, not a spinner. A button keeps its small spinner. | `FitSkeleton` |

## Icons

A Shorebird patch can't add an icon the release didn't already use (the icon font is tree-shaken). In a patch, use only icons already in the release: `git grep -ho "Icons\.[a-z_]*" <release tag> -- apps/mobile/lib | sort -u`. Give one icon one meaning: the trophy is rewards and records; people are Community.

## Checking a change

- Look at it in Dark and in Cobalt Light, at 360 px and at 200 % text.
- Before calling it done, walk the screen on the emulator against this page.
