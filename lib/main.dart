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
