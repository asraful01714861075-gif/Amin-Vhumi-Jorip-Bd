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
        colorSchemeSeed: const Color(0xFF087A50),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF3F6F4),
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
  bool closed = false;
  double feetPerPixel = 0.25;
  String landName = 'নতুন জমি';

  double get area {
    if (points.length < 3 || !closed) return 0;
    double sum = 0;
    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2 * feetPerPixel * feetPerPixel;
  }

  double get perimeter {
    if (points.length < 2) return 0;
    double total = 0;
    for (int i = 0; i < points.length; i++) {
      if (i == points.length - 1 && !closed) break;
      final a = points[i];
      final b = points[(i + 1) % points.length];
      total += (a - b).distance * feetPerPixel;
    }
    return total;
  }

  void addPoint(Offset p) {
    if (closed) return;

    if (points.length >= 3 &&
        (p - points.first).distance < 25) {
      setState(() => closed = true);
      return;
    }

    setState(() => points.add(p));
  }

  void finishDrawing() {
    if (points.length < 3) {
      message('জমির সীমানা বন্ধ করতে কমপক্ষে ৩টি পয়েন্ট দিন।');
      return;
    }
    setState(() => closed = true);
  }

  void undo() {
    if (closed) {
      setState(() => closed = false);
    } else if (points.isNotEmpty) {
      setState(() => points.removeLast());
    }
  }

  void clearDrawing() {
    setState(() {
      points.clear();
      closed = false;
    });
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  String format(double value) => value.toStringAsFixed(2);

  void showScaleDialog() {
    final controller = TextEditingController(
      text: feetPerPixel.toString(),
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('মাপের স্কেল নির্ধারণ'),
        content: TextField(
          controller: controller,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'প্রতি পিক্সেলে কত ফুট?',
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
                setState(() => feetPerPixel = value);
              }
              Navigator.pop(context);
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
  }

  void showDivision(String title) {
    if (!closed || points.length < 3) {
      message('প্রথমে জমির সীমানা সম্পূর্ণ বন্ধ করুন।');
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(
          'জমির মোট ক্ষেত্রফল: ${format(area / 435.6)} শতাংশ\n\n'
          'এই সংস্করণে বণ্টনের পরিমাপ ও জ্যামিতিক ভাগ করার ব্যবস্থা '
          'এখনো সম্পূর্ণ করা বাকি।',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ঠিক আছে'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF075B3E),
        foregroundColor: Colors.white,
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: showScaleDialog,
            icon: const Icon(Icons.settings),
            tooltip: 'সেটিংস',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            color: const Color(0xFFE2F1E9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                summary('মোট পয়েন্ট', '${points.length}'),
                summary('ক্ষেত্রফল',
                    closed ? '${format(area / 435.6)} শতক' : '—'),
                summary('সীমানা',
                    closed ? 'বন্ধ' : 'অসম্পূর্ণ'),
              ],
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade300),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      onTapDown: (details) =>
                          addPoint(details.localPosition),
                      child: CustomPaint(
                        painter: LandPainter(
                          points: points,
                          closed: closed,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        closed
                            ? 'জমির সীমানা সম্পূর্ণ'
                            : 'স্ক্রিনে চাপ দিয়ে জমির পয়েন্ট দিন',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    top: 65,
                    child: Column(
                      children: [
                        tool(Icons.undo, 'পেছনে', undo),
                        const SizedBox(height: 8),
                        tool(Icons.close, 'মুছুন', clearDrawing),
                        const SizedBox(height: 8),
                        tool(Icons.check_circle, 'বন্ধ করুন',
                            finishDrawing),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'জমির হিসাব',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Text('শতাংশ: ${format(area / 435.6)}'),
                    Text('বর্গফুট: ${format(area)}'),
                    Text('কাঠা: ${format(area / 720)}'),
                    Text('একর: ${format(area / 43560)}'),
                  ],
                ),
                const Divider(),
                Text('মোট পরিসীমা: ${format(perimeter)} ফুট'),
                const SizedBox(height: 5),
                const Text(
                  'নোট: সঠিক বাস্তব মাপ পেতে স্কেল নির্ধারণ করুন।',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: bottomButton(
                    Icons.grid_view,
                    'প্লট তৈরি করে বণ্টন করুন',
                    () => showDivision('প্লট তৈরি করে বণ্টন করুন'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: bottomButton(
                    Icons.call_split,
                    'সরাসরি বণ্টন',
                    () => showDivision('সরাসরি বণ্টন'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: bottomButton(
                    Icons.auto_awesome,
                    'অটোমেটিক বণ্টন',
                    () => showDivision('অটোমেটিক বণ্টন'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget summary(String title, String value) {
    return Column(
      children: [
        Text(title, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF075B3E),
          ),
        ),
      ],
    );
  }

  Widget tool(IconData icon, String label, VoidCallback action) {
    return Column(
      children: [
        IconButton.filledTonal(
          onPressed: action,
          icon: Icon(icon),
        ),
        Text(label, style: const TextStyle(fontSize: 10)),
      ],
    );
  }

  Widget bottomButton(
      IconData icon, String label, VoidCallback action) {
    return FilledButton(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          vertical: 12,
          horizontal: 4,
        ),
        backgroundColor: const Color(0xFF087A50),
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      onPressed: action,
      child: Column(
        children: [
          Icon(icon, size: 23),
          const SizedBox(height: 5),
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
  final bool closed;

  LandPainter({
    required this.points,
    required this.closed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withOpacity(0.12)
      ..strokeWidth = 0.7;

    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) return;

    final linePaint = Paint()
      ..color = const Color(0xFF087A50)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = const Color(0xFF087A50).withOpacity(0.15)
      ..style = PaintingStyle.fill;

    final path = Path()..moveTo(points.first.dx, points.first.dy);

    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    if (closed) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    canvas.drawPath(path, linePaint);

    final pointPaint = Paint()
      ..color = const Color(0xFFD84315);

    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 5, pointPaint);
      final text = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Colors.black,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      text.layout();
      text.paint(canvas, points[i] + const Offset(7, -16));
    }

    if (!closed && points.length >= 3) {
      canvas.drawCircle(
        points.first,
        12,
        Paint()
          ..color = Colors.green.withOpacity(0.2)
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant LandPainter oldDelegate) => true;
}
