import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:flutter_miuix/miuix.dart' as mx hide MiuixFontWeightAdjustment;

export 'design/adaptive_controls.dart';
export 'design/overlays.dart';
import 'miuix/miuix_components.dart';
import 'miuix/miuix_floating_bar.dart';
import 'theme_manager.dart';

/// 当前是否为 Miuix 风格。MD3 模式返回 false。
bool isMiuixUi() => ThemeManager().isMiuix;
bool isPrismUi() => ThemeManager().isPrism;

/// 内容页底部预留高度。
///
/// Miuix 悬浮底栏会盖住内容，需要为其（主栏 + 二级栏 + 官方底部间距）预留；
/// Miuix 贴底栏与 MD3 的贴底栏都由 Scaffold 自动避让，只需少量留白。
/// [withSubBar] 为 false 时只预留主底栏高度（如设置页这类没有二级栏的页面）。
double adaptiveBottomPadding(BuildContext context, {bool withSubBar = true}) {
  final tm = ThemeManager();
  final bool floating = tm.isMiuix && tm.enableBottomBarTransparent;
  if (!floating) return 16;
  final base =
      MiuixFloatingBarDefaults.bottomPadding(context) +
      MiuixFloatingBarDefaults.height +
      16;
  if (!withSubBar) return base;
  return base + MiuixFloatingBarDefaults.subBarHeight + 8;
}

/// 内容页统一内边距，底部自动适配当前风格的底栏高度。
EdgeInsets adaptivePagePadding(
  BuildContext context, {
  double horizontal = 16,
  double top = 16,
  double? bottom,
}) {
  return EdgeInsets.fromLTRB(
    horizontal,
    top,
    horizontal,
    bottom ?? adaptiveBottomPadding(context),
  );
}

/// 分组小标题：Miuix 用原生小标题，MD3 用标准 titleSmall。
class AdaptiveSectionTitle extends StatelessWidget {
  const AdaptiveSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: prism.AppTextStyle.body
                .of(context, emphasized: true)
                .copyWith(
                  color: prism.Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      );
    }
    if (isMiuixUi()) return MiuixSmallTitle(title);
    // M3 分组标题 = titleSmall + onSurfaceVariant（primary 不是标题角色）。
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// 设置分组卡片。
///
/// Miuix 使用官方 [MiuixCard]（实色 `surfaceContainer`，与 Compose 版设置页一致）；
/// MD3 使用标准 [Card]。
///
/// 这里刻意不用自绘的液态玻璃卡片：`BoxShadow` 会把形状内部一并填成黑色，
/// 而玻璃卡片的填充是半透明的，于是阴影内部的黑色会透出来，整张卡片发暗。
class AdaptiveCard extends StatelessWidget {
  const AdaptiveCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius,
    this.color,
    this.onTap,
    this.elevation,
    this.border,
  });

  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? margin;
  final double? borderRadius;
  final Color? color;
  final VoidCallback? onTap;
  final double? elevation;
  final BorderSide? border;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      final inset = padding ?? EdgeInsets.zero;
      final shape = prism.AppShape.all(borderRadius ?? 18);
      return Padding(
        padding: margin ?? EdgeInsets.zero,
        child: color == null && border == null
            ? prism.Card(
                radius: borderRadius,
                padding: inset,
                onPressed: onTap,
                child: child,
              )
            : prism.PressRegion(
                onTap: onTap,
                shape: shape,
                overlay: prism.PressRegion.pressOverlay,
                child: prism.Surface(
                  color: color ?? prism.Theme.of(context).colorScheme.surface,
                  shape: shape.copyWith(side: border ?? BorderSide.none),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(padding: inset, child: child),
                ),
              ),
      );
    }
    if (isMiuixUi()) {
      final scheme = Theme.of(context).colorScheme;
      Widget content = MiuixCard(
        cornerRadius: borderRadius ?? 16,
        insideMargin: padding ?? EdgeInsets.zero,
        colors: color == null
            ? null
            : MiuixCardColors(color: color!, contentColor: scheme.onSurface),
        child: child,
      );
      if (onTap != null) {
        content = MiuixNoRipple(onTap: onTap!, child: content);
      }
      return Padding(padding: margin ?? EdgeInsets.zero, child: content);
    }
    final content = Padding(padding: padding ?? EdgeInsets.zero, child: child);
    return Card.filled(
      margin: margin ?? EdgeInsets.zero,
      color: color,
      elevation: elevation,
      shape: border == null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: border!,
            ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// 页面大标题栏：圆形返回按钮 + 左侧大标题，参考 LSPosed 管理器的设置页头部。
class AdaptivePageHeader extends StatelessWidget {
  const AdaptivePageHeader({super.key, required this.title, this.onBack});

  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bool miuix = isMiuixUi();

    if (ThemeManager().isMaterial3) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            BackButton(onPressed: onBack),
            Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdaptiveIconButton(
            onPressed: onBack ?? () => Navigator.maybePop(context),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: miuix
                ? MiuixIcons.arrowBack()
                : const Icon(Icons.arrow_back_ios_new_rounded),
            size: 24,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: miuix
                ? _headerStyle(context, true, scheme)
                : prism.AppTextStyle.title1.of(context, emphasized: true),
          ),
        ],
      ),
    );
  }
}

