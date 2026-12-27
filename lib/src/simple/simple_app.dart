// ignore: deprecated_member_use
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoUiCompatibilityBridge;
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n_esperanto/l10n_esperanto.dart';
import 'package:lichess_mobile/l10n/l10n.dart';
import 'package:lichess_mobile/src/model/common/preloaded_data.dart';
import 'package:lichess_mobile/src/model/settings/board_preferences.dart';
import 'package:lichess_mobile/src/model/settings/general_preferences.dart';
import 'package:lichess_mobile/src/simple/simple_home_screen.dart';
import 'package:lichess_mobile/src/simple/simple_l10n.dart';
import 'package:lichess_mobile/src/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Root widget of the simple offline app.
///
/// Unlike `Application`, it starts none of the online services (account, challenges, messages,
/// notifications...). Like the Lichess app, it follows the language of the phone.
class const SimpleApp({super.key}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(preloadedDataProvider, (_, state) {
      if (state.hasValue || state.hasError) FlutterNativeSplash.remove();
    });

    final preloadedData = ref.watch(preloadedDataProvider);
    final generalPrefs = ref.watch(generalPreferencesProvider);
    final boardTheme = ref.watch(boardPreferencesProvider.select((prefs) => prefs.boardTheme));

    return MaterialApp(
      onGenerateTitle: (context) => SimpleL10n.of(context).appName,
      debugShowCheckedModeBanner: false,
      locale: generalPrefs.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
        MaterialLocalizationsEo.delegate,
        CupertinoLocalizationsEo.delegate,
      ],
      theme: makeAppTheme(
        context,
        themeMode: generalPrefs.themeMode,
        backgroundColor: generalPrefs.backgroundColor,
        backgroundImage: generalPrefs.backgroundImage,
        // Derive the colours from the board, not from the wallpaper.
        systemColors: false,
        boardTheme: boardTheme,
      ),
      // See `Application`: some packages still read the Flutter SDK themes.
      // ignore: deprecated_member_use
      builder: (context, child) => MaterialUiCompatibilityBridge(
        // ignore: deprecated_member_use
        child: CupertinoUiCompatibilityBridge(
          child: IconTheme(data: IconTheme.of(context), child: child!),
        ),
      ),
      home: switch (preloadedData) {
        AsyncData() => const SimpleHomeScreen(),
        AsyncError() => Builder(
          builder: (context) =>
              Scaffold(body: Center(child: Text(SimpleL10n.of(context).startError))),
        ),
        // The native splash screen is still shown.
        _ => const SizedBox.shrink(),
      },
    );
  }
}
