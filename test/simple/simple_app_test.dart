import 'dart:convert';

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lichess_mobile/l10n/l10n.dart';
import 'package:lichess_mobile/src/model/game/game_status.dart';
import 'package:lichess_mobile/src/model/game/offline_computer_game.dart';
import 'package:lichess_mobile/src/model/offline_computer/offline_computer_game_controller.dart';
import 'package:lichess_mobile/src/model/offline_computer/offline_computer_game_preferences.dart';
import 'package:lichess_mobile/src/model/offline_computer/offline_computer_game_storage.dart';
import 'package:lichess_mobile/src/model/settings/board_preferences.dart';
import 'package:lichess_mobile/src/model/settings/preferences_storage.dart';
import 'package:lichess_mobile/src/network/http.dart';
import 'package:lichess_mobile/src/network/socket.dart';
import 'package:lichess_mobile/src/simple/offline_network.dart';
import 'package:lichess_mobile/src/simple/simple_app.dart';
import 'package:lichess_mobile/src/simple/simple_board_preferences.dart';
import 'package:material_ui/material_ui.dart';

import '../model/engine/fake_engine.dart';
import '../test_helpers.dart';
import '../test_provider_scope.dart';

/// Keeps the saved game in memory, as JSON to go through the same conversion as the real file.
class _MemoryStorage() implements OfflineComputerGameStorage {
  SavedOfflineComputerGame? saved;

  @override
  Ref get ref => throw UnimplementedError();

  @override
  Future<SavedOfflineComputerGame?> fetchGame() async => saved;

  @override
  Future<void> save(SavedOfflineComputerGame savedGame) async {
    saved = SavedOfflineComputerGame.fromJson(
      jsonDecode(jsonEncode(savedGame.toJson())) as Map<String, dynamic>,
    );
  }
}

Future<void> _pumpApp(
  WidgetTester tester,
  _MemoryStorage storage, {
  Size size = kTestSurfaceSize,
  double textScale = 1,
  Locale locale = const Locale('de'),
}) async {
  tester.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final app = await makeTestProviderScope(
    tester,
    key: UniqueKey(),
    surfaceSize: size,
    // What the first launch stores on Android 12+.
    defaultPreferences: {
      PrefCategory.board.storageKey: jsonEncode(
        BoardPrefs.defaults.copyWith(boardTheme: BoardTheme.system).toJson(),
      ),
    },
    overrides: {
      boardPreferencesProvider: boardPreferencesProvider.overrideWith(SimpleBoardPreferences.new),
      offlineComputerGameStorageProvider: offlineComputerGameStorageProvider.overrideWithValue(
        storage,
      ),
      httpClientFactoryProvider: httpClientFactoryProvider.overrideWithValue(
        const OfflineHttpClientFactory(),
      ),
      webSocketChannelFactoryProvider: webSocketChannelFactoryProvider.overrideWithValue(
        const OfflineWebSocketChannelFactory(),
      ),
    },
    child: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: const SimpleApp(),
      ),
    ),
  );
  await tester.pumpWidget(app);
  await _settle(tester);
}

/// Lets the engine answer and the hints load.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Unmounts the app, and lets the timers of the providers that outlive it run out.
Future<void> _closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

OfflineComputerGameState _gameState(WidgetTester tester) =>
    _container(tester).read(offlineComputerGameControllerProvider);

bool _isEnabled(WidgetTester tester, String label) => tester
    .widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    )
    .enabled;

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await _settle(tester);
}

Future<void> _play(WidgetTester tester, String from, String to, {Side side = Side.white}) async {
  await playMove(tester, from, to, orientation: side);
  await _settle(tester);
}

/// Ends the game as lost. The app has no button for it, but it is the shortest way to an end.
Future<void> _endGame(WidgetTester tester) async {
  _container(tester).read(offlineComputerGameControllerProvider.notifier).resign();
  await _settle(tester);
}