/// 分组分隔线：两种风格各自使用主题分隔色。
class AdaptiveDivider extends StatelessWidget {
  const AdaptiveDivider({super.key});

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: prism.Divider(height: 1),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    if (isMiuixUi()) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: mx.MiuixHorizontalDivider(),
      );
    }
    // M3：分隔线直接用 outlineVariant 全不透明，不再叠 alpha。
    return Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: scheme.outlineVariant,
    );
  }
}

/// 设置分组容器。
///
/// - Miuix：`surfaceContainer` 卡片包住整组，组内用 0.5dp 分隔线——与 HyperOS
///   设置页一致（一组一张卡）。
/// - Material 3：单个标准 [Card]（主题默认圆角 12）+ 连续 [ListTile]，
///   组内用 [Divider] 分隔。**不再逐项套卡片**，那是 iOS / Miuix 形态。
class AdaptiveSettingsGroup extends StatelessWidget {
  const AdaptiveSettingsGroup({
    super.key,
    required this.children,
    this.dividerIndent = 56,
  });

  final List<Widget> children;

  /// MD3 下分隔线的左侧缩进（对齐 M3 列表的图标列）。
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final bool miuix = isMiuixUi();
    final List<Widget> rows = [];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          !ThemeManager().isMaterial3
              ? const AdaptiveDivider()
              : Divider(
                  height: 1,
                  thickness: 1,
                  indent: dividerIndent,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
        );
      }
      rows.add(children[i]);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: isPrismUi()
          ? prism.Card(
              padding: EdgeInsets.zero,
              child: Column(mainAxisSize: MainAxisSize.min, children: rows),
            )
          : miuix
          ? MiuixCard(
              cornerRadius: 20,
              insideMargin: EdgeInsets.zero,
              child: Column(mainAxisSize: MainAxisSize.min, children: rows),
            )
          : Card.filled(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(mainAxisSize: MainAxisSize.min, children: rows),
            ),
    );
  }
}

/// 设置行：Miuix 用原生组件，MD3 用标准 ListTile。
class AdaptiveSettingsTile extends StatelessWidget {
  const AdaptiveSettingsTile({
    super.key,
    required this.title,
    this.summary,
    this.leading,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? summary;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      return prism.PressRegion(
        onTap: onTap,
        overlay: prism.PressRegion.pressOverlay,
        child: prism.ListRow(
          title: Text(title),
          leading: leading,
          subtitle: summary == null ? null : Text(summary!),
          trailing: trailing,
        ),
      );
    }
    if (isMiuixUi()) {
      return MiuixComponent(
        title: title,
        summary: summary,
        leading: leading,
        trailing: trailing,
        onTap: onTap,
      );
    }
    return ListTile(
      title: Text(title),
      subtitle: summary != null ? Text(summary!) : null,
      leading: leading,
      trailing: trailing,
      onTap: onTap,
    );
  }
}

