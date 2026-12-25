import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// An illustration that fills whatever space [child] leaves above it.
class IllustratedPage extends StatelessWidget {
  /// An SVG asset.
  final String scene;
  final Color color;
  final Color onColor;
  final Widget child;

  const IllustratedPage({
    super.key,
    required this.scene,
    required this.color,
    required this.onColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      // Scrolls when the text is large or the screen is short.
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 180),
                      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        // Out of the layout, which would otherwise use the
                        // picture's own height.
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: SvgPicture.asset(
                                scene,
                                fit: BoxFit.cover,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    minimum: const EdgeInsets.only(bottom: 20),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                      child: DefaultTextStyle.merge(
                        style: TextStyle(color: onColor),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
