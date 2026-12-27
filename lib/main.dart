
import 'dart:math' as math;
import 'package:flutter/material.dart';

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
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF087B55),
        scaffoldBackgroundColor: const Color(0xFFF4F7F5),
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

  bool isClosed = false;
  double? firstSideFeet;
  double? squareFeet;

  double distance(Offset a, Offset b, Size size) {
    final dx = (a.dx - b.dx) * size.width;
    final dy = (a.dy - b.dy) * size.height;
    return math.sqrt(dx * dx + dy * dy);
  }

  double polygonArea(Size size) {
    if (points.length < 3) return 0;

    double sum = 0;

    for (int i = 0; i < points.length; i++) {
      final next = (i + 1) % points.length;

      final x1 = points[i].dx * size.width;
      final y1 = points[i].dy * size.height;
      final x2 = points[next].dx * size.width;
      final y2 = points[next].dy * size.height;

      sum += x1 * y2 - x2 * y1;
    }

    return sum.abs() / 2;
  }

  double get areaInSquareFeet {
    if (squareFeet == null) return 0;
    return squareFeet!;
  }

  double get shotok {
    return areaInSquareFeet / 435.6;
  }

  double get katha {
    return areaInSquareFeet / 720;
  }

  double get bigha {
    return katha / 20;
  }

  double get acre {
    return areaInSquareFeet / 43560;
  }

  void calculateArea(Size size) {
    if (points.length < 3 || firstSideFeet == null) return;

    final basePixels = distance(points[0], points[1], size);

    if (basePixels <= 0) return;

    final scale = firstSideFeet! / basePixels;
    squareFeet = polygonArea(size) * scale * scale;
  }

  Future<void> setFirstSide(Size size) async {
    if (points.length < 2) {
      showMessage('প্রথমে অন্তত দুটি পয়েন্ট দিন।');
      return;
    }

    final controller = TextEditingController();

    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('প্রথম বাহুর প্রকৃত মাপ'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          decoration: const InputDecoration(
            labelText: 'দৈর্ঘ্য (ফুট)',
            hintText: 'যেমন: ৫০.৫',
            border: OutlineInputBorder(),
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
              if (value != null && value > 0) {
                Navigator.pop(context, value);
              }
            },
            child: const Text('হিসাব করুন'),
          ),
        ],
      ),
    );

    if (value != null) {
      setState(() {
        firstSideFeet = value;
        calculateArea(size);
      });
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void undoPoint() {
    if (points.isEmpty) return;

    setState(() {
      if (isClosed) {
        isClosed = false;
      } else {
        points.removeLast();
      }
      squareFeet = null;
    });
  }

  void clearPlot() {
    setState(() {
      points.clear();
      isClosed = false;
      firstSideFeet = null;
      squareFeet = null;
    });
  }

  void closePlot(Size size) {
    if (points.length < 3) {
      showMessage('জমি আঁকতে অন্তত ৩টি পয়েন্ট প্রয়োজন।');
      return;
    }

    setState(() {
      isClosed = true;
      calculateArea(size);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF075E43),
        foregroundColor: Colors.white,
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: clearPlot,
            icon: const Icon(Icons.refresh),
            tooltip: 'নতুন জমি',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  summaryCard('মোট ক্ষেত্রফল',
                      '${shotok.toStringAsFixed(2)} শতাংশ'),
                  const SizedBox(width: 8),
                  summaryCard('বর্গফুট',
                      areaInSquareFeet.toStringAsFixed(2)),
                  const SizedBox(width: 8),
                  summaryCard('বিঘা',
                      bigha.toStringAsFixed(4)),
                ],
              ),
            ),

            const SizedBox(height: 12),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );

                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.green.shade200,
                          width: 1.5,
                        ),
                      ),
                      child: GestureDetector(
                        onTapDown: (details) {
                          if (isClosed) return;

                          final position = details.localPosition;

                          setState(() {
                            points.add(
                              Offset(
                                (position.dx / size.width)
                                    .clamp(0.0, 1.0),
                                (position.dy / size.height)
                                    .clamp(0.0, 1.0),
                              ),
                            );
                          });
                        },
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: PlotPainter(
                            points: points,
                            isClosed: isClosed,
                          ),
                          child: const Center(),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                isClosed
                    ? 'জমির নকশা সম্পন্ন হয়েছে'
                    : 'স্ক্রিনে স্পর্শ করে জমির সীমানার পয়েন্ট দিন',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF075E43),
                ),
              ),
            ),

            const SizedBox(height: 12),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  actionButton(
                    Icons.undo,
                    'ফিরে যান',
                    undoPoint,
                  ),
                  const SizedBox(width: 7),
                  actionButton(
                    Icons.straighten,
                    'মাপ দিন',
                    () {
                      final box = context.findRenderObject();
                      if (box == null) return;
                      final renderBox = box as RenderBox;
                      setFirstSide(renderBox.size);
                    },
                  ),
                  const SizedBox(width: 7),
                  actionButton(
                    Icons.check_circle,
                    'নকশা বন্ধ',
                    () {
                      final renderBox = context.findRenderObject();
                      if (renderBox is RenderBox) {
                        closePlot(renderBox.size);
                      } else {
                        showMessage('আবার চেষ্টা করুন।');
                      }
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: resultCard('শতাংশ', shotok),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: resultCard('কাঠা', katha),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: resultCard('একর', acre),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'পয়েন্ট: ${points.length}  |  প্রথম বাহু: '
                '${firstSideFeet?.toStringAsFixed(2) ?? 'নির্ধারিত নয়'} ফুট',
                style: const TextStyle(color: Colors.black54),
              ),
            ),

            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget summaryCard(String title, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(title, style: const TextStyle(fontSize: 11)),
            const SizedBox(height: 5),
            FittedBox(
              child: Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF087B55),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget actionButton(
    IconData icon,
    String title,
    VoidCallback onPressed,
  ) {
    return Expanded(
      child: FilledButton.tonal(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 21),
            const SizedBox(height: 4),
            Text(title, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget resultCard(String title, double value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFE4F2EA),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(title),
          const SizedBox(height: 4),
          Text(
            value.toStringAsFixed(3),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF075E43),
            ),
          ),
        ],
      ),
    );
  }
}

class PlotPainter extends CustomPainter {
  final List<Offset> points;
  final bool isClosed;

  PlotPainter({
    required this.points,
    required this.isClosed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.16)
      ..strokeWidth = 0.6;

    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        gridPaint,
      );
    }

    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        gridPaint,
      );
    }

    if (points.isEmpty) return;

    final actual = points
        .map((p) => Offset(
              p.dx * size.width,
              p.dy * size.height,
            ))
        .toList();

    final boundaryPaint = Paint()
      ..color = const Color(0xFF087B55)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = const Color(0xFF4CAF50).withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    final path = Path()..moveTo(actual.first.dx, actual.first.dy);

    for (int i = 1; i < actual.length; i++) {
      path.lineTo(actual[i].dx, actual[i].dy);
    }

    if (isClosed && actual.length >= 3) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    canvas.drawPath(path, boundaryPaint);

    final pointPaint = Paint()
      ..color = const Color(0xFFD32F2F)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < actual.length; i++) {
      canvas.drawCircle(actual[i], 5, pointPaint);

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
      );

      text.layout();
      text.paint(
        canvas,
        actual[i] + const Offset(7, -16),
      );
    }

    if (isClosed && actual.length >= 3) {
      canvas.drawLine(
        actual.last,
        actual.first,
        boundaryPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant PlotPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.isClosed != isClosed;
  }
}
