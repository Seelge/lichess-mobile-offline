import 'package:lichess_mobile/src/model/settings/board_preferences.dart';

/// Board preferences that always use the standard brown board.
///
/// On Android 12+ the Lichess app stores a board theme that follows the wallpaper on first launch,
/// and this app has no setting to change it.
class SimpleBoardPreferences() extends BoardPreferences {
  @override
  BoardPrefs build() => super.build().copyWith(boardTheme: .brown);
}
