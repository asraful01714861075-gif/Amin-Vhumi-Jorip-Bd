
import 'package:flutter/material.dart';
import 'dart:math' as math;

void main() {
  runApp(const AminBhumiJorip());
}

class AminBhumiJorip extends StatelessWidget {
  const AminBhumiJorip({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'আমিন ভূমি জরিপ',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF087A52),
        useMaterial3: true,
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
  final TextEditingController lengthController =
      TextEditingController(text: '10');

  double area = 0;
  String unit = 'ফুট';

  void calculateArea() {
    if (points.length < 3) {
      setState(() => area = 0);
      return;
    }

    double sum = 0;
    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }

    setState(() {
      area = sum.abs() / 2;
    });
  }

  void addPoint(Offset position) {
    setState(() {
      points.add(position);
    });
    calculateArea();
  }

  void clearDrawing() {
    setState(() {
      points.clear();
      area = 0;
    });
  }

  @override
  void dispose() {
    lengthController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF087A52),
        foregroundColor: Colors.white,
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: clearDrawing,
            icon: const Icon(Icons.delete_outline),
            tooltip: 'মুছে ফেলুন',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            color: const Color(0xFFE5F4EC),
            child: Column(
              children: [
                const Text('জমির মোট ক্ষেত্রফল'),
                const SizedBox(height: 5),
                Text(
                  '${(area / 435.6).toStringAsFixed(3)} শতাংশ',
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF087A52),
                  ),
                ),
                Text('${area.toStringAsFixed(2)} বর্গফুট'),
              ],
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTapDown: (details) =>
                  addPoint(details.localPosition),
              child: Container(
                width: double.infinity,
                color: const Color(0xFFF8FAF8),
                child: CustomPaint(
                  painter: LandPainter(points),
                  child: const Center(
                    child: Text(
                      'এখানে জমির কোণগুলোতে ট্যাপ করুন',
                      style: TextStyle(color: Colors.black45),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text('মোট পয়েন্ট: ${points.length}'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: calculateArea,
                        icon: const Icon(Icons.calculate),
                        label: const Text('হিসাব করুন'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: clearDrawing,
                        icon: const Icon(Icons.refresh),
                        label: const Text('নতুন জমি'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: points.length >= 3
                        ? () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'বণ্টন মডিউল পরবর্তী ধাপে যুক্ত হবে।',
                                ),
                              ),
                            );
                          }
                        : null,
                    icon: const Icon(Icons.call_split),
                    label: const Text('প্লট তৈরি করে বণ্টন করুন'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LandPainter extends CustomPainter {
  final List<Offset> points;

  LandPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.green.withAlpha(25)
      ..strokeWidth = 0.5;

    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) return;

    final boundaryPaint = Paint()
      ..color = const Color(0xFF087A52)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = const Color(0xFF4CAF50).withAlpha(35)
      ..style = PaintingStyle.fill;

    final path = Path()..moveTo(points.first.dx, points.first.dy);

    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    if (points.length >= 3) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    canvas.drawPath(path, boundaryPaint);

    final pointPaint = Paint()..color = Colors.red;

    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 5, pointPaint);
      final text = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Colors.black,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, points[i] + const Offset(7, -18));
    }
  }

  @override
  bool shouldRepaint(covariant LandPainter oldDelegate) => true;
}
