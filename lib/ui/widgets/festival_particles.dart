import 'dart:math' as math;

import 'package:astral_game/data/models/festival.dart';
import 'package:flutter/material.dart';

/// 节日氛围粒子层：按 [mood] 绘制飘落 / 上升的轻量粒子。
///
/// 只用于首页风景卡与祝福卡片的装饰层，不接收手势，不参与布局占位。
class FestivalParticles extends StatefulWidget {
  const FestivalParticles({super.key, required this.mood, required this.color});

  final FestivalMood mood;

  /// 基础着色；实际绘制时会与白色混出多层次。
  final Color color;

  @override
  State<FestivalParticles> createState() => _FestivalParticlesState();
}

class _Particle {
  const _Particle({
    required this.x,
    required this.phase,
    required this.speed,
    required this.size,
    required this.sway,
    required this.rotation,
    required this.tint,
  });

  /// 水平基准位置（0–1）。
  final double x;

  /// 生命周期相位（0–1），让粒子错开分布。
  final double phase;

  /// 相对动画速度倍率。
  final double speed;

  final double size;

  /// 水平摆动幅度（占宽度比例）。
  final double sway;

  final double rotation;

  final Color tint;
}

class _FestivalParticlesState extends State<FestivalParticles>
    with SingleTickerProviderStateMixin {
  static const _cycle = Duration(seconds: 10);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _cycle,
  )..repeat();

  late List<_Particle> _particles = _buildParticles(widget.mood, widget.color);

  @override
  void didUpdateWidget(FestivalParticles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood || oldWidget.color != widget.color) {
      _particles = _buildParticles(widget.mood, widget.color);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static List<_Particle> _buildParticles(FestivalMood mood, Color color) {
    final (count, minSize, maxSize, speedMin, speedMax, sway) = switch (mood) {
      FestivalMood.none => (0, 0.0, 0.0, 0.0, 0.0, 0.0),
      FestivalMood.snow => (34, 2.0, 4.5, 0.55, 1.0, 0.02),
      FestivalMood.petal => (22, 4.0, 7.0, 0.45, 0.8, 0.035),
      FestivalMood.lantern => (10, 6.0, 10.0, 0.3, 0.5, 0.02),
      FestivalMood.heart => (16, 3.5, 6.0, 0.35, 0.6, 0.03),
      FestivalMood.confetti => (30, 3.0, 6.0, 0.7, 1.3, 0.03),
      FestivalMood.moon => (26, 1.2, 2.6, 0.0, 0.0, 0.0),
      FestivalMood.pumpkin => (12, 5.0, 8.0, 0.4, 0.7, 0.025),
      FestivalMood.leaf => (18, 4.0, 7.0, 0.45, 0.9, 0.04),
      FestivalMood.drizzle => (38, 5.0, 11.0, 1.5, 2.4, 0.008),
    };

    final random = math.Random(0x5A57 + mood.index);
    final tints = [
      color,
      Colors.white,
      Color.lerp(color, Colors.white, 0.45) ?? Colors.white,
    ];

    return List.generate(count, (index) {
      return _Particle(
        x: random.nextDouble(),
        phase: random.nextDouble(),
        speed: speedMin + random.nextDouble() * (speedMax - speedMin),
        size: minSize + random.nextDouble() * (maxSize - minSize),
        sway: sway * (0.5 + random.nextDouble()),
        rotation: random.nextDouble() * math.pi * 2,
        tint: tints[index % tints.length],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mood == FestivalMood.none) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _ParticlePainter(
                mood: widget.mood,
                particles: _particles,
                progress: _controller.value,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _ParticlePainter extends CustomPainter {
  const _ParticlePainter({
    required this.mood,
    required this.particles,
    required this.progress,
  });

  final FestivalMood mood;
  final List<_Particle> particles;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()..isAntiAlias = true;
    final rise = mood == FestivalMood.lantern || mood == FestivalMood.heart;
    final twinkle = mood == FestivalMood.moon;

    for (final particle in particles) {
      final t = (progress * particle.speed + particle.phase) % 1.0;
      final x =
          particle.x * size.width +
          math.sin((t * 2 + particle.phase) * math.pi * 2) *
              particle.sway *
              size.width;
      final y = twinkle
          ? particle.phase * size.height
          : (rise ? size.height * (1 - t) : size.height * t);

      final double alpha;
      if (twinkle) {
        final blink =
            0.5 + 0.5 * math.sin(progress * math.pi * 2 + particle.phase * 6);
        alpha = 0.16 + 0.32 * blink;
      } else {
        alpha = 0.2 + 0.38 * math.sin(t * math.pi);
      }
      paint.color = particle.tint.withValues(alpha: alpha);

      _drawShape(canvas, paint, particle, Offset(x, y), t);
    }
  }

  void _drawShape(
    Canvas canvas,
    Paint paint,
    _Particle particle,
    Offset center,
    double t,
  ) {
    final size = particle.size;
    switch (mood) {
      case FestivalMood.none:
        return;
      case FestivalMood.snow:
        canvas.drawCircle(center, size, paint);
      case FestivalMood.drizzle:
        paint.strokeWidth = 1.1;
        paint.strokeCap = StrokeCap.round;
        canvas.drawLine(
          center.translate(0, -size),
          center.translate(0, size),
          paint,
        );
      case FestivalMood.petal:
      case FestivalMood.leaf:
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(particle.rotation + t * math.pi * 2);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: size * 1.7, height: size),
          paint,
        );
        canvas.restore();
      case FestivalMood.lantern:
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: size, height: size * 1.3),
          Radius.circular(size * 0.45),
        );
        canvas.drawRRect(rect, paint);
        paint.strokeWidth = 1;
        canvas.drawLine(
          center.translate(0, -size * 0.65),
          center.translate(0, -size * 0.65).translate(0, -2),
          paint,
        );
      case FestivalMood.heart:
        final path = Path()
          ..moveTo(center.dx, center.dy + size * 0.9)
          ..cubicTo(
            center.dx - size * 1.6,
            center.dy - size * 0.2,
            center.dx - size * 0.7,
            center.dy - size * 1.2,
            center.dx,
            center.dy - size * 0.35,
          )
          ..cubicTo(
            center.dx + size * 0.7,
            center.dy - size * 1.2,
            center.dx + size * 1.6,
            center.dy - size * 0.2,
            center.dx,
            center.dy + size * 0.9,
          )
          ..close();
        canvas.drawPath(path, paint);
      case FestivalMood.confetti:
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(particle.rotation + t * math.pi * 4);
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: size,
            height: size * 0.45,
          ),
          paint,
        );
        canvas.restore();
      case FestivalMood.moon:
        canvas.drawCircle(center, size, paint);
        paint.color = paint.color.withValues(alpha: paint.color.a * 0.35);
        canvas.drawCircle(center, size * 2.2, paint);
      case FestivalMood.pumpkin:
        canvas.drawOval(
          Rect.fromCenter(
            center: center.translate(0, size * 0.15),
            width: size * 1.3,
            height: size,
          ),
          paint,
        );
        paint.strokeWidth = 1.2;
        canvas.drawLine(
          center.translate(0, -size * 0.35),
          center.translate(0, -size * 0.6),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.mood != mood ||
        oldDelegate.particles != particles;
  }
}