/// 开关行：Miuix 用原生偏好开关，MD3 用标准 SwitchListTile。
class AdaptiveSwitchTile extends StatelessWidget {
  const AdaptiveSwitchTile({
    super.key,
    required this.title,
    this.summary,
    this.leading,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String title;
  final String? summary;
  final Widget? leading;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      return AdaptiveSettingsTile(
        title: title,
        summary: summary,
        leading: leading,
        trailing: prism.Switch(
          value: value,
          onChanged: enabled ? onChanged : null,
          semanticLabel: title,
        ),
        onTap: enabled ? () => onChanged(!value) : null,
      );
    }
    if (isMiuixUi()) {
      return MiuixSwitchPreference(
        title: title,
        summary: summary,
        startAction: leading,
        value: value,
        enabled: enabled,
        onChanged: onChanged,
      );
    }
    return SwitchListTile(
      title: Text(title),
      subtitle: summary != null ? Text(summary!) : null,
      secondary: leading,
      value: value,
      onChanged: enabled ? onChanged : null,
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Icon(Icons.check)
            : null,
      ),
    );
  }
}

/// 主按钮：Miuix 用原生主按钮，MD3 用标准 FilledButton。
class AdaptivePrimaryButton extends StatelessWidget {
  const AdaptivePrimaryButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.minimumSize = const Size.fromHeight(48),
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final Size minimumSize;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      final colors = prism.Theme.of(context).colorScheme;
      final style = prism.ButtonStyle.from(
        minimumSize: Size(
          minimumSize.width.isFinite ? minimumSize.width : 64,
          minimumSize.height,
        ),
      );
      return icon == null
          ? prism.FilledButton(onPressed: onPressed, style: style, child: child)
          : prism.FilledButton.icon(
              onPressed: onPressed,
              style: style,
              icon: icon!,
              label: child,
            );
    }
    if (isMiuixUi()) {
      return MiuixPrimaryButton(
        onPressed: onPressed,
        icon: icon,
        minimumSize: minimumSize,
        child: child,
      );
    }
    // M3：几何用 FilledButton 默认值（高 40），不套 48/52 这类自定义高度。
    if (icon != null) {
      return FilledButton.icon(onPressed: onPressed, icon: icon!, label: child);
    }
    return FilledButton(onPressed: onPressed, child: child);
  }
}

/// 危险按钮：Miuix 用原生危险按钮，MD3 用错误配色的标准按钮。
class AdaptiveDangerButton extends StatelessWidget {
  const AdaptiveDangerButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.minimumSize = const Size.fromHeight(48),
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final Size minimumSize;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      final colors = prism.Theme.of(context).colorScheme;
      final style = prism.ButtonStyle.from(
        minimumSize: Size(
          minimumSize.width.isFinite ? minimumSize.width : 64,
          minimumSize.height,
        ),
        backgroundColor: colors.error,
        foregroundColor: colors.onError,
      );
      return icon == null
          ? prism.FilledButton(onPressed: onPressed, style: style, child: child)
          : prism.FilledButton.icon(
              onPressed: onPressed,
              style: style,
              icon: icon!,
              label: child,
            );
    }
    if (isMiuixUi()) {
      return MiuixDangerButton(
        onPressed: onPressed,
        icon: icon,
        minimumSize: minimumSize,
        child: child,
      );
    }
    // M3 规范：破坏性操作使用 error 配色的 FilledButton，
    // 统一图标与文字颜色为 onError，背景为 error，并严格遵循 minimumSize 几何约束。
    final scheme = Theme.of(context).colorScheme;
    final ButtonStyle style = FilledButton.styleFrom(
      backgroundColor: scheme.error,
      foregroundColor: scheme.onError,
      disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.12),
      disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
      minimumSize: minimumSize,
    );
    if (icon != null) {
      return FilledButton.icon(
        style: style,
        onPressed: onPressed,
        icon: icon!,
        label: child,
      );
    }
    return FilledButton(style: style, onPressed: onPressed, child: child);
  }
}

