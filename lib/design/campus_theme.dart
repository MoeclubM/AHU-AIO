import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:prism_ui/prism_ui.dart' as prism;

import '../miuix/miuix_theme.dart';
import '../theme_manager.dart';

/// GetX 和平台插件共用同一 Navigator，切换外观不能重建路由或登录状态。
class CampusTheme extends StatefulWidget {
  const CampusTheme({
    super.key,
    required this.mode,
    required this.seed,
    required this.child,
    required this.amoled,
    required this.glass,
  });

  final UiMode mode;
  final Color seed;
  final Widget child;
  final bool amoled;
  final bool glass;

  @override
  State<CampusTheme> createState() => _CampusThemeState();
}

class _CampusThemeState extends State<CampusTheme> {
  final _navigator = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _navigator, child: widget.child);
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    switch (widget.mode) {
      case UiMode.prism:
        final size = MediaQuery.sizeOf(context);
        final glassEnabled =
            widget.glass && !MediaQuery.disableAnimationsOf(context);
        final themed = prism.ViewScope(
          size: size,
          isMobile: size.width < 600,
          child: prism.Theme(
            data: prismData(widget.seed, brightness, widget.amoled),
            child: Builder(
              builder: (context) => prism.MeasureScope(
                measure: prism.Measure.of(
                  context,
                  MediaQuery.textScalerOf(context).scale(14) / 14,
                ),
                child: prism.LiquidGlassScope(
                  enabled: glassEnabled,
                  quality: prism.LiquidGlassQuality.standard,
                  child: prism.LiquidGlassHost(
                    enabled: glassEnabled,
                    child: prism.SurfaceScope(
                      level: prism.SurfaceLevel.page,
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        if (defaultTargetPlatform != TargetPlatform.android) return themed;
        final icons = dark ? Brightness.light : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: icons,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: icons,
            // Preserve Android's contrast scrim for three-button navigation.
            systemNavigationBarContrastEnforced: true,
          ),
          sized: false,
          child: themed,
        );
      case UiMode.miuix:
        final colors = mx.miuixColorsFromSeed(seed: widget.seed, dark: dark);
        final weight = MediaQuery.boldTextOf(context) ? 100 : 0;
        return mx.MiuixTheme(
          data: dark
              ? mx.MiuixThemeData.dark(
                  colors: colors,
                  fontWeightAdjustment: weight,
                )
              : mx.MiuixThemeData.light(
                  colors: colors,
                  fontWeightAdjustment: weight,
                ),
          child: MiuixTheme(
            data: MiuixThemeData.of(
              brightness,
              lightColors: miuixColorsFromSeed(seed: widget.seed, dark: false),
              darkColors: widget.amoled
                  ? amoledColorScheme(keyColor: widget.seed)
                  : miuixColorsFromSeed(seed: widget.seed, dark: true),
              isDynamic: true,
            ),
            child: child,
          ),
        );
    }
  }
}

prism.ThemeData prismData(Color seed, Brightness brightness, bool amoled) {
  final scheme = prism.seededColorScheme(
    seedColor: seed,
    brightness: brightness,
    style: prism.ColorStyle.vivid,
  );
  return prism.ThemeData(
    colorScheme: prism.ColorSchemeExtension(scheme).toPureBlack(amoled),
  );
}

/// 旧业务页通过 Theme.of 读取语义色，桥接到 Prism 的同一套色值。
ThemeData prismBridge(Color seed, Brightness brightness, bool amoled) {
  final data = prismData(seed, brightness, amoled);
  final c = data.colorScheme;
  return ThemeData(
    brightness: brightness,
    scaffoldBackgroundColor: data.scaffoldBackgroundColor,
    splashFactory: NoSplash.splashFactory,
    colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: brightness)
        .copyWith(
          primary: c.primary,
          onPrimary: c.onPrimary,
          primaryContainer: c.primaryContainer,
          onPrimaryContainer: c.onPrimaryContainer,
          secondary: c.secondary,
          secondaryContainer: c.secondaryContainer,
          onSecondaryContainer: c.onSecondaryContainer,
          surface: c.surface,
          onSurface: c.onSurface,
          onSurfaceVariant: c.onSurfaceVariant,
          surfaceContainer: c.surfaceContainer,
          surfaceContainerLowest: c.surfaceContainerLowest,
          surfaceContainerLow: c.surfaceContainerLow,
          surfaceContainerHigh: c.surfaceContainerHigh,
          surfaceContainerHighest: c.surfaceContainerHighest,
          outline: c.outline,
          outlineVariant: c.outlineVariant,
          error: c.error,
          onError: c.onError,
        ),
  );
}

class CampusStrings extends LocalizationsDelegate<prism.UiLocalizations> {
  const CampusStrings();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<prism.UiLocalizations> load(Locale locale) =>
      SynchronousFuture(_Strings(locale.languageCode == 'zh'));
  @override
  bool shouldReload(CampusStrings old) => false;
}

class _Strings implements prism.UiLocalizations {
  const _Strings(this.zh);
  final bool zh;
  @override
  String get back => zh ? '返回' : 'Back';
  @override
  String get cancel => zh ? '取消' : 'Cancel';
  @override
  String get clearSearch => zh ? '清空搜索' : 'Clear search';
  @override
  String get close => zh ? '关闭' : 'Close';
  @override
  String get copy => zh ? '复制' : 'Copy';
  @override
  String get cut => zh ? '剪切' : 'Cut';
  @override
  String get dialog => zh ? '对话框' : 'Dialog';
  @override
  String get hidePassword => zh ? '隐藏密码' : 'Hide password';
  @override
  String get more => zh ? '更多' : 'More';
  @override
  String get noSearchResults => zh ? '无搜索结果' : 'No results';
  @override
  String get paste => zh ? '粘贴' : 'Paste';
  @override
  String get reset => zh ? '重置' : 'Reset';
  @override
  String get select => zh ? '选择' : 'Select';
  @override
  String get search => zh ? '搜索' : 'Search';
  @override
  String get selectAll => zh ? '全选' : 'Select all';
  @override
  String get showLess => zh ? '收起' : 'Show less';
  @override
  String get showMore => zh ? '展开' : 'Show more';
  @override
  String get showPassword => zh ? '显示密码' : 'Show password';
  @override
  String get sort => zh ? '排序' : 'Sort';
  @override
  String get submit => zh ? '提交' : 'Submit';
}
