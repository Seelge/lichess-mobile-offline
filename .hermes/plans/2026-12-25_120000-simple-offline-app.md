# Simple Offline Chess: Implementation Plan

**Goal:** A very simple app variant: open the app, tap a difficulty, play the computer.
Nothing else on screen, no network use.

**Status:** Tasks 1-5 implemented on 2026-12-25; see `handoff.md` for the current state.

**Architecture:** A separate entry point, `lib/main_simple.dart`, boots a small app of our own with
two screens. It reuses the upstream game controller, engine, board, storage, theme and sounds. The
Lichess UI stays in the repo untouched and is simply never shown.

---

## Why a separate entry point instead of hiding buttons

- Upstream already works this way: `main.dart`, `main_fdroid.dart` and `device_preview_main.dart`
  all call `bootstrapApp(...)`, which accepts an `app:` widget (`lib/src/bootstrap.dart`).
- Online features are spread over five tabs and many screens. Hiding them means many edits in files
  upstream changes often. Commits in the last 6 months: `offline_computer_game_screen.dart` 26,
  `home_tab_screen.dart` 23, `tab_scaffold.dart` 9, `bootstrap.dart` 3.
- `Application` (`lib/src/app.dart`) starts account, challenge, message, notification and broadcast
  services. Our own app widget never starts them.

Tradeoff: we own about two screens of UI. If upstream changes an API we use, we get a compile error
in our files rather than a merge conflict in theirs.

## What the player sees

The texts follow the phone language; the German ones are given here. Opening the app with an
unfinished game goes straight to the board.

**Start page:** level as a number (-2 to 12) with large down/up buttons, White or Black, "Spielen".
First run: level 1, White. After that the last choice is remembered. The level is fixed during a game.

**Game page:** a status line ("Du bist am Zug", "Computer überlegt …"), the board, and three large
buttons: Zug zurück, Tipp, Neue Partie. Neue Partie asks first. When the game ends, the status
line shows the result and only "Neue Partie" remains; the final position stays visible (no dialog
covers it).

Fixed settings: standard chess, no clock, `casual: true` (enables take back and hints). The game is
saved after every move.

## Files

New (cannot cause merge conflicts):
- `lib/main_simple.dart`: entry point, uses `FdroidLichessBinding` (its Firebase init is a no-op)
- `lib/src/simple/`: `simple_app`, `simple_home_screen` (resume and save), `simple_new_game_screen`,
  `simple_game_screen`, `offline_network` (network overrides), `simple_board_preferences`
  (brown board), `simple_l10n` (texts)
- `test/simple/`

Upstream files edited:
- `README.md`: section about this fork at the top
- `lib/src/bootstrap.dart`: optional `overrides` parameter
- `lib/src/model/offline_computer/offline_computer_game_controller.dart`: an engine move found for a
  previous game is dropped (upstream bug, 3 places)
- `lib/src/model/engine/opponent_level.dart`, `lib/src/view/offline_computer/opponent_settings.dart`
  and its test: levels -2 to 0
- `android/app/build.gradle.kts`: app ID, debug-key signing, no Crashlytics mapping upload
- `android/app/google-services.json` and the debug copy: `package_name`
- `strings.xml` (main, debug) and the new `values-b+de/app_name.xml`: app name
- `styles.xml` (values, values-v31): splash icon
- `drawable-anydpi/ic_launcher_foreground.xml`: knight icon
- `AndroidManifest.xml`: Crashlytics collection off

---

## Tasks

1. Offline guarantee: done
2. Start page: done
3. Game page: done
4. Resume and save: done
5. Entry point, app ID, name, icon, signing: done
6. Release build and device test, in airplane mode: start, play, hint, take back, kill the app
   mid-game, continue. See `handoff.md`.

### Every task
`dart format` and `flutter analyze` on touched files, plus the relevant tests.

---

## Merging upstream later
1. `git fetch upstream --tags`, then merge a release tag into this branch.
2. Expected conflict spots are only the edited files listed above.
3. Run code generation, analyze, `flutter test test/simple test/view/offline_computer`, rebuild.

## Risks
- **iPhone/iPad:** this plan covers Android. iOS needs a Mac, Apple signing, and separate work on the
  bundle ID and widget extension.
- **Leftover Android entries:** home screen widgets and "open with" entries for PGN files and Lichess
  links stay registered. They are harmless but visible. Removing them means more manifest edits.
- **Level feel:** can only be judged by playing.
