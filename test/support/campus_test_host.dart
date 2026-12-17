import 'package:ahu_aio/design/campus_theme.dart';
import 'package:ahu_aio/miuix/miuix_theme.dart';
import 'package:ahu_aio/theme_manager.dart';
import 'package:flutter/material.dart';

Widget host(Widget child, {double scale = 1.0}) {
  final tm = ThemeManager();
  return ListenableBuilder(
    listenable: tm,
    builder: (_, _) => MaterialApp(
      localizationsDelegates: const [CampusStrings()],
      theme: switch (tm.uiMode) {
        UiMode.prism => prismBridge(tm.keyColor, Brightness.light, false),
        UiMode.material3 => material3LightTheme(),
        UiMode.miuix => miuixLightTheme(),
      },
      builder: (context, navigator) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: CampusTheme(
          mode: tm.uiMode,
          seed: tm.keyColor,
          amoled: false,
          glass: tm.prismGlass,
          child: navigator!,
        ),
      ),
      home: child,
    ),
  );
}
