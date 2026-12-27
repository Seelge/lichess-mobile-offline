import 'dart:async';

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/game/game_board_params.dart';
import 'package:lichess_mobile/src/model/game/offline_computer_game.dart';
import 'package:lichess_mobile/src/model/offline_computer/offline_computer_game_controller.dart';
import 'package:lichess_mobile/src/simple/simple_l10n.dart';
import 'package:lichess_mobile/src/utils/focus_detector.dart';
import 'package:lichess_mobile/src/utils/immersive_mode.dart';
import 'package:lichess_mobile/src/view/game/status_l10n.dart';
import 'package:lichess_mobile/src/widgets/game_layout.dart';
import 'package:material_ui/material_ui.dart';

const _kButtonHeight = 56.0;
const _kButtonSpacing = 8.0;

/// The board, a status line, and the few buttons needed to play against the computer.
class const SimpleGameScreen({required final VoidCallback onNewGame, super.key})
    extends ConsumerStatefulWidget {
  @override
  ConsumerState<SimpleGameScreen> createState() => _SimpleGameScreenState();
}

class _SimpleGameScreenState() extends ConsumerState<SimpleGameScreen> {
  OfflineComputerGameController get _controller =>
      ref.read(offlineComputerGameControllerProvider.notifier);

  Future<void> _confirmNewGame() async {
    final game = ref.read(offlineComputerGameControllerProvider).game;
    if (game.playable && game.steps.length > 1) {
      final l10n = SimpleL10n.of(context);
      final confirmed = await _confirm(
        title: l10n.newGame,
        content: l10n.newGameExplanation,
        yes: l10n.yes,
        no: l10n.no,
      );
      if (!confirmed || !mounted) return;
    }
    widget.onNewGame();
  }

  Future<void> _offerDraw() async {
    final l10n = SimpleL10n.of(context);
    final confirmed = await _confirm(
      title: l10n.drawQuestion,
      content: l10n.drawExplanation,
      yes: l10n.draw,
      no: l10n.playOn,
    );
    if (confirmed && mounted) _controller.claimThreefoldDraw();
  }

