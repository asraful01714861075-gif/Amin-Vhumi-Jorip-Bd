import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() => runApp(const AminBhumiJoripApp());

class AminBhumiJoripApp extends StatelessWidget {
  const AminBhumiJoripApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'আমিন ভূমি জরিপ',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF087A55),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F6F4),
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
  final List<Offset> _points = [];
  final Map<int, double> _edgeMeasurements = {};
  final TextEditingController _projectController =
      TextEditingController(text: 'নতুন জমির নকশা');
  final TextEditingController _percentController =
      TextEditingController(text: '50');
  Size _canvasSize = Size.zero;
  double? _feetPerPixel;
  int? _selectedEdge;
  double? _splitY;
  String _status = 'ক্যানভাসে ট্যাপ করে জমির সীমানার পয়েন্ট দিন।';
  bool _showSplit = false;

  static const double _sqftPerDecimal = 435.6;
  static const double _sqftPerKatha = 720.0;
  static const double _sqftPerBigha = 14400.0;
  static const double _sqftPerAcre = 43560.0;

  @override
  void dispose() {
    _projectController.dispose();
    _percentController.dispose();
    super.dispose();
  }

  double _distance(Offset a, Offset b) => (a - b).distance;

  List<Offset> _pixelPoints() => _points
      .map((p) => Offset(p.dx * _canvasSize.width, p.dy * _canvasSize.height))
      .toList();

  double _polygonArea(List<Offset> polygon) {
    if (polygon.length < 3) return 0;
    double sum = 0;
    for (int i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[(i + 1) % polygon.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  List<Offset> _clipAtY(List<Offset> polygon, double y, {required bool top}) {
    if (polygon.isEmpty) return [];
    final result = <Offset>[];
    bool inside(Offset p) => top ? p.dy <= y : p.dy >= y;

    for (int i = 0; i < polygon.length; i++) {
      final current = polygon[i];
      final previous = polygon[(i - 1 + polygon.length) % polygon.length];
      final currentInside = inside(current);
      final previousInside = inside(previous);

      if (currentInside != previousInside) {
        final dy = current.dy - previous.dy;
        if (dy.abs() > 1e-9) {
          final t = (y - previous.dy) / dy;
          result.add(Offset(
            previous.dx + t * (current.dx - previous.dx),
            y,
          ));
        }
      }
      if (currentInside) result.add(current);
    }
    return result;
  }

  bool _segmentsIntersect(Offset a, Offset b, Offset c, Offset d) {
    double cross(Offset p, Offset q, Offset r) =>
        (q.dx - p.dx) * (r.dy - p.dy) -
        (q.dy - p.dy) * (r.dx - p.dx);

    final o1 = cross(a, b, c);
    final o2 = cross(a, b, d);
    final o3 = cross(c, d, a);
    final o4 = cross(c, d, b);
    return (o1 * o2 < 0) && (o3 * o4 < 0);
  }

  bool _hasSelfIntersection() {
    final p = _pixelPoints();
    if (p.length < 4) return false;
    for (int i = 0; i < p.length; i++) {
      final a = p[i];
      final b = p[(i + 1) % p.length];
      for (int j = i + 1; j < p.length; j++) {
        if (j == i || j == (i + 1) % p.length ||
            (j + 1) % p.length == i) {
          continue;
        }
        final c = p[j];
        final d = p[(j + 1) % p.length];
        if (_segmentsIntersect(a, b, c, d)) return true;
      }
    }
    return false;
  }

  double get _areaSqft {
    if (_feetPerPixel == null || _points.length < 3) return 0;
    final pixels = _polygonArea(_pixelPoints());
    return pixels * _feetPerPixel! * _feetPerPixel!;
  }

  double get _areaDecimal => _areaSqft / _sqftPerDecimal;

  bool get _shapeReady =>
      _points.length >= 3 &&
      _feetPerPixel != null &&
      !_hasSelfIntersection() &&
      _polygonArea(_pixelPoints()) > 0;

  void _addPoint(Offset localPosition) {
    if (_showSplit) {
      setState(() {
        _showSplit = false;
        _splitY = null;
      });
    }
    setState(() {
      _points.add(Offset(
        (localPosition.dx / _canvasSize.width).clamp(0.0, 1.0).toDouble(),
        (localPosition.dy / _canvasSize.height).clamp(0.0, 1.0).toDouble(),
      ));
      _status = 'পয়েন্ট ${_points.length} যোগ হয়েছে।';
    });
  }

  void _undoPoint() {
    if (_points.isEmpty) return;
    setState(() {
      _points.removeLast();
      _edgeMeasurements.clear();
      _selectedEdge = null;
      _splitY = null;
      _showSplit = false;
      _status = 'সর্বশেষ পয়েন্ট সরানো হয়েছে।';
    });
  }

  void _clearDrawing() {
    setState(() {
      _points.clear();
      _edgeMeasurements.clear();
      _feetPerPixel = null;
      _selectedEdge = null;
      _splitY = null;
      _showSplit = false;
      _status = 'নতুন নকশার জন্য ক্যানভাস পরিষ্কার করা হয়েছে।';
    });
  }

  int? _findNearestEdge(Offset localPosition) {
    if (_points.length < 2) return null;
    final p = _pixelPoints();
    final tap = localPosition;
    double best = 22;
    int? bestIndex;

    final edgeCount = _points.length >= 3 ? _points.length : _points.length - 1;
    for (int i = 0; i < edgeCount; i++) {
      final a = p[i];
      final b = p[(i + 1) % p.length];
      final ab = b - a;
      final length2 = ab.dx * ab.dx + ab.dy * ab.dy;
      if (length2 == 0) continue;
      final t = (((tap - a).dx * ab.dx + (tap - a).dy * ab.dy) /
              length2)
          .clamp(0.0, 1.0)
          .toDouble();
      final projection = a + ab * t;
      final distance = (tap - projection).distance;
      if (distance < best) {
        best = distance;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  Future<void> _editEdge(int edgeIndex) async {
    final pixelPoints = _pixelPoints();
    if (edgeIndex >= pixelPoints.length) return;
    final a = pixelPoints[edgeIndex];
    final b = pixelPoints[(edgeIndex + 1) % pixelPoints.length];
    final drawnLength = _distance(a, b);
    final existing = _edgeMeasurements[edgeIndex];
    final feetController = TextEditingController(
      text: existing == null ? '' : existing.floor().toString(),
    );
    final inchController = TextEditingController(
      text: existing == null
          ? ''
          : ((existing - existing.floor()) * 12).toStringAsFixed(1),
    );

    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('বাহু ${edgeIndex + 1}-এর মাপ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('ফুট ও ইঞ্চিতে প্রকৃত দৈর্ঘ্য লিখুন।'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: feetController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'ফুট'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: inchController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'ইঞ্চি'),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final feet = double.tryParse(feetController.text.trim()) ?? 0;
              final inches =
                  double.tryParse(inchController.text.trim()) ?? 0;
              if (feet < 0 || inches < 0 || inches >= 12 ||
                  (feet == 0 && inches == 0)) {
                return;
              }
              Navigator.pop(context, feet + inches / 12);
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );

    feetController.dispose();
    inchController.dispose();
    if (result == null || !mounted) return;

    setState(() {
      _edgeMeasurements[edgeIndex] = result;
      if (_feetPerPixel == null && drawnLength > 0) {
        _feetPerPixel = result / drawnLength;
        _status = 'প্রথম বাহুর মাপ দিয়ে নকশার স্কেল নির্ধারণ হয়েছে।';
      } else {
        _status = 'বাহু ${edgeIndex + 1}-এর মাপ সংরক্ষিত হয়েছে।';
      }
    });
  }

  double? _edgeDifferencePercent(int edgeIndex) {
    if (_feetPerPixel == null || !_edgeMeasurements.containsKey(edgeIndex)) {
