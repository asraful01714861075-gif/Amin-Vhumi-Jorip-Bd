import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() => runApp(const AminBhumiJoripApp());

class AminBhumiJoripApp extends StatelessWidget {
  const AminBhumiJoripApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'আমিন ভূমি জরিপ',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF087B35)),
          useMaterial3: true,
          fontFamily: 'NotoSansBengali',
        ),
        home: const SurveyHome(),
      );
}

class Parcel {
  Parcel(this.name, this.percent, this.area);
  final String name;
  final double percent;
  final double area;
}

class SurveyHome extends StatefulWidget {
  const SurveyHome({super.key});
  @override
  State<SurveyHome> createState() => _SurveyHomeState();
}

class _SurveyHomeState extends State<SurveyHome> {
  final List<Offset> points = [];
  final List<Parcel> parcels = [];
  String tool = 'নির্বাচন';
  String owner = 'জমির মালিক';
  String dag = 'দাগ নম্বর';
  double feetPerPixel = 1;
  double? circleRadius;
  bool drawing = false;
  Offset? freehandPoint;
  final List<Offset> freehand = [];

  double get areaSqFt {
    if (points.length < 3) return 0;
    if (tool == 'বৃত্ত' && circleRadius != null) {
      return math.pi * circleRadius! * circleRadius! *
          feetPerPixel * feetPerPixel;
    }
    double sum = 0;
    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2 * feetPerPixel * feetPerPixel;
  }

  double get totalShotangsho => areaSqFt / 435.6;
  double get allocated => parcels.fold<double>(0.0, (v, p) => v + p.area);
  double get remaining => math.max(0.0, totalShotangsho - allocated);

  String fmt(double n) => n.toStringAsFixed(2);

  void chooseTool(String value) {
    if (value == 'মাপজোক') { setScale(); return; }
    setState(() {
      tool = value;
      drawing = false;
      if (value == 'নির্বাচন') return;
      if (value == 'নতুন নকশা') {
        points.clear();
        freehand.clear();
        circleRadius = null;
        parcels.clear();
      }
    });
  }

  void canvasTap(Offset p) {
    setState(() {
      if (tool == 'আয়তক্ষেত্র') {
        points.add(p);
        if (points.length == 2) {
          final a = points[0], b = points[1];
          points
            ..clear()
            ..addAll([
              a,
              Offset(b.dx, a.dy),
              b,
              Offset(a.dx, b.dy),
            ]);
          tool = 'নির্বাচন';
        }
      } else if (tool == 'ত্রিভুজ') {
        points.add(p);
        if (points.length == 3) tool = 'নির্বাচন';
      } else if (tool == 'বৃত্ত') {
        if (points.isEmpty) {
          points.add(p);
        } else {
          circleRadius = (p - points.first).distance;
          final c = points.first;
          points
            ..clear()
            ..addAll(List.generate(48, (i) {
              final a = i * math.pi * 2 / 48;
              return Offset(c.dx + circleRadius! * math.cos(a),
                  c.dy + circleRadius! * math.sin(a));
            }));
          tool = 'নির্বাচন';
        }
      } else if (tool == 'বহুভুজ' || tool == 'হাতে আঁকা') {
        points.add(p);
      }
    });
  }

  void finishPolygon() {
    if (points.length >= 3) setState(() => tool = 'নির্বাচন');
  }