/// 全局统一风格的「退出登录」页面大按钮。
///
/// 规范化采用 [Icons.logout_rounded] 图标、加粗文字、一致的破坏性配色与 50dp 高度，
/// 在 Miuix 与 Material 3 模式下均保持统一步调。
class AdaptiveLogoutButton extends StatelessWidget {
  const AdaptiveLogoutButton({
    super.key,
    required this.onPressed,
    this.label = '退出登录',
    this.minimumSize = const Size.fromHeight(50),
  });

  final VoidCallback? onPressed;
  final String label;
  final Size minimumSize;

  @override
  Widget build(BuildContext context) {
    return AdaptiveDangerButton(
      onPressed: onPressed,
      icon: const Icon(Icons.logout_rounded),
      minimumSize: minimumSize,
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }
}

/// 文本按钮：Miuix 用原生文本按钮，MD3 用标准 TextButton。
class AdaptiveTextButton extends StatelessWidget {
  const AdaptiveTextButton({
    super.key,
    this.text,
    required this.onPressed,
    this.child,
    this.icon,
  });

  final String? text;
  final VoidCallback? onPressed;
  final Widget? child;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      final label = child ?? Text(text ?? '');
      return icon == null
          ? prism.TextButton(onPressed: onPressed, child: label)
          : prism.TextButton.icon(
              onPressed: onPressed,
              icon: icon!,
              label: label,
            );
    }
    final Widget label = child ?? Text(text ?? '');
    if (isMiuixUi()) {
      return MiuixTextButton(onPressed: onPressed, icon: icon, child: label);
    }
    if (icon != null) {
      return TextButton.icon(onPressed: onPressed, icon: icon!, label: label);
    }
    return TextButton(onPressed: onPressed, child: label);
  }
}

/// 图标按钮：Miuix 用无水波纹、按下缩放的原生按钮，MD3 用标准 IconButton。
///
/// 顶栏和卡片里的操作图标都应走这个组件，否则 Miuix 模式会带出 Material 的
/// 水波纹与 48dp 触摸圈，看起来就不是 HyperOS 了。
class AdaptiveIconButton extends StatelessWidget {
  const AdaptiveIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.size,
    this.color,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      return prism.IconButton(
        icon: icon,
        onPressed: onPressed,
        tooltip: tooltip,
        iconSize: size,
        style: color == null
            ? null
            : prism.ButtonStyle.from(foregroundColor: color),
      );
    }
    if (isMiuixUi()) {
      final Widget button = MiuixIconButton(
        icon: icon,
        onPressed: onPressed,
        size: size ?? MiuixTopAppBarDefaults.iconSize,
        color: color,
      );
      return tooltip == null
          ? button
          : Tooltip(message: tooltip!, child: button);
    }
    return IconButton(
      icon: icon,
      onPressed: onPressed,
      tooltip: tooltip,
      iconSize: size,
      color: color,
    );
  }
}

/// 次级按钮（Tonal 按钮）：Miuix 用原生次级按钮配色（secondaryVariant 底色），MD3 用 FilledButton.tonal。
class AdaptiveSecondaryButton extends StatelessWidget {
  const AdaptiveSecondaryButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.minimumSize = const Size.fromHeight(40),
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final Size minimumSize;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      final colors = prism.Theme.of(context).colorScheme;
      final style = prism.ButtonStyle.from(
        minimumSize: Size(
          minimumSize.width.isFinite ? minimumSize.width : 64,
          minimumSize.height,
        ),
        backgroundColor: colors.secondaryContainer,
        foregroundColor: colors.onSecondaryContainer,
      );
      return icon == null
          ? prism.FilledButton(onPressed: onPressed, style: style, child: child)
          : prism.FilledButton.icon(
              onPressed: onPressed,
              style: style,
              icon: icon!,
              label: child,
            );
    }
    if (isMiuixUi()) {
      return MiuixButton(
        onPressed: onPressed,
        icon: icon,
        minWidth: minimumSize.width,
        minHeight: minimumSize.height,
        child: child,
      );
    }
    if (icon != null) {
      return FilledButton.tonalIcon(
        onPressed: onPressed,
        icon: icon!,
        label: child,
      );
    }
    return FilledButton.tonal(onPressed: onPressed, child: child);
  }
}

