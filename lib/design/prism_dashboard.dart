import 'package:flutter/material.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../adaptive_ui.dart';

/// Shared dimensions for Prism pages, independent of the navigation width.
abstract final class CampusPrismLayout {
  static const maxContentWidth = 1040.0;
  static const twoColumnWidth = 680.0;
  static const gap = 16.0;

  static double gutter(double width) {
    if (width < 360) return 12;
    if (width < 720) return 16;
    return 24;
  }

  static EdgeInsets padding(BuildContext context, {double top = 12}) {
    final gutter = CampusPrismLayout.gutter(MediaQuery.sizeOf(context).width);
    return EdgeInsets.fromLTRB(
      gutter,
      top,
      gutter,
      24 + prism.BottomInsetScope.of(context),
    );
  }
}

class PrismPageFrame extends StatelessWidget {
  const PrismPageFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CampusPrismLayout.maxContentWidth,
        ),
        child: SizedBox.expand(child: child),
      ),
    );
  }
}

class PrismDashboardPair extends StatelessWidget {
  const PrismDashboardPair({
    super.key,
    required this.first,
    required this.second,
  });

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < CampusPrismLayout.twoColumnWidth ||
            MediaQuery.textScalerOf(context).scale(14) > 19) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              first,
              const SizedBox(height: CampusPrismLayout.gap),
              second,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: CampusPrismLayout.gap),
            Expanded(child: second),
          ],
        );
      },
    );
  }
}

class CampusToolTile extends StatelessWidget {
  const CampusToolTile({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AdaptiveCard(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: theme.textTheme.bodyMedium)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A four-character label should fit on a narrow phone without a chevron
/// consuming the title column. Accessibility scaling can reduce column count.
class CampusToolGrid extends StatelessWidget {
  const CampusToolGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final minTileWidth =
            MediaQuery.textScalerOf(context).scale(16) * 4 + 60;
        final maxColumns = constraints.maxWidth >= 680 ? 3 : 2;
        final count = ((constraints.maxWidth + gap) / (minTileWidth + gap))
            .floor()
            .clamp(1, maxColumns);
        final width = (constraints.maxWidth - (count - 1) * gap) / count;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}
