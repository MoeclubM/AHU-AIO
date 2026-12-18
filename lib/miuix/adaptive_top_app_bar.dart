import 'package:flutter/material.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../theme_manager.dart';
import 'miuix_kit.dart';
import 'miuix_theme.dart';

/// 自适应应用顶栏。
///
/// Prism 使用原生 AppBar；Miuix 使用自己的顶栏与按压反馈。
class AdaptiveTopAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AdaptiveTopAppBar({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.centerTitle,
    this.bottom,
    this.toolbarHeight,
  });

  final Widget title;
  final Widget? leading;
  final List<Widget>? actions;
  final bool? centerTitle;
  final PreferredSizeWidget? bottom;
  final double? toolbarHeight;

  @override
  Size get preferredSize {
    if (!ThemeManager().isMiuix) {
      // 不指定高度时是框架默认（含 bottom 的偏好高度）。
      final double height = toolbarHeight ?? kToolbarHeight;
      return Size.fromHeight(height + (bottom?.preferredSize.height ?? 0.0));
    }
    return Size.fromHeight(
      (toolbarHeight ?? MiuixTopAppBarDefaults.smallTopAppBarCenterHeight) +
          (bottom?.preferredSize.height ?? 0.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ThemeManager().isPrism) {
      final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
      final size = MediaQuery.sizeOf(context);
      return prism.ViewScope(
        size: size,
        isMobile: size.width < 600,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height:
                  (toolbarHeight ?? kToolbarHeight) +
                  MediaQuery.paddingOf(context).top,
              child: prism.AppBar(
                toolbarHeight: toolbarHeight ?? kToolbarHeight,
                title: title,
                leading:
                    leading ??
                    (canPop
                        ? prism.IconButton(
                            onPressed: () => Navigator.maybePop(context),
                            icon: const Icon(Icons.arrow_back_ios_new_rounded),
                            tooltip: MaterialLocalizations.of(context)
                                .backButtonTooltip,
                          )
                        : null),
                centerTitle: centerTitle ?? true,
                actions: actions ?? const [],
              ),
            ),
            ?bottom,
          ],
        ),
      );
    }

    // Miuix 的导航图标不自动推导，这里按可返回性补一个自绘返回箭头。
    Widget? navigationIcon = leading;
    if (navigationIcon == null) {
      final NavigatorState? navigator = Navigator.maybeOf(context);
      if (navigator != null && navigator.canPop()) {
        navigationIcon = Tooltip(
          message: MaterialLocalizations.of(context).backButtonTooltip,
          child: MiuixIconButton(
            icon: MiuixIcons.arrowBack(),
            onPressed: () => Navigator.maybePop(context),
          ),
        );
      }
    }

    return MiuixTopAppBar(
      title: title,
      navigationIcon: navigationIcon,
      actions: actions ?? const <Widget>[],
      bottom: bottom,
      height:
          toolbarHeight ?? MiuixTopAppBarDefaults.smallTopAppBarCenterHeight,
    );
  }
}
