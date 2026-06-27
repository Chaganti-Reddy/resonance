import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Frosted-glass card. Applies BackdropFilter blur + semi-transparent surface
/// + thin white border. Works best when content exists behind it to blur.
class GlassCard extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final double blur;
  final Color? tint;
  final Color? borderColor;
  final EdgeInsetsGeometry? padding;

  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.blur = 14.0,
    this.tint,
    this.borderColor,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            color: tint ?? AppColors.kSurface.withValues(alpha: 0.70),
            border: Border.all(
              color: borderColor ?? Colors.white.withValues(alpha: 0.07),
              width: 0.5,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Frosted-glass bottom sheet container. Use as the root widget in
/// showModalBottomSheet with backgroundColor: Colors.transparent.
class GlassSheet extends StatelessWidget {
  final Widget child;
  final double blur;

  const GlassSheet({super.key, required this.child, this.blur = 28.0});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(20)),
            color: AppColors.kSurface.withValues(alpha: 0.84),
            border: Border(
              top: BorderSide(
                color: Colors.white.withValues(alpha: 0.10),
                width: 0.5,
              ),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
