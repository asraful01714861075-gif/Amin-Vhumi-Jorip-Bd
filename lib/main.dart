
import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() {
  runApp(const AminSurveyApp());
}

class AminSurveyApp extends StatelessWidget {
  const AminSurveyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'আমিন ভূমি জরিপ',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF075B46),
          brightness: Brightness.light,
        ),
      ),
      home: const SurveyHome(),
    );
  }
}

enum Direction { north, south, east, west }

enum SurveyMode { draw, target, direct, automatic }

class SurveyHome extends StatefulWidget {
  const SurveyHome({super.key});

  @override
  State<SurveyHome> createState() => _SurveyHomeState();
}

class _SurveyHomeState extends State<SurveyHome> {
  final List<Offset> points = [];
  final TextEditingController scaleController =
      TextEditingController(text: '1');
  final TextEditingController targetController =
      TextEditingController(text: '2');

  Direction direction = Direction.north;
  SurveyMode mode = SurveyMode.draw;

  int divisions = 2;
  double directPercent = 50;
  bool closed = false;
  String message = 'জমির সীমানার পয়েন্ট বসানো শুরু করুন।';

  List<List<Offset>> parcels = [];

  static const double decimalPerShotok = 435.6;
  static const double sqftPerKatha = 720;
  static const double sqftPerBigha = 14400;

  double get scale {
    return double.tryParse(scaleController.text) ?? 1;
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

  double get totalSqFt => polygonArea(points) * scale * scale;

  double get totalShotok => totalSqFt / decimalPerShotok;

  double areaSqFt(List<Offset> polygon) =>
      polygonArea(polygon) * scale * scale;

  double getAreaInShotok(List<Offset> polygon) =>
      areaSqFt(polygon) / decimalPerShotok;

  String get directionName {
    switch (direction) {
      case Direction.north:
        return 'উত্তর';
      case Direction.south:
        return 'দক্ষিণ';
      case Direction.east:
        return 'পূর্ব';
      case Direction.west:
        return 'পশ্চিম';
    }
  }

  double coordinate(Offset p) {
    switch (direction) {
      case Direction.north:
        return -p.dy;
      case Direction.south:
        return p.dy;
      case Direction.east:
        return p.dx;
      case Direction.west:
        return -p.dx;
    }
  }

  List<Offset> clipPolygon(
    List<Offset> polygon,
    double boundary, {
    required bool keepGreater,
  }) {
    if (polygon.length < 3) return [];

    final result = <Offset>[];

    bool inside(Offset p) {
      final v = coordinate(p);
      return keepGreater ? v >= boundary : v <= boundary;
    }

    for (int i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[(i + 1) % polygon.length];
      final aInside = inside(a);
      final bInside = inside(b);

      if (aInside && bInside) {
        result.add(b);
      } else if (aInside && !bInside) {
        result.add(intersection(a, b, boundary));
      } else if (!aInside && bInside) {
        result.add(intersection(a, b, boundary));
        result.add(b);
      }
    }

    return result;
  }

  Offset intersection(Offset a, Offset b, double boundary) {
    final av = coordinate(a);
    final bv = coordinate(b);

    if ((bv - av).abs() < 0.0000001) return a;

    final t = (boundary - av) / (bv - av);
    return Offset(
      a.dx + (b.dx - a.dx) * t,
      a.dy + (b.dy - a.dy) * t,
    );
  }

  double findBoundary(double desiredArea) {
    final values = points.map(coordinate).toList();
    double low = values.reduce(math.min);
    double high = values.reduce(math.max);

    for (int i = 0; i < 70; i++) {
      final mid = (low + high) / 2;
      final candidate = clipPolygon(
        points,
        mid,
        keepGreater: true,
      );
      final area = polygonArea(candidate) * scale * scale;

      if (area < desiredArea) {
        low = mid;
      } else {
        high = mid;
      }
    }

    return (low + high) / 2;
  }

  void createTargetPlot() {
    if (!closed || points.length < 3) {
      showMessage('প্রথমে জমির সীমানা সম্পূর্ণ করুন।');
      return;
    }

    final target = double.tryParse(targetController.text);
    if (target == null || target <= 0) {
      showMessage('সঠিক কাঙ্ক্ষিত শতাংশ লিখুন।');
      return;
    }

    final targetSqFt = target * decimalPerShotok;
    if (targetSqFt >= totalSqFt) {
      showMessage('কাঙ্ক্ষিত জমি মূল জমির চেয়ে কম হতে হবে।');
      return;
    }

    final boundary = findBoundary(targetSqFt);
    final selected = clipPolygon(
      points,
      boundary,
      keepGreater: true,
    );
    final remaining = clipPolygon(
      points,
      boundary,
      keepGreater: false,
    );

    setState(() {
      parcels = [selected, remaining];
      mode = SurveyMode.target;
      message = 'লক্ষ্যভিত্তিক প্লট তৈরি হয়েছে।';
    });
  }

  void createDirectDivision() {
    if (!closed || points.length < 3) {
      showMessage('আগে জমির সীমানা সম্পূর্ণ করুন।');
      return;
    }

    final desired = totalSqFt * directPercent / 100;
    final boundary = findBoundary(desired);

    final first = clipPolygon(
      points,
      boundary,
      keepGreater: true,
    );
    final second = clipPolygon(
      points,
      boundary,
      keepGreater: false,
    );

    setState(() {
      parcels = [first, second];
      mode = SurveyMode.direct;
      message = 'সরাসরি কাটছাঁট সম্পন্ন হয়েছে।';
    });
  }

  void createAutomaticDivision() {
    if (!closed || points.length < 3) {
      showMessage('আগে জমির সীমানা সম্পূর্ণ করুন।');
      return;
    }

    if (divisions < 2 || divisions > 20) {
      showMessage('২ থেকে ২০ ভাগ নির্বাচন করুন।');
      return;
    }

    final cuts = <double>[0];
    for (int i = 1; i < divisions; i++) {
      cuts.add(findBoundary(totalSqFt * i / divisions));
    }

    final values = points.map(coordinate).toList();
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);

    cuts.add(maxValue + 0.0001);

    final result = <List<Offset>>[];

    for (int i = 0; i < divisions; i++) {
      final lower = i == 0 ? minValue - 0.0001 : cuts[i];
      final upper = cuts[i + 1];

      final upperPolygon = clipPolygon(
        points,
        upper,
        keepGreater: false,
      );
      final parcel = clipPolygon(
        upperPolygon,
        lower,
        keepGreater: true,
      );

      if (polygonArea(parcel) > 0.000001) {
        result.add(parcel);
      }
    }

    setState(() {
      parcels = result;
      mode = SurveyMode.automatic;
      message = 'স্বয়ংক্রিয় বণ্টন সম্পন্ন হয়েছে।';
    });
  }

