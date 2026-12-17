/// KernelSU Manager 风格组件（**只作视觉/交互参考，全部自研实现**）。
///
/// 对照 [KernelSU-Style-UI-Kit](https://github.com/chenaizhang/KernelSU-Style-UI-Kit)：
/// 该套件与 Miuix 同源观感，但依赖 Compose + `miuix-kmp`，本项目不能直接引用。
/// 这里在 Flutter / 自研 Miuix 上复刻其布局节奏与组件形态：
/// 警告卡、状态大卡与搜索栏。
library;

import 'package:flutter/material.dart';

import 'miuix/miuix_components.dart';
import 'miuix/miuix_theme.dart';
import 'theme_manager.dart';
import 'adaptive_ui.dart';

bool _isMiuix() => ThemeManager().isMiuix;

/// KernelSU 风格警告条：浅红底 + 红字，右侧可放操作按钮。
///
/// 对应 Compose `WarningCard`：动态取色用 `errorContainer`，否则
/// 浅色 `#F8E2E2` / 深色 `#310808`，文字 `#F72727`（动态取色时
/// `onErrorContainer`）。按压反馈为 Tilt。
class WarningCard extends StatelessWidget {
  const WarningCard({
    super.key,
    required this.message,
    this.action,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
  });

  final String message;
  final Widget? action;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (!_isMiuix()) {
      final colors = Theme.of(context).colorScheme;
      return AdaptiveCard(
        padding: padding,
        color: colors.errorContainer,
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: colors.onErrorContainer),
              ),
            ),
            ?action,
          ],
        ),
      );
    }
    final MiuixThemeData miuix = MiuixTheme.of(context);
    final bool dynamic = miuix.isDynamic;
    final Color bg = dynamic
        ? miuix.colors.errorContainer
        : (Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF310808)
              : const Color(0xFFF8E2E2));
    final Color fg = dynamic
        ? miuix.colors.onErrorContainer
        : const Color(0xFFF72727);

    final Widget row = Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 14, height: 1.35, color: fg),
            ),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ],
      ),
    );

    return MiuixCard(
      cornerRadius: 16,
      colors: MiuixCardColors(color: bg, contentColor: fg),
      onTap: onTap,
      pressFeedback: MiuixPressFeedback.tilt,
      child: row,
    );
  }
}

/// KernelSU 权限/状态大卡：色块 + 超大水印图标 + 标题摘要。
///
/// 对应首页 `PermissionCardMiuix`：通过时绿系，否则红系。
class StatusCard extends StatelessWidget {
  const StatusCard({
    super.key,
    required this.ok,
    required this.title,
    required this.summary,
    this.onTap,
    this.okIcon = Icons.check_circle_outline,
    this.badIcon = Icons.cancel_outlined,
    this.height = 140,
  });

  final bool ok;
  final String title;
  final String summary;
  final VoidCallback? onTap;
  final IconData okIcon;
  final IconData badIcon;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (!_isMiuix()) {
      final colors = Theme.of(context).colorScheme;
      return AdaptiveCard(
        color: ok ? colors.secondaryContainer : colors.errorContainer,
        onTap: onTap,
        child: CampusRow(
          title: Text(title),
          subtitle: Text(summary),
          leading: Icon(ok ? okIcon : badIcon),
        ),
      );
    }
    final Color bg = ok ? const Color(0xFFDFFAE4) : const Color(0xFFF8E2E2);
    final Color iconColor = ok
        ? const Color(0xFF36D167)
        : const Color(0xFFF72727);
    const Color textColor = Color(0xFF111111);

    return MiuixCard(
      cornerRadius: 16,
      colors: MiuixCardColors(color: bg, contentColor: textColor),
      onTap: onTap,
      pressFeedback: MiuixPressFeedback.tilt,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          children: [
            // 右下超大水印图标（对应参考实现 offset 后的 182dp 图标）。
            Positioned(
              right: -12,
              bottom: -18,
              child: Icon(
                ok ? okIcon : badIcon,
                size: height * 1.15,
                color: iconColor.withValues(alpha: 0.9),
              ),
            ),
            Positioned(
              left: 16,
              top: 16,
              right: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    summary,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: textColor.withValues(alpha: 0.72),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// KernelSU 风格搜索栏：圆角胶囊输入框 + 支持一键清空。
///
/// 对应 `SuperSearchBar` / Material `SearchBar` 的简化 Flutter 形态，
/// 适合放在列表顶部做本地过滤。
class SuperSearchBar extends StatelessWidget {
  const SuperSearchBar({
    super.key,
    required this.controller,
    this.hintText = '搜索',
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return CampusInput(
      controller: controller,
      autofocus: autofocus,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            if (value.text.isEmpty) return const SizedBox.shrink();
            return AdaptiveIconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: '清空',
              onPressed: () {
                controller.clear();
                onChanged?.call('');
              },
            );
          },
        ),
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: scheme.primary, width: 1.2),
        ),
      ),
    );
  }
}