/// 描边按钮：Miuix 用 Squircle 描边（无底色，带 outline 边框与按下微缩），MD3 用 OutlinedButton。
class AdaptiveOutlinedButton extends StatelessWidget {
  const AdaptiveOutlinedButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.minimumSize = const Size.fromHeight(40),
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final Size minimumSize;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      final colors = prism.Theme.of(context).colorScheme;
      final style = prism.ButtonStyle.from(
        minimumSize: Size(
          minimumSize.width.isFinite ? minimumSize.width : 64,
          minimumSize.height,
        ),
      );
      return icon == null
          ? prism.OutlinedButton(
              onPressed: onPressed,
              style: style,
              child: child,
            )
          : prism.OutlinedButton.icon(
              onPressed: onPressed,
              style: style,
              icon: icon!,
              label: child,
            );
    }
    if (isMiuixUi()) {
      final scheme = Theme.of(context).colorScheme;
      return MiuixButton(
        onPressed: onPressed,
        icon: icon,
        minWidth: minimumSize.width,
        minHeight: minimumSize.height,
        borderSide: BorderSide(color: scheme.outline, width: 0.8),
        colors: MiuixButtonColors(
          color: Colors.transparent,
          disabledColor: Colors.transparent,
          contentColor: scheme.primary,
          disabledContentColor: scheme.onSurfaceVariant.withValues(alpha: 0.38),
        ),
        child: child,
      );
    }
    if (icon != null) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: icon!,
        label: child,
      );
    }
    return OutlinedButton(onPressed: onPressed, child: child);
  }
}

/// 自适应标签栏。
///
/// - Miuix 模式：完全去除 Material 水波纹与下划线指示器，采用 HyperOS 风格的胶囊滑动/圆角药丸背景，
///   选中项使用 `primary` 柔和底色，无下划线和点击涟漪。
/// - MD3 模式：纯标准 Material 3 TabBar 规范，保留系统默认指示器与主题色彩。
class AdaptiveTabBar extends StatelessWidget implements PreferredSizeWidget {
  const AdaptiveTabBar({
    super.key,
    required this.tabs,
    this.controller,
    this.onTap,
    this.isScrollable = false,
    this.secondary = false,
    this.padding,
    this.height,
  });

  final List<Widget> tabs;
  final TabController? controller;
  final ValueChanged<int>? onTap;
  final bool isScrollable;
  final EdgeInsetsGeometry? padding;
  final double? height;

  final bool secondary;

  @override
  Size get preferredSize {
    if (height != null) return Size.fromHeight(height!);
    if (!ThemeManager().isMaterial3) return const Size.fromHeight(52);
    return TabBar(tabs: tabs).preferredSize;
  }

