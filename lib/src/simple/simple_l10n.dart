import 'package:flutter/widgets.dart';
import 'package:lichess_mobile/l10n/l10n.dart';

/// The texts of the simple app, in all the languages of the Lichess app.
///
/// They reuse the Lichess translations, so there is nothing to translate for this app. German has
/// its own wording, but only where that is easier to understand.
class const SimpleL10n._(final AppLocalizations _l10n, final bool _isGerman) {
  factory of(BuildContext context) => SimpleL10n._(
    AppLocalizations.of(context),
    Localizations.localeOf(context).languageCode == 'de',
  );

  /// The name for the list of recent apps. The name below the icon is in the Android resources
  /// (`app_name`).
  String get appName => _isGerman ? 'Schach' : 'Chess';

  String get level => _l10n.level;
  String get easier => _l10n.puzzleEasier;
  String get harder => _l10n.puzzleHarder;
  String get side => _l10n.side;
  String get white => _l10n.white;
  String get black => _l10n.black;
  String get play => _l10n.play;

  String get takeback => _isGerman ? 'Zug zurück' : _l10n.takeback;
  String get hint => _isGerman ? 'Tipp' : _l10n.getAHint;
  String get newGame => _l10n.mobileNewGame;

  String get newGameExplanation =>
      _isGerman ? 'Die aktuelle Partie wird dann beendet.' : _l10n.mobileAreYouSure;

  String get drawQuestion => _isGerman ? 'Unentschieden?' : _l10n.draw;
  String get drawExplanation => _isGerman
      ? 'Die gleiche Stellung ist dreimal vorgekommen. '
            'Möchtest du die Partie unentschieden beenden oder weiterspielen?'
      : _l10n.threefoldRepetition;
  String get playOn => _isGerman ? 'Weiterspielen' : _l10n.resume;

  String get yes => _l10n.yes;
  String get no => _l10n.no;

  String get computerThinking => _l10n.computerThinking;
  String get yourTurn => _l10n.yourTurn;

  /// Lichess has no translation of a plain "Check!": the board marks the king in any language.
  String get yourTurnInCheck => _isGerman ? 'Schach! Du bist am Zug' : _l10n.yourTurn;
  String get won => _l10n.congratsYouWon;
  String get lost => _isGerman ? 'Du hast verloren' : _l10n.defeat;
  String get draw => _isGerman ? 'Unentschieden' : _l10n.draw;
  String get threefoldRepetition => _l10n.threefoldRepetition;
  String get insufficientMaterial => _l10n.insufficientMaterial;

  String get startError =>
      _isGerman ? 'Die App konnte nicht gestartet werden.' : 'The app could not be started.';

  /// The number of a level. In right-to-left languages, the mark keeps the minus sign on the left.
  String levelNumber(int level) => level < 0 ? '\u200E$level' : '$level';
}
