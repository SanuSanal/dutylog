import 'package:flutter/material.dart';

class DataLoadingPage extends StatelessWidget {
  final String message;

  /// For the text and spinner. Defaults to the theme's.
  final Color? color;

  const DataLoadingPage({super.key, required this.message, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(strokeCap: StrokeCap.round, color: color),
          const SizedBox(height: 20),
          Text(
            message,
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: color ?? theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