void main() {
  setUp(() => fakeEngine = LegalMoveEngine());

  testWidgets('starts at level 1 with White, and remembers the last choice', (tester) async {
    final storage = _MemoryStorage();
    await _pumpApp(tester, storage);

    expect(find.text('1'), findsOneWidget);
    for (final level in ['0', '\u200E-1', '\u200E-2', '\u200E-2']) {
      await tester.tap(find.byTooltip('Einfacher'), warnIfMissed: false);
      await tester.pump();
      expect(find.text(level), findsOneWidget);
    }

    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byTooltip('Schwieriger'));
      await tester.pump();
    }
    expect(find.text('4'), findsOneWidget);
    await _tap(tester, 'Spielen');

    expect(find.text('Stufe 4'), findsOneWidget);
    expect(find.text('Du bist am Zug'), findsOneWidget);
    final game = _gameState(tester).game;
    expect(game.playerSide, Side.white);
    expect(game.opponentSpec, const StockfishOpponentSpec(StockfishLevel.level4));

    final prefs = _container(tester).read(offlineComputerGamePreferencesProvider);
    expect(prefs.opponentSpec, const StockfishOpponentSpec(StockfishLevel.level4));
    expect(prefs.sideChoice, SideChoice.white);

    await _tap(tester, 'Neue Partie');
    expect(find.text('4'), findsOneWidget);
    await _closeApp(tester);
  });

  test('the added levels differ from level 1 only in skill, and are saved', () {
    const level1 = StockfishLevel.level1;
    for (final (number, skill) in const [(-2, -20), (-1, -18), (0, -15), (1, -12)]) {
      final level = StockfishLevel.fromLevel(number)!;
      expect(level.level, number);
      expect(level.skill, skill);
      expect(
        (level.multiPv, level.searchTime, level.threads),
        (level1.multiPv, level1.searchTime, level1.threads),
      );
      final spec = StockfishOpponentSpec(level);
      expect(OpponentSpec.fromJson(spec.toJson()), spec);
    }
    expect(StockfishLevel.level12.level, 12);
    expect(StockfishLevel.fromLevel(-3), isNull);
    expect(StockfishLevel.fromLevel(13), isNull);
  });

  testWidgets('a castling hint points to where the king goes', (tester) async {
    await _pumpApp(tester, _MemoryStorage());
    await _tap(tester, 'Spielen');
    final controller = _container(tester).read(offlineComputerGameControllerProvider.notifier);
    controller.startNewGame(
      opponentSpec: const StockfishOpponentSpec(StockfishLevel.level1),
      playerSide: Side.white,
      casual: true,
      practiceMode: false,
      initialFen: 'r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQkq - 0 1',
    );
    await _settle(tester);
    for (final (uci, dest) in const [
      ('e1h1', Square.g1),
      ('e1a1', Square.c1),
      ('e1g1', Square.g1),
    ]) {
      controller.state = controller.state.copyWith(hintMove: Move.parse(uci));
      await tester.pump();
      final arrow = tester.widget<Chessboard>(find.byType(Chessboard)).shapes.single as Arrow;
      expect((arrow.orig, arrow.dest), (Square.e1, dest), reason: uci);
    }
    await _closeApp(tester);
  });

  testWidgets('the board is brown even if the wallpaper colours were stored', (tester) async {
    await _pumpApp(tester, _MemoryStorage());
    await _tap(tester, 'Spielen');
    expect(_container(tester).read(boardPreferencesProvider).boardTheme, BoardTheme.brown);
    await _closeApp(tester);
  });

  // Lichess's own word for each language, and English for a language it does not have.
  for (final (locale, play, takeback) in const [
    (Locale('en'), 'Play', 'Takeback'),
    (Locale('fr'), 'Jouer', 'Annuler le coup'),
    (Locale('th'), 'Play', 'Takeback'),
  ]) {
    testWidgets('follows the phone language: $locale', (tester) async {
      await _pumpApp(tester, _MemoryStorage(), locale: locale);
      await _tap(tester, play);
      expect(find.text(takeback), findsOneWidget);
      await _closeApp(tester);
    });
  }

  testWidgets('works in every language of the Lichess app', (tester) async {
    final overflows = <String>[];
    final onError = FlutterError.onError;
    addTearDown(() => FlutterError.onError = onError);

    for (final locale in AppLocalizations.supportedLocales) {
      await _pumpApp(tester, _MemoryStorage(), size: const Size(360, 640), locale: locale);
      // [makeTestProviderScope] ignores overflows: fail on them here.
      FlutterError.onError = (details) => overflows.add('$locale: ${details.exceptionAsString()}');
      final l10n = lookupAppLocalizations(locale);
      await tester.ensureVisible(find.text(l10n.play));
      await _tap(tester, l10n.play);
      expect(Localizations.localeOf(tester.element(find.byType(Chessboard))), locale);
      await _play(tester, 'e2', 'e4');
      expect(_gameState(tester).game.steps, hasLength(3), reason: '$locale');
      await tester.tap(find.byIcon(Icons.add));
      await _settle(tester);
      await _tap(tester, l10n.no);
      await _endGame(tester);
      FlutterError.onError = onError;
      await _closeApp(tester);
    }
    expect(overflows, isEmpty);
  });

  testWidgets('the computer opens when playing Black', (tester) async {
    await _pumpApp(tester, _MemoryStorage());
    await _tap(tester, 'Schwarz');
    await _tap(tester, 'Spielen');

    final state = _gameState(tester);
    expect(state.game.playerSide, Side.black);
    expect(state.game.steps, hasLength(2));
    expect(tester.widget<Chessboard>(find.byType(Chessboard)).orientation, Side.black);
    expect(_isEnabled(tester, 'Zug zurück'), isFalse, reason: 'the player has not moved yet');
    await _closeApp(tester);
  });

  testWidgets('move, reply, hint and take back work without network', (tester) async {
    await _pumpApp(tester, _MemoryStorage());
    await _tap(tester, 'Spielen');

    await _play(tester, 'e2', 'e4');
    expect(_gameState(tester).game.steps, hasLength(3));
    expect(find.text('Du bist am Zug'), findsOneWidget);

    await _tap(tester, 'Tipp');
    final hint = _gameState(tester).hintMove! as NormalMove;
    final arrow = tester.widget<Chessboard>(find.byType(Chessboard)).shapes.single as Arrow;
    expect((arrow.orig, arrow.dest), (hint.from, hint.to));

    await _tap(tester, 'Zug zurück');
    expect(_gameState(tester).game.steps, hasLength(1));
    expect(boardHasPiece(tester, Square.e2, Piece.whitePawn), isTrue);
    await _closeApp(tester);
  });

  testWidgets('an unfinished game is continued when the app is opened again', (tester) async {
    final storage = _MemoryStorage();
    await _pumpApp(tester, storage);
    await _tap(tester, 'Spielen');
    expect(storage.saved, isNotNull, reason: 'a new game replaces the one saved before');
    await _play(tester, 'e2', 'e4');
    final fen = _gameState(tester).currentPosition.fen;
    expect(storage.saved!.game.lastPosition.fen, fen, reason: 'saved after each move');

    await _closeApp(tester);
    await _pumpApp(tester, storage);

    expect(find.text('Spielen'), findsNothing);
    expect(_gameState(tester).currentPosition.fen, fen);
    await _play(tester, 'd2', 'd4');
    expect(_gameState(tester).game.steps, hasLength(5));
    await _closeApp(tester);
  });

  testWidgets('a move the computer still owed is played after reopening', (tester) async {
    final storage = _MemoryStorage();
    await _pumpApp(tester, storage);
    await _tap(tester, 'Spielen');
    await _play(tester, 'e2', 'e4');
    final saved = storage.saved!;
    storage.saved = saved.copyWith(game: saved.game.copyWith(steps: saved.game.steps.removeLast()));

    await _closeApp(tester);
    await _pumpApp(tester, storage);
    expect(_gameState(tester).game.steps, hasLength(3));
    await _closeApp(tester);
  });

  testWidgets('a finished game shows the result and is not continued', (tester) async {
    final storage = _MemoryStorage();
    await _pumpApp(tester, storage);
    await _tap(tester, 'Spielen');
    await _play(tester, 'e2', 'e4');

    await _endGame(tester);
    expect(find.text('Du hast verloren'), findsOneWidget);
    expect(find.text('Zug zurück'), findsNothing);
    expect(storage.saved!.game.status, GameStatus.resign);

    await _closeApp(tester);
    await _pumpApp(tester, storage);
    expect(find.text('Spielen'), findsOneWidget);
    await _closeApp(tester);
  });

  testWidgets('after a threefold repetition the player may play on or take the draw', (
    tester,
  ) async {
    await _pumpApp(tester, _MemoryStorage());
    await _tap(tester, 'Spielen');
    await _play(tester, 'e2', 'e4');
    final controller = _container(tester).read(offlineComputerGameControllerProvider.notifier);
    Future<void> repeat() async {
      controller.state = controller.state.copyWith(
        game: controller.state.game.copyWith(isThreefoldRepetition: true),
      );
      await _settle(tester);
      expect(find.text('Unentschieden?'), findsOneWidget);
    }

    await repeat();
    await _tap(tester, 'Weiterspielen');
    expect(_gameState(tester).game.playable, isTrue);
    await _play(tester, 'd2', 'd4');
    expect(_gameState(tester).game.steps, hasLength(5));

    await repeat();
    await _tap(tester, 'Unentschieden');
    expect(find.text('Unentschieden'), findsOneWidget);
    expect(find.text('Dreifache Stellungswiederholung'), findsOneWidget);
    expect(find.textContaining('Remis'), findsNothing);
    expect(_gameState(tester).game.status, GameStatus.draw);
    await _closeApp(tester);
  });

  testWidgets('a new game asks first, and going back returns to the current one', (tester) async {
    await _pumpApp(tester, _MemoryStorage());
    await _tap(tester, 'Spielen');
    await _play(tester, 'e2', 'e4');
    final id = _gameState(tester).game.id;

    await _tap(tester, 'Neue Partie');
    await _tap(tester, 'Nein');
    expect(find.byType(Chessboard), findsOneWidget);

    await _tap(tester, 'Neue Partie');
    await _tap(tester, 'Ja');
    expect(find.byType(Chessboard), findsNothing);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(_gameState(tester).game.id, id);
    expect(_gameState(tester).game.steps, hasLength(3));

    await _tap(tester, 'Neue Partie');
    await _tap(tester, 'Ja');
    await _tap(tester, 'Spielen');
    expect(_gameState(tester).game.id, isNot(id));
    expect(_gameState(tester).game.steps, hasLength(1));
    await _closeApp(tester);
  });

  testWidgets('a move found for the previous game is not played in the new one', (tester) async {
    await _pumpApp(tester, _MemoryStorage());
    await _tap(tester, 'Schwarz');
    final controller = _container(tester).read(offlineComputerGameControllerProvider.notifier);
    void start(Side side) => controller.startNewGame(
      opponentSpec: const StockfishOpponentSpec(StockfishLevel.level1),
      playerSide: side,
      casual: true,
      practiceMode: false,
    );
    start(Side.black);
    expect(_gameState(tester).isEngineThinking, isTrue);
    start(Side.white);
    await _settle(tester);

    expect(_gameState(tester).game.steps, hasLength(1));
    await _closeApp(tester);
  });

  for (final (size, textScale) in const [
    (Size(360, 592), 1.0),
    (Size(360, 640), 2.0),
    (Size(412, 915), 2.0),
    (Size(1280, 800), 1.0),
  ]) {
    testWidgets('fits on $size with text scale $textScale', (tester) async {
      await _pumpApp(tester, _MemoryStorage(), size: size, textScale: textScale);
      // [makeTestProviderScope] ignores overflows: fail on them here.
      final overflows = <String>[];
      final onError = FlutterError.onError;
      FlutterError.onError = (details) => overflows.add(details.exceptionAsString());
      addTearDown(() => FlutterError.onError = onError);

      await tester.ensureVisible(find.text('Spielen'));
      await _tap(tester, 'Spielen');
      await _play(tester, 'e2', 'e4');
      for (final label in ['Zug zurück', 'Tipp', 'Neue Partie']) {
        final rect = tester.getRect(find.text(label));
        expect((Offset.zero & size).contains(rect.bottomRight), isTrue, reason: label);
      }
      await _tap(tester, 'Neue Partie');
      await _tap(tester, 'Nein');
      await _endGame(tester);
      expect(find.text('Du hast verloren'), findsOneWidget);

      FlutterError.onError = onError;
      expect(overflows, isEmpty);
      await _closeApp(tester);
    });
  }
}
