import 'package:flutter/material.dart';

class BannerAdShimmer extends StatefulWidget {
  final bool isDark;
  final Color surface;
  final double height;

  const BannerAdShimmer({
    super.key,
    required this.isDark,
    required this.surface,
    this.height = 60,
  });

  @override
  State<BannerAdShimmer> createState() => _BannerAdShimmerState();
}

class _BannerAdShimmerState extends State<BannerAdShimmer>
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

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.isDark
        ? const Color(0xFF30343C)
        : const Color(0xFFE1E4E9);

    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: Container(
        decoration: BoxDecoration(
          color: widget.surface,
          border: Border.all(
            color: widget.isDark
                ? const Color(0xFF414650)
                : const Color(0xFFD9DDE3),
            width: 0.4
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.all(10),
        child: AnimatedBuilder(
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
                  stops: const [0, 0.30, 0.50, 0.70, 1],
                ).createShader(bounds);
              },
              child: child,
            );
          },
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: baseColor,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 110,
                      height: 9,
                      decoration: BoxDecoration(
                        color: baseColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Container(
                      width: 170,
                      height: 7,
                      decoration: BoxDecoration(
                        color: baseColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 55,
                height: 30,
                decoration: BoxDecoration(
                  color: baseColor,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
