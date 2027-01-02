import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() => runApp(const AminBhumiJoripApp());

class AminBhumiJoripApp extends StatelessWidget {
  const AminBhumiJoripApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'আমিন ভূমি জরিপ',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF08783D)),
        useMaterial3: true,
      ),
      home: const SurveyPage(),
    );
  }
}

enum LandShape { polygon, rectangle, triangle, circle }
enum ActiveTool { draw, point, select, erase }

class Parcel {
  final List<Offset> points;
  final Color color;
  final String name;
  Parcel(this.points, this.color, this.name);
  double get area => polygonArea(points);
}

double polygonArea(List<Offset> p) {
  if (p.length < 3) return 0;
  double s = 0;
  for (int i = 0; i < p.length; i++) {
    final a = p[i], b = p[(i + 1) % p.length];
    s += a.dx * b.dy - b.dx * a.dy;
  }
  return s.abs() / 2;
}

Offset polygonCentroid(List<Offset> p) {
  if (p.isEmpty) return Offset.zero;
  double x = 0, y = 0;
  for (final v in p) { x += v.dx; y += v.dy; }
  return Offset(x / p.length, y / p.length);
}

List<Offset> circlePolygon(Offset c, double r, [int n = 120]) =>
    List.generate(n, (i) {
      final a = 2 * math.pi * i / n;
      return Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
    });

List<Offset> clipPolygon(List<Offset> input, double x, bool keepLeft) {
  if (input.length < 3) return <Offset>[];
  final out = <Offset>[];
  bool inside(Offset p) => keepLeft ? p.dx <= x : p.dx >= x;
  for (int i = 0; i < input.length; i++) {
    final a = input[i], b = input[(i + 1) % input.length];
    final ia = inside(a), ib = inside(b);
    if (ia && ib) {
      out.add(b);
    } else if (ia && !ib) {
      final t = (x - a.dx) / (b.dx - a.dx);
      out.add(Offset(x, a.dy + (b.dy - a.dy) * t));
    } else if (!ia && ib) {
      final t = (x - a.dx) / (b.dx - a.dx);
      out.add(Offset(x, a.dy + (b.dy - a.dy) * t));
      out.add(b);
    }
  }
  return out.length >= 3 ? out : <Offset>[];
}

class SurveyPage extends StatefulWidget {
  const SurveyPage({super.key});
  @override
  State<SurveyPage> createState() => _SurveyPageState();
}

class _SurveyPageState extends State<SurveyPage> {
  static const double sqftPerDecimal = 435.6;
  static const double sqftPerKatha = 720.0;

  final List<Offset> points = [];
  final List<List<Offset>> undoStack = [];
  final List<Parcel> parcels = [];
  LandShape shape = LandShape.polygon;
  ActiveTool tool = ActiveTool.draw;
  bool snap = true;
  int? selectedEdge;
  bool showLabels = true;

  bool get isCircle => shape == LandShape.circle;
  bool get isClosed => isCircle ? points.length == 2 : points.length >= 3;
  double get radius => points.length >= 2 ? (points[1] - points[0]).distance : 0;
  List<Offset> get boundary => isCircle && points.length == 2
      ? circlePolygon(points[0], radius)
      : List<Offset>.from(points);
  double get totalSqft => isCircle ? math.pi * radius * radius : polygonArea(points);
  double get allocatedSqft => parcels.fold(0, (s, p) => s + p.area);
  double get remainingSqft => (totalSqft - allocatedSqft).clamp(0.0, double.infinity).toDouble();
  double get totalDecimal => totalSqft / sqftPerDecimal;
  double get allocatedDecimal => allocatedSqft / sqftPerDecimal;
  double get remainingDecimal => remainingSqft / sqftPerDecimal;

  void saveUndo() {
    undoStack.add(List<Offset>.from(points));
    if (undoStack.length > 60) undoStack.removeAt(0);
  }

  void undo() {
    if (undoStack.isEmpty) {
      if (parcels.isNotEmpty) {
        setState(() => parcels.clear());
      }
      return;
    }
    setState(() {
      points
        ..clear()
        ..addAll(undoStack.removeLast());
      parcels.clear();
      selectedEdge = null;
    });
  }

  void clearDrawing() {
    if (points.isEmpty && parcels.isEmpty) return;
    saveUndo();
    setState(() {
      points.clear();
      parcels.clear();
      selectedEdge = null;
    });
  }

