import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() => runApp(const AminBhumiJoripApp());

class AminBhumiJoripApp extends StatelessWidget {
  const AminBhumiJoripApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'আমিন ভূমি জরিপ',
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF101817),
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF00BFA5),
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
        ),
        home: const SurveyHome(),
      );
}

class SurveyHome extends StatefulWidget {
  const SurveyHome({super.key});
  @override
  State<SurveyHome> createState() => _SurveyHomeState();
}

class _SurveyHomeState extends State<SurveyHome> {
  static const mint = Color(0xFF64FFDA);
  final nameController = TextEditingController(text: 'নতুন জমি');
  final List<Offset> points = [
    const Offset(0, 0),
    const Offset(237.42, 0),
    const Offset(237.42, 312.72),
    const Offset(1.2, 309.8),
  ];
  double allocatedSqFt = 0;
  int selectedEdge = 0;
  int draggingVertex = -1;
  bool showGrid = true;
  bool showLengths = true;
  bool addPointMode = false;
  String unit = 'শতাংশ';
  String message = 'বাহুতে ট্যাপ করে মাপ সম্পাদনা করুন';

  double get areaSqFt {
    if (points.length < 3) return 0;
    var sum = 0.0;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  double get totalShotangsho => areaSqFt / 435.6;
  double get allocatedShotangsho => allocatedSqFt / 435.6;
  double get remainingShotangsho => math.max(0, areaSqFt - allocatedSqFt) / 435.6;
  String fmt(double n) => n.toStringAsFixed(3);
  double length(Offset a, Offset b) => (b - a).distance;

  Rect get worldBounds {
    final xs = points.map((p) => p.dx);
    final ys = points.map((p) => p.dy);
    return Rect.fromLTRB(xs.reduce(math.min) - 20, ys.reduce(math.min) - 20,
        xs.reduce(math.max) + 20, ys.reduce(math.max) + 20);
  }

  Offset toWorld(Offset p, Size size) {
    final r = worldBounds;
    final scale = math.min((size.width - 44) / r.width, (size.height - 44) / r.height);
    final ox = (size.width - r.width * scale) / 2 - r.left * scale;
    final oy = (size.height - r.height * scale) / 2 - r.top * scale;
    return Offset((p.dx - ox) / scale, (p.dy - oy) / scale);
  }

  Offset toScreen(Offset p, Size size) {
    final r = worldBounds;
    final scale = math.min((size.width - 44) / r.width, (size.height - 44) / r.height);
    final ox = (size.width - r.width * scale) / 2 - r.left * scale;
    final oy = (size.height - r.height * scale) / 2 - r.top * scale;
    return Offset(p.dx * scale + ox, p.dy * scale + oy);
  }

  int nearestVertex(Offset p, Size size) {
    final w = toWorld(p, size);
    var best = -1;
    var bestDistance = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final d = length(w, points[i]);
      if (d < bestDistance) { bestDistance = d; best = i; }
    }
    return bestDistance < 32 ? best : -1;
  }

