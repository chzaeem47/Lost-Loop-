import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Plays the original local Lottie animation. The fallback is only used
/// when the animation cannot be loaded.
class CustomLoader extends StatelessWidget {
  final double size;
  const CustomLoader({super.key, this.size = 56});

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
          errorBuilder: (context, error, stackTrace) => Center(
            child: SizedBox.square(
              dimension: (size * 0.55).clamp(0.0, 30.0).toDouble(),
              child: const CustomLoader(size:100)
            ),
          ),
        ),
      ),
    );
  }
}
