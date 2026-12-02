import 'dart:math' as math;
import 'package:flutter/material.dart';

/// All artwork is drawn from original vector primitives, offline and resolution independent.
const gardenColors = [
  Color(0xffff8fa9),
  Color(0xffffba67),
  Color(0xff83dcb0),
  Color(0xff8fc9fa),
  Color(0xffc4a1f7),
  Color(0xffffdb73),
  Color(0xfff38d7f),
  Color(0xffafde87),
  Color(0xffefd18f),
  Color(0xff74c9a2),
];

class GardenArt extends StatelessWidget {
  const GardenArt({
    super.key,
    required this.kind,
    this.glyph,
    this.size = 64,
    this.celebrate = false,
  });
  final int kind;
  final String? glyph;
  final double size;
  final bool celebrate;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: GardenArtPainter(kind, glyph: glyph, celebrate: celebrate),
    ),
  );
}

class GardenArtPainter extends CustomPainter {
  const GardenArtPainter(this.kind, {this.glyph, this.celebrate = false});
  final int kind;
  final String? glyph;
  final bool celebrate;

  @override
  void paint(Canvas canvas, Size size) {
    final d = math.min(size.width, size.height);
    drawGardenFriend(
      canvas,
      size.center(Offset.zero),
      d * .44,
      kind,
      glyph: glyph,
      celebrate: celebrate,
    );
  }

  @override
  bool shouldRepaint(covariant GardenArtPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.glyph != glyph ||
      oldDelegate.celebrate != celebrate;
}

void drawGardenFriend(
  Canvas canvas,
  Offset center,
  double radius,
  int kind, {
  String? glyph,
  bool celebrate = false,
}) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(radius / 40);
  final k = kind.abs() % gardenColors.length;
  final base = gardenColors[k];
  final outline = Color.lerp(base, const Color(0xff3f3a51), .37)!;
  final p = Paint();
  canvas.drawOval(
    const Rect.fromLTRB(-29, 30, 29, 39),
    p..color = const Color(0x28000000),
  );
  final shape = Path();
  switch (k) {
    case 0: // rounded blossom
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3;
        shape.addOval(
          Rect.fromCircle(
            center: Offset(math.cos(a) * 17, math.sin(a) * 17),
            radius: 18,
          ),
        );
      }
      break;
    case 1: // mango
      shape.moveTo(-4, -33);
      shape.cubicTo(26, -41, 37, -7, 28, 17);
      shape.cubicTo(18, 40, -36, 40, -37, 4);
      shape.cubicTo(-37, -12, -15, -20, -4, -33);
      shape.close();
      break;
    case 2: // sprout
      shape.addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-34, -24, 34, 34),
          const Radius.circular(28),
        ),
      );
      break;
    case 3: // rounded diamond
      shape.moveTo(0, -37);
      shape.quadraticBezierTo(7, -37, 34, -8);
      shape.quadraticBezierTo(43, 1, 33, 12);
      shape.lineTo(8, 34);
      shape.quadraticBezierTo(0, 42, -10, 33);
      shape.lineTo(-34, 9);
      shape.quadraticBezierTo(-42, 0, -33, -9);
      shape.close();
      break;
    case 4: // berry
      shape.moveTo(0, -29);
      shape.cubicTo(38, -48, 47, 3, 25, 26);
      shape.quadraticBezierTo(0, 50, -25, 26);
      shape.cubicTo(-47, 3, -38, -48, 0, -29);
      shape.close();
      break;
    case 5: // star
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + math.pi * i / 5;
        final r = i.isEven ? 37.0 : 24.0;
        final point = Offset(math.cos(a) * r, math.sin(a) * r);
        if (i == 0) {
          shape.moveTo(point.dx, point.dy);
        } else {
          shape.lineTo(point.dx, point.dy);
        }
      }
      shape.close();
      break;
    case 6:
      shape.addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-35, -30, 35, 34),
          const Radius.circular(16),
        ),
      );
      break;
    case 7:
      shape.addOval(const Rect.fromLTRB(-35, -29, 35, 33));
      break;
    case 8:
      shape.moveTo(0, -37);
      shape.cubicTo(8, -24, 36, -11, 34, 13);
      shape.cubicTo(32, 41, -32, 41, -34, 13);
      shape.cubicTo(-36, -11, -8, -24, 0, -37);
      shape.close();
      break;
    case 9:
      shape.addOval(const Rect.fromLTRB(-37, -34, 37, 34));
      break;
  }
  canvas.drawPath(
    shape,
    p
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(base, Colors.white, .44)!,
          base,
          Color.lerp(base, outline, .23)!,
        ],
      ).createShader(const Rect.fromLTRB(-40, -40, 40, 40)),
  );
  canvas.drawPath(
    shape,
    p
      ..shader = null
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.7,
  );
  p.style = PaintingStyle.fill;
  canvas.drawOval(
    const Rect.fromLTWH(-22, -21, 17, 7),
    p..color = const Color(0x70ffffff),
  );

  if ([1, 2, 4, 7, 8, 9].contains(k)) {
    final leaf = Path()
      ..moveTo(0, -26)
      ..quadraticBezierTo(2, -46, 20, -39)
      ..quadraticBezierTo(19, -26, 0, -26)
      ..close();
    canvas.drawPath(leaf, p..color = const Color(0xff398761));
    canvas.drawPath(
      Path()
        ..moveTo(0, -26)
        ..quadraticBezierTo(-5, -46, -21, -40)
        ..quadraticBezierTo(-21, -26, 0, -26)
        ..close(),
      p..color = const Color(0xff69ab77),
    );
  }

  if (glyph != null) {
    final text = TextPainter(
      text: TextSpan(
        text: glyph,
        style: const TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w900,
          color: Color(0xff293c37),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 62);
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2 - 5));
  }
  final y = glyph == null ? 2.0 : 18.0;
  final eyeX = glyph == null ? 11.0 : 9.0;
  for (final x in [-eyeX, eyeX]) {
    if (celebrate) {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(x, y), width: 9, height: 8),
        math.pi,
        math.pi,
        false,
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xff30333b),
      );
      p.style = PaintingStyle.fill;
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 5.5, height: 7.5),
        p..color = const Color(0xff30333b),
      );
      canvas.drawCircle(Offset(x - 1, y - 1.5), 1.1, p..color = Colors.white);
    }
  }
  for (final x in [-19.0, 19.0]) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, y + 7), width: 10, height: 5),
      p..color = const Color(0x98ed7189),
    );
  }
  canvas.drawArc(
    Rect.fromCenter(center: Offset(0, y + 5), width: 9, height: 8),
    0,
    math.pi,
    false,
    p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xff30333b),
  );
  canvas.restore();
}

