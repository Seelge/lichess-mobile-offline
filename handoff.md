# Handoff: "Chess" (simple offline app)

Last updated: 2026-12-27. Update this file before ending a session. **The remote repository is
public: keep personal details (people, devices, local paths) out of this file and the plan.**

**State:** the app is complete and runs on a current Android phone. `flutter analyze` is clean and
417 tests pass. The release APK (165 MB) supports 32-bit and 64-bit ARM phones and is built from the
current code. Checked on the phone: start, play, hint, second hint, level -2, brown board, German
texts, and, with the first build in airplane mode, take back and resuming after the app was killed.
The question after a threefold repetition was only checked in the tests.

Plan: `.hermes/plans/2026-12-25_120000-simple-offline-app.md`. Paths and devices on the development
PC: `handoff.local.md` (ignored by Git).

## Next steps

1. Test on the older, slow target phone:
   - Before installing: Android version (8.0 or newer), free storage (about 500 MB) and
     `adb shell getprop ro.product.cpu.abilist`.
   - Install the existing APK, no rebuild needed.
   - In airplane mode: start-up time, how long "Tipp" stays grey, smooth board, time for a computer
     move, take back, killing and resuming the app, texts at the phone's font size, sound.
   - If hints are too slow, look at `kPracticeUsableDepth` and `kPracticeMaxSearchTime` in
     `lib/src/model/engine/practice_analyser.dart`.
2. Commit only when the owner asks. The owner pushes manually.

## Build and test

- Run the build on its own, with nothing else running (it takes 5 to 20 minutes):
  `flutter build apk --release --target-platform android-arm,android-arm64 -t lib/main_simple.dart`
- Then install `build/app/outputs/flutter-apk/app-release.apk` with `adb install -r --user 0`.
- Checks: `flutter analyze`, then
  `flutter test test/simple test/view/offline_computer test/model/engine test/app_test.dart test/model/model_layer_test.dart`

## Decisions

| Topic | Decision |
|---|---|
| Approach | Separate entry point `lib/main_simple.dart`, minimal upstream edits, fork is never merged back |
| Difficulty | A number with large up/down buttons. Levels -2 to 12 (`StockfishLevel`); Lichess has 1 to 12. Levels -2, -1 and 0 have skill -20, -18 and -15, and are otherwise like level 1 |
| Level mid-game | Fixed. A change applies to the next game |
| Colour | Choice of White or Black, default White |
| Language | That of the phone, with the same languages as Lichess (English otherwise). `simple_l10n.dart` reuses the Lichess translations; German has its own wording only where that is easier to understand (e.g. "Unentschieden", not "Remis") |
| Opening with an unfinished game | Go straight to the board and continue |
| Game buttons | Zug zurück, Tipp, Neue Partie. No "Aufgeben": it was redundant |
| Hint | A blue arrow showing the whole move. It comes from full-strength Stockfish, whatever the level |
| Board colours | Always the standard brown; wallpaper colours are ignored |
| Name and icon | "Chess", and "Schach" on German phones (`res/values-b+de/app_name.xml`). Not translated further, because Android needs a file per language. Knight piece as icon, installed alongside Lichess under its own app ID |
| Distribution | Not distributed; installed manually via adb |

## Defaults

- First start at level 1, then remember the last level.
- White is only the first-run default; the last colour is remembered.
- "Neue Partie" asks for confirmation while a game is running.
- App ID `org.lichess.mobileV2.simple`.
- Icon: white knight on a plain dark background, drawn from the knight glyph in the Lichess icon font
  (`LichessIcons.chess_knight`, `lib/src/styles/lichess_icons.dart`).
- At the end of a game the status line shows the result; no dialog covers the final position.
- On threefold repetition the player chooses between a draw and playing on, but only on their turn.

## Signing

The release build is signed with the local Android debug key (`build.gradle.kts`), which is enough for
personal use. Back up `~/.android/debug.keystore` and never commit it. Updates must be signed with
the same key; otherwise the app must be uninstalled first, which deletes the saved game.

## Toolchain

- Flutter 3.50.3, Temurin JDK 21.0.13.1
- Android SDK: platforms 36 and 37.0, build-tools 36.0.0, NDK 28.2.13676358, platform-tools (adb)
- On Windows, Flutter's Linux, Windows and web targets are switched off in its config. With them on,
  `pub get` asks for Windows Developer Mode.

## What was built

- `lib/main_simple.dart`, `lib/src/simple/`, `test/simple/`; the plan lists every upstream file edited.
- Offline: HTTP and WebSocket factories always throw `SocketException`. The INTERNET permission stays
  in the manifest, because native libraries may crash without it.
- The game is saved after every move by `simple_home_screen.dart`.
- Upstream bug fixed in `offline_computer_game_controller.dart`: a computer move found for the
  previous game could be played in a new one. The test fails without the fix.
- Crashlytics collection and its mapping upload are off, so nothing goes to Lichess's Firebase.

## Known leftovers

- Lichess home screen widgets and "open with" entries (PGN files, lichess.org links) are still
  registered on Android. Removing them needs more manifest edits.
