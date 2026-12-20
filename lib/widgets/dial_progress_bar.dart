import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../providers/theme_provider.dart';

class DialProgressBar extends StatefulWidget {
  final double progress; // 0.0 to 1.0
  final bool isPlaying;
  final ProgressBarStyle style;
  final Color activeColor;
  final Color inactiveColor;
  final Color thumbColor;
  final ValueChanged<double>? onSeek;
  final bool interactive;

  const DialProgressBar({
    super.key,
    required this.progress,
    required this.isPlaying,
    required this.style,
    required this.activeColor,
    required this.inactiveColor,
    this.thumbColor = Colors.white,
    this.onSeek,
    this.interactive = true,
  });

  @override
  State<DialProgressBar> createState() => _DialProgressBarState();
}

class _DialProgressBarState extends State<DialProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;
  double? _dragProgress;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _syncWaveAnimation();
  }

  @override
  void didUpdateWidget(covariant DialProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying ||
        oldWidget.style != widget.style) {
      _syncWaveAnimation();
    }
  }

  void _syncWaveAnimation() {
    if (widget.style == ProgressBarStyle.wave && widget.isPlaying) {
      if (!_waveController.isAnimating) {
        _waveController.repeat();
      }
    } else {
      _waveController.stop();
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  void _updateDrag(Offset localPosition, double width) {
    if (!widget.interactive || width <= 0) return;
    final next = (localPosition.dx / width).clamp(0.0, 1.0);
    setState(() => _dragProgress = next);
  }

  @override
  Widget build(BuildContext context) {
    final effectiveProgress = (_dragProgress ?? widget.progress).clamp(0.0, 1.0);

    if (widget.style == ProgressBarStyle.plain && widget.interactive) {
      return SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 4,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          activeTrackColor: widget.activeColor,
          inactiveTrackColor: widget.inactiveColor,
          thumbColor: widget.thumbColor,
          overlayColor: widget.activeColor.withValues(alpha: 0.2),
        ),
        child: Slider(
          value: effectiveProgress,
          onChanged: (val) => widget.onSeek?.call(val),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: widget.interactive
              ? (d) => _updateDrag(d.localPosition, width)
              : null,
          onHorizontalDragUpdate: widget.interactive
              ? (d) => _updateDrag(d.localPosition, width)
              : null,
          onHorizontalDragEnd: widget.interactive
              ? (_) {
                  if (_dragProgress != null) {
                    widget.onSeek?.call(_dragProgress!);
                  }
                  setState(() => _dragProgress = null);
                }
              : null,
          onTapDown: widget.interactive
              ? (d) {
                  final next = (d.localPosition.dx / width).clamp(0.0, 1.0);
                  widget.onSeek?.call(next);
                }
              : null,
          child: SizedBox(
            height: widget.interactive ? 32 : 6,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _waveController,
              builder: (_, __) => CustomPaint(
                painter: _DialProgressPainter(
                  progress: effectiveProgress,
                  phase: _waveController.value * 2 * math.pi,
                  style: widget.style,
                  isPlaying: widget.isPlaying,
                  activeColor: widget.activeColor,
                  inactiveColor: widget.inactiveColor,
                  thumbColor: widget.thumbColor,
                  showThumb: widget.interactive,
                  isDragging: _dragProgress != null,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DialProgressPainter extends CustomPainter {
  final double progress;
  final double phase;
  final ProgressBarStyle style;
  final bool isPlaying;
  final Color activeColor;
  final Color inactiveColor;
  final Color thumbColor;
  final bool showThumb;
  final bool isDragging;

  _DialProgressPainter({
    required this.progress,
    required this.phase,
    required this.style,
    required this.isPlaying,
    required this.activeColor,
    required this.inactiveColor,
    required this.thumbColor,
    required this.showThumb,
    required this.isDragging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final pad = showThumb ? 8.0 : 0.0;
    final trackW = (size.width - pad * 2).clamp(1.0, double.infinity);
    final activeX = pad + trackW * progress;
    final strokeW = showThumb ? 4.0 : 2.5;

    // Inactive background track
    final inactivePaint = Paint()
      ..color = inactiveColor
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(pad, cy), Offset(pad + trackW, cy), inactivePaint);

    if (style == ProgressBarStyle.wave && activeX > pad + 2) {
      final path = Path();
      final amp = showThumb ? (isPlaying ? 3.6 : 1.8) : 1.2;
      final freq = showThumb ? 0.14 : 0.18;
      path.moveTo(pad, cy + math.sin(phase) * amp);
      for (double x = pad + 2; x <= activeX; x += 2) {
        final y = cy + math.sin((x - pad) * freq - phase) * amp;
        path.lineTo(x, y);
      }
      final glowPaint = Paint()
        ..color = activeColor.withValues(alpha: 0.35)
        ..strokeWidth = strokeW + 5
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawPath(path, glowPaint);

      final wavePaint = Paint()
        ..color = activeColor
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, wavePaint);
    } else if (activeX > pad) {
      if (style == ProgressBarStyle.glow) {
        final haloPaint = Paint()
          ..color = activeColor.withValues(alpha: 0.45)
          ..strokeWidth = strokeW + 7
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
        canvas.drawLine(Offset(pad, cy), Offset(activeX, cy), haloPaint);
      }
      final activePaint = Paint()
        ..color = activeColor
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(pad, cy), Offset(activeX, cy), activePaint);
    }

    if (showThumb) {
      final thumbRadius = isDragging ? 8.5 : 6.5;
      if (style == ProgressBarStyle.glow) {
        canvas.drawCircle(
          Offset(activeX, cy),
          thumbRadius + 4,
          Paint()..color = activeColor.withValues(alpha: 0.35),
        );
      }
      canvas.drawCircle(
        Offset(activeX, cy),
        thumbRadius,
        Paint()..color = thumbColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DialProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.phase != phase ||
        oldDelegate.style != style ||
        oldDelegate.isPlaying != isPlaying ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.isDragging != isDragging;
  }
}
