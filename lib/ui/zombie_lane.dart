import 'dart:math';
import 'package:flutter/material.dart';
import 'theme.dart';

class ZombieLane extends StatelessWidget {
  final double danger;
  final int lives;
  final bool defeated;
  final bool compact;
  const ZombieLane({
    super.key,
    required this.danger,
    required this.lives,
    this.defeated = false,
    this.compact = false,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    label:
        'Zombie a ${(danger * 100).round()} por ciento del recorrido. $lives vidas.',
    child: Container(
      height: compact ? 80 : 138,
      decoration: BoxDecoration(
        color: nightCanvas,
        borderRadius: BorderRadius.circular(compact ? 16 : 22),
      ),
      child: Stack(
        children: [
          Positioned(
            left: compact ? 12 : 16,
            top: compact ? 5 : 12,
            child: Text(
              'ZONA DE GUARDIA',
              style: TextStyle(
                fontSize: compact ? 9 : 10,
                letterSpacing: 2,
                color: Colors.white.withValues(alpha: .65),
              ),
            ),
          ),
          Positioned(
            right: compact ? 10 : 14,
            top: compact ? 3 : 8,
            child: Row(
              children: List.generate(
                3,
                (i) => Icon(
                  i < lives
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: compact ? 16 : 20,
                  color: i < lives ? sun : Colors.white38,
                ),
              ),
            ),
          ),
          Positioned.fill(
            top: compact ? 18 : 28,
            child: CustomPaint(
              painter: _LanePainter(danger, defeated, compact: compact),
            ),
          ),
        ],
      ),
    ),
  );
}

class _LanePainter extends CustomPainter {
  final double progress;
  final bool defeated;
  final bool compact;
  _LanePainter(this.progress, this.defeated, {this.compact = false});
  @override
  void paint(Canvas c, Size s) {
    final ground = s.height - (compact ? 9 : 17);
    final line = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2;
    c.drawLine(Offset(16, ground), Offset(s.width - 16, ground), line);
    for (var x = 25.0; x < s.width; x += 24) {
      final dashY = ground + (compact ? 4 : 8);
      c.drawLine(Offset(x, dashY), Offset(x + 8, dashY), line);
    }
    final gate = Paint()
      ..color = accentCyan
      ..strokeWidth = 4;
    final gateX = s.width - (compact ? 24 : 30);
    final gateY = compact ? 13.0 : 22.0;
    c.drawLine(Offset(gateX, ground), Offset(gateX, compact ? 15 : 25), gate);
    c.drawCircle(Offset(gateX, gateY), compact ? 8 : 10, Paint()..color = sun);
    c.drawLine(
      Offset(gateX - (compact ? 4 : 5), gateY),
      Offset(gateX + (compact ? 4 : 5), gateY),
      Paint()
        ..color = navy
        ..strokeWidth = 3,
    );
    c.drawLine(
      Offset(gateX, gateY - (compact ? 4 : 5)),
      Offset(gateX, gateY + (compact ? 4 : 5)),
      Paint()
        ..color = navy
        ..strokeWidth = 3,
    );
    final x = 35 + (s.width - 110) * progress;
    if (defeated) {
      final centerY = compact ? 21.0 : 45.0;
      for (var i = 0; i < 8; i++) {
        final a = i * pi / 4;
        c.drawCircle(
          Offset(x + cos(a) * 22, centerY + sin(a) * 22),
          compact ? 2 : 3,
          Paint()..color = sun,
        );
      }
      return;
    }
    c.save();
    c.translate(x, ground - (compact ? 2 : 8));
    if (compact) c.scale(.56);
    final skin = Paint()..color = sun;
    final coat = Paint()..color = frenchBlue;
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-13, -45, 27, 30),
        const Radius.circular(6),
      ),
      coat,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-15, -72, 31, 29),
        const Radius.circular(8),
      ),
      skin,
    );
    c.drawRect(
      const Rect.fromLTWH(-11, -75, 22, 6),
      Paint()..color = accentCyan,
    );
    c.drawCircle(const Offset(-5, -59), 3, Paint()..color = navy);
    c.drawCircle(const Offset(9, -59), 3, Paint()..color = navy);
    c.drawLine(
      const Offset(0, -50),
      const Offset(9, -50),
      Paint()
        ..color = navy
        ..strokeWidth = 2,
    );
    final limbs = Paint()
      ..color = sun
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    final walk = sin(progress * 65) * 4;
    c.drawLine(const Offset(-6, -15), Offset(-9 + walk, 0), limbs);
    c.drawLine(const Offset(9, -15), Offset(12 - walk, 0), limbs);
    c.drawLine(
      const Offset(10, -36),
      const Offset(28, -33),
      Paint()
        ..color = sun
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
    c.drawRect(const Rect.fromLTWH(0, -39, 4, 12), Paint()..color = accentCyan);
    c.restore();
  }

  @override
  bool shouldRepaint(_LanePainter old) =>
      old.progress != progress ||
      old.defeated != defeated ||
      old.compact != compact;
}