  void showMessage(String text) {
    setState(() => message = text);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  void addPoint(Offset p) {
    if (closed) return;
    setState(() {
      points.add(p);
      parcels.clear();
      message = '${points.length}টি পয়েন্ট যোগ হয়েছে।';
    });
  }

  void undo() {
    if (points.isEmpty) return;
    setState(() {
      if (closed) {
        closed = false;
      } else {
        points.removeLast();
      }
      parcels.clear();
    });
  }

  void clearAll() {
    setState(() {
      points.clear();
      parcels.clear();
      closed = false;
      mode = SurveyMode.draw;
      message = 'নতুন জমি আঁকার জন্য প্রস্তুত।';
    });
  }

  void closePlot() {
    if (points.length < 3) {
      showMessage('কমপক্ষে ৩টি পয়েন্ট প্রয়োজন।');
      return;
    }
    setState(() {
      closed = true;
      parcels.clear();
      message = 'জমির সীমানা বন্ধ করা হয়েছে।';
    });
  }

  void selectMode(SurveyMode newMode) {
    setState(() {
      mode = newMode;
      parcels.clear();
    });
  }

  @override
  void dispose() {
    scaleController.dispose();
    targetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF075B46),
        foregroundColor: Colors.white,
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'সেটিংস',
            icon: const Icon(Icons.settings),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('জরিপ সেটিংস'),
                content: TextField(
                  controller: scaleController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'প্রতি ড্রয়িং ইউনিটে কত ফুট?',
                    helperText: 'বাস্তব মাপ অনুযায়ী স্কেল নির্ধারণ করুন।',
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('বন্ধ করুন'),
                  ),
                  FilledButton(
                    onPressed: () {
                      setState(() => parcels.clear());
                      Navigator.pop(context);
                    },
                    child: const Text('সংরক্ষণ'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            summaryPanel(),
            Expanded(child: drawingArea()),
            toolBar(),
            subdivisionPanel(),
          ],
        ),
      ),
    );
  }

  Widget summaryPanel() {
    final divided = parcels.fold<double>(
      0,
      (sum, parcel) => sum + areaSqFt(parcel),
    );

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Row(
        children: [
          summaryItem('মোট জমি', totalShotok),
          summaryItem('বণ্টিত', divided / decimalPerShotok),
          summaryItem(
            'অবশিষ্ট',
            math.max(0, totalSqFt - divided) / decimalPerShotok,
          ),
        ],
      ),
    );
  }

  Widget summaryItem(String title, double value) {
    return Expanded(
      child: Column(
        children: [
          Text(title, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            '${value.toStringAsFixed(3)} শতাংশ',
            style: const TextStyle(
              color: Color(0xFF075B46),
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget drawingArea() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.black12),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return GestureDetector(
              onTapDown: (details) {
                if (mode == SurveyMode.draw) {
                  addPoint(details.localPosition);
                }
              },
              child: CustomPaint(
                size: Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                ),
                painter: LandPainter(
                  points: points,
                  closed: closed,
                  parcels: parcels,
                  direction: direction,
                ),
                child: Center(
                  child: points.isEmpty
                      ? const Text(
                          'এখানে জমির পয়েন্ট বসান\nকমপক্ষে ৩টি পয়েন্ট দিয়ে সীমানা তৈরি করুন',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black45),
                        )
                      : null,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget toolBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 5),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            toolButton(Icons.add_location_alt, 'পয়েন্ট', () {
              selectMode(SurveyMode.draw);
            }),
            toolButton(Icons.undo, 'Undo', undo),
            toolButton(Icons.check_circle_outline, 'সীমানা বন্ধ', closePlot),
            toolButton(Icons.delete_outline, 'মুছুন', clearAll),
            toolButton(Icons.grid_on, 'গ্রিড', () {
              showMessage('গ্রিড টুল পরবর্তী উন্নয়নে যুক্ত হবে।');
            }),
            toolButton(Icons.zoom_in, 'Zoom', () {
              showMessage('উন্নত Zoom নিয়ন্ত্রণ পরবর্তী উন্নয়নে যুক্ত হবে।');
            }),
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
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: OutlinedButton(
        onPressed: action,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20),
            Text(label, style: const TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget subdivisionPanel() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: modeButton(
                  Icons.add_box_outlined,
                  'প্লট তৈরি করে বণ্টন',
                  SurveyMode.target,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: modeButton(
                  Icons.content_cut,
                  'সরাসরি বণ্টন',
                  SurveyMode.direct,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: modeButton(
                  Icons.auto_awesome,
                  'অটোমেটিক বণ্টন',
                  SurveyMode.automatic,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('বণ্টনের দিক: '),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButton<Direction>(
                  isExpanded: true,
                  value: direction,
                  items: Direction.values.map((d) {
                    final name = switch (d) {
                      Direction.north => 'উত্তর',
                      Direction.south => 'দক্ষিণ',
                      Direction.east => 'পূর্ব',
                      Direction.west => 'পশ্চিম',
                    };
                    return DropdownMenuItem(
                      value: d,
                      child: Text(name),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        direction = value;
                        parcels.clear();
                      });
                    }
                  },
                ),
              ),
            ],
          ),
          if (mode == SurveyMode.target) targetControls(),
          if (mode == SurveyMode.direct) directControls(),
          if (mode == SurveyMode.automatic) automaticControls(),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF075B46),
            ),
          ),
          if (parcels.isNotEmpty) parcelResults(),
        ],
      ),
    );
  }

  Widget modeButton(
    IconData icon,
    String title,
    SurveyMode selected,
  ) {
    final active = mode == selected;
    return FilledButton.tonal(
      style: FilledButton.styleFrom(
        backgroundColor: active
            ? const Color(0xFFB9E3D2)
            : const Color(0xFFF0F3F2),
        padding: const EdgeInsets.symmetric(
          vertical: 9,
          horizontal: 3,
        ),
      ),
      onPressed: () => selectMode(selected),
      child: Column(
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 3),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget targetControls() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'কাঙ্ক্ষিত জমি (শতাংশ)',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        SizedBox(
          width: 90,
          child: TextField(
            controller: targetController,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: const InputDecoration(
              hintText: '২.০০',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 6),
        FilledButton(
          onPressed: createTargetPlot,
          child: const Text('প্লট তৈরি'),
        ),
      ],
    );
  }

  Widget directControls() {
    return Column(
      children: [
        Text(
          'কাটার অবস্থান: ${directPercent.toStringAsFixed(1)}%',
        ),
        Slider(
          value: directPercent,
          min: 1,
          max: 99,
          onChanged: (value) {
            setState(() {
              directPercent = value;
              parcels.clear();
            });
          },
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: createDirectDivision,
            icon: const Icon(Icons.content_cut),
            label: const Text('নির্বাচিত অবস্থানে কাটুন'),
          ),
        ),
      ],
    );
  }

  Widget automaticControls() {
    return Row(
      children: [
        const Text('কয় ভাগ করবেন?'),
        const SizedBox(width: 10),
        DropdownButton<int>(
          value: divisions,
          items: List.generate(19, (i) => i + 2)
              .map(
                (n) => DropdownMenuItem(
                  value: n,
                  child: Text('$n ভাগ'),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() {
                divisions = value;
                parcels.clear();
              });
            }
          },
        ),
        const Spacer(),
        FilledButton.icon(
          onPressed: createAutomaticDivision,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('বণ্টন করুন'),
        ),
      ],
    );
  }

  Widget parcelResults() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        const Text(
          'বণ্টনের ফলাফল',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        ...List.generate(parcels.length, (i) {
          final sqft = areaSqFt(parcels[i]);
          final shotok = sqft / decimalPerShotok;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Text('প্লট ${i + 1}'),
                const Spacer(),
                Text('${shotok.toStringAsFixed(4)} শতাংশ'),
                const SizedBox(width: 8),
                Text('${sqft.toStringAsFixed(2)} বর্গফুট'),
              ],
            ),
          );
        }),
        const SizedBox(height: 5),
        Text(
          '১ কাঠা = $sqftPerKatha বর্গফুট | '
          '১ বিঘা = $sqftPerBigha বর্গফুট',
          style: const TextStyle(fontSize: 10, color: Colors.black54),
        ),
      ],
    );
  }
}

