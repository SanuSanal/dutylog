import 'package:anjus_duties/widget/illustrated_page.dart';
import 'package:flutter/material.dart';

class UserNotAdded extends StatelessWidget {
  final VoidCallback onOpenRosters;

  const UserNotAdded({super.key, required this.onOpenRosters});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return IllustratedPage(
      image: 'assets/images/training.png',
      imageAlignment: const Alignment(0, -0.4),
      color: colors.surface,
      onColor: colors.onSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Know your next shift', style: theme.textTheme.displaySmall),
          const SizedBox(height: 12),
          Text(
            'Create your own duty roster, or open a link someone shared with you.',
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: onOpenRosters,
            child: const Text('Set up my roster'),
          ),
        ],
      ),
    );
  }
}
