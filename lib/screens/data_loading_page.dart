import 'package:flutter/material.dart';

class DataLoadingPage extends StatelessWidget {
  final String message;

  const DataLoadingPage({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(strokeCap: StrokeCap.round),
          const SizedBox(height: 20),
          Text(
            message,
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
