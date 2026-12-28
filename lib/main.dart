
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
        colorSchemeSeed: const Color(0xFF087F5B),
        brightness: Brightness.light,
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
      TextEditingController(text: 'নতুন জমির নকশা');

  double firstSideFeet = 0;
  bool isClosed = false;
  bool isSaved = false;
  Size canvasSize = Size.zero;

  static const String storageKey = 'amin_survey_project_v1';

  double get pixelArea {
    if (points.length < 3 || !isClosed) return 0;

    double sum = 0;
    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  double get firstEdgePixels {
    if (points.length < 2) return 0;
    return (points[1] - points[0]).distance;
  }

  double get squareFeet {
    if (firstSideFeet <= 0 || firstEdgePixels <= 0) return 0;
    final scale = firstSideFeet / firstEdgePixels;
    return pixelArea * scale * scale;
  }

  double get shotok => squareFeet / 435.6;
  double get katha => squareFeet / 720;
  double get bigha => squareFeet / 14400;
  double get acre => squareFeet / 43560;

  String fmt(double v) => v.toStringAsFixed(3);

  void addPoint(Offset position) {
    if (isClosed) return;

    setState(() {
      points.add(position);
      isSaved = false;
    });
    saveProject();
  }

  void undoPoint() {
    if (points.isEmpty) return;
    setState(() {
      if (isClosed) isClosed = false;
      points.removeLast();
      isSaved = false;
    });
    saveProject();
  }

  void closeShape() {
    if (points.length < 3) {
      message('কমপক্ষে ৩টি পয়েন্ট দিন।');
      return;
    }
    setState(() {
      isClosed = true;
      isSaved = false;
    });
    saveProject();
  }

  void clearDrawing() {
    setState(() {
      points.clear();
      isClosed = false;
      firstSideFeet = 0;
      isSaved = false;
    });
    saveProject();
  }

  Future<void> setFirstSide() async {
    final controller = TextEditingController(
      text: firstSideFeet > 0 ? firstSideFeet.toString() : '',
    );

    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('প্রথম বাহুর প্রকৃত দৈর্ঘ্য'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          decoration: const InputDecoration(
            labelText: 'দৈর্ঘ্য (ফুট)',
            hintText: 'যেমন ৫০.৫',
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
              final value = double.tryParse(controller.text.trim());
              if (value != null && value > 0) {
                Navigator.pop(context, value);
              }
            },
            child: const Text('নির্ধারণ'),
          ),
        ],
      ),
    );

    if (result != null) {
      setState(() {
        firstSideFeet = result;
        isSaved = false;
      });
      saveProject();
    }
  }

  Future<void> saveProject() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final data = {
        'name': nameController.text,
        'points': points
            .map((p) => [p.dx, p.dy])
            .toList(),
        'closed': isClosed,
        'firstSideFeet': firstSideFeet,
      };

      await prefs.setString(storageKey, jsonEncode(data));

      if (mounted) {
        setState(() => isSaved = true);
      }
    } catch (_) {
      if (mounted) message('সংরক্ষণ করা যায়নি।');
    }
  }

  Future<void> loadProject() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);

      if (raw == null) {
        message('আগে সংরক্ষিত কোনো নকশা নেই।');
        return;
      }

      final data = jsonDecode(raw) as Map<String, dynamic>;
      final savedPoints = data['points'] as List;

      setState(() {
        nameController.text = data['name'] ?? 'নতুন জমির নকশা';
        points
          ..clear()
          ..addAll(savedPoints.map((p) =>
              Offset(
                (p[0] as num).toDouble(),
                (p[1] as num).toDouble(),
              )));
        isClosed = data['closed'] ?? false;
        firstSideFeet =
            (data['firstSideFeet'] as num?)?.toDouble() ?? 0;
        isSaved = true;
      });

      message('সংরক্ষিত নকশা খোলা হয়েছে।');
    } catch (_) {
      message('নকশা খোলা যায়নি।');
    }
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Widget actionButton(
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: FilledButton.tonal(
          onPressed: action,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 23),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget resultCard(String title, String value, String unit) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Column(
            children: [
              Text(title, style: const TextStyle(fontSize: 11)),
              const SizedBox(height: 5),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF087F5B),
                ),
              ),
              Text(unit, style: const TextStyle(fontSize: 10)),
            ],
          ),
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
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF087F5B),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'আমিন ভূমি জরিপ',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              'PROFESSIONAL LAND SURVEY',
              style: TextStyle(fontSize: 10),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'নকশা খুলুন',
            onPressed: loadProject,
            icon: const Icon(Icons.folder_open),
          ),
          IconButton(
            tooltip: 'সংরক্ষণ',
            onPressed: saveProject,
            icon: const Icon(Icons.save),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: TextField(
                controller: nameController,
                onChanged: (_) => setState(() => isSaved = false),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.landscape),
                  labelText: 'জমি / মালিকের নাম',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  resultCard('ক্ষেত্রফল', fmt(shotok), 'শতাংশ'),
                  resultCard('বর্গফুট', fmt(squareFeet), 'sq ft'),
                  resultCard('কাঠা', fmt(katha), 'কাঠা'),
                  resultCard('বিঘা', fmt(bigha), 'বিঘা'),
                ],
              ),
            ),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    canvasSize = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );

                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(
                          color: const Color(0xFF087F5B),
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: GestureDetector(
                              onTapDown: (details) {
                                final p = details.localPosition;
                                final normalized = Offset(
                                  p.dx / canvasSize.width,
                                  p.dy / canvasSize.height,
                                );
                                addPoint(normalized);
                              },
                              child: CustomPaint(
                                painter: SurveyPainter(
                                  points: points,
                                  isClosed: isClosed,
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            left: 10,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(8),
                                child: Text(
                                  'স্কেচ করতে এখানে পয়েন্ট দিন',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 10,
                            left: 10,
                            child: Text(
                              'পয়েন্ট: ${points.length}  |  '
                              '${isClosed ? "সীমানা বন্ধ" : "অঙ্কন চলছে"}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF087F5B),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: Column(
                              children: [
                                FloatingActionButton.small(
                                  heroTag: 'undo',
                                  onPressed: undoPoint,
                                  child: const Icon(Icons.undo),
                                ),
                                const SizedBox(height: 7),
                                FloatingActionButton.small(
                                  heroTag: 'clear',
                                  onPressed: clearDrawing,
                                  child: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  actionButton(
                    Icons.straighten,
                    'প্রথম বাহুর মাপ',
                    setFirstSide,
                  ),
                  actionButton(
                    Icons.check_circle_outline,
                    'সীমানা বন্ধ',
                    closeShape,
                  ),
                  actionButton(
                    Icons.save_outlined,
                    'সংরক্ষণ',
                    saveProject,
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 5),
              child: Row(
                children: [
                  actionButton(
                    Icons.add_box_outlined,
                    'প্লট তৈরি করে বণ্টন করুন',
                    () => message(
                      'পরবর্তী সংস্করণে প্লটভিত্তিক বণ্টন যুক্ত হবে।',
                    ),
                  ),
                  actionButton(
                    Icons.call_split,
                    'সরাসরি বণ্টন',
                    () => message(
                      'পরবর্তী সংস্করণে সরাসরি বণ্টন যুক্ত হবে।',
                    ),
                  ),
                  actionButton(
                    Icons.auto_awesome,
                    'অটোমেটিক বণ্টন',
                    () => message(
                      'পরবর্তী সংস্করণে অটোমেটিক বণ্টন যুক্ত হবে।',
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                firstSideFeet > 0
                    ? 'প্রথম বাহু: ${fmt(firstSideFeet)} ফুট'
                    : 'প্রথম বাহুর প্রকৃত মাপ নির্ধারণ করুন',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF087F5B),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SurveyPainter extends CustomPainter {
  final List<Offset> points;
  final bool isClosed;

  SurveyPainter({
    required this.points,
    required this.isClosed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.15)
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

    final actual = points.map(
      (p) => Offset(p.dx * size.width, p.dy * size.height),
    ).toList();

    final linePaint = Paint()
      ..color = const Color(0xFF087F5B)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = const Color(0xFF087F5B).withValues(alpha: 0.13)
      ..style = PaintingStyle.fill;

    final path = Path()..moveTo(actual.first.dx, actual.first.dy);

    for (int i = 1; i < actual.length; i++) {
      path.lineTo(actual[i].dx, actual[i].dy);
    }

    if (isClosed && actual.length >= 3) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    canvas.drawPath(path, linePaint);

    for (int i = 0; i < actual.length; i++) {
      final p = actual[i];

      canvas.drawCircle(
        p,
        6,
        Paint()..color = const Color(0xFF087F5B),
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        p - Offset(textPainter.width / 2, textPainter.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant SurveyPainter oldDelegate) => true;
}