class LandPainter extends CustomPainter {
  final List<Offset> points;
  final bool closed;
  final List<List<Offset>> parcels;
  final Direction direction;

  LandPainter({
    required this.points,
    required this.closed,
    required this.parcels,
    required this.direction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFE9EFEC)
      ..strokeWidth = 0.6;

    for (double x = 0; x < size.width; x += 25) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 25) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (parcels.isNotEmpty) {
      final colors = [
        const Color(0xFF42A77B),
        const Color(0xFFFFC15A),
        const Color(0xFF69A9DB),
        const Color(0xFFD28AD0),
        const Color(0xFFE58C68),
      ];

      for (int i = 0; i < parcels.length; i++) {
        drawPolygon(
          canvas,
          parcels[i],
          colors[i % colors.length],
        );
      }
    } else if (points.length >= 2) {
      final path = Path()
        ..moveTo(points.first.dx, points.first.dy);

      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }

      if (closed) path.close();

      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF075B46)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(
        points[i],
        5,
        Paint()..color = const Color(0xFF075B46),
      );

      final text = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      text.paint(
        canvas,
        points[i] + const Offset(7, -17),
      );
    }

    final north = TextPainter(
      text: const TextSpan(
        text: 'N ↑',
        style: TextStyle(
          color: Colors.black87,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    north.paint(canvas, const Offset(12, 12));
  }

  void drawPolygon(
    Canvas canvas,
    List<Offset> polygon,
    Color color,
  ) {
    if (polygon.length < 3) return;

    final path = Path()..moveTo(polygon.first.dx, polygon.first.dy);

    for (final p in polygon.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }

    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color.withOpacity(0.40)
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant LandPainter oldDelegate) => true;
}
