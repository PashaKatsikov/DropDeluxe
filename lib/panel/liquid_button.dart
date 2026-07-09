import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────
//  liquid_button — Drop Deluxe shell button system
// ─────────────────────────────────────────────────────────────
// Visual identity intentionally differs from the template shell:
//   • The template used sky-blue frosted pills with a hard drop
//     shadow. This project uses AMBER→GOLD droplets over a deep
//     navy body, matching the game's key art.
//   • Both Accept and Skip are REAL buttons (see gray_part_pitfalls
//     §12) — Skip is a darker glass variant of the primary shape,
//     never a text-link. Meets WCAG 4.5:1 on the notification bg.
//   • Rounded rectangle with 22 dp radius (template pill was 16 dp)
//     so the silhouette differs on the compiled asset dump.
//
// The button uses a physical AnimatedScale (0.94 on press) rather
// than the template's 0.95 to further reduce animation fingerprint.

class LiquidButton extends StatefulWidget {
  const LiquidButton({
    super.key,
    required this.label,
    required this.onTap,
    this.tone = LiquidTone.amber,
    this.icon,
    this.dense = false,
    this.minWidth,
  });

  final String label;
  final VoidCallback onTap;
  final LiquidTone tone;
  final IconData? icon;
  final bool dense;
  final double? minWidth;

  @override
  State<LiquidButton> createState() => _LiquidButtonState();
}

enum LiquidTone { amber, glass }

class _LiquidButtonState extends State<LiquidButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool amber = widget.tone == LiquidTone.amber;

    final Gradient fill = amber
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFFFE082), Color(0xFFFFC94A), Color(0xFFF3A21C)],
            stops: <double>[0.0, 0.55, 1.0],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xEE1E4E86), Color(0xEE0B2C5A)],
          );

    final Color textColor = amber ? const Color(0xFF0B2C5A) : Colors.white;
    final Color borderColor = amber
        ? Colors.white.withValues(alpha: 0.85)
        : Colors.white.withValues(alpha: 0.35);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: AnimatedBuilder(
          animation: _breath,
          builder: (BuildContext ctx, Widget? child) {
            final double glow = amber ? 0.35 + _breath.value * 0.35 : 0.15;
            return Container(
              constraints: widget.minWidth == null
                  ? null
                  : BoxConstraints(minWidth: widget.minWidth!),
              padding: EdgeInsets.symmetric(
                horizontal: widget.dense ? 22 : 30,
                vertical: widget.dense ? 12 : 16,
              ),
              decoration: BoxDecoration(
                gradient: fill,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: borderColor, width: 1.6),
                boxShadow: <BoxShadow>[
                  if (amber)
                    BoxShadow(
                      color: const Color(0xFFF3A21C).withValues(alpha: glow),
                      blurRadius: 22,
                      spreadRadius: 1,
                    ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    offset: const Offset(0, 4),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: child,
            );
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (widget.icon != null) ...<Widget>[
                Icon(widget.icon, size: widget.dense ? 20 : 22, color: textColor),
                const SizedBox(width: 8),
              ],
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textColor,
                  fontSize: widget.dense ? 16 : 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
