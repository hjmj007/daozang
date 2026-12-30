import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'pages.dart';

const jade = Color(0xff183f38),
    seal = Color(0xffa93e29),
    ivory = Color(0xfffaf6ea);

class Mountains extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0xffbb5943);
    c.drawCircle(Offset(s.width * .79, s.height * .32), s.height * .135, p);
    for (int z = 0; z < 5; z++) {
      final shape = Path()..moveTo(0, s.height);
      final rand = math.Random(z + 14);
      for (int i = 0; i <= 200; i++) {
        double t = i / 200;
        double y =
            1.12 -
            .72 * t +
            .12 * z +
            .084 * math.sin(t * 21 + z * 4) +
            .036 * math.cos(49 * t + z) +
            rand.nextDouble() * .038;
        shape.lineTo(s.width * t, s.height * y);
      }
      shape.lineTo(s.width, s.height);
      shape.close();
      c.drawPath(shape, p..color = jade.withValues(alpha: .10 + z * .073));
    }
    for (int j = 0; j < 3; j++) {
      double x = s.width * .62 + j * 16, y = 32 - j * 6.0;
      c.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + 4, y, x + 7, y + 4)
          ..quadraticBezierTo(x + 10, y - 1, x + 14, y - 1),
        p
          ..color = jade
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(Mountains old) => false;
}

class Paper extends StatelessWidget {
  final PageGrid grid;
  final String body;
  final int offset;
  final double size, dx, dy;
  final Color ink, paper;
  final List<(int, int)> matches, lines, notes;
  final void Function(int)? choose;
  const Paper({
    super.key,
    required this.grid,
    required this.body,
    required this.offset,
    required this.dx,
    required this.dy,
    required this.size,
    required this.ink,
    required this.paper,
    this.matches = const [],
    this.lines = const [],
    this.notes = const [],
    this.choose,
  });
  @override
  Widget build(BuildContext context) {
    final w = dx * grid.columns, h = dy * grid.rows;
    return ColoredBox(
      color: paper,
      child: Center(
        child: GestureDetector(
          onLongPressStart: choose == null
              ? null
              : (e) {
                  int? idx;
                  grid.walk(body, (i, x, y, c) {
                    if (x == (e.localPosition.dx / dx).floor() &&
                        y == (e.localPosition.dy / dy).floor())
                      idx = i;
                  });
                  if (idx != null) choose!(offset + idx!);
                },
          child: Semantics(
            label: body,
            child: CustomPaint(size: Size(w, h), painter: InkPage(this)),
          ),
        ),
      ),
    );
  }
}

class InkPage extends CustomPainter {
  final Paper a;
  InkPage(this.a);
  @override
  void paint(Canvas canvas, Size bounds) {
    final pen = Paint();
    final glyphs = <String, TextPainter>{};
    bool contains(List<(int, int)> ranges, int pos) =>
        ranges.any((r) => pos >= r.$1 && pos < r.$2);
    a.grid.walk(a.body, (i, x, y, ch) {
      final pos = i + a.offset, l = x * a.dx, t = y * a.dy;
      if (contains(a.matches, pos))
        canvas.drawRect(
          Rect.fromLTWH(l, t, a.dx, a.dy),
          pen..color = const Color(0x80e6a53a),
        );
      if (contains(a.lines, pos) || contains(a.notes, pos)) {
        pen.color = contains(a.notes, pos)
            ? const Color(0xffca9236)
            : const Color(0xffbb5141);
        canvas.drawRect(
          a.grid.vertical
              ? Rect.fromLTWH(l + 1, t, 1.5, a.dy)
              : Rect.fromLTWH(l, t + a.dy / 2 + a.size * .56, a.dx, 1.5),
          pen,
        );
      }
      if (ch.trim().isEmpty) return;
      final tp = glyphs.putIfAbsent(
        ch,
        () => TextPainter(
          text: TextSpan(
            text: ch,
            style: TextStyle(
              fontFamily: 'Song',
              fontSize: a.size,
              color: a.ink,
              height: 1.05,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      );
      tp.paint(
        canvas,
        Offset(l + (a.dx - tp.width) / 2, t + (a.dy - tp.height) / 2),
      );
    });
    for (final g in glyphs.values) {
      g.dispose();
    }
  }

  @override
  bool shouldRepaint(InkPage old) => old.a != a;
}

class Turn extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;
  final bool right;
  final Color color;
  const Turn({
    super.key,
    required this.animation,
    required this.child,
    required this.right,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, page) {
      if (animation.status != AnimationStatus.reverse) return page!;
      final t = animation.value, wave = math.sin(math.pi * t);
      return LayoutBuilder(
        builder: (context, b) {
          final w = b.maxWidth, fold = w * .22 * wave;
          return ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRect(clipper: Slice(t, right), child: page),
                Positioned(
                  top: -35,
                  bottom: -35,
                  left: (right ? w * (1 - t) : w * t) - (right ? 0 : fold),
                  width: fold,
                  child: Transform.rotate(
                    angle: (right ? -1 : 1) * wave * .025,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: wave * .35),
                            blurRadius: 20,
                          ),
                        ],
                        gradient: LinearGradient(
                          begin: right
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          end: right
                              ? Alignment.centerLeft
                              : Alignment.centerRight,
                          colors: [
                            Color.alphaBlend(Colors.black26, color),
                            color,
                            Color.alphaBlend(Colors.white24, color),
                            Color.alphaBlend(Colors.black12, color),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class Slice extends CustomClipper<Rect> {
  final double t;
  final bool right;
  Slice(this.t, this.right);
  @override
  Rect getClip(Size s) =>
      Rect.fromLTWH(right ? s.width * (1 - t) : 0, 0, s.width * t, s.height);
  @override
  bool shouldReclip(Slice old) => true;
}
