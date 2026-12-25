import 'package:flutter/material.dart';

/// The bar on pages opened from home. Its look comes from the theme.
class TopBar extends AppBar {
  TopBar({super.key, required String title, List<Widget> actions = const []})
      : super(
          leadingWidth: 68,
          leading: Center(
            child: Builder(
              builder: (context) => BarButton(
                icon: Icons.arrow_back_rounded,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
          ),
          titleSpacing: 4,
          title: Text(title),
          actions: [...actions, const SizedBox(width: 12)],
        );
}

/// A round button tinted with the bar's own text colour.
class BarButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const BarButton(
      {super.key,
      required this.icon,
      required this.tooltip,
      required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color!;
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 22),
      style: IconButton.styleFrom(
        foregroundColor: color,
        disabledForegroundColor: color.withValues(alpha: 0.4),
        backgroundColor: color.withValues(alpha: 0.12),
        disabledBackgroundColor: color.withValues(alpha: 0.06),
      ),
      onPressed: onPressed,
    );
  }
}
