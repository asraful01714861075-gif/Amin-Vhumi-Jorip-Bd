
import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() {
  runApp(const AminBhumiApp());
}

class AminBhumiApp extends StatelessWidget {
  const AminBhumiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'আমিন ভূমি জরিপ',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF087B55),
        scaffoldBackgroundColor: const Color(0xFFF3F6F5),
      ),
      home: const SurveyHome(),
    );
  }
}

class Parcel {
  final List<Offset> points;
  final Color color;
  final String name;

  Parcel(this.points, this.color, this.name);
}

class SurveyHome extends StatefulWidget {
  const SurveyHome({super.key});

  @override
  State<SurveyHome> createState() => _SurveyHomeState();
}

class _SurveyHomeState extends State<SurveyHome> {
  final List<Offset> points = [];
  final List<Parcel> parcels = [];

  double scaleFeet = 10;
  bool divided = false;
  int plotCount = 2;

  final List<Color> colors = [
    const Color(0xFFB9E5D0),
    const Color(0xFFFFD59B),
    const Color(0xFFAED8F4),
    const Color(0xFFE8C3F2),
    const Color(0xFFF5B8B8),
    const Color(0xFFC9D4A8),
    const Color(0xFFFFE69A),
    const Color(0xFFB9D4E8),
  ];

