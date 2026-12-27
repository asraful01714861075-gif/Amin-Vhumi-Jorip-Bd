
import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() {
  runApp(const AminBhumiJoripApp());
}

class AminBhumiJoripApp extends StatelessWidget {
  const AminBhumiJoripApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'আমিন ভূমি জরিপ',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF087B58),
        scaffoldBackgroundColor: const Color(0xFFF3F6F4),
        fontFamily: 'Roboto',
      ),
      home: const SurveyHome(),
    );
  }
}

class SurveyHome extends StatefulWidget {
  const SurveyHome({super.key});

  @override
  State<SurveyHome> createState() => _SurveyHomeState();
}

class _SurveyHomeState extends State<SurveyHome> {
  final List<Offset> points = [];
  double feetPerPixel = 1.0;
  String landName = 'নতুন জমি';
  bool showDiagonals = true;

  double get areaPixels {
    if (points.length < 3) return 0;
    double sum = 0;
    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  double get areaSqFt => areaPixels * feetPerPixel * feetPerPixel;
  double get decimal => areaSqFt / 435.6;
  double get katha => areaSqFt / 720;
  double get bigha => areaSqFt / 14400;
  double get acre => areaSqFt / 43560;

  double sideLength(int index) {
    if (points.length < 2) return 0;
    final a = points[index];
    final b = points[(index + 1) % points.length];
    return (a - b).distance * feetPerPixel;
  }

  void undo() {
    if (points.isNotEmpty) {
      setState(() => points.removeLast());
    }
  }

  void clearDrawing() {
    setState(() => points.clear());
  }

  Future<void> changeScale() async {
    final controller = TextEditingController(
      text: feetPerPixel.toString(),
    );

    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ড্রয়িং স্কেল নির্ধারণ'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          decoration: const InputDecoration(
            labelText: 'প্রতি ড্রয়িং পিক্সেলে কত ফুট?',
            hintText: 'যেমন: 1',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text);
              if (value != null && value > 0 && value.isFinite) {
                Navigator.pop(context, value);
              }
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );

    if (result != null) {
      setState(() => feetPerPixel = result);
    }
  }

  Future<void> changeLandName() async {
    final controller = TextEditingController(text: landName);

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('জমির নাম'),
        content: TextField(controller: controller),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, controller.text.trim()),
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      setState(() => landName = result);
    }
  }

  void showFeatureMessage(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature ফিচারটি পরবর্তী উন্নত সংস্করণে যুক্ত হবে।'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF087B58),
        foregroundColor: Colors.white,
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'জমির নাম',
            onPressed: changeLandName,
            icon: const Icon(Icons.edit_note),
          ),
          IconButton(
            tooltip: 'স্কেল সেটিং',
            onPressed: changeScale,
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                summary('মোট জমি', '${decimal.toStringAsFixed(3)}',
                    'শতাংশ'),
                summary('বাহু', '${points.length}', 'টি'),
                summary('স্কেল', '$feetPerPixel', 'ফুট/পিক্সেল'),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return GestureDetector(
                          onTapDown: (details) {
                            setState(() {
                              points.add(details.localPosition);
                            });
                          },
                          child: CustomPaint(
                            size: Size(
                              constraints.maxWidth,
                              constraints.maxHeight,
                            ),
                            painter: LandPainter(
                              points: points,
                              showDiagonals: showDiagonals,
                            ),
                            child: SizedBox.expand(
                              child: points.isEmpty
                                  ? const Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.gesture,
                                            size: 48,
                                            color: Colors.grey,
                                          ),
                                          SizedBox(height: 10),
                                          Text(
                                            'এখানে জমির সীমানায়\nএকটির পর একটি ট্যাপ করুন',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: Colors.grey,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Container(
                    width: 48,
                    margin: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF4EF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        tool(Icons.undo, 'ফিরুন', undo),
                        tool(Icons.delete_outline, 'মুছুন',
                            clearDrawing),
                        tool(
                          Icons.straighten,
                          'কর্ণ',
                          () => setState(
                            () => showDiagonals = !showDiagonals,
                          ),
                        ),
                        tool(
                          Icons.settings,
                          'স্কেল',
                          changeScale,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.landscape, color: Color(0xFF087B58)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        landName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text('${areaSqFt.toStringAsFixed(2)} বর্গফুট'),
                  ],
                ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    areaValue('শতাংশ', decimal),
                    areaValue('কাঠা', katha),
                    areaValue('বিঘা', bigha),
                    areaValue('একর', acre),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: actionButton(
                    Icons.add_box_outlined,
                    'প্লট তৈরি করে বণ্টন করুন',
                    () => showFeatureMessage('প্লট তৈরি করে বণ্টন'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: actionButton(
                    Icons.call_split,
                    'সরাসরি বণ্টন',
                    () => showFeatureMessage('সরাসরি বণ্টন'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: actionButton(
                    Icons.auto_awesome,
                    'অটোমেটিক বণ্টন',
                    () => showFeatureMessage('অটোমেটিক বণ্টন'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget summary(String title, String value, String unit) {
    return Column(
      children: [
        Text(title, style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        Text(unit, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget areaValue(String title, double value) {
    return Column(
      children: [
        Text(title, style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 4),
        Text(
          value.toStringAsFixed(3),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF087B58),
          ),
        ),
      ],
    );
  }

  Widget tool(IconData icon, String label, VoidCallback action) {
    return IconButton(
      onPressed: action,
      tooltip: label,
      icon: Icon(icon, color: const Color(0xFF087B58)),
    );
  }

  Widget actionButton(
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return FilledButton(
      onPressed: action,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF087B58),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class LandPainter extends CustomPainter {
  final List<Offset> points;
  final bool showDiagonals;

  LandPainter({
    required this.points,
    required this.showDiagonals,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.15)
      ..strokeWidth = 0.5;

    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) return;

    final linePaint = Paint()
      ..color = const Color(0xFF087B58)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = const Color(0xFF087B58).withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;

    final path = Path()..moveTo(points.first.dx, points.first.dy);

    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }

    if (points.length >= 3) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    canvas.drawPath(path, linePaint);

    if (points.length >= 3 && showDiagonals) {
      final diagonalPaint = Paint()
        ..color = Colors.orange
        ..strokeWidth = 1.5;

      for (int i = 2; i < points.length - 1; i++) {
        canvas.drawLine(
          points.first,
          points[i],
          diagonalPaint,
        );
      }
    }

    for (int i = 0; i < points.length; i++) {
      final point = points[i];
      canvas.drawCircle(
        point,
        6,
        Paint()..color = const Color(0xFF087B58),
      );
      canvas.drawCircle(
        point,
        2,
        Paint()..color = Colors.white,
      );

      final text = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      text.paint(canvas, point + const Offset(7, -18));
    }
  }

  @override
  bool shouldRepaint(covariant LandPainter oldDelegate) => true;
}