  Offset snapPoint(Offset p) {
    if (!snap) return p;
    const grid = 10.0;
    return Offset((p.dx / grid).round() * grid, (p.dy / grid).round() * grid);
  }

  void addPoint(Offset p) {
    saveUndo();
    setState(() {
      final v = snapPoint(p);
      if (shape == LandShape.rectangle) {
        if (points.isEmpty) {
          points.add(v);
        } else {
          final a = points.first;
          points
            ..clear()
            ..addAll([a, Offset(v.dx, a.dy), v, Offset(a.dx, v.dy)]);
        }
      } else if (shape == LandShape.triangle) {
        if (points.length == 3) points.clear();
        points.add(v);
      } else if (shape == LandShape.circle) {
        if (points.length == 2) points.clear();
        points.add(v);
      } else {
        // In polygon mode, tap near the first vertex to finish the boundary.
        if (shape == LandShape.polygon && points.length >= 3 &&
            (v - points.first).distance <= 22) {
          tool = ActiveTool.select;
        } else {
          points.add(v);
        }
      }
      parcels.clear();
      selectedEdge = null;
    });
  }

  void onCanvasTap(Offset p) {
    if (tool == ActiveTool.erase) {
      if (points.isEmpty) return;
      int nearest = 0;
      double best = double.infinity;
      for (int i = 0; i < points.length; i++) {
        final d = (points[i] - p).distance;
        if (d < best) { best = d; nearest = i; }
      }
      if (best > 35) {
        message('মুছতে একটি লাল পয়েন্টের কাছে চাপ দিন।');
        return;
      }
      saveUndo();
      setState(() {
        points.removeAt(nearest);
        parcels.clear();
        selectedEdge = null;
      });
      return;
    }
    if (tool == ActiveTool.draw || tool == ActiveTool.point) {
      addPoint(p);
      return;
    }
    selectEdge(p);
  }

  double distanceToSegment(Offset p, Offset a, Offset b) {
    final v = b - a, w = p - a;
    final d = v.dx * v.dx + v.dy * v.dy;
    if (d == 0) return (p - a).distance;
    final t = ((w.dx * v.dx + w.dy * v.dy) / d).clamp(0.0, 1.0);
    return (p - (a + v * t)).distance;
  }

  void selectEdge(Offset p) {
    if (!isClosed) {
      message('আগে জমির সীমানা সম্পূর্ণ আঁকুন।');
      return;
    }
    final poly = boundary;
    int bestIndex = -1;
    double best = double.infinity;
    for (int i = 0; i < poly.length; i++) {
      final d = distanceToSegment(p, poly[i], poly[(i + 1) % poly.length]);
      if (d < best) { best = d; bestIndex = i; }
    }
    if (bestIndex >= 0 && best < 30) {
      setState(() => selectedEdge = bestIndex);
      if (isCircle) {
        editCircleRadius();
      } else if (bestIndex < points.length) {
        editEdge(bestIndex);
      }
    } else {
      message('একটি নীল বাহুর উপর চাপ দিন।');
    }
  }

