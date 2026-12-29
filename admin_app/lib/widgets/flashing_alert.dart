import 'package:flutter/material.dart';

/// Animated flashing alert banner/badge used in Admin app:
/// - Flashing RED for active "Flagged as Possible Scam" alerts (Req 18)
/// - Flashing PURPLE for advertiser review responses (Req 19)
class FlashingAlertBanner extends StatefulWidget {
  const FlashingAlertBanner({
    super.key,
    required this.color,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.compact = false,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool compact;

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
      duration: const Duration(milliseconds: 600),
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
          widget.color.withValues(alpha: 0.18),
          widget.color,
          _controller.value,
        )!;
        final fg = _controller.value > 0.45 ? Colors.white : widget.color;
        return Material(
          color: bg,
          borderRadius: BorderRadius.circular(widget.compact ? 6 : 10),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(widget.compact ? 6 : 10),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 8 : 12,
                vertical: widget.compact ? 4 : 10,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.compact ? 6 : 10),
                border: Border.all(color: widget.color, width: widget.compact ? 1.5 : 2),
              ),
              child: Row(
                mainAxisSize: widget.compact ? MainAxisSize.min : MainAxisSize.max,
                children: [
                  Icon(widget.icon, color: fg, size: widget.compact ? 16 : 22),
                  SizedBox(width: widget.compact ? 4 : 10),
                  if (widget.compact)
                    Text(
                      widget.title,
                      style: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    )
                  else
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
