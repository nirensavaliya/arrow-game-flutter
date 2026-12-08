import 'package:flutter/material.dart';
import 'package:get/get.dart';

class NativeAdShimmer extends StatefulWidget {
  final Color accent;
  final bool isDark;
  final Color surface;
  final double height;

  const NativeAdShimmer({
    super.key,
    required this.accent,
    required this.isDark,
    required this.surface,
    this.height = 336,
  });

  @override
  State<NativeAdShimmer> createState() => _NativeAdShimmerState();
}

class _NativeAdShimmerState extends State<NativeAdShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _animation = Tween<double>(
      begin: -1.5,
      end: 2.5,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _shimmerBox({
    double? width,
    required double height,
    double radius = 10,
  }) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(_animation.value - 1, 0),
              end: Alignment(_animation.value + 1, 0),
              colors: widget.isDark
                  ? const [
                      Color(0xFF252830),
                      Color(0xFF414650),
                      Color(0xFFBFC5CE),
                      Color(0xFF414650),
                      Color(0xFF252830),
                    ]
                  : const [
                      Color(0xFFD9DDE3),
                      Color(0xFFE9ECF0),
                      Color(0xFFFFFFFF),
                      Color(0xFFE9ECF0),
                      Color(0xFFD9DDE3),
                    ],
              stops: const [0.0, 0.30, 0.50, 0.70, 1.0],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: widget.isDark
              ? const Color(0xFF30343C)
              : const Color(0xFFE1E4E9),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const cardRadius = 28.0;

    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: widget.height,
        maxHeight: widget.height,
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: widget.surface,
          borderRadius: BorderRadius.circular(cardRadius),
          border: Border.all(color: widget.accent.withValues(alpha: 0.20)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _shimmerBox(width: 42, height: 42, radius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _shimmerBox(width: 120, height: 10),
                      const SizedBox(height: 8),
                      _shimmerBox(width: 175, height: 8),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: widget.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'ad_badge'.tr,
                    style: TextStyle(
                      color: widget.accent,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(child: _shimmerBox(height: double.infinity, radius: 16)),
            const SizedBox(height: 14),
            _shimmerBox(width: 190, height: 12),
            const SizedBox(height: 9),
            _shimmerBox(width: double.infinity, height: 9),
            const SizedBox(height: 7),
            _shimmerBox(width: 145, height: 9),
            const SizedBox(height: 14),
            _shimmerBox(width: double.infinity, height: 38, radius: 10),
          ],
        ),
      ),
    );
  }
}
