import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00BFA5),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const SurveyScreen(),
    );
  }
}

class SurveyScreen extends StatefulWidget {
  const SurveyScreen({super.key});

  @override
  State<SurveyScreen> createState() => _SurveyScreenState();
}

class _SurveyScreenState extends State<SurveyScreen> {
  final List<Offset> points = [];
  final List<List<Offset>> undoStack = [];
  final List<List<Offset>> redoStack = [];
  // A separate entered value is kept for each edge index.
  final Map<int, double> edgeMeasurements = {};

  final TextEditingController nameController =
      TextEditingController(text: 'নতুন জমি');

  int selectedPoint = -1;
  int selectedEdge = -1;
  int selectedTool = 0;
  bool closed = false;
  bool showDimensions = true;

  // This is the drawing calibration scale. Editing an edge never changes it.
  double scale = 1.0;
  double allocatedArea = 0;
  String unit = 'শতাংশ';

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

  double get areaSqFt => pixelArea * scale * scale;

  double get area {
    switch (unit) {
      case 'শতাংশ':
        return areaSqFt / 435.6;
      case 'কাঠা':
        return areaSqFt / 720;
      case 'বিঘা':
        return areaSqFt / 14400;
      case 'একর':
        return areaSqFt / 43560;
      default:
        return areaSqFt;
    }
  }

