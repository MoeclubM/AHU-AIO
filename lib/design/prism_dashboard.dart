import 'package:flutter/material.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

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

class PrismOverviewCard extends StatelessWidget {
  const PrismOverviewCard({
    super.key,
    required this.label,
    required this.title,
    required this.description,
    required this.icon,
  });

  final String label;
  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = prism.Theme.of(context).colorScheme;
    return prism.Surface(
      color: colors.primaryContainer,
      shape: prism.AppShape.all(24),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Icon(icon, size: 22, color: colors.onPrimaryContainer),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: prism.AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colors.onPrimaryContainer),
                  ),
                  const SizedBox(height: 3),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: prism.AppTextStyle.title1
                          .of(context, emphasized: true)
                          .copyWith(color: colors.onPrimaryContainer),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    description,
                    style: prism.AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colors.onPrimaryContainer),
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
