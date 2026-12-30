import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Plays the original local Lottie animation.
/// The fallback is only used when the animation cannot be loaded.
class CustomLoader extends StatelessWidget {
  final double size;
  final Color? color;

  const CustomLoader({super.key, this.size = 56, this.color});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Refreshing',
      liveRegion: true,
      child: SizedBox.square(
        dimension: size,
        child: Lottie.asset(
          'assets/animations/loading.json',
          fit: BoxFit.contain,
          animate: true,
          repeat: true,

          // Apply optional loader color.
          delegates: color != null
              ? LottieDelegates(
                  values: [
                    ValueDelegate.color(const ['**'], value: color!),
                  ],
                )
              : null,

          errorBuilder: (context, error, stackTrace) => Center(
            child: SizedBox.square(
              dimension: (size * 0.55).clamp(0.0, 30.0).toDouble(),
              child: const CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