  String get formattedArea => area.toStringAsFixed(3);

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
  }

  double distance(Offset a, Offset b) => (a - b).distance;

  void saveUndo() {
    undoStack.add(List<Offset>.from(points));
    if (undoStack.length > 40) undoStack.removeAt(0);
    redoStack.clear();
  }

  void undo() {
    if (undoStack.isEmpty) return;
    redoStack.add(List<Offset>.from(points));
    setState(() {
      points
        ..clear()
        ..addAll(undoStack.removeLast());
      closed = points.length >= 3;
      selectedPoint = -1;
      selectedEdge = -1;
      // Geometry history changed; old edge indices may no longer identify
      // the same physical sides, so stale measurements are discarded.
      edgeMeasurements.clear();
      allocatedArea = 0;
    });
  }

  void redo() {
    if (redoStack.isEmpty) return;
    undoStack.add(List<Offset>.from(points));
    setState(() {
      points
        ..clear()
        ..addAll(redoStack.removeLast());
      closed = points.length >= 3;
      selectedPoint = -1;
      selectedEdge = -1;
      edgeMeasurements.clear();
      allocatedArea = 0;
    });
  }

  void addPoint(Offset p) {
    if (closed) return;
    saveUndo();
    setState(() {
      points.add(p);
      selectedPoint = points.length - 1;
      selectedEdge = -1;
    });
  }

  void finishShape() {
    if (points.length < 3) {
      message('কমপক্ষে ৩টি পয়েন্ট প্রয়োজন।');
      return;
    }
    saveUndo();
    setState(() {
      closed = true;
      selectedPoint = -1;
    });
    message('জমির সীমানা সম্পন্ন হয়েছে।');
  }

  void clearShape() {
    if (points.isEmpty) return;
    saveUndo();
    setState(() {
      points.clear();
      edgeMeasurements.clear();
      closed = false;
      selectedPoint = -1;
      selectedEdge = -1;
      allocatedArea = 0;
    });
  }

  void selectEdge(Offset position) {
    double best = 22;
    int index = -1;
    final count = closed ? points.length : points.length - 1;

    for (int i = 0; i < count; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final ab = b - a;
      final ap = position - a;
      final denominator = ab.dx * ab.dx + ab.dy * ab.dy;
      if (denominator == 0) continue;
      final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / denominator)
          .clamp(0.0, 1.0);
      final nearest = a + ab * t;
      final d = distance(position, nearest);
      if (d < best) {
        best = d;
        index = i;
      }
    }

    setState(() {
      selectedEdge = index;
      selectedPoint = -1;
    });
    if (index >= 0) editEdge(index);
  }

  Future<void> editEdge(int index) async {
    if (index < 0 || index >= points.length) return;
    final current = edgeMeasurements[index] ??
        distance(points[index], points[(index + 1) % points.length]) * scale;
    final controller =
        TextEditingController(text: current.toStringAsFixed(2));

    final result = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('বাহু ${index + 1} সম্পাদনা'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('এই বাহুর দৈর্ঘ্য ফুটে লিখুন'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'দৈর্ঘ্য (ফুট)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'এই মানটি শুধু নির্বাচিত বাহুর জন্য সংরক্ষিত হবে। '
              'অন্য বাহুর মাপ পরিবর্তন হবে না।',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              if (value != null && value > 0 && value.isFinite) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );

    if (result != null && mounted) {
      setState(() {
        edgeMeasurements[index] = result;
        selectedEdge = index;
      });
    }
  }

  void deleteSelected() {
    if (selectedPoint < 0 || selectedPoint >= points.length) {
      message('মুছে ফেলার জন্য একটি পয়েন্ট নির্বাচন করুন।');
      return;
    }
    saveUndo();
    setState(() {
      points.removeAt(selectedPoint);
      selectedPoint = -1;
      closed = points.length >= 3 && closed;
      // Removing a vertex changes edge numbering.
      edgeMeasurements.clear();
      allocatedArea = 0;
    });
  }

  void movePoint(Offset position) {
    if (selectedPoint < 0 || selectedPoint >= points.length) return;
    setState(() {
      points[selectedPoint] = position;
      // Keep separately entered side lengths; moving a point changes the
      // drawing geometry, not the stored survey annotations.
    });
  }

  void setUnit(String? value) {
    if (value != null) setState(() => unit = value);
  }

  Future<void> changeScale() async {
    final controller = TextEditingController(text: scale.toStringAsFixed(4));
    final result = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('স্কেল নির্ধারণ'),
        content: TextField(
          controller: controller,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'প্রতি ড্রয়িং ইউনিটে ফুট',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              if (value != null && value > 0 && value.isFinite) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('ঠিক আছে'),
          ),
        ],
      ),
    );
    if (result != null && mounted) setState(() => scale = result);
  }

  Future<void> divideLand(int mode) async {
    if (!closed || points.length < 3) {
      message('প্রথমে জমির আকৃতি সম্পূর্ণ আঁকুন।');
      return;
    }
    final controller = TextEditingController(text: '50');
    final result = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text([
          'প্লট তৈরি করে বণ্টন করুন',
          'সরাসরি বণ্টন',
          'অটোমেটিক বণ্টন',
        ][mode]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('মোট জমির কত শতাংশ বরাদ্দ করবেন?'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                suffixText: '%',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              if (value != null && value > 0 && value <= 100) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('হিসাব করুন'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    setState(() => allocatedArea = area * result / 100);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('বণ্টনের হিসাব'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('মোট জমি: $formattedArea $unit'),
            Text('বরাদ্দ: ${allocatedArea.toStringAsFixed(3)} $unit'),
            Text('অবশিষ্ট: ${(area - allocatedArea).toStringAsFixed(3)} $unit'),
            const SizedBox(height: 12),
            const Text(
              'সতর্কতা: এই সংস্করণে বণ্টন ক্ষেত্রফলের হিসাব দেখায়; '
              'এখনো জমির সীমানা কেটে পৃথক জ্যামিতিক প্লট তৈরি করে না।',
              style: TextStyle(color: Colors.orangeAccent),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('ঠিক আছে'),
          ),
        ],
      ),
    );
  }

  Widget toolButton(
    IconData icon,
    String label,
    VoidCallback action, {
    bool active = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Tooltip(
        message: label,
        child: IconButton.filledTonal(
          style: IconButton.styleFrom(
            backgroundColor:
                active ? Colors.teal : const Color(0xFF263A45),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: action,
          icon: Icon(icon, size: 21),
        ),
      ),
    );
  }

  Widget actionButton(IconData icon, String title, VoidCallback action) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: FilledButton.tonal(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: action,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 23),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10),
              ),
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
      appBar: AppBar(
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF102A36),
        actions: [
          IconButton(
            tooltip: 'সেটিংস',
            onPressed: changeScale,
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF173B46),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _summary('মোট জমি', formattedArea),
                  _summary('বণ্টিত', allocatedArea.toStringAsFixed(3)),
                  _summary(
                    'অবশিষ্ট',
                    (area - allocatedArea).toStringAsFixed(3),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.landscape),
                        hintText: 'জমির নাম',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: unit,
                    items: ['শতাংশ', 'বর্গফুট', 'কাঠা', 'বিঘা', 'একর']
                        .map((v) => DropdownMenuItem(
                              value: v,
                              child: Text(v),
                            ))
                        .toList(),
                    onChanged: setUnit,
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
                            final p = details.localPosition;
                            if (selectedTool == 0) {
                              if (closed) {
                                selectEdge(p);
                              } else {
                                addPoint(p);
                              }
                            }
                          },
                          onPanStart: (details) {
                            if (selectedTool != 1) return;
                            saveUndo();
                            final p = details.localPosition;
                            double best = 25;
                            selectedPoint = -1;
                            for (int i = 0; i < points.length; i++) {
                              final d = distance(p, points[i]);
                              if (d < best) {
                                best = d;
                                selectedPoint = i;
                              }
                            }
                          },
                          onPanUpdate: (details) {
                            if (selectedTool == 1 && selectedPoint >= 0) {
                              movePoint(details.localPosition);
                            }
                          },
                          onPanEnd: (_) {
                            if (selectedTool == 1) {
                              setState(() => selectedPoint = -1);
                            }
                          },
                          child: CustomPaint(
                            size: Size(
                              constraints.maxWidth,
                              constraints.maxHeight,
                            ),
                            painter: SurveyPainter(
                              points: points,
                              closed: closed,
                              selectedPoint: selectedPoint,
                              selectedEdge: selectedEdge,
                              showDimensions: showDimensions,
                              scale: scale,
                              edgeMeasurements: edgeMeasurements,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Container(
                    width: 58,
                    color: const Color(0xFF142C38),
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          toolButton(
                            Icons.touch_app,
                            'নির্বাচন ও আঁকা',
                            () => setState(() => selectedTool = 0),
                            active: selectedTool == 0,
                          ),
                          toolButton(
                            Icons.open_with,
                            'পয়েন্ট সরান',
                            () => setState(() => selectedTool = 1),
                            active: selectedTool == 1,
                          ),
                          toolButton(Icons.undo, 'Undo', undo),
                          toolButton(Icons.redo, 'Redo', redo),
                          toolButton(
                            Icons.delete_outline,
                            'পয়েন্ট মুছুন',
                            deleteSelected,
                          ),
                          toolButton(Icons.straighten, 'স্কেল', changeScale),
                          toolButton(
                            Icons.visibility,
                            'মাপ দেখান/লুকান',
                            () => setState(
                              () => showDimensions = !showDimensions,
                            ),
                            active: showDimensions,
                          ),
                          toolButton(
                            Icons.check_circle_outline,
                            'আকৃতি সম্পূর্ণ',
                            finishShape,
                          ),
                          toolButton(
                            Icons.restart_alt,
                            'নতুন আঁকুন',
                            clearShape,
                          ),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(5, 5, 5, 8),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF102A36),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.teal.shade700),
              ),
              child: Row(
                children: [
                  actionButton(
                    Icons.grid_view,
                    'প্লট তৈরি করে বণ্টন করুন',
                    () => divideLand(0),
                  ),
                  actionButton(
                    Icons.call_split,
                    'সরাসরি বণ্টন',
                    () => divideLand(1),
                  ),
                  actionButton(
                    Icons.auto_awesome,
                    'অটোমেটিক বণ্টন',
                    () => divideLand(2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(String title, String value) {
    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 11, color: Colors.white70),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Colors.tealAccent,
          ),
        ),
      ],
    );
  }
}

