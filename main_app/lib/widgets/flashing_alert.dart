import 'package:flutter/material.dart';

/// Pulsing / flashing alert banner used for scam flag workflows
/// (flashing RED for active scam flag, flashing PURPLE for advertiser response).
class FlashingAlertBanner extends StatefulWidget {
  const FlashingAlertBanner({
    super.key,
    required this.color,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  State<FlashingAlertBanner> createState() => _FlashingAlertBannerState();
}

class _FlashingAlertBannerState extends State<FlashingAlertBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final bg = Color.lerp(
          widget.color.withValues(alpha: 0.25),
          widget.color,
          _controller.value,
        )!;
        final fg = _controller.value > 0.45 ? Colors.white : widget.color;
        return Material(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: widget.color, width: 2),
              ),
              child: Row(
                children: [
                  Icon(widget.icon, color: fg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        if (widget.subtitle != null &&
                            widget.subtitle!.isNotEmpty)
                          Text(
                            widget.subtitle!,
                            style: TextStyle(color: fg, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                  if (widget.trailing != null) widget.trailing!,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
