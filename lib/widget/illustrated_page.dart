import 'package:flutter/material.dart';

/// An illustration that fills whatever space [child] leaves above it.
class IllustratedPage extends StatelessWidget {
  final String image;

  /// Keeps the person in view when the picture is cropped.
  final Alignment imageAlignment;
  final Color color;
  final Color onColor;
  final Widget child;

  const IllustratedPage({
    super.key,
    required this.image,
    required this.imageAlignment,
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
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        image: DecorationImage(
                          image: AssetImage(image),
                          fit: BoxFit.cover,
                          alignment: imageAlignment,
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
