import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:dynamic_color/dynamic_color.dart';

import 'dart:io';

import 'theme_manager.dart';
import 'design/campus_theme.dart';
import 'design/campus_scaffold.dart';
import 'auth/auth_manager.dart';
import 'miuix/liquid_glass_layer.dart';
import 'miuix/miuix_theme.dart';
import 'main_layout_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isAndroid) {
    WebViewPlatform.instance = AndroidWebViewPlatform();
  }

  final themeManager = ThemeManager();
  await themeManager.loadThemeMode();
  await AuthManager().loadConfig();
  // 预加载液态玻璃着色器，避免底栏首帧缺少边缘高光。
  if (themeManager.isMiuix) await preloadLiquidGlassShaders();

  runApp(MyApp(themeManager: themeManager));
}

class MyApp extends StatelessWidget {
  final ThemeManager themeManager;

  const MyApp({super.key, required this.themeManager});

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        return AnimatedBuilder(
          animation: themeManager,
          builder: (context, child) {
            final Color effectiveKeyColor =
                (themeManager.colorMode == ColorMode.monet &&
                    lightDynamic != null)
                ? lightDynamic.primary
                : themeManager.keyColor;

            final prismDarkSeed = themeManager.colorMode == ColorMode.monet
                ? darkDynamic?.primary ?? effectiveKeyColor
                : effectiveKeyColor;

            final ThemeData light;
            final ThemeData dark;
            if (themeManager.isPrism) {
              light = prismBridge(effectiveKeyColor, Brightness.light, false);
              dark = prismBridge(
                prismDarkSeed,
                Brightness.dark,
                themeManager.isAmoled,
              );
            } else {
              light = miuixLightTheme(keyColor: effectiveKeyColor);
              dark = themeManager.isAmoled
                  ? miuixAmoledTheme(keyColor: effectiveKeyColor)
                  : miuixDarkTheme(keyColor: effectiveKeyColor);
            }

            // 预测性返回手势（仅 Android 生效），与全局界面缩放一起在根部应用。
            final ThemeData effectiveLight = withPredictiveBack(
              light,
              themeManager.predictiveBack,
            );
            final ThemeData effectiveDark = withPredictiveBack(
              dark,
              themeManager.predictiveBack,
            );

            return GetMaterialApp(
              title: 'AHU AIO',
              debugShowCheckedModeBanner: false,
              localizationsDelegates: const [
                CampusStrings(),
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
              theme: effectiveLight,
              darkTheme: effectiveDark,
              themeMode: themeManager.themeModeEnum,
              builder: (context, child) {
                final mediaQuery = MediaQuery.of(context);
                // 界面缩放：在系统文字缩放之上叠加用户设置的比例。
                return MediaQuery(
                  data: mediaQuery.copyWith(
                    textScaler: CampusTextScaler(
                      mediaQuery.textScaler,
                      themeManager.uiScale,
                    ),
                  ),
                  child: CampusTheme(
                    mode: themeManager.uiMode,
                    seed:
                        themeManager.isPrism &&
                            Theme.of(context).brightness == Brightness.dark
                        ? prismDarkSeed
                        : effectiveKeyColor,
                    amoled: themeManager.isAmoled,
                    glass: themeManager.prismGlass,
                    child: child ?? const SizedBox.shrink(),
                  ),
                );
              },
              home: const MainLayoutScreen(),
            );
          },
        );
      },
    );
  }
}