class GardenHero extends StatelessWidget {
  const GardenHero({super.key, this.kind = 2, this.celebrate = false});
  final int kind;
  final bool celebrate;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 560),
    curve: Curves.easeOutBack,
    builder: (context, value, child) =>
        Transform.scale(scale: .82 + .18 * value, child: child),
    child: CustomPaint(painter: _HeroPainter(kind, celebrate)),
  );
}

class _HeroPainter extends CustomPainter {
  const _HeroPainter(this.kind, this.celebrate);
  final int kind;
  final bool celebrate;
  @override
  void paint(Canvas canvas, Size size) {
    final d = math.min(size.width, size.height);
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, d * .44, Paint()..color = const Color(0x55ffffff));
    drawGardenFriend(
      canvas,
      c + Offset(-d * .26, d * .20),
      d * .21,
      0,
      celebrate: true,
    );
    drawGardenFriend(
      canvas,
      c + Offset(d * .28, -d * .19),
      d * .20,
      5,
      celebrate: true,
    );
    drawGardenFriend(
      canvas,
      c + Offset(0, d * .04),
      d * .40,
      kind,
      celebrate: celebrate,
    );
    final paint = Paint()
      ..color = const Color(0xfffffff2)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (final pos in [
      c + Offset(-d * .36, -d * .31),
      c + Offset(d * .39, d * .30),
    ]) {
      canvas.drawLine(pos.translate(-4, 0), pos.translate(4, 0), paint);
      canvas.drawLine(pos.translate(0, -4), pos.translate(0, 4), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.celebrate != celebrate;
}

class GardenBurstPainter extends CustomPainter {
  GardenBurstPainter(this.progress, this.celebration);
  final double progress;
  final bool celebration;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = size.center(Offset.zero);
    final distance =
        math.min(size.width, size.height) * (celebration ? .49 : .38);
    final count = celebration ? 34 : 16;
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final angle = (i * 2.399963);
      final r =
          distance *
          (.45 + (i % 5) * .12) *
          Curves.easeOutCubic.transform(progress);
      final offset =
          center +
          Offset(
            math.cos(angle) * r,
            math.sin(angle) * r + progress * progress * 24,
          );
      paint.color = gardenColors[i % gardenColors.length].withValues(
        alpha: (1 - progress).clamp(0, 1).toDouble(),
      );
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      canvas.rotate(angle + progress * 6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 7, height: 4),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant GardenBurstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.celebration != celebration;
}
