import 'package:dartchess/dartchess.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/game/offline_computer_game.dart';
import 'package:lichess_mobile/src/model/offline_computer/offline_computer_game_preferences.dart';
import 'package:lichess_mobile/src/model/settings/board_preferences.dart';
import 'package:lichess_mobile/src/simple/simple_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Page to choose the level and the colour, and start a game.
class const SimpleNewGameScreen({
  required final void Function(StockfishLevel level, Side side) onStart,
  super.key,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<SimpleNewGameScreen> createState() => _SimpleNewGameScreenState();
}

class _SimpleNewGameScreenState() extends ConsumerState<SimpleNewGameScreen> {
  late StockfishLevel _level;
  late Side _side;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(offlineComputerGamePreferencesProvider);
    final side = prefs.sideChoice.toSide();
    // This page always stores a side, so without one no game was started yet, and the level is
    // the default of the Lichess app rather than a choice of the player.
    _side = side ?? .white;
    _level = switch (prefs.opponentSpec) {
      StockfishOpponentSpec(:final level) when side != null => level,
      _ => .level1,
    };
  }

  void _changeLevel(int offset) {
    final level = StockfishLevel.fromLevel(_level.level + offset);
    if (level != null) setState(() => _level = level);
  }

  Future<void> _start() async {
    final (level, side) = (_level, _side);
    final prefs = ref.read(offlineComputerGamePreferencesProvider.notifier);
    widget.onStart(level, side);
    await prefs.setOpponent(StockfishOpponentSpec(level));
    await prefs.setSideChoice(SideChoice.fromSide(side));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SimpleL10n.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  Text(l10n.level, style: textTheme.headlineMedium, textAlign: .center),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _LevelButton(
                        icon: Icons.arrow_downward,
                        label: l10n.easier,
                        onPressed: _level == StockfishLevel.values.first
                            ? null
                            : () => _changeLevel(-1),
                      ),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: SizedBox(
                            height: 96,
                            child: FittedBox(
                              child: Text(
                                l10n.levelNumber(_level.level),
                                style: const TextStyle(fontWeight: .bold),
                              ),
                            ),
                          ),
                        ),
                      ),
                      _LevelButton(
                        icon: Icons.arrow_upward,
                        label: l10n.harder,
                        onPressed: _level == StockfishLevel.values.last
                            ? null
                            : () => _changeLevel(1),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  Text(l10n.side, style: textTheme.headlineMedium, textAlign: .center),
                  const SizedBox(height: 12),
                  Row(
                    spacing: 16,
                    children: [
                      for (final side in Side.values)
                        Expanded(
                          child: _SideButton(
                            side: side,
                            selected: side == _side,
                            onPressed: () => setState(() => _side = side),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 48),
                  FilledButton(
                    onPressed: _start,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(80),
                      textStyle: textTheme.headlineMedium,
                    ),
                    child: Text(l10n.play),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A large arrow button that changes the level by one.
class const _LevelButton({
  required final IconData icon,
  required final String label,
  required final VoidCallback? onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      onPressed: onPressed,
      tooltip: label,
      iconSize: 56,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(96),
        shape: const RoundedRectangleBorder(borderRadius: .all(.circular(20))),
      ),
      icon: Icon(icon),
    );
  }
}

/// A large button showing the king of [side].
class const _SideButton({
  required final Side side,
  required final bool selected,
  required final VoidCallback onPressed,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = SimpleL10n.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final pieceAssets = ref.watch(
      boardPreferencesProvider.select((prefs) => prefs.pieceSet.assets),
    );

    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.all(12),
          backgroundColor: selected ? colorScheme.secondaryContainer : null,
          foregroundColor: selected ? colorScheme.onSecondaryContainer : colorScheme.onSurface,
          side: BorderSide(
            color: selected ? colorScheme.primary : colorScheme.outlineVariant,
            width: selected ? 4 : 1,
          ),
          shape: const RoundedRectangleBorder(borderRadius: .all(.circular(20))),
        ),
        child: Column(
          children: [
            Image(
              image: pieceAssets[side == .white ? PieceKind.whiteKing : PieceKind.blackKing]!,
              width: 72,
              height: 72,
            ),
            const SizedBox(height: 4),
            FittedBox(
              child: Text(
                side == .white ? l10n.white : l10n.black,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