  Future<void> editEdge(int index) async {
    if (points.length < 2) return;
    final a = points[index], b = points[(index + 1) % points.length];
    final controller = TextEditingController(
        text: fmt((b - a).distance * feetPerPixel));
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('বাহু ${index + 1}-এর মাপ'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
              labelText: 'দৈর্ঘ্য (ফুট)', suffixText: 'ft'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(
                  context, double.tryParse(controller.text.trim())),
              child: const Text('সংরক্ষণ')),
        ],
      ),
    );
    if (value == null || value <= 0) return;
    final old = (b - a).distance;
    if (old == 0) return;
    setState(() {
      // Keep the edge direction; adjust its drawn length to the entered feet.
      final direction = (b - a) / old;
      points[(index + 1) % points.length] =
          a + direction * (value / feetPerPixel);
    });
  }

  Future<void> setScale() async {
    final c = TextEditingController(text: fmt(feetPerPixel));
    final v = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ড্রয়িং স্কেল নির্ধারণ'),
        content: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
              labelText: 'প্রতি স্ক্রিন পিক্সেল কত ফুট?', hintText: 'যেমন 1.0'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(context, double.tryParse(c.text.trim())),
              child: const Text('সেট করুন')),
        ],
      ),
    );
    if (v != null && v > 0) setState(() => feetPerPixel = v);
  }

  Future<void> parcelDialog({required bool automatic}) async {
    if (areaSqFt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('আগে জমির সীমানা এঁকে নিন।')));
      return;
    }
    final name = TextEditingController(text: 'প্লট ${parcels.length + 1}');
    final percent = TextEditingController(text: automatic ? '25' : '10');
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(automatic ? 'অটোমেটিক বণ্টন' : 'সরাসরি বণ্টন'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'মালিক/প্লটের নাম')),
          TextField(
              controller: percent,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'জমির অংশ (শতাংশ জমির %)')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(context, [name.text, percent.text]),
              child: const Text('বণ্টন যোগ করুন')),
        ],
      ),
    );
    if (result == null) return;
    final p = double.tryParse(result[1]) ?? 0;
    if (p <= 0 || p > 100 || p > remaining / totalShotangsho * 100) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('শতকরা অংশ সঠিক নয় অথবা অবশিষ্ট জমির বেশি।')));
      return;
    }
    setState(() => parcels.add(
        Parcel(result[0].trim().isEmpty ? 'নতুন প্লট' : result[0], p,
            totalShotangsho * p / 100)));
  }

  Future<void> plotDialog() async {
    if (areaSqFt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('আগে জমির সীমানা এঁকে নিন।')));
      return;
    }
    await parcelDialog(automatic: true);
  }

  Widget toolButton(IconData icon, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: InkWell(
          onTap: () => chooseTool(label),
          child: Container(
            width: 76,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            decoration: BoxDecoration(
              color: tool == label ? const Color(0xFFD9F1E1) : Colors.white,
              border: Border.all(
                  color: tool == label
                      ? const Color(0xFF07833A)
                      : Colors.blue.shade100),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(children: [
              Icon(icon, color: const Color(0xFF064E9B), size: 25),
              const SizedBox(height: 3),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final divided = allocated;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF087B35),
        foregroundColor: Colors.white,
        title: const Text('আমিন ভূমি জরিপ',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
              tooltip: 'স্কেল সেটিংস',
              onPressed: setScale,
              icon: const Icon(Icons.settings)),
          IconButton(
              tooltip: 'নতুন নকশা',
              onPressed: () => chooseTool('নতুন নকশা'),
              icon: const Icon(Icons.more_vert)),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(6),
          child: Row(children: [
            _stat('মোট জমি', '${fmt(totalShotangsho)} শতাংশ',
                Icons.landscape, Colors.blue),
            _stat('বণ্টিত জমি', '${fmt(divided)} শতাংশ',
                Icons.check_circle, Colors.green),
            _stat('অবশিষ্ট', '${fmt(remaining)} শতাংশ',
                Icons.pie_chart, Colors.deepOrange),
          ]),
        ),
        Expanded(
          child: Row(children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(left: 5, bottom: 5),
                decoration: BoxDecoration(
                    color: const Color(0xFFE8F2E8),
                    border: Border.all(color: Colors.green.shade300)),
                child: LayoutBuilder(builder: (context, constraints) {
                  return GestureDetector(
                    onTapDown: (d) => canvasTap(d.localPosition),
                    onLongPress: finishPolygon,
                    child: CustomPaint(
                      size: Size(constraints.maxWidth, constraints.maxHeight),
                      painter: PlotPainter(points, owner, dag, tool),
                      child: Stack(children: [
                        Positioned(
                            left: 8,
                            bottom: 8,
                            child: Text(
                                'স্কেল: ${fmt(feetPerPixel)} ft/px\nলম্বা চাপ: বহুভুজ শেষ করুন',
                                style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold))),
                        if (points.length >= 2)
                          Positioned(
                              top: 8,
                              left: 8,
                              child: Text(
                                  'বাহু: ${points.length}   ক্ষেত্রফল: ${fmt(areaSqFt)} বর্গফুট',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold))),
                      ]),
                    ),
                  );
                }),
              ),
            ),
            SizedBox(
              width: 80,
              child: SingleChildScrollView(
                child: Column(children: [
                  toolButton(Icons.ads_click, 'নির্বাচন'),
                  toolButton(Icons.rectangle_outlined, 'আয়তক্ষেত্র'),
                  toolButton(Icons.change_history, 'ত্রিভুজ'),
                  toolButton(Icons.pentagon_outlined, 'বহুভুজ'),
                  toolButton(Icons.circle_outlined, 'বৃত্ত'),
                  toolButton(Icons.gesture, 'হাতে আঁকা'),
                  toolButton(Icons.straighten, 'মাপজোক'),
                  toolButton(Icons.add_task, 'নতুন নকশা'),
                  if (tool == 'বহুভুজ' || tool == 'হাতে আঁকা')
                    FilledButton(
                        onPressed: finishPolygon,
                        child: const Text('শেষ')),
                  if (points.length >= 2)
                    TextButton(
                        onPressed: () => editEdge(0),
                        child: const Text('বাহু ১\nমাপ দিন')),
                ]),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(5, 2, 5, 5),
          child: Row(children: [
            Expanded(
                child: _actionButton(
                    'প্লট তৈরি করে\nবণ্টন করুন',
                    Icons.dashboard_customize,
                    Colors.blue,
                    plotDialog)),
            const SizedBox(width: 4),
            Expanded(
                child: _actionButton('সরাসরি\nবণ্টন', Icons.compare_arrows,
                    Colors.green, () => parcelDialog(automatic: false))),
            const SizedBox(width: 4),
            Expanded(
                child: _actionButton('অটোমেটিক\nবণ্টন', Icons.auto_fix_high,
                    Colors.deepPurple, () => parcelDialog(automatic: true))),
          ]),
        ),
        if (parcels.isNotEmpty)
          SizedBox(
            height: 88,
            child: ListView.builder(
              itemCount: parcels.length,
              itemBuilder: (context, i) {
                final p = parcels[i];
                return ListTile(
                  dense: true,
                  title: Text(p.name),
                  subtitle: Text(
                      '${fmt(p.percent)}%  •  ${fmt(p.area)} শতাংশ (আনুমানিক)'),
                  trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() => parcels.removeAt(i))),
                );
              },
            ),
          ),
      ]),
      floatingActionButton: points.length >= 2
          ? FloatingActionButton.small(
              onPressed: () => editEdge(0),
              child: const Icon(Icons.straighten))
          : null,
    );
  }

  Widget _stat(String title, String value, IconData icon, Color color) =>
      Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
          decoration: BoxDecoration(
              color: color.withOpacity(.08),
              border: Border.all(color: color.withOpacity(.35)),
              borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Icon(icon, color: color, size: 22),
            Text(title,
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            FittedBox(
                child: Text(value,
                    style: TextStyle(
                        color: color,
                        fontSize: 13,
                        fontWeight: FontWeight.bold))),
          ]),
        ),
      );

  Widget _actionButton(
          String text, IconData icon, Color color, VoidCallback onTap) =>
      SizedBox(
        height: 68,
        child: FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: color,
              padding: const EdgeInsets.symmetric(horizontal: 3)),
          onPressed: onTap,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 23),
            Text(text,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ]),
        ),
      );
}