  Future<bool> _confirm({
    required String title,
    required String content,
    required String yes,
    required String no,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _ConfirmDialog(title: title, content: content, yes: yes, no: no),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      offlineComputerGameControllerProvider.select(
        // Only on the player's turn: the computer would move on while the question is shown.
        (s) =>
            s.game.playable && s.game.isThreefoldRepetition == true && s.turn == s.game.playerSide,
      ),
      (_, canClaimDraw) {
        if (canClaimDraw) _offerDraw();
      },
    );

    final l10n = SimpleL10n.of(context);
    final gameState = ref.watch(offlineComputerGameControllerProvider);
    // Not read in the callbacks below, which may be called after this widget is disposed.
    final controller = _controller;
    final game = gameState.game;
    final isPlayerTurn =
        game.playable && gameState.turn == game.playerSide && !gameState.isEngineThinking;
    final hintArrow = _hintArrow(gameState);

    return Scaffold(
      body: SafeArea(
        child: WakelockWidget(
          child: FocusDetector(
            onFocusGained: controller.resumeAnalysis,
            onFocusLost: controller.suspendAnalysis,
            child: GameLayout(
              orientation: game.playerSide,
              boardSettingsOverrides: const BoardSettingsOverrides(enablePremoves: false),
              boardParams: GameBoardParams.interactive(
                variant: game.meta.variant,
                position: gameState.currentPosition,
                playerSide: !isPlayerTurn
                    ? .none
                    : game.playerSide == .white
                    ? .white
                    : .black,
                lastMove: gameState.lastMove,
                onMove: (move, {viaDragAndDrop}) => controller.makeMove(move),
              ),
              shapes: hintArrow != null ? ISet({hintArrow}) : null,
              topTable: _Status(gameState: gameState),
              bottomTableFlex: 0,
              userActionsBar: Padding(
                padding: const EdgeInsets.all(_kButtonSpacing),
                child: SizedBox(
                  height: 2 * _kButtonHeight + _kButtonSpacing,
                  child: game.playable
                      ? Column(
                          spacing: _kButtonSpacing,
                          children: [
                            Row(
                              spacing: _kButtonSpacing,
                              children: [
                                _GameButton(
                                  icon: Icons.undo,
                                  label: l10n.takeback,
                                  onPressed: _canTakeback(gameState) ? controller.takeback : null,
                                ),
                                _GameButton(
                                  icon: Icons.lightbulb_outline,
                                  label: l10n.hint,
                                  onPressed: isPlayerTurn && !gameState.isLoadingHint
                                      ? controller.hint
                                      : null,
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                _GameButton(
                                  icon: Icons.add,
                                  label: l10n.newGame,
                                  onPressed: _confirmNewGame,
                                ),
                              ],
                            ),
                          ],
                        )
                      : FilledButton(
                          onPressed: _confirmNewGame,
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(80)),
                          child: FittedBox(
                            child: Text(l10n.newGame, style: const TextStyle(fontSize: 28)),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Whether the player has made a move to take back, and not only the computer.
  bool _canTakeback(OfflineComputerGameState gameState) =>
      gameState.canTakeback &&
      gameState.game.steps.length > (gameState.game.playerSide == .white ? 1 : 2);

  /// Shows the whole suggested move, where the Lichess app only marks the piece to move.
  Arrow? _hintArrow(OfflineComputerGameState gameState) {
    final move = gameState.hintMove;
    if (move is! NormalMove) return null;
    final NormalMove(:from, :to) = move;

    // Castling may be given as the king taking its own rook: point to where the king ends up.
    final board = gameState.currentPosition.board;
    final isKingTakesRook = board.roleAt(from) == .king && board.sideAt(from) == board.sideAt(to);
    final dest = isKingTakesRook
        ? Square.fromCoords(to.file > from.file ? File.g : File.c, from.rank)
        : to;

    // Blue stands out from the brown board, the pieces and the green of the last move.
    return Arrow(color: const Color(0xE60066CC), orig: from, dest: dest);
  }
}

/// Says whose turn it is, or how the game ended.
class const _Status({required final OfflineComputerGameState gameState}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = SimpleL10n.of(context);
    final game = gameState.game;
    final String title;
    final String subtitle;
    if (game.playable) {
      title = gameState.turn != game.playerSide
          ? l10n.computerThinking
          : gameState.currentPosition.isCheck
          ? l10n.yourTurnInCheck
          : l10n.yourTurn;
      subtitle = switch (game.opponentSpec) {
        StockfishOpponentSpec(:final level) => '${l10n.level} ${l10n.levelNumber(level.level)}',
        final opponent => opponent.displayName,
      };
    } else {
      title = switch (game.winner) {
        null => l10n.draw,
        final winner when winner == game.playerSide => l10n.won,
        _ => l10n.lost,
      };
      // The reason only: the title already says that it is a draw.
      subtitle = game.status == .draw
          ? game.lastPosition.isInsufficientMaterial
                ? l10n.insufficientMaterial
                : l10n.threefoldRepetition
          : gameStatusL10n(
              context,
              variant: game.meta.variant,
              status: game.status,
              lastPosition: game.lastPosition,
              winner: game.winner,
            );
    }

    // Fixed heights, so that a large system font cannot push the board or the buttons off screen.
    return Semantics(
      liveRegion: true,
      child: Column(
        mainAxisSize: .min,
        children: [
          SizedBox(
            height: 36,
            child: FittedBox(
              fit: .scaleDown,
              child: Text(title, style: const TextStyle(fontSize: 26, fontWeight: .bold)),
            ),
          ),
          SizedBox(
            height: 24,
            child: FittedBox(
              fit: .scaleDown,
              child: Text(subtitle, style: const TextStyle(fontSize: 17)),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the large buttons below the board.
class const _GameButton({
  required final IconData icon,
  required final String label,
  required final VoidCallback? onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: FilledButton.tonal(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          fixedSize: const Size.fromHeight(_kButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: const RoundedRectangleBorder(borderRadius: .all(.circular(16))),
        ),
        child: FittedBox(
          child: Row(
            spacing: 8,
            children: [
              Icon(icon, size: 28),
              Text(label, style: const TextStyle(fontSize: 20)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A question with two large buttons.
class const _ConfirmDialog({
  required final String title,
  required final String content,
  required final String yes,
  required final String no,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        spacing: 12,
        children: [
          Text(content, style: const TextStyle(fontSize: 20)),
          const SizedBox(height: 4),
          for (final (label, value) in [(yes, true), (no, false)])
            FilledButton.tonal(
              onPressed: () => Navigator.of(context).pop(value),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
              child: Text(label, style: const TextStyle(fontSize: 22)),
            ),
        ],
      ),
    );
  }
}