  int nearestEdge(Offset p, Size size) {
    final w = toWorld(p, size);
    var best = -1;
    var bestDistance = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final ab = b - a;
      final denom = ab.dx * ab.dx + ab.dy * ab.dy;
      final t = denom == 0 ? 0.0 : (((w.dx - a.dx) * ab.dx + (w.dy - a.dy) * ab.dy) / denom).clamp(0.0, 1.0);
      final q = a + ab * t;
      final d = length(w, q);
      if (d < bestDistance) { bestDistance = d; best = i; }
    }
    return bestDistance < 22 ? best : -1;
  }

  void editEdge(int i) {
    final controller = TextEditingController(text: length(points[i], points[(i + 1) % points.length]).toStringAsFixed(2));
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('বাহু ${i + 1} এর মাপ'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'দৈর্ঘ্য (ফুট)', suffixText: 'ft'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              if (value == null || !value.isFinite || value <= 0 || value > 100000) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('সঠিক দৈর্ঘ্য লিখুন।')));
                return;
              }
              setState(() {
                final next = (i + 1) % points.length;
                final a = points[i];
                final old = length(a, points[next]);
                if (old > 0) points[next] = a + (points[next] - a) / old * value;
                selectedEdge = i;
                message = 'বাহুর দৈর্ঘ্য পরিবর্তন হয়েছে; নকশার ক্ষেত্রফল পুনর্গণনা করা হয়েছে';
              });
              Navigator.pop(dialogContext);
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
  }

  void allocate(String mode) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(mode),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('মোট জমি: ${fmt(totalShotangsho)} শতাংশ'),
          Text('অবশিষ্ট: ${fmt(remainingShotangsho)} শতাংশ'),
          const SizedBox(height: 12),
          TextField(controller: controller, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'বণ্টনের পরিমাণ', suffixText: 'শতাংশ')),
          const SizedBox(height: 8),
          const Text('এটি আপাতত বণ্টনের হিসাব সংরক্ষণ করে; জমির ভেতরে সীমানা কেটে নতুন প্লট তৈরি করে না.',
              style: TextStyle(fontSize: 12, color: Colors.orangeAccent)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('বাতিল')),
          FilledButton(onPressed: () {
            final value = double.tryParse(controller.text.trim());
            if (value == null || !value.isFinite || value <= 0 || value > remainingShotangsho) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('পরিমাণটি অবশিষ্ট জমির মধ্যে হতে হবে।')));
              return;
            }
            setState(() { allocatedSqFt += value * 435.6; message = '$mode: ${fmt(value)} শতাংশ হিসাব সংরক্ষিত'; });
            Navigator.pop(dialogContext);
          }, child: const Text('সংরক্ষণ')),
        ],
      ),
    );
  }

  void resetPlot() {
    setState(() {
      points..clear()..addAll([const Offset(0, 0), const Offset(237.42, 0), const Offset(237.42, 312.72), const Offset(1.2, 309.8)]);
      allocatedSqFt = 0;
      selectedEdge = 0;
      message = 'প্রাথমিক নকশা ফিরিয়ে আনা হয়েছে';
    });
  }

  void showSettings() {
    showModalBottomSheet<void>(context: context, backgroundColor: const Color(0xFF20383D), builder: (ctx) => SafeArea(
      child: StatefulBuilder(builder: (ctx, setSheet) => Padding(padding: const EdgeInsets.all(18), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('নকশা সেটিংস', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: mint)),
        SwitchListTile(title: const Text('গ্রিড দেখান'), value: showGrid, onChanged: (v) { setState(() => showGrid = v); setSheet(() {}); }),
        SwitchListTile(title: const Text('বাহুর মাপ দেখান'), value: showLengths, onChanged: (v) { setState(() => showLengths = v); setSheet(() {}); }),
        ListTile(leading: const Icon(Icons.restart_alt), title: const Text('বণ্টনের হিসাব রিসেট'), onTap: () { setState(() { allocatedSqFt = 0; message = 'বণ্টনের হিসাব রিসেট হয়েছে'; }); Navigator.pop(ctx); }),
      ]))),
    ));
  }

  @override
  void dispose() { nameController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: const Color(0xFF18383F), title: const Text('আমিন ভূমি জরিপ', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [IconButton(onPressed: showSettings, icon: const Icon(Icons.settings, size: 28))]),
      body: SafeArea(child: Column(children: [
        Container(margin: const EdgeInsets.fromLTRB(12, 8, 12, 8), padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: const Color(0xFF193B43), borderRadius: BorderRadius.circular(20)),
          child: Row(children: [summary('মোট জমি', totalShotangsho), summary('বণ্টিত', allocatedShotangsho), summary('অবশিষ্ট', remainingShotangsho)])),
        Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 8), child: Row(children: [
          Expanded(child: TextField(controller: nameController, decoration: const InputDecoration(prefixIcon: Icon(Icons.landscape), filled: true,
            fillColor: Color(0xFF111918), border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(vertical: 10)))),
          const SizedBox(width: 8),
          DropdownButton<String>(value: unit, dropdownColor: const Color(0xFF193B43), items: const ['শতাংশ', 'বর্গফুট', 'কাঠা', 'বিঘা', 'একর'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => unit = v ?? 'শতাংশ')),
        ])),
        Expanded(child: Row(children: [
          Expanded(child: LayoutBuilder(builder: (context, constraints) {
            final size = constraints.biggest;
            return GestureDetector(
              onTapUp: (details) {
                if (addPointMode) {
                  if (points.length < 30) setState(() { points.insert(points.length - 1, toWorld(details.localPosition, size)); message = 'নতুন কোণ যোগ হয়েছে'; });
                  return;
                }
                final edge = nearestEdge(details.localPosition, size);
                if (edge >= 0) { setState(() { selectedEdge = edge; }); editEdge(edge); }
              },
              onPanStart: (details) { if (!addPointMode) setState(() => draggingVertex = nearestVertex(details.localPosition, size)); },
              onPanUpdate: (details) { if (draggingVertex >= 0) setState(() { points[draggingVertex] = toWorld(details.localPosition, size); message = 'কোণের অবস্থান পরিবর্তন হচ্ছে'; }); },
              onPanEnd: (_) => setState(() => draggingVertex = -1),
              child: CustomPaint(size: Size.infinite, painter: PlotPainter(points: points, showGrid: showGrid, showLengths: showLengths, selectedEdge: selectedEdge)),
            );
          })),
          Container(width: 62, color: const Color(0xFF14262B), child: SingleChildScrollView(child: Column(children: [
            tool(Icons.touch_app, 'বাহু নির্বাচন', () => setState(() { addPointMode = false; message = 'বাহুতে ট্যাপ করে মাপ সম্পাদনা করুন'; })),
            tool(Icons.open_with, 'কোণ সরান', () => setState(() { addPointMode = false; message = 'কমলা কোণ ধরে সরান'; }), active: !addPointMode),
            tool(Icons.add_location_alt, 'কোণ যোগ', () => setState(() { addPointMode = true; message = 'নকশায় ট্যাপ করে নতুন কোণ যোগ করুন'; }), active: addPointMode),
            tool(Icons.undo, 'শেষ কোণ মুছুন', () => setState(() { if (points.length > 3) points.removeAt(points.length - 2); message = 'শেষের কোণ মুছে ফেলা হয়েছে'; })),
            tool(Icons.delete_outline, 'নকশা রিসেট', resetPlot),
            tool(Icons.straighten, 'নির্বাচিত বাহুর মাপ', () => editEdge(selectedEdge.clamp(0, points.length - 1))),
            tool(Icons.visibility, 'মাপ দেখান/লুকান', () => setState(() => showLengths = !showLengths), active: showLengths),
            tool(Icons.check_circle_outline, 'নকশা যাচাই', () => setState(() => message = points.length < 3 ? 'কমপক্ষে ৩টি কোণ প্রয়োজন' : 'নকশায় ${points.length}টি কোণ আছে; মাঠের মাপ যাচাই করুন')),
            tool(Icons.refresh, 'রিফ্রেশ', () => setState(() => message = 'নকশা হালনাগাদ হয়েছে')),
          ]))),
        ])),
        Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), child: Text(message, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white60))),
        Container(margin: const EdgeInsets.fromLTRB(8, 0, 8, 8), padding: const EdgeInsets.all(7), decoration: BoxDecoration(color: const Color(0xFF18383F), border: Border.all(color: const Color(0xFF008F83)), borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            action(Icons.grid_view, 'প্লট তৈরি করে\nবণ্টন করুন', () => allocate('প্লট তৈরি করে বণ্টন')),
            action(Icons.call_split, 'সরাসরি\nবণ্টন', () => allocate('সরাসরি বণ্টন')),
            action(Icons.auto_awesome, 'অটোমেটিক\nবণ্টন', () => allocate('অটোমেটিক বণ্টন')),
          ])),
      ])),
    );
  }

  Widget summary(String label, double value) => Expanded(child: Column(children: [Text(label, style: const TextStyle(color: Colors.white70)), const SizedBox(height: 7),
    Text(fmt(value), style: const TextStyle(color: mint, fontSize: 21, fontWeight: FontWeight.bold))]));

  Widget tool(IconData icon, String tip, VoidCallback onTap, {bool active = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6), child: Tooltip(message: tip, child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14),
    child: Container(width: 50, height: 56, decoration: BoxDecoration(color: active ? const Color(0xFF009F91) : const Color(0xFF263D46), borderRadius: BorderRadius.circular(14)), child: Icon(icon, size: 26)))));

  Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(child: Padding(padding: const EdgeInsets.all(3), child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(15),
    child: Container(height: 92, decoration: BoxDecoration(color: const Color(0xFF294A49), borderRadius: BorderRadius.circular(15)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 27, color: Colors.white70), const SizedBox(height: 6), Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white70))]))));
}