class PlotPainter extends CustomPainter {
  PlotPainter(this.points, this.owner, this.dag, this.tool);
  final List<Offset> points;
  final String owner, dag, tool;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = Colors.green.withOpacity(.12)
      ..strokeWidth = .6;
    for (double x = 0; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 22) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (points.isEmpty) {
      _text(canvas, 'এখানে জমির নকশা আঁকুন', Offset(15, 30),
          const TextStyle(fontSize: 15, color: Colors.black54));
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    if (points.length >= 3) {
      path.close();
      canvas.drawPath(
          path,
          Paint()
            ..color = Colors.lightGreen.withOpacity(.45)
            ..style = PaintingStyle.fill);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = Colors.red.shade700
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke);
    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      canvas.drawCircle(
          p,
          5,
          Paint()
            ..color = Colors.red
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      final next = points[(i + 1) % points.length];
      if (points.length > 1 && (i < points.length - 1 || points.length >= 3)) {
        final mid = (p + next) / 2;
        _text(canvas, '${(next - p).distance.toStringAsFixed(0)} px',
            mid + const Offset(3, -17),
            const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.black));
      }
    }
    if (points.length >= 3) {
      final center = points.reduce((a, b) => a + b) / points.length.toDouble();
      _text(canvas, '$owner\n$dag', center - const Offset(45, 18),
          const TextStyle(
              fontSize: 13, fontWeight: FontWeight.bold, color: Colors.indigo));
    }
  }

  void _text(Canvas canvas, String text, Offset position, TextStyle style) {
    final tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center)
      ..layout(maxWidth: 180);
    tp.paint(canvas, position);
  }

  @override
  bool shouldRepaint(covariant PlotPainter oldDelegate) => true;
}