class SurveyPainter extends CustomPainter {
  final List<Offset> points;
  final bool closed;
  final int selectedPoint;
  final int selectedEdge;
  final bool showDimensions;
  final double scale;
  final Map<int, double> edgeMeasurements;

  SurveyPainter({
    required this.points,
    required this.closed,
    required this.selectedPoint,
    required this.selectedEdge,
    required this.showDimensions,
    required this.scale,
    required this.edgeMeasurements,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 0.5;

    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) {
      _text(
        canvas,
        'জমির সীমানা আঁকতে এখানে ট্যাপ করুন',
        Offset(size.width / 2, size.height / 2),
        Colors.white70,
        13,
      );
      return;
    }

    final linePaint = Paint()
      ..color = Colors.tealAccent
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final fillPaint = Paint()
      ..color = Colors.teal.withValues(alpha: 0.17)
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
    if (closed) canvas.drawLine(points.last, points.first, linePaint);

    final pointPaint = Paint()
      ..color = Colors.orangeAccent
      ..style = PaintingStyle.fill;

    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 6, pointPaint);
      final next = (i + 1) % points.length;
      if (showDimensions && (closed || i < points.length - 1)) {
        final mid = Offset(
          (points[i].dx + points[next].dx) / 2,
          (points[i].dy + points[next].dy) / 2,
        );
        final length = edgeMeasurements[i] ??
            (points[next] - points[i]).distance * scale;
        _text(
          canvas,
          '${length.toStringAsFixed(2)} ft',
          mid,
          selectedEdge == i ? Colors.orangeAccent : Colors.white,
          11,
        );
      }
    }

    if (selectedPoint >= 0 && selectedPoint < points.length) {
      canvas.drawCircle(
        points[selectedPoint],
        11,
        Paint()
          ..color = Colors.yellowAccent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  void _text(
    Canvas canvas,
    String value,
    Offset position,
    Color color,
    double fontSize,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          backgroundColor: const Color(0xAA102A36),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(
        position.dx - painter.width / 2,
        position.dy - painter.height / 2 - 12,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant SurveyPainter oldDelegate) => true;
}
