import 'dart:async';

import 'package:dartchess/dartchess.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/game/offline_computer_game.dart';
import 'package:lichess_mobile/src/model/offline_computer/offline_computer_game_controller.dart';
import 'package:lichess_mobile/src/model/offline_computer/offline_computer_game_storage.dart';
import 'package:lichess_mobile/src/simple/simple_game_screen.dart';
import 'package:lichess_mobile/src/simple/simple_new_game_screen.dart';
import 'package:material_ui/material_ui.dart';

enum _Page() {
  loading,
  newGame,
  game,
}

/// Shows the unfinished game if there is one, and the new game page otherwise.
///
/// It also saves the game after every move, so that nothing is lost when the app is killed.
class const SimpleHomeScreen({super.key}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<SimpleHomeScreen> createState() => _SimpleHomeScreenState();
}

class _SimpleHomeScreenState() extends ConsumerState<SimpleHomeScreen> {
  _Page _page = .loading;

  /// Whether the controller holds a game that was started or restored, and not its initial state.
  bool _hasGame = false;

  /// The last save, which the next one waits for: two writes to the same file must not overlap.
  Future<void> _lastSave = Future.value();

  @override
  void initState() {
    super.initState();
    // Also keeps the game alive while the new game page is shown.
    ref.listenManual(offlineComputerGameControllerProvider, (previous, next) {
      if (previous == null || _isSameProgress(previous.game, next.game)) return;
      final storage = ref.read(offlineComputerGameStorageProvider);
      _lastSave = _lastSave.then((_) => storage.save(SavedOfflineComputerGame(game: next.game)));
    });
    _restoreGame();
  }

  /// Whether nothing worth saving changed: the engine evaluations are stored in the game too, and
  /// they change many times per second.
  bool _isSameProgress(OfflineComputerGame a, OfflineComputerGame b) =>
      a.id == b.id &&
      a.status == b.status &&
      a.steps.length == b.steps.length &&
      a.lastPosition == b.lastPosition;

  Future<void> _restoreGame() async {
    final savedGame = await ref.read(offlineComputerGameStorageProvider).fetchGame();
    if (!mounted) return;
    if (savedGame != null && savedGame.game.playable) {
      ref.read(offlineComputerGameControllerProvider.notifier).loadGame(savedGame);
      _showGame();
    } else {
      setState(() => _page = .newGame);
    }
  }

  void _showGame() {
    setState(() {
      _hasGame = true;
      _page = .game;
    });
  }

  void _startGame(StockfishLevel level, Side side) {
    ref
        .read(offlineComputerGameControllerProvider.notifier)
        .startNewGame(
          opponentSpec: StockfishOpponentSpec(level),
          playerSide: side,
          casual: true,
          practiceMode: false,
        );
    _showGame();
  }

  @override
  Widget build(BuildContext context) {
    return switch (_page) {
      .loading => const Scaffold(),
      .newGame => PopScope(
        // Going back leads to the current game, which is only replaced once a new one starts.
        canPop: !_hasGame,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _showGame();
        },
        child: SimpleNewGameScreen(onStart: _startGame),
      ),
      .game => SimpleGameScreen(onNewGame: () => setState(() => _page = .newGame)),
    };
  }
}