  double polygonArea(List<Offset> p) {
    if (p.length < 3) return 0;
    double sum = 0;
    for (int i = 0; i < p.length; i++) {
      final a = p[i];
      final b = p[(i + 1) % p.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  double areaSqFt(List<Offset> p) {
    return polygonArea(p) * math.pow(scaleFeet / 40, 2);
  }

  double get totalArea {
    if (divided) {
      return parcels.fold(0, (sum, p) => sum + areaSqFt(p.points));
    }
    return areaSqFt(points);
  }

  double get decimal => totalArea / 435.6;
  double get katha => totalArea / 720;
  double get bigha => totalArea / 14400;
  double get acre => totalArea / 43560;

  void undo() {
    setState(() {
      if (divided && parcels.isNotEmpty) {
        parcels.clear();
        divided = false;
      } else if (points.isNotEmpty) {
        points.removeLast();
      }
    });
  }

  void clearDrawing() {
    setState(() {
      points.clear();
      parcels.clear();
      divided = false;
    });
  }

  List<Offset> clip(
    List<Offset> polygon,
    double x,
    bool keepLeft,
  ) {
    final result = <Offset>[];
    if (polygon.length < 3) return result;

    for (int i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[(i + 1) % polygon.length];

      final insideA = keepLeft ? a.dx <= x : a.dx >= x;
      final insideB = keepLeft ? b.dx <= x : b.dx >= x;

      if (insideA && insideB) {
        result.add(b);
      } else if (insideA && !insideB) {
        final t = (x - a.dx) / (b.dx - a.dx);
        result.add(Offset(x, a.dy + t * (b.dy - a.dy)));
      } else if (!insideA && insideB) {
        final t = (x - a.dx) / (b.dx - a.dx);
        result.add(Offset(x, a.dy + t * (b.dy - a.dy)));
        result.add(b);
      }
    }
    return result;
  }

  List<Offset> clipBand(
    List<Offset> polygon,
    double left,
    double right,
  ) {
    return clip(clip(polygon, left, false), right, true);
  }

  void divideInto(int count, {bool automatic = false}) {
    if (points.length < 3) {
      message('আগে কমপক্ষে ৩টি পয়েন্ট দিয়ে জমি আঁকুন।');
      return;
    }

    final source = List<Offset>.from(points);
    final minX = source.map((p) => p.dx).reduce(math.min);
    final maxX = source.map((p) => p.dx).reduce(math.max);
    final minY = source.map((p) => p.dy).reduce(math.min);
    final maxY = source.map((p) => p.dy).reduce(math.max);

    final vertical = !automatic || (maxX - minX) >= (maxY - minY);

    if (!vertical) {
      final rotated = source.map((p) => Offset(p.dy, p.dx)).toList();
      final min = minY;
      final max = maxY;
      final result = <Parcel>[];

      for (int i = 0; i < count; i++) {
        final a = min + (max - min) * i / count;
        final b = min + (max - min) * (i + 1) / count;
        final part = clipBand(rotated, a, b)
            .map((p) => Offset(p.dy, p.dx))
            .toList();

        if (part.length >= 3 && polygonArea(part) > 0.01) {
          result.add(Parcel(part, colors[i % colors.length], 'প্লট ${i + 1}'));
        }
      }
      setState(() {
        parcels
          ..clear()
          ..addAll(result);
        divided = true;
      });
      return;
    }

    final result = <Parcel>[];
    for (int i = 0; i < count; i++) {
      final left = minX + (maxX - minX) * i / count;
      final right = minX + (maxX - minX) * (i + 1) / count;
      final part = clipBand(source, left, right);

      if (part.length >= 3 && polygonArea(part) > 0.01) {
        result.add(Parcel(part, colors[i % colors.length], 'প্লট ${i + 1}'));
      }
    }

    setState(() {
      parcels
        ..clear()
        ..addAll(result);
      divided = true;
    });
  }

  void directDivide() => divideInto(2);

  void automaticDivide() => divideInto(2, automatic: true);

  void plotDivide() {
    if (points.length < 3) {
      message('আগে জমির সীমানা আঁকুন।');
      return;
    }

    final controller = TextEditingController(text: '4');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('প্লট তৈরি করে বণ্টন'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'কতটি প্লট তৈরি করবেন?',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final n = int.tryParse(controller.text) ?? 0;
              if (n < 2 || n > 8) {
                message('২ থেকে ৮টি প্লট নির্বাচন করুন।');
                return;
              }
              Navigator.pop(ctx);
              divideInto(n);
            },
            child: const Text('তৈরি করুন'),
          ),
        ],
      ),
    );
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  void settings() {
    final controller = TextEditingController(
      text: scaleFeet.toString(),
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('জরিপ সেটিংস'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'প্রতি ৪০ ড্রয়িং পিক্সেল = কত ফুট?',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text);
              if (value != null && value > 0) {
                setState(() {
                  scaleFeet = value;
                  parcels.clear();
                  divided = false;
                });
                Navigator.pop(ctx);
              }
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
  }

  Widget stat(String title, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(title, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: Color(0xFF087B55),
            ),
          ),
        ],
      ),
    );
  }

  Widget unit(String name, double value) {
    return Expanded(
      child: Column(
        children: [
          Text(name, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 3),
          Text(
            value.toStringAsFixed(3),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget actionButton(
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return Expanded(
      child: FilledButton(
        onPressed: action,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 11),
          minimumSize: const Size(0, 58),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF087B55),
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                stat('মোট জমির পরিমাণ', decimal.toStringAsFixed(3)),
                stat('বাহু', points.length.toString()),
                stat('স্কেল', scaleFeet.toStringAsFixed(1)),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Stack(
                    children: [
                      GestureDetector(
                        onTapDown: (details) {
                          if (divided) {
                            message('নতুন আঁকার আগে Delete চাপুন।');
                            return;
                          }
                          setState(() {
                            points.add(details.localPosition);
                          });
                        },
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: SurveyPainter(
                            points: points,
                            parcels: parcels,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 7,
                        top: 12,
                        child: Column(
                          children: [
                            toolbar(Icons.undo, 'Back', undo),
                            const SizedBox(height: 9),
                            toolbar(Icons.delete_outline, 'Delete', clearDrawing),
                            const SizedBox(height: 9),
                            toolbar(Icons.settings, 'Settings', settings),
                          ],
                        ),
                      ),
                      if (points.isEmpty && parcels.isEmpty)
                        const Center(
                          child: Text(
                            'এখানে জমির প্রতিটি কোণ স্পর্শ করে আঁকুন\n'
                            'কমপক্ষে ৩টি পয়েন্ট দিন',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 6),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                unit('শতাংশ', decimal),
                unit('কাঠা', katha),
                unit('বিঘা', bigha),
                unit('একর', acre),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 0, 9, 5),
            child: Row(
              children: [
                actionButton(
                  Icons.grid_view_rounded,
                  'প্লট তৈরি করে বণ্টন',
                  plotDivide,
                ),
                const SizedBox(width: 5),
                actionButton(
                  Icons.call_split_rounded,
                  'সরাসরি বণ্টন',
                  directDivide,
                ),
                const SizedBox(width: 5),
                actionButton(
                  Icons.auto_awesome,
                  'অটোমেটিক বণ্টন',
                  automaticDivide,
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
        ],
      ),
    );
  }

  Widget toolbar(
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return Material(
      color: const Color(0xFF087B55),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: action,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 49,
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 21),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SurveyPainter extends CustomPainter {
  final List<Offset> points;
  final List<Parcel> parcels;

  SurveyPainter({
    required this.points,
    required this.parcels,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.13)
      ..strokeWidth = 0.6;

    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (parcels.isNotEmpty) {
      for (final parcel in parcels) {
        drawPolygon(
          canvas,
          parcel.points,
          parcel.color,
          parcel.name,
        );
      }
      return;
    }

    if (points.isEmpty) return;

    final linePaint = Paint()
      ..color = const Color(0xFF087B55)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    final path = Path()..moveTo(points.first.dx, points.first.dy);

    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    if (points.length >= 3) {
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFB9E5D0).withValues(alpha: 0.55)
          ..style = PaintingStyle.fill,
      );
    }

    canvas.drawPath(path, linePaint);

    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(
        points[i],
        5,
        Paint()..color = const Color(0xFF087B55),
      );
      drawText(
        canvas,
        '${i + 1}',
        points[i] + const Offset(6, -17),
        Colors.black87,
        11,
      );
    }
  }

  void drawPolygon(
    Canvas canvas,
    List<Offset> points,
    Color color,
    String name,
  ) {
    if (points.length < 3) return;

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF087B55)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );

    final center = points.reduce(
      (a, b) => Offset(a.dx + b.dx, a.dy + b.dy),
    ) / points.length.toDouble();

    drawText(canvas, name, center, Colors.black, 13);
  }

  void drawText(
    Canvas canvas,
    String text,
    Offset position,
    Color color,
    double size,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    painter.paint(canvas, position);
  }

  @override
  bool shouldRepaint(covariant SurveyPainter oldDelegate) => true;
}
