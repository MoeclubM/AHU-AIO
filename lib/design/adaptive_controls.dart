import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:prism_ui/prism_ui.dart' as p;

import '../theme_manager.dart';

class CampusInput extends StatelessWidget {
  const CampusInput({
    super.key,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.keyboardType,
    this.obscureText = false,
    this.autofocus = false,
    this.maxLines = 1,
    this.decoration = const InputDecoration(),
  });

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool autofocus;
  final int? maxLines;
  final InputDecoration decoration;

  @override
  Widget build(BuildContext context) {
    final d = decoration;
    final label = d.labelText ?? d.hintText ?? '';
    switch (ThemeManager().uiMode) {
      case UiMode.prism:
        return Semantics(
          label: label,
          child: p.TextField(
            controller: controller,
            autofocus: autofocus,
            obscureText: obscureText,
            autocorrect: !obscureText,
            enableSuggestions: !obscureText,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            maxLines: maxLines,
            onSubmitted: onSubmitted,
            onChanged: onChanged,
            decoration: p.InputDecoration(
              hintText: label,
              prefixIcon: d.prefixIcon,
              suffixIcon: d.suffixIcon,
              prefixText: d.prefixText,
              suffixText: d.suffixText,
              errorText: d.errorText,
              helperText: d.helperText,
              filled: true,
            ),
          ),
        );
      case UiMode.miuix:
        return mx.MiuixTextField(
          controller: controller,
          autofocus: autofocus,
          obscureText: obscureText,
          label: label,
          useLabelAsPlaceholder: d.labelText == null,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          maxLines: maxLines,
          singleLine: maxLines == 1,
          leadingIcon:
              d.prefixIcon ??
              (d.prefixText == null ? null : Text(d.prefixText!)),
          trailingIcon:
              d.suffixIcon ??
              (d.suffixText == null ? null : Text(d.suffixText!)),
        );
      case UiMode.material3:
        return TextField(
          controller: controller,
          autofocus: autofocus,
          obscureText: obscureText,
          autocorrect: !obscureText,
          enableSuggestions: !obscureText,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          maxLines: maxLines,
          decoration: d,
        );
    }
  }
}

class CampusCheckbox extends StatelessWidget {
  const CampusCheckbox({
    super.key,
    required this.title,
    required this.value,
    this.onChanged,
  });
  final String title;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) {
    switch (ThemeManager().uiMode) {
      case UiMode.prism:
        return p.PressRegion(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: p.ListRow(
            padding: EdgeInsets.zero,
            horizontalTitleGap: 6,
            title: Text(title),
            leading: p.Checkbox(
              value: value,
              onChanged: onChanged == null
                  ? null
                  : (v) => onChanged!(v ?? false),
            ),
          ),
        );
      case UiMode.miuix:
        return mx.MiuixCheckboxPreference(
          title: title,
          value: value,
          onChanged: onChanged,
          enabled: onChanged != null,
          insideMargin: const EdgeInsets.symmetric(vertical: 10),
        );
      case UiMode.material3:
        return CheckboxListTile(
          title: Text(title),
          value: value,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false),
        );
    }
  }
}

class CampusProgress extends StatelessWidget {
  const CampusProgress({
    super.key,
    this.color,
    this.strokeWidth = 4,
    this.valueColor,
  });
  final Color? color;
  final double strokeWidth;
  final Animation<Color?>? valueColor;
  @override
  Widget build(BuildContext context) {
    final tint = color ?? valueColor?.value;
    return switch (ThemeManager().uiMode) {
      UiMode.prism => p.ActivityIndicator(color: tint),
      UiMode.miuix => mx.MiuixInfiniteProgressIndicator(
        color: tint ?? mx.MiuixTheme.of(context).colors.primary,
      ),
      UiMode.material3 => CircularProgressIndicator(
        color: color,
        strokeWidth: strokeWidth,
        valueColor: valueColor,
      ),
    };
  }
}

