import 'package:lichess_mobile/src/binding/binding_fdroid.dart';
import 'package:lichess_mobile/src/bootstrap.dart';
import 'package:lichess_mobile/src/model/settings/board_preferences.dart';
import 'package:lichess_mobile/src/simple/offline_network.dart';
import 'package:lichess_mobile/src/simple/simple_app.dart';
import 'package:lichess_mobile/src/simple/simple_board_preferences.dart';

/// Entry point of "Chess", the offline app that only plays against the computer.
Future<void> main() {
  return bootstrapApp(
    FdroidLichessBinding.ensureInitialized,
    app: const SimpleApp(),
    overrides: [
      ...offlineNetworkOverrides,
      boardPreferencesProvider.overrideWith(SimpleBoardPreferences.new),
    ],
  );
}
