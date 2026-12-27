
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
        colorSchemeSeed: const Color(0xFF087D55),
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
  final List<double?> edgeFeet = [];
  final List<List<Offset>> parcels = [];

  double feetPerPixel = 0;
  int divisionCount = 0;
  int selectedTool = 0;

  double get rawArea {
    if (points.length < 3) return 0;
    double sum = 0;
    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  double polygonArea(List<Offset> polygon) {
    if (polygon.length < 3) return 0;
    double sum = 0;
    for (int i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[(i + 1) % polygon.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  double get totalArea => rawArea * feetPerPixel * feetPerPixel;

  double get totalShotangsho => totalArea / 435.6;

  String formatArea(double value) {
    return value.toStringAsFixed(2);
  }

  void addPoint(Offset p) {
    setState(() {
      points.add(p);
      edgeFeet.add(null);
      parcels.clear();
      divisionCount = 0;
    });
  }

  void undoPoint() {
    if (points.isEmpty) return;
    setState(() {
      points.removeLast();
      edgeFeet.removeLast();
      parcels.clear();
    });
  }

  void clearDrawing() {
    setState(() {
      points.clear();
      edgeFeet.clear();
      parcels.clear();
      feetPerPixel = 0;
      divisionCount = 0;
    });
  }

  Future<void> editEdge(int index) async {
    final controller = TextEditingController(
      text: edgeFeet[index]?.toString() ?? '',
    );

    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('বাহু ${index + 1}-এর মাপ'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          decoration: const InputDecoration(
            labelText: 'দৈর্ঘ্য (ফুট)',
            hintText: 'যেমন: 25.5',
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
              final v = double.tryParse(controller.text.trim());
              if (v != null && v > 0) {
                Navigator.pop(context, v);
              }
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );

    if (value == null) return;

    setState(() {
      edgeFeet[index] = value;
      final next = (index + 1) % points.length;
      final distance = (points[next] - points[index]).distance;

      // প্রথম বাহু দিয়ে অঙ্কনের স্কেল নির্ধারণ
      if (index == 0 && distance > 0) {
        feetPerPixel = value / distance;
      }

      parcels.clear();
      divisionCount = 0;
    });
  }

  void setScale() {
    if (points.length < 2) {
      showMessage('প্রথমে কমপক্ষে দুটি বিন্দু আঁকুন।');
      return;
    }
    editEdge(0);
  }

  int nearestEdge(Offset p) {
    if (points.length < 2) return -1;

    double best = 18;
    int result = -1;

    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final d = distanceToSegment(p, a, b);
      if (d < best) {
        best = d;
        result = i;
      }
    }
    return result;
  }

  double distanceToSegment(Offset p, Offset a, Offset b) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final length = dx * dx + dy * dy;
    if (length == 0) return (p - a).distance;

    final t = (((p.dx - a.dx) * dx + (p.dy - a.dy) * dy) /
            length)
        .clamp(0.0, 1.0);

    final projection = Offset(
      a.dx + t * dx,
      a.dy + t * dy,
    );

    return (p - projection).distance;
  }

  void canvasTap(Offset p) {
    final edge = nearestEdge(p);
    if (edge >= 0 && points.length >= 3) {
      editEdge(edge);
    } else {
      addPoint(p);
    }
  }

  List<Offset> clipPolygon(
    List<Offset> polygon,
    double y,
    bool above,
  ) {
    if (polygon.isEmpty) return [];

    final result = <Offset>[];

    bool inside(Offset p) =>
        above ? p.dy <= y : p.dy >= y;

    for (int i = 0; i < polygon.length; i++) {
      final current = polygon[i];
      final previous =
          polygon[(i - 1 + polygon.length) % polygon.length];

      final ci = inside(current);
      final pi = inside(previous);

      if (ci != pi) {
        final t = (y - previous.dy) /
            (current.dy - previous.dy);
        result.add(
          Offset(
            previous.dx + t * (current.dx - previous.dx),
            y,
          ),
        );
      }

      if (ci) result.add(current);
    }

    return result;
  }

  void divideLand() {
    if (points.length < 3) {
      showMessage('প্রথমে অন্তত তিনটি বিন্দু দিয়ে জমি আঁকুন।');
      return;
    }

    if (feetPerPixel <= 0) {
      showMessage('প্রথম বাহুর মাপ দিয়ে স্কেল নির্ধারণ করুন।');
      return;
    }

    if (rawArea <= 0) {
      showMessage('জমির অঙ্কন সঠিক নয়।');
      return;
    }

    final controller = TextEditingController(text: '2');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('জমি বণ্টন'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'কয়টি সমান অংশ করবেন?',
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
              final count = int.tryParse(controller.text);
              if (count == null || count < 2 || count > 20) {
                return;
              }
              Navigator.pop(context);
              createEqualParcels(count);
            },
            child: const Text('বণ্টন করুন'),
          ),
        ],
      ),
    );
  }

  void createEqualParcels(int count) {
    final minY = points.map((p) => p.dy).reduce(math.min);
    final maxY = points.map((p) => p.dy).reduce(math.max);

    final target = rawArea / count;
    final results = <List<Offset>>[];

    double previousY = minY;

    for (int i = 1; i < count; i++) {
      final wanted = target * i;
      double low = minY;
      double high = maxY;

      for (int step = 0; step < 55; step++) {
        final mid = (low + high) / 2;
        final clipped = clipPolygon(points, mid, true);
        final area = polygonArea(clipped);

        if (area < wanted) {
          low = mid;
        } else {
          high = mid;
        }
      }

      final cut = (low + high) / 2;

      final part = clipPolygon(
        clipPolygon(points, cut, true),
        previousY,
        false,
      );

      results.add(part);
      previousY = cut;
    }

    final last = clipPolygon(points, previousY, true);
    results.add(last);

    setState(() {
      parcels
        ..clear()
        ..addAll(results);
      divisionCount = count;
    });

    showMessage('$countটি অংশে প্রাথমিক সমান-ক্ষেত্রফল বণ্টন তৈরি হয়েছে।');
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void showEdgeList() {
    if (points.length < 2) {
      showMessage('আগে জমির বাহু আঁকুন।');
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'জমির বাহুর পরিমাপ',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (int i = 0; i < points.length; i++)
              ListTile(
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text('বাহু ${i + 1}'),
                subtitle: Text(
                  edgeFeet[i] == null
                      ? 'মাপ দেওয়া হয়নি'
                      : '${edgeFeet[i]!.toStringAsFixed(2)} ফুট',
                ),
                trailing: const Icon(Icons.edit),
                onTap: () {
                  Navigator.pop(context);
                  editEdge(i);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allMeasured = points.isNotEmpty &&
        edgeFeet.length == points.length &&
        edgeFeet.every((v) => v != null);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF075C43),
        foregroundColor: Colors.white,
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'সেটিংস',
            icon: const Icon(Icons.settings),
            onPressed: showEdgeList,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 8,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                summary('মোট জমি', '${formatArea(totalShotangsho)} শতাংশ'),
                summary('বাহু', '${points.length} টি'),
                summary(
                  'স্কেল',
                  feetPerPixel > 0 ? 'নির্ধারিত' : 'নেই',
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return GestureDetector(
                          onTapDown: (details) {
                            canvasTap(details.localPosition);
                          },
                          child: CustomPaint(
                            size: Size(
                              constraints.maxWidth,
                              constraints.maxHeight,
                            ),
                            painter: SurveyPainter(
                              points: points,
                              parcels: parcels,
                              edgeFeet: edgeFeet,
                              scale: feetPerPixel,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Container(
                  width: 57,
                  margin: const EdgeInsets.only(
                    top: 7,
                    bottom: 7,
                    right: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      tool(Icons.undo, 'ফেরত', undoPoint),
                      tool(Icons.straighten, 'মাপ', showEdgeList),
                      tool(Icons.scale, 'স্কেল', setScale),
                      tool(Icons.check_circle_outline, 'বণ্টন', divideLand),
                      tool(Icons.delete_outline, 'মুছুন', clearDrawing),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(7),
            child: Row(
              children: [
                Expanded(
                  child: bottomAction(
                    Icons.grid_view,
                    'প্লট তৈরি করে বণ্টন করুন',
                    () {
                      divideLand();
                    },
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: bottomAction(
                    Icons.call_split,
                    'সরাসরি বণ্টন',
                    divideLand,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: bottomAction(
                    Icons.auto_awesome,
                    'অটোমেটিক বণ্টন',
                    divideLand,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            color: const Color(0xFFE5F1EB),
            padding: const EdgeInsets.all(10),
            child: Text(
              points.length < 3
                  ? 'ক্যানভাসে ট্যাপ করে জমির কোণগুলো আঁকুন।'
                  : feetPerPixel <= 0
                      ? 'প্রথম বাহুতে ট্যাপ করে তার মাপ দিন ও স্কেল নির্ধারণ করুন।'
                      : allMeasured
                          ? 'সব বাহুর মাপ দেওয়া হয়েছে। ক্ষেত্রফল: ${formatArea(totalShotangsho)} শতাংশ'
                          : 'কিছু বাহুর মাপ এখনো দেওয়া হয়নি।',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget summary(String title, String value) {
    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.black54,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Color(0xFF075C43),
          ),
        ),
      ],
    );
  }

  Widget tool(IconData icon, String label, VoidCallback action) {
    return Expanded(
      child: InkWell(
        onTap: action,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF087D55), size: 23),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }

  Widget bottomAction(
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 67,
        decoration: BoxDecoration(
          color: const Color(0xFFE7F2EC),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: const Color(0xFFD0E3D8)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF075C43), size: 23),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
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
  final List<List<Offset>> parcels;
  final List<double?> edgeFeet;
  final double scale;

  SurveyPainter({
    required this.points,
    required this.parcels,
    required this.edgeFeet,
    required this.scale,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withAlpha(35)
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
      drawText(
        canvas,
        'এখানে ট্যাপ করে জমি আঁকুন',
        Offset(size.width / 2 - 75, size.height / 2),
        Colors.grey,
        13,
      );
      return;
    }

    final boundary = Paint()
      ..color = const Color(0xFF087D55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    final fill = Paint()
      ..color = const Color(0xFFB5DEC8).withAlpha(100)
      ..style = PaintingStyle.fill;

    if (points.length >= 3) {
      final path = Path()..moveTo(points[0].dx, points[0].dy);

      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      path.close();

      canvas.drawPath(path, fill);
      canvas.drawPath(path, boundary);

      final colors = [
        const Color(0xFF3C9B71).withAlpha(65),
        const Color(0xFF3986CB).withAlpha(65),
        const Color(0xFFE6A33B).withAlpha(75),
        const Color(0xFF9B73C5).withAlpha(65),
        const Color(0xFFD36D72).withAlpha(65),
      ];

      for (int i = 0; i < parcels.length; i++) {
        final parcel = parcels[i];
        if (parcel.length < 3) continue;

        final parcelPath = Path()
          ..moveTo(parcel[0].dx, parcel[0].dy);

        for (final p in parcel.skip(1)) {
          parcelPath.lineTo(p.dx, p.dy);
        }
        parcelPath.close();

        canvas.drawPath(
          parcelPath,
          Paint()
            ..color = colors[i % colors.length]
            ..style = PaintingStyle.fill,
        );

        canvas.drawPath(
          parcelPath,
          Paint()
            ..color = const Color(0xFF087D55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );

        final center = Offset(
          parcel.map((p) => p.dx).reduce((a, b) => a + b) /
              parcel.length,
          parcel.map((p) => p.dy).reduce((a, b) => a + b) /
              parcel.length,
        );

        drawText(
          canvas,
          'প্লট ${i + 1}',
          center,
          const Color(0xFF075C43),
          11,
        );
      }
    }

    if (points.length >= 2) {
      for (int i = 0; i < points.length; i++) {
        if (i == points.length - 1 && points.length < 3) break;

        final a = points[i];
        final b = points[(i + 1) % points.length];

        canvas.drawLine(a, b, boundary);

        final middle = Offset(
          (a.dx + b.dx) / 2,
          (a.dy + b.dy) / 2,
        );

        final label = edgeFeet[i] != null
            ? '${edgeFeet[i]!.toStringAsFixed(1)} ft'
            : scale > 0
                ? '${((b - a).distance * scale).toStringAsFixed(1)} ft'
                : 'বাহু ${i + 1}';

        drawText(
          canvas,
          label,
          Offset(middle.dx + 5, middle.dy - 15),
          const Color(0xFF183F32),
          11,
        );
      }
    }

    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(
        points[i],
        5,
        Paint()..color = const Color(0xFF075C43),
      );

      drawText(
        canvas,
        '${i + 1}',
        Offset(points[i].dx + 6, points[i].dy + 5),
        Colors.black87,
        10,
      );
    }
  }

  void drawText(
    Canvas canvas,
    String text,
    Offset position,
    Color color,
    double size,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    painter.layout();
    painter.paint(canvas, position);
  }

  @override
  bool shouldRepaint(covariant SurveyPainter oldDelegate) => true;
}
