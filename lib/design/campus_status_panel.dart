import 'package:flutter/material.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../adaptive_ui.dart';

/// Scrollable recovery/empty state for compact, landscape and larger text.
class CampusStatusPanel extends StatelessWidget {
  const CampusStatusPanel({
    super.key,
    required this.title,
    this.detail,
    this.onRetry,
    this.isError = false,
  });

  final String title;
  final String? detail;
  final VoidCallback? onRetry;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + prism.BottomInsetScope.of(context),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: AdaptiveCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isError ? Icons.error_outline : Icons.inbox_outlined,
                  color: isError ? colors.error : colors.onSurfaceVariant,
                  size: 28,
                ),
                const SizedBox(height: 12),
                Semantics(
                  header: true,
                  liveRegion: isError,
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
                if (detail case final String message
                    when message.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
                if (onRetry != null) ...[
                  const SizedBox(height: 14),
                  AdaptivePrimaryButton(
                    onPressed: onRetry,
                    minimumSize: const Size(120, 48),
                    child: const Text('重试'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