  @override
  Widget build(BuildContext context) {
    if (ThemeManager().isMaterial3) {
      final scroll =
          isScrollable ||
          (tabs.length >= 3 &&
              (MediaQuery.sizeOf(context).width < 360 ||
                  MediaQuery.textScalerOf(context).scale(14) > 18));
      if (secondary) {
        return TabBar.secondary(
          controller: controller,
          onTap: onTap,
          isScrollable: scroll,
          tabAlignment: scroll ? TabAlignment.start : null,
          padding: padding,
          tabs: tabs,
        );
      }
      return TabBar(
        controller: controller,
        onTap: onTap,
        isScrollable: scroll,
        tabAlignment: scroll ? TabAlignment.start : null,
        padding: padding,
        tabs: tabs,
      );
    }
    final state = controller ?? DefaultTabController.of(context);
    final labels = [for (final tab in tabs) (tab as Tab).text ?? ''];
    return Padding(
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SizedBox(
        height: height ?? 44,
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            void select(int i) {
              if (MediaQuery.disableAnimationsOf(context)) {
                state.index = i;
              } else {
                state.animateTo(i);
              }
              onTap?.call(i);
            }

            if (isMiuixUi()) {
              return mx.MiuixTabRow(
                tabs: labels,
                selectedTabIndex: state.index,
                onTabSelected: select,
              );
            }
            final segment = prism.SegmentedControl<int>(
              segments: [for (final (i, text) in labels.indexed) (i, text)],
              value: state.index,
              onChanged: select,
            );
            return LayoutBuilder(
              builder: (context, constraints) {
                final width =
                    labels.fold<int>(
                      0,
                      (n, label) => math.max(n, label.length),
                    ) *
                    MediaQuery.textScalerOf(context).scale(14);
                final requiredWidth = (width + 22) * labels.length;
                if (constraints.maxWidth >= requiredWidth) return segment;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: requiredWidth, child: segment),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// 自适应悬浮操作按钮。
///
/// - Miuix 模式：采用 HyperOS 风格的平坦 squircle 形状（无 Material 投射阴影，无水波纹，按下轻微下沉缩放）。
/// - MD3 模式：纯标准 Material 3 FloatingActionButton（标准海拔与调色板）。
class AdaptiveFloatingActionButton extends StatelessWidget {
  const AdaptiveFloatingActionButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.tooltip,
    this.backgroundColor,
    this.foregroundColor,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final String? tooltip;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      return prism.IconButton.filled(
        icon: child,
        onPressed: onPressed,
        tooltip: tooltip,
        style: prism.ButtonStyle.from(
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          minimumSize: const Size.square(56),
        ),
      );
    }
    if (isMiuixUi()) {
      final scheme = Theme.of(context).colorScheme;
      final Color bg = backgroundColor ?? scheme.primary;
      final Color fg = foregroundColor ?? scheme.onPrimary;

      Widget button = Container(
        width: 56,
        height: 56,
        decoration: ShapeDecoration(
          color: bg,
          shape: const MiuixSquircleBorder(cornerRadius: 18),
        ),
        child: Center(
          child: IconTheme(
            data: IconThemeData(color: fg, size: 24),
            child: child,
          ),
        ),
      );
      if (onPressed != null) {
        button = MiuixNoRipple(onTap: onPressed!, child: button);
      }
      if (tooltip != null) {
        button = Tooltip(message: tooltip!, child: button);
      }
      return button;
    }
    return FloatingActionButton(
      onPressed: onPressed,
      tooltip: tooltip,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      child: child,
    );
  }
}

/// 自适应警告/消息弹窗：
///
/// - Miuix 模式：零海拔、24dp Squircle 弹窗，符合 HyperOS 规范。
/// - MD3 模式：标准 Material 3 AlertDialog，28dp 圆角与 tonal elevation。
class AdaptiveAlertDialog extends StatelessWidget {
  const AdaptiveAlertDialog({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.contentPadding,
  });

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) {
    if (isPrismUi()) {
      final heading = title is Text ? (title as Text).data : null;
      return prism.AlertDialog(
        title: heading ?? '',
        destructive: actions?.lastOrNull is AdaptiveDangerButton,
        actions: actions,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [if (heading == null && title != null) title!, ?content],
        ),
      );
    }
    if (isMiuixUi()) {
      return SafeArea(
        child: AnimatedPadding(
          padding: MediaQuery.viewInsetsOf(context) + const EdgeInsets.all(18),
          duration: const Duration(milliseconds: 180),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: MiuixCard(
                cornerRadius: 30,
                insideMargin: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 18,
                ),
                child: DefaultTextStyle(
                  style: Theme.of(context).textTheme.bodyMedium!,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (title != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: DefaultTextStyle(
                            style: MiuixTheme.of(context).textStyles.title3,
                            child: title!,
                          ),
                        ),
                      if (content != null)
                        Flexible(child: SingleChildScrollView(child: content!)),
                      if (actions?.isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: actions!,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return AlertDialog(
      title: title,
      content: content,
      contentPadding: contentPadding,
      actions: actions,
      scrollable: true,
    );
  }
}

Future<T?> showAdaptiveAppDialog<T>({
  required BuildContext context,
  required Widget Function(BuildContext) builder,
  bool barrierDismissible = true,
}) {
  if (isPrismUi() &&
      Localizations.of<prism.UiLocalizations>(context, prism.UiLocalizations) !=
          null) {
    return prism.showFloatingDialog<T>(
      context: context,
      dismissible: barrierDismissible,
      child: Builder(builder: builder),
    );
  }
  if (!ThemeManager().isMaterial3) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      pageBuilder: (ctx, _, _) => builder(ctx),
      transitionBuilder: (ctx, animation, _, child) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: 0.95, end: 1.0).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
    );
  }
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: builder,
  );
}

/// 自适应确认弹窗。
Future<bool?> showAdaptiveConfirmDialog({
  required BuildContext context,
  required String title,
  required Widget content,
  String confirmText = '确定',
  String cancelText = '取消',
  bool isDanger = false,
}) {
  return showAdaptiveAppDialog<bool>(
    context: context,
    builder: (ctx) {
      return AdaptiveAlertDialog(
        title: Text(title),
        content: content,
        actions: [
          AdaptiveTextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(cancelText),
          ),
          if (isDanger)
            AdaptiveDangerButton(
              minimumSize: const Size(80, 38),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(confirmText),
            )
          else
            AdaptivePrimaryButton(
              minimumSize: const Size(80, 38),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(confirmText),
            ),
        ],
      );
    },
  );
}

/// 选项弹窗中的一项。
@immutable
class AdaptiveChoice<T> {
  const AdaptiveChoice({
    required this.value,
    required this.label,
    this.summary,
  });

