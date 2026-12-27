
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
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF087C58),
          brightness: Brightness.light,
        ),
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
  final List<List<Offset>> history = [];

  bool closed = false;
  double feetPerPixel = 0;
  String landName = 'নতুন জমির নকশা';

  double distance(Offset a, Offset b) {
    return (a - b).distance;
  }

  double get pixelArea {
    if (!closed || points.length < 3) return 0;

    double sum = 0;
    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  double get areaSqft => pixelArea * feetPerPixel * feetPerPixel;

  double get perimeter {
    if (points.length < 2 || feetPerPixel <= 0) return 0;

    double total = 0;
    for (int i = 0; i < points.length; i++) {
      if (i == points.length - 1 && !closed) break;
      total += distance(
        points[i],
        points[(i + 1) % points.length],
      );
    }
    return total * feetPerPixel;
  }

  double get shotok => areaSqft / 435.6;
  double get katha => areaSqft / 720;
  double get bigha => areaSqft / 14400;
  double get acre => areaSqft / 43560;

  void saveHistory() {
    history.add(List<Offset>.from(points));
  }

  void addPoint(Offset point) {
    if (closed) return;
    saveHistory();
    setState(() => points.add(point));
  }

  void undo() {
    if (history.isEmpty) return;
    setState(() {
      points
        ..clear()
        ..addAll(history.removeLast());
      closed = false;
    });
  }

  void clearDrawing() {
    setState(() {
      points.clear();
      history.clear();
      closed = false;
      feetPerPixel = 0;
    });
  }

  void closeShape() {
    if (points.length < 3) {
      message('নকশা বন্ধ করতে অন্তত ৩টি বিন্দু দিন।');
      return;
    }
    setState(() => closed = true);
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> calibrateScale() async {
    if (points.length < 2) {
      message('প্রথমে অন্তত দুটি বিন্দু দিয়ে একটি বাহু আঁকুন।');
      return;
    }

    final pixels = distance(points[0], points[1]);
    if (pixels <= 0) return;

    final controller = TextEditingController();

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('স্কেল নির্ধারণ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('প্রথম বাহুটির প্রকৃত দৈর্ঘ্য ফুটে লিখুন।'),
            const SizedBox(height: 12),
            TextField(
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
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              controller.text,
            ),
            child: const Text('নির্ধারণ করুন'),
          ),
        ],
      ),
    );

    final value = double.tryParse(
      (result ?? '').trim().replaceAll(',', '.'),
    );

    if (value == null || value <= 0) {
      message('সঠিক দৈর্ঘ্য লিখুন।');
      return;
    }

    setState(() => feetPerPixel = value / pixels);
    message('স্কেল নির্ধারণ সম্পন্ন হয়েছে।');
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
            onPressed: () => Navigator.pop(
              context,
              controller.text,
            ),
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );

    if (result != null && result.trim().isNotEmpty) {
      setState(() => landName = result.trim());
    }
  }

  Widget stat(String title, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF087C58), size: 20),
            const SizedBox(height: 5),
            Text(
              title,
              style: const TextStyle(fontSize: 11),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget toolButton(
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: 58,
        child: Column(
          children: [
            IconButton.filledTonal(
              onPressed: action,
              icon: Icon(icon),
              tooltip: label,
            ),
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
        backgroundColor: const Color(0xFF087C58),
        foregroundColor: Colors.white,
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: renameLand,
            icon: const Icon(Icons.edit_note),
            tooltip: 'জমির নাম',
          ),
          IconButton(
            onPressed: calibrateScale,
            icon: const Icon(Icons.straighten),
            tooltip: 'স্কেল',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 5),
              child: Row(
                children: [
                  stat('মোট ক্ষেত্রফল', feetPerPixel > 0
                      ? '${shotok.toStringAsFixed(3)} শতাংশ'
                      : 'স্কেল নেই', Icons.landscape),
                  const SizedBox(width: 7),
                  stat('বাহুর সংখ্যা', '${closed ? points.length : math.max(0, points.length - 1)}',
                      Icons.polyline),
                  const SizedBox(width: 7),
                  stat('পরিধি', feetPerPixel > 0
                      ? '${perimeter.toStringAsFixed(1)} ফুট'
                      : '—', Icons.straighten),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 5,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      landName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Text(
                    closed ? 'নকশা সম্পূর্ণ' : 'নকশা আঁকুন',
                    style: TextStyle(
                      color: closed ? Colors.green : Colors.orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (details) {
                                addPoint(details.localPosition);
                              },
                              child: CustomPaint(
                                size: Size(
                                  constraints.maxWidth,
                                  constraints.maxHeight,
                                ),
                                painter: LandPainter(
                                  points: points,
                                  closed: closed,
                                  scale: feetPerPixel,
                                ),
                                child: const SizedBox.expand(),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        toolButton(
                          Icons.undo,
                          'ব্যাক',
                          undo,
                        ),
                        toolButton(
                          Icons.check_circle_outline,
                          'বন্ধ',
                          closeShape,
                        ),
                        toolButton(
                          Icons.straighten,
                          'স্কেল',
                          calibrateScale,
                        ),
                        toolButton(
                          Icons.delete_outline,
                          'মুছুন',
                          clearDrawing,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (feetPerPixel > 0)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 3,
                ),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceAround,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text('বর্গফুট: ${areaSqft.toStringAsFixed(2)}'),
                      Text('শতাংশ: ${shotok.toStringAsFixed(3)}'),
                      Text('কাঠা: ${katha.toStringAsFixed(3)}'),
                      Text('বিঘা: ${bigha.toStringAsFixed(4)}'),
                      Text('একর: ${acre.toStringAsFixed(4)}'),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                8,
                8,
                8,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: actionButton(
                      Icons.add_box_outlined,
                      'প্লট তৈরি করে\\nবণ্টন করুন',
                      () => message(
                        'প্লট বণ্টন মডিউল পরবর্তী সংস্করণে যুক্ত হবে।',
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: actionButton(
                      Icons.call_split,
                      'সরাসরি\\nবণ্টন',
                      () => message(
                        'প্রকৃত জ্যামিতিক বণ্টন মডিউল এখনো যুক্ত হয়নি।',
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: actionButton(
                      Icons.auto_awesome,
                      'অটোমেটিক\\nবণ্টন',
                      () => message(
                        'স্বয়ংক্রিয় বণ্টন মডিউল পরবর্তী সংস্করণে যুক্ত হবে।',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget actionButton(
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return FilledButton.tonal(
      onPressed: action,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 58),
        padding: const EdgeInsets.symmetric(
          horizontal: 4,
          vertical: 8,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 21),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class LandPainter extends CustomPainter {
  final List<Offset> points;
  final bool closed;
  final double scale;

  LandPainter({
    required this.points,
    required this.closed,
    required this.scale,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.13)
      ..strokeWidth = 0.5;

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

    if (points.isEmpty) {
      final text = TextPainter(
        text: const TextSpan(
          text: 'এখানে ট্যাপ করে জমির নকশা আঁকুন',
          style: TextStyle(
            color: Colors.grey,
            fontSize: 14,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width - 20);

      text.paint(
        canvas,
        Offset(
          (size.width - text.width) / 2,
          size.height / 2,
        ),
      );
      return;
    }

    final linePaint = Paint()
      ..color = const Color(0xFF087C58)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = const Color(0xFF087C58).withValues(alpha: 0.12)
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

    if (closed && scale > 0) {
      for (int i = 0; i < points.length; i++) {
        final a = points[i];
        final b = points[(i + 1) % points.length];
        final mid = Offset(
          (a.dx + b.dx) / 2,
          (a.dy + b.dy) / 2,
        );

        final length = (a - b).distance * scale;

        final text = TextPainter(
          text: TextSpan(
            text: '${length.toStringAsFixed(1)} ft',
            style: const TextStyle(
              color: Color(0xFF075D43),
              fontSize: 11,
              fontWeight: FontWeight.bold,
              backgroundColor: Colors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        text.paint(
          canvas,
          Offset(mid.dx - text.width / 2, mid.dy - text.height / 2),
        );
      }
    }

    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(
        points[i],
        5,
        Paint()..color = const Color(0xFF087C58),
      );

      final number = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      number.paint(
        canvas,
        points[i] + const Offset(7, -15),
      );
    }
  }

  @override
  bool shouldRepaint(covariant LandPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.closed != closed ||
        oldDelegate.scale != scale;
  }
}
