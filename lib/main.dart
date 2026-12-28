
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
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF087A52),
        ),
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
  double feetPerPixel = 0;
  bool closed = false;
  String landName = 'নতুন জমির নকশা';

  double distance(Offset a, Offset b) {
    return (a - b).distance;
  }

  double get perimeter {
    if (points.length < 2) return 0;
    double result = 0;
    for (int i = 0; i < points.length; i++) {
      final next = (i + 1) % points.length;
      if (i == points.length - 1 && !closed) break;
      result += distance(points[i], points[next]);
    }
    return result * feetPerPixel;
  }

  double get areaSquareFeet {
    if (!closed || points.length < 3 || feetPerPixel <= 0) {
      return 0;
    }

    double sum = 0;
    for (int i = 0; i < points.length; i++) {
      final next = (i + 1) % points.length;
      sum += points[i].dx * points[next].dy;
      sum -= points[next].dx * points[i].dy;
    }

    return sum.abs() / 2 * feetPerPixel * feetPerPixel;
  }

  double get areaShotangsho => areaSquareFeet / 435.6;
  double get areaKatha => areaSquareFeet / 720;
  double get areaBigha => areaSquareFeet / 14400;

  void addPoint(Offset point) {
    if (closed) return;
    setState(() => points.add(point));
  }

  void undo() {
    if (points.isEmpty) return;
    setState(() {
      points.removeLast();
      closed = false;
    });
  }

  void clearDrawing() {
    setState(() {
      points.clear();
      closed = false;
      feetPerPixel = 0;
    });
  }

  void closeShape() {
    if (points.length < 3) {
      message('নকশা বন্ধ করতে কমপক্ষে ৩টি পয়েন্ট দিন।');
      return;
    }
    setState(() => closed = true);
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> setMeasurement() async {
    if (points.length < 2) {
      message('আগে অন্তত দুটি পয়েন্ট দিয়ে একটি বাহু আঁকুন।');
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
            labelText: 'বাহুর দৈর্ঘ্য (ফুট)',
            hintText: 'যেমন: 50.5',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final number = double.tryParse(controller.text.trim());
              if (number == null || number <= 0) return;
              Navigator.pop(context, number);
            },
            child: const Text('সেট করুন'),
          ),
        ],
      ),
    );

    if (value == null) return;

    final pixelLength = distance(points[0], points[1]);
    if (pixelLength <= 0) return;

    setState(() {
      feetPerPixel = value / pixelLength;
    });

    message('পরিমাপের স্কেল সেট হয়েছে।');
  }

  Future<void> renameLand() async {
    final controller = TextEditingController(text: landName);

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('জমির নাম'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'জমির মালিক বা জমির নাম',
          ),
        ),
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

  Future<void> divideInfo(String type) async {
    if (!closed || feetPerPixel <= 0) {
      message('আগে নকশা বন্ধ করুন এবং প্রকৃত মাপ সেট করুন।');
      return;
    }

    final controller = TextEditingController(text: '2');

    final count = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(type),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'কতটি সমান অংশ করতে চান?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final n = int.tryParse(controller.text);
              if (n == null || n < 2 || n > 100) return;
              Navigator.pop(context, n);
            },
            child: const Text('হিসাব'),
          ),
        ],
      ),
    );

    if (count == null) return;

    final each = areaSquareFeet / count;

    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('সমান ক্ষেত্রফলের হিসাব'),
        content: Text(
          'মোট অংশ: $count\n'
          'প্রতি অংশ: ${each.toStringAsFixed(2)} বর্গফুট\n'
          'প্রতি অংশ: ${(each / 435.6).toStringAsFixed(4)} শতাংশ\n\n'
          'এটি ক্ষেত্রফলভিত্তিক প্রাথমিক হিসাব। '
          'এখনো নকশার ভেতরে সীমানা কেটে বাস্তব বণ্টন তৈরি করে না।',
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
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF087A52),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: renameLand,
            icon: const Icon(Icons.edit_location_alt),
            tooltip: 'জমির নাম',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: const Color(0xFFE7F4EE),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  landName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Text('পয়েন্ট: ${points.length}'),
                    Text(
                      'স্কেল: ${feetPerPixel > 0 ? "সেট করা" : "সেট করা হয়নি"}',
                    ),
                    Text(
                      'অবস্থা: ${closed ? "নকশা বন্ধ" : "আঁকা চলছে"}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return GestureDetector(
                        onTapDown: (details) {
                          addPoint(details.localPosition);
                        },
                        child: Container(
                          color: const Color(0xFFF8FAF8),
                          child: CustomPaint(
                            size: Size(
                              constraints.maxWidth,
                              constraints.maxHeight,
                            ),
                            painter: SurveyPainter(
                              points: points,
                              closed: closed,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  width: 58,
                  color: const Color(0xFFEAF1ED),
                  child: Column(
                    children: [
                      toolButton(Icons.undo, 'Undo', undo),
                      toolButton(
                        Icons.close_fullscreen,
                        'বন্ধ',
                        closeShape,
                      ),
                      toolButton(
                        Icons.straighten,
                        'মাপ',
                        setMeasurement,
                      ),
                      toolButton(
                        Icons.delete_outline,
                        'মুছুন',
                        clearDrawing,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Colors.white,
            child: Column(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'জমির হিসাব',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    areaItem('বর্গফুট', areaSquareFeet),
                    areaItem('শতাংশ', areaShotangsho),
                    areaItem('কাঠা', areaKatha),
                    areaItem('বিঘা', areaBigha),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: actionButton(
                        'প্লট তৈরি করে বণ্টন করুন',
                        Icons.grid_view,
                        () => divideInfo('প্লট তৈরি করে বণ্টন'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: actionButton(
                        'সরাসরি বণ্টন',
                        Icons.call_split,
                        () => divideInfo('সরাসরি বণ্টন'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: actionButton(
                        'অটোমেটিক বণ্টন',
                        Icons.auto_awesome,
                        () => divideInfo('অটোমেটিক বণ্টন'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget toolButton(
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        children: [
          IconButton(
            onPressed: action,
            icon: Icon(icon, color: const Color(0xFF087A52)),
          ),
          Text(label, style: const TextStyle(fontSize: 10)),
        ],
      ),
    );
  }

  Widget areaItem(String label, double value) {
    return Column(
      children: [
        Text(
          value.toStringAsFixed(2),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget actionButton(
    String label,
    IconData icon,
    VoidCallback action,
  ) {
    return FilledButton(
      onPressed: action,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
        backgroundColor: const Color(0xFF087A52),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20),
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

class SurveyPainter extends CustomPainter {
  final List<Offset> points;
  final bool closed;

  SurveyPainter({
    required this.points,
    required this.closed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.18)
      ..strokeWidth = 0.5;

    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) return;

    final linePaint = Paint()
      ..color = const Color(0xFF087A52)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = const Color(0xFF087A52).withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;

    final path = Path()..moveTo(points.first.dx, points.first.dy);

    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    if (closed && points.length >= 3) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    canvas.drawPath(path, linePaint);

    if (closed && points.length >= 3) {
      canvas.drawLine(points.last, points.first, linePaint);
    }

    final pointPaint = Paint()
      ..color = Colors.orange
      ..style = PaintingStyle.fill;

    for (final point in points) {
      canvas.drawCircle(point, 6, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant SurveyPainter oldDelegate) => true;
}