  Future<void> editEdge(int index) async {
    if (index >= points.length || points.length < 2) return;
    final a = points[index], b = points[(index + 1) % points.length];
    final old = (b - a).distance;
    final c = TextEditingController(text: old.toStringAsFixed(2));
    final value = await showDialog<double>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('বাহুর মাপ সম্পাদনা'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'নতুন দৈর্ঘ্য (ফুট)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(c.text);
              if (v != null && v > 0) Navigator.pop(dctx, v);
            },
            child: const Text('প্রয়োগ'),
          ),
        ],
      ),
    );
    if (value == null) return;
    saveUndo();
    setState(() {
      final vec = b - a;
      final len = vec.distance;
      final dir = len == 0 ? const Offset(1, 0) : vec / len;
      points[(index + 1) % points.length] = a + dir * value;
      parcels.clear();
    });
  }

  Future<void> editCircleRadius() async {
    final c = TextEditingController(text: radius.toStringAsFixed(2));
    final value = await showDialog<double>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('বৃত্তের ব্যাসার্ধ সম্পাদনা'),
        content: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'ব্যাসার্ধ (ফুট)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('বাতিল')),
          FilledButton(onPressed: () {
            final v = double.tryParse(c.text);
            if (v != null && v > 0) Navigator.pop(dctx, v);
          }, child: const Text('প্রয়োগ')),
        ],
      ),
    );
    if (value == null) return;
    saveUndo();
    setState(() {
      final center = points.first;
      points[1] = center + Offset(value, 0);
      parcels.clear();
    });
  }

  Future<void> editArea() async {
    if (!isClosed || totalSqft <= 0) {
      message('আগে জমির সীমানা সম্পূর্ণ আঁকুন, তারপর ক্ষেত্রফল সম্পাদনা করুন।');
      return;
    }
    final c = TextEditingController(text: totalDecimal.toStringAsFixed(3));
    final value = await showDialog<double>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('মোট ক্ষেত্রফল পরিবর্তন'),
        content: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'লক্ষ্য ক্ষেত্রফল (শতাংশ)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('বাতিল')),
          FilledButton(onPressed: () {
            final v = double.tryParse(c.text);
            if (v != null && v > 0) Navigator.pop(dctx, v);
          }, child: const Text('প্রয়োগ')),
        ],
      ),
    );
    if (value == null) return;
    final factor = math.sqrt((value * sqftPerDecimal) / totalSqft);
    saveUndo();
    setState(() {
      if (isCircle) {
        points[1] = points[0] + (points[1] - points[0]) * factor;
      } else {
        final center = polygonCentroid(points);
        for (int i = 0; i < points.length; i++) {
          points[i] = center + (points[i] - center) * factor;
        }
      }
      parcels.clear();
    });
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<double?> askPercent({String title = 'কত শতাংশ জমি বণ্টন করবেন?'}) async {
    final c = TextEditingController(text: '50');
    return showDialog<double>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'মোট জমির শতকরা ভাগ (%)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('বাতিল')),
          FilledButton(onPressed: () {
            final v = double.tryParse(c.text);
            if (v != null && v > 0 && v < 100) Navigator.pop(dctx, v);
          }, child: const Text('বণ্টন করুন')),
        ],
      ),
    );
  }

  double findCut(List<Offset> poly, double targetArea, bool keepLeft) {
    final minX = poly.map((p) => p.dx).reduce((a, b) => a < b ? a : b);
    final maxX = poly.map((p) => p.dx).reduce((a, b) => a > b ? a : b);
    double lo = minX, hi = maxX;
    for (int i = 0; i < 70; i++) {
      final mid = (lo + hi) / 2;
      final area = polygonArea(clipPolygon(poly, mid, keepLeft));
      if (area < targetArea) {
        if (keepLeft) lo = mid; else hi = mid;
      } else {
        if (keepLeft) hi = mid; else lo = mid;
      }
    }
    return (lo + hi) / 2;
  }

  void splitAtPercent(double percent, {String firstName = 'বণ্টিত প্লট'}) {
    if (!isClosed || totalSqft <= 0) {
      message('আগে জমির সীমানা সম্পূর্ণ আঁকুন।');
      return;
    }
    final poly = boundary;
    final target = totalSqft * percent / 100;
    final cut = findCut(poly, target, true);
    final left = clipPolygon(poly, cut, true);
    final right = clipPolygon(poly, cut, false);
    if (left.length < 3 || right.length < 3) {
      message('এই আকৃতিতে এই কাটটি তৈরি করা যায়নি। জমির চিত্রটি পরীক্ষা করুন।');
      return;
    }
    final actual = polygonArea(left);
    final error = (actual - target).abs();
    if (error > math.max(0.5, totalSqft * 0.00001)) {
      message('এই জটিল সীমানায় নির্ভরযোগ্য একক কাট পাওয়া যায়নি।');
      return;
    }
    setState(() {
      parcels
        ..clear()
        ..add(Parcel(left, const Color(0xFF42A5F5), firstName))
        ..add(Parcel(right, const Color(0xFFFFB74D), 'অবশিষ্ট প্লট'));
    });
  }

  Future<void> directDivision() async {
    final p = await askPercent(title: 'সরাসরি বণ্টন');
    if (p != null) splitAtPercent(p, firstName: 'সরাসরি বণ্টিত অংশ');
  }

  Future<void> createPlots() async {
    if (!isClosed) { message('আগে জমির চিত্র সম্পূর্ণ করুন।'); return; }
    final countController = TextEditingController(text: '2');
    final count = await showDialog<int>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('কয়টি সমান প্লট তৈরি করবেন?'),
        content: TextField(
          controller: countController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'প্লট সংখ্যা (২–১০)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('বাতিল')),
          FilledButton(onPressed: () {
            final n = int.tryParse(countController.text);
            if (n != null && n >= 2 && n <= 10) Navigator.pop(dctx, n);
          }, child: const Text('প্লট তৈরি')),
        ],
      ),
    );
    if (count == null) return;
    buildEqualPlots(count);
  }

  void buildEqualPlots(int count) {
    final poly = boundary;
    final minX = poly.map((p) => p.dx).reduce((a, b) => a < b ? a : b);
    final maxX = poly.map((p) => p.dx).reduce((a, b) => a > b ? a : b);
    final total = polygonArea(poly);
    final result = <Parcel>[];
    double previous = minX - 0.001;
    for (int i = 1; i <= count; i++) {
      final targetCumulative = total * i / count;
      double lo = minX, hi = maxX;
      for (int j = 0; j < 70; j++) {
        final mid = (lo + hi) / 2;
        final a = polygonArea(clipPolygon(poly, mid, true));
        if (a < targetCumulative) lo = mid; else hi = mid;
      }
      final cut = (lo + hi) / 2;
      final current = clipPolygon(poly, cut, true);
      final previousClip = previous <= minX ? <Offset>[] : clipPolygon(poly, previous, true);
      // The difference between consecutive vertical clips is formed by clipping to a slab.
      final slab = clipPolygon(current, previous, false);
      if (slab.length >= 3 && polygonArea(slab) > 0.0001) {
        result.add(Parcel(slab, Colors.primaries[(i * 2) % Colors.primaries.length].shade300, 'প্লট $i'));
      }
      previous = cut;
    }
    if (result.length != count) {
      message('সমান প্লট তৈরি করা যায়নি; সীমানা বা আকৃতি পরীক্ষা করুন।');
      return;
    }
    setState(() {
      parcels
        ..clear()
        ..addAll(result);
    });
  }

  Future<void> automaticDivision() async {
    if (!isClosed) { message('আগে জমির চিত্র সম্পূর্ণ করুন।'); return; }
    final c = TextEditingController(text: '2');
    final n = await showDialog<int>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('অটোমেটিক বণ্টন'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'সমান ভাগের সংখ্যা (২–১০)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('বাতিল')),
          FilledButton(onPressed: () {
            final v = int.tryParse(c.text);
            if (v != null && v >= 2 && v <= 10) Navigator.pop(dctx, v);
          }, child: const Text('স্বয়ংক্রিয়ভাবে ভাগ করুন')),
        ],
      ),
    );
    if (n != null) buildEqualPlots(n);
  }

  Future<void> chooseShape() async {
    final selected = await showModalBottomSheet<LandShape>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(title: Text('জমির আকৃতি নির্বাচন করুন')),
          ListTile(leading: const Icon(Icons.crop_square), title: const Text('আয়তক্ষেত্র'), onTap: () => Navigator.pop(ctx, LandShape.rectangle)),
          ListTile(leading: const Icon(Icons.change_history), title: const Text('ত্রিভুজ'), onTap: () => Navigator.pop(ctx, LandShape.triangle)),
          ListTile(leading: const Icon(Icons.circle_outlined), title: const Text('বৃত্ত'), onTap: () => Navigator.pop(ctx, LandShape.circle)),
          ListTile(leading: const Icon(Icons.polyline), title: const Text('বহুভুজ / অনিয়মিত'), onTap: () => Navigator.pop(ctx, LandShape.polygon)),
        ]),
      ),
    );
    if (selected == null) return;
    setState(() {
      shape = selected;
      points.clear();
      parcels.clear();
      undoStack.clear();
      selectedEdge = null;
      tool = ActiveTool.draw;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F3),
      body: SafeArea(
        child: Column(children: [
          header(),
          Expanded(child: Row(children: [
            Expanded(child: drawingCanvas()),
            toolRail(),
          ])),
          divisionButtons(),
        ]),
      ),
    );
  }

  Widget header() {
    return Container(
      color: const Color(0xFF08783D),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        const Icon(Icons.assessment, color: Colors.white, size: 32),
        const SizedBox(width: 8),
        const Expanded(child: Text('আমিন ভূমি জরিপ',
          style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold))),
        summary('মোট জমি', totalDecimal, const Color(0xFF123E91)),
        const SizedBox(width: 5),
        summary('বণ্টিত অংশ', allocatedDecimal, const Color(0xFF16833F)),
        const SizedBox(width: 5),
        summary('অবশিষ্ট অংশ', remainingDecimal, const Color(0xFF7422A8)),
        IconButton(onPressed: chooseShape, tooltip: 'আকৃতি নির্বাচন', icon: const Icon(Icons.settings, color: Colors.white)),
      ]),
    );
  }

  Widget summary(String title, double value, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white70)),
    child: Column(children: [
      Text(title, style: const TextStyle(color: Colors.white, fontSize: 11)),
      Text('${value.toStringAsFixed(2)}%', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
    ]),
  );

  Widget drawingCanvas() {
    return Container(
      margin: const EdgeInsets.all(7),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFB7C8C0)), borderRadius: BorderRadius.circular(12)),
      child: LayoutBuilder(builder: (ctx, box) {
        return GestureDetector(
          onTapDown: (d) => onCanvasTap(d.localPosition),
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(
              painter: SurveyPainter(
                points: points,
                parcels: parcels,
                shape: shape,
                selectedEdge: selectedEdge,
              ),
            )),
            Positioned(left: 10, top: 8, child: Text('${shapeName()} • ${points.length} পয়েন্ট',
              style: const TextStyle(color: Color(0xFF52645B), fontWeight: FontWeight.w600))),
            Positioned(left: 10, right: 10, bottom: 8, child: InkWell(
              onTap: editArea,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(color: const Color(0xFFE8F5E9), border: Border.all(color: const Color(0xFF2E9B55)), borderRadius: BorderRadius.circular(9)),
                child: Text(
                  isClosed
                    ? 'মোট ক্ষেত্রফল • সম্পাদনা করতে চাপ দিন\n${totalDecimal.toStringAsFixed(3)} শতাংশ  |  ${totalSqft.toStringAsFixed(2)} বর্গফুট  |  ${ (totalSqft / sqftPerKatha).toStringAsFixed(3)} কাঠা'
                    : 'চিত্র সম্পূর্ণ হলে ক্ষেত্রফল দেখাবে • ক্ষেত্রফল সম্পাদনা করতে এখানে চাপ দিন',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF0A6B35), fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            )),
            if (points.isEmpty)
              const Center(child: Text('আকৃতি নির্বাচন করে এখানে পয়েন্ট দিয়ে জমির সীমানা আঁকুন\nবহুভুজ আঁকা শেষ করতে প্রথম পয়েন্টের কাছে আবার চাপ দিন',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.black45, height: 1.5))),
          ]),
        );
      }),
    );
  }

  String shapeName() {
    switch (shape) {
      case LandShape.rectangle: return 'আয়তক্ষেত্র';
      case LandShape.triangle: return 'ত্রিভুজ';
      case LandShape.circle: return 'বৃত্ত';
      case LandShape.polygon: return 'বহুভুজ';
    }
  }

  Widget toolRail() => Container(
    width: 76,
    margin: const EdgeInsets.fromLTRB(0, 7, 7, 7),
    padding: const EdgeInsets.symmetric(vertical: 5),
    decoration: BoxDecoration(color: const Color(0xFFE6EFFB), border: Border.all(color: const Color(0xFFB5C9E7)), borderRadius: BorderRadius.circular(12)),
    child: Column(children: [
      toolButton(Icons.gesture, 'আঁকুন', ActiveTool.draw, () => setState(() => tool = ActiveTool.draw)),
      toolButton(Icons.grid_4x4, snap ? 'স্ন্যাপ চালু' : 'স্ন্যাপ বন্ধ', null, () => setState(() => snap = !snap), selected: snap),
      toolButton(Icons.place, 'পয়েন্ট', ActiveTool.point, () => setState(() => tool = ActiveTool.point)),
      toolButton(Icons.touch_app, 'নির্বাচন', ActiveTool.select, () => setState(() => tool = ActiveTool.select)),
      toolButton(Icons.delete_outline, 'মুছুন', ActiveTool.erase, () => setState(() => tool = ActiveTool.erase)),
      toolButton(Icons.undo, 'ব্যাক', null, undo),
      toolButton(Icons.clear_all, 'সব মুছুন', null, clearDrawing),
      const Spacer(),
      toolButton(Icons.category, 'আকৃতি', null, chooseShape),
    ]),
  );

  Widget toolButton(IconData icon, String label, ActiveTool? mode, VoidCallback action, {bool selected = false}) {
    final active = selected || (mode != null && tool == mode);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: InkWell(
        onTap: action,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 66,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 1),
          decoration: BoxDecoration(color: active ? const Color(0xFF154FA8) : const Color(0xFF2468C8), borderRadius: BorderRadius.circular(8)),
          child: Column(children: [
            Icon(icon, color: Colors.white, size: 22),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }

  Widget divisionButtons() => Padding(
    padding: const EdgeInsets.fromLTRB(7, 0, 7, 7),
    child: Row(children: [
      Expanded(child: divisionButton(Icons.dashboard_customize, 'প্লট তৈরি করে\nবণ্টন করুন', const Color(0xFF149447), createPlots)),
      const SizedBox(width: 6),
      Expanded(child: divisionButton(Icons.pie_chart, 'সরাসরি\nবণ্টন', const Color(0xFF1264C8), directDivision)),
      const SizedBox(width: 6),
      Expanded(child: divisionButton(Icons.auto_awesome, 'অটোমেটিক\nবণ্টন', const Color(0xFF7624B7), automaticDivision)),
    ]),
  );

  Widget divisionButton(IconData icon, String label, Color color, VoidCallback action) => FilledButton(
    onPressed: action,
    style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, minimumSize: const Size(0, 66), padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 24),
      const SizedBox(width: 5),
      Flexible(child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
    ]),
  );
}