class CampusLinearProgress extends StatelessWidget {
  const CampusLinearProgress({
    super.key,
    this.value,
    this.minHeight = 4,
    this.backgroundColor,
    this.valueColor,
  });
  final Color? backgroundColor;
  final double? value;
  final double minHeight;
  final Animation<Color?>? valueColor;
  @override
  Widget build(BuildContext context) {
    return switch (ThemeManager().uiMode) {
      UiMode.prism => p.LinearProgressIndicator(
        value: value,
        minHeight: minHeight,
        backgroundColor: backgroundColor,
      ),
      UiMode.miuix => mx.MiuixLinearProgressIndicator(
        progress: value,
        height: minHeight,
      ),
      UiMode.material3 => LinearProgressIndicator(
        value: value,
        minHeight: minHeight,
        backgroundColor: backgroundColor,
        valueColor: valueColor,
      ),
    };
  }
}

class CampusRefresh extends StatefulWidget {
  const CampusRefresh({
    super.key,
    required this.child,
    required this.onRefresh,
  });
  final Widget child;
  final RefreshCallback onRefresh;
  @override
  State<CampusRefresh> createState() => _CampusRefreshState();
}

class _CampusRefreshState extends State<CampusRefresh> {
  bool _busy = false;

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ThemeManager().isMiuix) {
      return mx.MiuixPullToRefresh(
        isRefreshing: _busy,
        onRefresh: _refresh,
        child: widget.child,
      );
    }
    if (ThemeManager().isPrism) {
      return RefreshIndicator.noSpinner(
        onRefresh: _refresh,
        child: Stack(
          fit: StackFit.expand,
          children: [
            widget.child,
            if (_busy)
              const Positioned(
                top: 10,
                left: 0,
                right: 0,
                child: Center(child: p.ActivityIndicator()),
              ),
          ],
        ),
      );
    }
    return RefreshIndicator(onRefresh: _refresh, child: widget.child);
  }
}