class PlotPainter extends CustomPainter {
  final List<Offset> points;
  final bool showGrid;
  final bool showLengths;
  final int selectedEdge;
  const PlotPainter({required this.points, required this.showGrid, required this.showLengths, required this.selectedEdge});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF101817));
    if (showGrid) {
      final grid = Paint()..color = Colors.white.withOpacity(.055)..strokeWidth = 1;
      for (double x = 0; x < size.width; x += 40) canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      for (double y = 0; y < size.height; y += 40) canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (points.length < 2) return;
    final xs = points.map((p) => p.dx); final ys = points.map((p) => p.dy);
    final bounds = Rect.fromLTRB(xs.reduce(math.min) - 20, ys.reduce(math.min) - 20, xs.reduce(math.max) + 20, ys.reduce(math.max) + 20);
    final scale = math.min((size.width - 44) / bounds.width, (size.height - 44) / bounds.height);
    final ox = (size.width - bounds.width * scale) / 2 - bounds.left * scale;
    final oy = (size.height - bounds.height * scale) / 2 - bounds.top * scale;
    Offset map(Offset p) => Offset(p.dx * scale + ox, p.dy * scale + oy);
    final path = Path()..moveTo(map(points.first).dx, map(points.first).dy);
    for (final p in points.skip(1)) path.lineTo(map(p).dx, map(p).dy);
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF00BFA5).withOpacity(.13));
    canvas.drawPath(path, Paint()..color = const Color(0xFF64FFDA)..style = PaintingStyle.stroke..strokeWidth = 3.5);
    for (var i = 0; i < points.length; i++) {
      final a = map(points[i]); final b = map(points[(i + 1) % points.length]);
      if (i == selectedEdge) canvas.drawLine(a, b, Paint()..color = Colors.orangeAccent..strokeWidth = 5);
      if (showLengths) {
        final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 - 15);
        final len = (points[(i + 1) % points.length] - points[i]).distance;
        final painter = TextPainter(text: TextSpan(text: '${len.toStringAsFixed(2)} ft', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold, shadows: [Shadow(color: Colors.black, blurRadius: 4)])), textDirection: TextDirection.ltr)..layout();
        painter.paint(canvas, mid - Offset(painter.width / 2, painter.height / 2));
      }
      canvas.drawCircle(a, 8, Paint()..color = const Color(0xFFFFB347));
      canvas.drawCircle(a, 8, Paint()..color = Colors.white38..style = PaintingStyle.stroke);
    }
  }
  @override
  bool shouldRepaint(covariant PlotPainter oldDelegate) => true;
}