  final T value;
  final String label;
  final String? summary;
}

/// 单选弹窗：Miuix 用原生单选偏好，MD3 用标准 RadioListTile。
///
/// 参考 LSPosed 管理器的做法——列表只显示当前值，点按后用弹窗完成选择。
Future<T?> showAdaptiveChoiceDialog<T>({
  required BuildContext context,
  required String title,
  required List<AdaptiveChoice<T>> options,
  required T current,
}) async {
  // 先让旧风格的弹窗退出，再更新全局组件树。否则退出动画中的
  // Prism 选择项可能变成没有 Material 祖先的 ListTile。
  ModalRoute<dynamic>? dialog;
  final choice = await showAdaptiveAppDialog<T>(
    context: context,
    builder: (ctx) {
      dialog = ModalRoute.of(ctx);
      final items = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            if (isMiuixUi())
              MiuixRadioButtonPreference(
                title: option.label,
                summary: option.summary,
                selected: option.value == current,
                radioButtonLocation: MiuixRadioButtonLocation.end,
                onClick: () => Navigator.pop(ctx, option.value),
              )
            else if (isPrismUi())
              AdaptiveSettingsTile(
                title: option.label,
                summary: option.summary,
                trailing: option.value == current
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(ctx, option.value),
              )
            else
              RadioListTile<T>(
                title: Text(option.label),
                subtitle: option.summary == null ? null : Text(option.summary!),
                value: option.value,
              ),
        ],
      );
      return AdaptiveAlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: ThemeManager().isMaterial3
                ? RadioGroup<T>(
                    groupValue: current,
                    onChanged: (value) => Navigator.pop(ctx, value),
                    child: items,
                  )
                : items,
          ),
        ),
        actions: [
          AdaptiveTextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
        ],
      );
    },
  );
  await dialog?.completed;
  return choice;
}

/// 页头大标题样式。
///
/// Miuix 走官方大标题规格：`textStyles.title1`(32sp) + 常规字重 + 字重偏移
/// （对应官方 `MiuixTopAppBar` 的 largeTitle）；MD3 用框架 headlineLarge。
TextStyle _headerStyle(BuildContext context, bool miuix, ColorScheme scheme) {
  if (!miuix) {
    // M3：大标题取 headlineMedium，字号/字重/字距全由主题决定。
    final theme = Theme.of(context);
    return theme.textTheme.headlineMedium?.copyWith(color: scheme.onSurface) ??
        TextStyle(fontSize: 28, color: scheme.onSurface);
  }
  final theme = MiuixTheme.of(context);
  return theme.textStyles.title1
      .copyWith(color: scheme.onSurface, fontWeight: FontWeight.normal)
      .withMiuixWeight(theme.fontWeightAdjustment);
}