class CampusRow extends StatelessWidget {
  const CampusRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.contentPadding,
    this.dense = false,
  });
  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? contentPadding;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    switch (ThemeManager().uiMode) {
      case UiMode.prism:
        return p.PressRegion(
          onTap: onTap,
          overlay: p.PressRegion.pressOverlay,
          child: p.ListRow(
            title: title,
            subtitle: subtitle,
            leading: leading,
            trailing: trailing,
            padding:
                contentPadding ?? const EdgeInsets.symmetric(horizontal: 16),
            minHeight: dense ? 44 : 52,
          ),
        );
      case UiMode.miuix:
        final theme = mx.MiuixTheme.of(context);
        return mx.MiuixBasicComponent(
          startAction: leading,
          endActions: trailing == null ? null : [trailing!],
          onClick: onTap,
          insideMargin:
              contentPadding ??
              EdgeInsets.symmetric(horizontal: 16, vertical: dense ? 8 : 12),
          content: [
            DefaultTextStyle(
              style: theme.textStyles.body1.copyWith(
                color: theme.colors.onSurface,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    DefaultTextStyle(
                      style: theme.textStyles.footnote1.copyWith(
                        color: theme.colors.onSurfaceVariantSummary,
                      ),
                      child: subtitle!,
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      case UiMode.material3:
        return ListTile(
          title: title,
          subtitle: subtitle,
          leading: leading,
          trailing: trailing,
          contentPadding: contentPadding,
          dense: dense ? true : null,
          onTap: onTap,
        );
    }
  }
}

class CampusExpansion extends StatefulWidget {
  const CampusExpansion({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.initiallyExpanded = false,
    required this.children,
  });
  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool initiallyExpanded;
  final List<Widget> children;
  @override
  State<CampusExpansion> createState() => _CampusExpansionState();
}

class _CampusExpansionState extends State<CampusExpansion> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    if (ThemeManager().isMaterial3) {
      return ExpansionTile(
        title: widget.title,
        subtitle: widget.subtitle,
        leading: widget.leading,
        trailing: widget.trailing,
        initiallyExpanded: _open,
        onExpansionChanged: (value) => _open = value,
        children: widget.children,
      );
    }
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          expanded: _open,
          child: CampusRow(
            title: widget.title,
            subtitle: widget.subtitle,
            leading: widget.leading,
            trailing:
                widget.trailing ??
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: duration,
                  child: const Icon(Icons.expand_more),
                ),
            onTap: () => setState(() => _open = !_open),
          ),
        ),
        AnimatedSize(
          duration: duration,
          alignment: Alignment.topCenter,
          curve: Curves.easeOutCubic,
          child: _open
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: widget.children,
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class CampusDivider extends StatelessWidget {
  const CampusDivider({super.key, this.height});
  final double? height;

  @override
  Widget build(BuildContext context) => switch (ThemeManager().uiMode) {
    UiMode.material3 => Divider(height: height),
    UiMode.prism => p.Divider(height: height ?? 16),
    UiMode.miuix => SizedBox(
      height: height ?? 16,
      child: const Center(child: mx.MiuixHorizontalDivider()),
    ),
  };
}

class CampusChip extends StatelessWidget {
  const CampusChip({
    super.key,
    required this.label,
    this.onPressed,
    this.selected,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool? selected;
  @override
  Widget build(BuildContext context) {
    if (ThemeManager().isPrism) {
      return p.Chip(
        label: label,
        onPressed: onPressed,
        selected: selected ?? false,
      );
    }
    if (ThemeManager().isMiuix) {
      final c = mx.MiuixTheme.of(context).colors;
      return Semantics(
        selected: selected,
        button: onPressed != null,
        child: mx.MiuixCard(
          insideMargin: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          cornerRadius: 12,
          onPressed: onPressed,
          colors: mx.MiuixCardColors(
            color: selected == true ? c.primary : c.secondaryContainer,
            contentColor: selected == true ? c.onPrimary : c.onSurface,
          ),
          child: Text(label, maxLines: 1),
        ),
      );
    }
    if (selected != null) {
      return ChoiceChip(
        label: Text(label),
        selected: selected!,
        onSelected: onPressed == null ? null : (_) => onPressed!(),
      );
    }
    if (onPressed != null) {
      return ActionChip(label: Text(label), onPressed: onPressed);
    }
    return Chip(label: Text(label));
  }
}

class CampusTap extends StatelessWidget {
  const CampusTap({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
  });
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) => switch (ThemeManager().uiMode) {
    UiMode.material3 => InkWell(
      onTap: onTap,
      borderRadius: borderRadius,
      child: child,
    ),
    UiMode.prism => p.PressRegion(
      onTap: onTap,
      overlay: p.PressRegion.pressOverlay,
      child: child,
    ),
    UiMode.miuix => mx.MiuixPressable(onPressed: onTap, child: child),
  };
}

/// Material 3 沿用框架头像。其余模式下沿用本套组件的表面与文字色。
class CampusAvatar extends StatelessWidget {
  const CampusAvatar({
    super.key,
    this.radius = 20,
    this.child,
    this.backgroundImage,
    this.backgroundColor,
  });
  final double radius;
  final Widget? child;
  final ImageProvider<Object>? backgroundImage;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final mode = ThemeManager().uiMode;
    if (mode == UiMode.material3) {
      return CircleAvatar(
        radius: radius,
        child: child,
        backgroundImage: backgroundImage,
        backgroundColor: backgroundColor,
      );
    }
    final c = Theme.of(context).colorScheme;
    final content = SizedBox.square(
      dimension: radius * 2,
      child: backgroundImage == null
          ? Center(
              child: IconTheme.merge(
                data: IconThemeData(color: c.onPrimaryContainer),
                child: child ?? const SizedBox.shrink(),
              ),
            )
          : Image(image: backgroundImage!, fit: BoxFit.cover),
    );
    final color = backgroundColor ?? c.primaryContainer;
    return ClipOval(
      child: mode == UiMode.miuix
          ? mx.MiuixCard(
              insideMargin: EdgeInsets.zero,
              cornerRadius: radius,
              colors: mx.MiuixCardColors(
                color: color,
                contentColor: c.onPrimaryContainer,
              ),
              child: content,
            )
          : p.Surface(color: color, child: content),
    );
  }
}
