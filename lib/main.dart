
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
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF087B55),
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F6F5),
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
  final TextEditingController nameController =
      TextEditingController();

  double? feetPerPixel;
  String landName = 'নতুন জমি';

  double distance(Offset a, Offset b) {
    return (a - b).distance;
  }

  double get areaSquareFeet {
    if (points.length < 3 || feetPerPixel == null) return 0;

    double area = 0;
    for (int i = 0; i < points.length; i++) {
      final next = (i + 1) % points.length;
      area += points[i].dx * points[next].dy -
          points[next].dx * points[i].dy;
    }

    return area.abs() / 2 * feetPerPixel! * feetPerPixel!;
  }

  double get areaDecimal => areaSquareFeet / 435.6;
  double get areaKatha => areaSquareFeet / 720;
  double get areaBigha => areaSquareFeet / 14400;
  double get areaAcre => areaSquareFeet / 43560;

  double get perimeter {
    if (points.length < 2 || feetPerPixel == null) return 0;
    double total = 0;
    for (int i = 0; i < points.length; i++) {
      total += distance(
        points[i],
        points[(i + 1) % points.length],
      );
    }
    return total * feetPerPixel!;
  }

  Future<void> calibrate() async {
    if (points.length < 2) {
      message('প্রথমে কমপক্ষে দুটি কোণ চিহ্নিত করুন।');
      return;
    }

    final controller = TextEditingController();

    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('প্রথম বাহুর প্রকৃত মাপ'),
        content: TextField(
          controller: controller,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'দৈর্ঘ্য (ফুট)',
            hintText: 'যেমন ৫০',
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
              final v = double.tryParse(controller.text.trim());
              if (v != null && v > 0) Navigator.pop(context, v);
            },
            child: const Text('নিশ্চিত করুন'),
          ),
        ],
      ),
    );

    if (value != null) {
      final pixelLength = distance(points[0], points[1]);
      if (pixelLength <= 0) return;
      setState(() {
        feetPerPixel = value / pixelLength;
      });
      message('মাপের স্কেল সেট হয়েছে।');
    }
  }

  Future<void> editLandName() async {
    nameController.text = landName;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('জমির নাম'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            hintText: 'জমির নাম লিখুন',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, nameController.text.trim()),
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      setState(() => landName = result);
    }
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  void undo() {
    if (points.isEmpty) return;
    setState(() {
      points.removeLast();
      feetPerPixel = null;
    });
  }

  void clearDrawing() {
    setState(() {
      points.clear();
      feetPerPixel = null;
    });
  }

  Widget resultTile(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE0E8E4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 5),
            Text(value,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = points.length >= 3 && feetPerPixel != null;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF087B55),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('আমিন ভূমি জরিপ',
                style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.bold)),
            Text('পেশাদার ভূমি পরিমাপ',
                style: TextStyle(fontSize: 11)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'জমির নাম',
            onPressed: editLandName,
            icon: const Icon(Icons.edit_note),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.landscape,
                          color: Color(0xFF087B55), size: 30),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('জমির নাম',
                                style: TextStyle(
                                    color: Colors.black54,
                                    fontSize: 12)),
                            Text(landName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16)),
                          ],
                        ),
                      ),
                      Text('${points.length} কোণ',
                          style: const TextStyle(
                              color: Color(0xFF087B55),
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.green.shade100),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        onTapDown: (details) {
                          setState(() {
                            points.add(details.localPosition);
                            feetPerPixel = null;
                          });
                        },
                        child: CustomPaint(
                          painter: LandPainter(points),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                    const Positioned(
                      top: 10,
                      left: 10,
                      child: IgnorePointer(
                        child: Text(
                          'ক্যানভাসে ট্যাপ করে জমির কোণ আঁকুন',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Column(
                        children: [
                          toolButton(Icons.undo, 'পেছনে যান', undo),
                          const SizedBox(height: 8),
                          toolButton(Icons.straighten, 'স্কেল সেট',
                              calibrate),
                          const SizedBox(height: 8),
                          toolButton(Icons.delete_outline, 'মুছুন',
                              clearDrawing),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      resultTile(
                        'মোট জমি',
                        ready
                            ? '${areaDecimal.toStringAsFixed(3)} শতাংশ'
                            : 'স্কেল প্রয়োজন',
                      ),
                      const SizedBox(width: 8),
                      resultTile(
                        'মোট সীমানা',
                        ready
                            ? '${perimeter.toStringAsFixed(2)} ফুট'
                            : '--',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      resultTile(
                        'বর্গফুট',
                        ready
                            ? areaSquareFeet.toStringAsFixed(2)
                            : '--',
                      ),
                      const SizedBox(width: 8),
                      resultTile(
                        'কাঠা',
                        ready ? areaKatha.toStringAsFixed(3) : '--',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      resultTile(
                        'বিঘা',
                        ready ? areaBigha.toStringAsFixed(4) : '--',
                      ),
                      const SizedBox(width: 8),
                      resultTile(
                        'একর',
                        ready ? areaAcre.toStringAsFixed(4) : '--',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: points.length >= 2 ? calibrate : null,
                      icon: const Icon(Icons.tune),
                      label: const Text('প্রথম বাহুর মাপ দিয়ে স্কেল সেট করুন'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: undo,
                          icon: const Icon(Icons.undo),
                          label: const Text('শেষ কোণ বাতিল'),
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
                  const SizedBox(height: 5),
                  Text(
                    ready
                        ? 'স্কেল সেট করা হয়েছে • ক্ষেত্রফল প্রস্তুত'
                        : 'কমপক্ষে ৩টি কোণ আঁকুন এবং প্রথম বাহুর প্রকৃত দৈর্ঘ্য দিন',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget toolButton(
      IconData icon, String tooltip, VoidCallback action) {
    return Material(
      color: const Color(0xFF087B55),
      borderRadius: BorderRadius.circular(10),
      child: IconButton(
        tooltip: tooltip,
        onPressed: action,
        color: Colors.white,
        icon: Icon(icon),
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
      ..color = const Color(0xFFE9EFEB)
      ..strokeWidth = 0.6;

    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) return;

    final linePaint = Paint()
      ..color = const Color(0xFF087B55)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = const Color(0xFF20A879).withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;

    final path = Path()..moveTo(points.first.dx, points.first.dy);

    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    if (points.length >= 3) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    canvas.drawPath(path, linePaint);

    for (int i = 0; i < points.length; i++) {
      final p = points[i];

      canvas.drawCircle(
        p,
        7,
        Paint()..color = const Color(0xFF087B55),
      );

      canvas.drawCircle(
        p,
        3,
        Paint()..color = Colors.white,
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Color(0xFF075D42),
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(canvas, p + const Offset(8, -20));
    }
  }

  @override
  bool shouldRepaint(covariant LandPainter oldDelegate) => true;
}
