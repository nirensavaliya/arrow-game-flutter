import 'package:flutter/material.dart';

/// The app's dialog look, the same as the "Reset progress" confirmation:
/// rounded card, icon circle, centred title and text, buttons underneath.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.actions,
    this.message,
    this.content,
    this.color = accent,
  });

  static const Color accent = Color(0xFF8175FF);

  static bool _dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color ink(BuildContext context) =>
      _dark(context) ? const Color(0xFFF7F7FC) : const Color(0xFF14162A);

  static Color muted(BuildContext context) =>
      _dark(context) ? const Color(0xFF8E92AB) : const Color(0xFF6F7390);

  final IconData icon;
  final Color color;
  final String title;
  final String? message;
  final Widget? content;
  final List<Widget> actions;

  /// The filled button.
  static Widget primary({
    required String label,
    required VoidCallback? onPressed,
    IconData? icon,
    Color color = accent,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        disabledBackgroundColor: color.withValues(alpha: 0.5),
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: _label(label, icon),
    );
  }

  /// The outlined button.
  static Widget secondary({
    required BuildContext context,
    required String label,
    required VoidCallback? onPressed,
    IconData? icon,
  }) {
    final dark = _dark(context);

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: muted(context),
        side: BorderSide(
          color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.07),
        ),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: _label(label, icon),
    );
  }

  static Widget _label(String label, IconData? icon) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = _dark(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 25, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF12141F) : Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: (dark ? Colors.white : Colors.black).withValues(
              alpha: dark ? 0.08 : 0.055,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.32 : 0.10),
              blurRadius: 35,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 23, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: dark ? 0.16 : 0.09),
                  border: Border.all(color: color.withValues(alpha: 0.20)),
                ),
                child: Icon(icon, color: color, size: 33),
              ),
              const SizedBox(height: 19),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ink(context),
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: 9),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: muted(context),
                    fontSize: 14,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              if (content != null) ...[const SizedBox(height: 16), content!],
              const SizedBox(height: 23),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}