class SurveyPainter extends CustomPainter {
  final List<Offset> points;
  final List<Parcel> parcels;
  final LandShape shape;
  final int? selectedEdge;

  SurveyPainter({required this.points, required this.parcels, required this.shape, required this.selectedEdge});

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = const Color(0xFFE8ECEA)..strokeWidth = .7;
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    for (final parcel in parcels) {
      if (parcel.points.length < 3) continue;
      final path = Path()..moveTo(parcel.points.first.dx, parcel.points.first.dy);
      for (final p in parcel.points.skip(1)) { path.lineTo(p.dx, p.dy); }
      path.close();
      canvas.drawPath(path, Paint()..color = parcel.color.withValues(alpha: .52));
      canvas.drawPath(path, Paint()..color = parcel.color.withValues(alpha: .95)..style = PaintingStyle.stroke..strokeWidth = 2.5);
      final c = polygonCentroid(parcel.points);
      drawLabel(canvas, c, parcel.name, color: Colors.black87);
    }

    if (points.isEmpty) return;
    final line = Paint()..color = const Color(0xFF0649D8)..strokeWidth = 3.5..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = const Color(0xFF8BE28D).withValues(alpha: .30);
    final red = Paint()..color = const Color(0xFFE52424);

    if (shape == LandShape.circle && points.length >= 2) {
      final r = (points[1] - points[0]).distance;
      canvas.drawCircle(points[0], r, fill);
      canvas.drawCircle(points[0], r, line);
      canvas.drawCircle(points[0], 5, red);
      canvas.drawCircle(points[1], 5, red);
      drawLabel(canvas, Offset(points[0].dx + r * .55, points[0].dy), 'R ${r.toStringAsFixed(2)} ft');
      return;
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) { path.lineTo(p.dx, p.dy); }
    if (points.length >= 3) {
      path.close();
      canvas.drawPath(path, fill);
    }
    canvas.drawPath(path, line);

    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 5.5, red);
      canvas.drawCircle(points[i], 2, Paint()..color = Colors.white);
    }

    if (points.length >= 2) {
      final edgeCount = points.length >= 3 ? points.length : points.length - 1;
      for (int i = 0; i < edgeCount; i++) {
        final a = points[i], b = points[(i + 1) % points.length];
        final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
        drawLabel(canvas, mid, '${(b - a).distance.toStringAsFixed(2)} ft', selected: selectedEdge == i);
      }
    }
  }

  void drawLabel(Canvas canvas, Offset center, String text, {bool selected = false, Color color = const Color(0xFF102B62)}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: TextStyle(color: selected ? Colors.white : color, fontSize: 11, fontWeight: FontWeight.bold)),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = Rect.fromCenter(center: center, width: painter.width + 10, height: painter.height + 7);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(5)), Paint()..color = selected ? const Color(0xFF1559B7) : Colors.white);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(5)), Paint()..color = const Color(0xFF315FC0)..style = PaintingStyle.stroke..strokeWidth = 1);
    painter.paint(canvas, Offset(center.dx - painter.width / 2, center.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(covariant SurveyPainter oldDelegate) => true;
}
