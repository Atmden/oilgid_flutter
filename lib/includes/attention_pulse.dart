import 'package:material_ui/material_ui.dart';
import 'package:oil_gid/themes/app_colors.dart';

/// Подсвечивает поле, которое пользователь ещё должен заполнить:
/// пульсирующая рамка, подсказка под полем и прокрутка к нему.
class AttentionPulse extends StatefulWidget {
  const AttentionPulse({
    super.key,
    required this.child,
    required this.active,
    this.hint,
  });

  final Widget child;
  final bool active;
  final String? hint;

  @override
  State<AttentionPulse> createState() => _AttentionPulseState();
}

class _AttentionPulseState extends State<AttentionPulse>
    with SingleTickerProviderStateMixin {
  static const _pulseCount = 4;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _activate();
  }

  @override
  void didUpdateWidget(covariant AttentionPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _activate();
    } else if (!widget.active && oldWidget.active) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  void _activate() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.active) return;
      Scrollable.maybeOf(context)?.position.ensureVisible(
        context.findRenderObject()!,
        alignment: 0.3,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _controller.value = 1;
        return;
      }
      _controller
          .repeat(reverse: true, count: _pulseCount * 2)
          .whenCompleteOrCancel(() {
            if (mounted && widget.active) _controller.value = 1;
          });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hint = widget.hint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = widget.active ? _controller.value : 0.0;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: widget.active
                      ? AppColors.accent.withValues(alpha: 0.5 + 0.5 * t)
                      : Colors.transparent,
                  width: 1 + 1.5 * t,
                ),
                boxShadow: [
                  if (widget.active)
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.35 * t),
                      blurRadius: 12 * t,
                      spreadRadius: 2 * t,
                    ),
                ],
              ),
              child: child,
            );
          },
          child: widget.child,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          child: widget.active && hint != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 6, left: 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.arrow_upward,
                        size: 16,
                        color: AppColors.accentDark,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          hint,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.accentDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
