import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() {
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
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF087A55),
        scaffoldBackgroundColor: const Color(0xFFF2F5F3),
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
      TextEditingController();
  final TextEditingController scaleController =
      TextEditingController(text: '1');

  Size canvasSize = Size.zero;
  bool closed = false;

  double get scale {
    return double.tryParse(scaleController.text) ?? 1;
  }

  double get areaSqFt {
    if (points.length < 3 || canvasSize == Size.zero) {
      return 0;
    }

    double sum = 0;

    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];

      sum += a.dx * canvasSize.width * b.dy * canvasSize.height -
          b.dx * canvasSize.width * a.dy * canvasSize.height;
    }

    final areaPixels = sum.abs() / 2;
    final factor = scale / 100;

    return areaPixels * factor * factor;
  }

  double get shotok => areaSqFt / 435.6;
  double get katha => areaSqFt / 720;
  double get bigha => areaSqFt / 14400;

  void addPoint(Offset position) {
    if (closed) return;

    setState(() {
      points.add(Offset(
        (position.dx / canvasSize.width).clamp(0.0, 1.0),
        (position.dy / canvasSize.height).clamp(0.0, 1.0),
      ));
    });
  }

  void undo() {
    if (points.isEmpty) return;

    setState(() {
      points.removeLast();
      closed = false;
    });
  }

  void clearDrawing() {
    setState(() {
      points.clear();
      closed = false;
    });
  }

  void closeShape() {
    if (points.length < 3) {
      showMessage('কমপক্ষে ৩টি পয়েন্ট দিন।');
      return;
    }

    setState(() {
      closed = true;
    });
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void divisionDialog(String title) {
    if (points.length < 3 || !closed) {
      showMessage('প্রথমে জমির আকৃতি সম্পূর্ণ করুন।');
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(
          'মোট জমি: ${shotok.toStringAsFixed(3)} শতাংশ\n\n'
          'মোট ক্ষেত্রফল: ${areaSqFt.toStringAsFixed(2)} বর্গফুট\n\n'
          'উন্নত বণ্টনের আগে জমির প্রকৃত বাহুর মাপ ও কোণ যাচাই করতে হবে।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ঠিক আছে'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF075D43),
        foregroundColor: Colors.white,
        title: const Text(
          'আমিন ভূমি জরিপ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'সেটিংস',
            icon: const Icon(Icons.settings),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('জরিপ সেটিংস'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('স্কেল: প্রতি ১০০ ক্যানভাস পিক্সেলে কত ফুট'),
                      TextField(
                        controller: scaleController,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'স্কেল (ফুট)',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('সংরক্ষণ'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'জমি / মালিকের নাম',
                  prefixIcon: const Icon(Icons.person_outline),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),

            Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF075D43),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  summary('মোট শতাংশ',
                      shotok.toStringAsFixed(3)),
                  summary('বর্গফুট',
                      areaSqFt.toStringAsFixed(1)),
                  summary('পয়েন্ট',
                      '${points.length}'),
                ],
              ),
            ),

            const Padding(
              padding: EdgeInsets.all(10),
              child: Text(
                'ANY SHAPE DIVIDER',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF075D43),
                ),
              ),
            ),

            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.green.shade200,
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    canvasSize = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );

                    return GestureDetector(
                      onTapDown: (details) {
                        addPoint(details.localPosition);
                      },
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: LandPainter(
                          points: points,
                          closed: closed,
                        ),
                        child: Center(
                          child: points.isEmpty
                              ? const Text(
                                  'এখানে জমির সীমানা আঁকুন\n\n'
                                  'স্ক্রিনে স্পর্শ করে পয়েন্ট যোগ করুন',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 15,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              child: Row(
                children: [
                  toolButton(
                    Icons.undo,
                    'ফিরিয়ে নিন',
                    undo,
                  ),
                  toolButton(
                    Icons.check_circle_outline,
                    'আকৃতি শেষ',
                    closeShape,
                  ),
                  toolButton(
                    Icons.delete_outline,
                    'মুছুন',
                    clearDrawing,
                  ),
                ],
              ),
            ),

            Container(
              padding: const EdgeInsets.all(10),
              color: Colors.white,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceAround,
                    children: [
                      unit('শতাংশ', shotok),
                      unit('বর্গফুট', areaSqFt),
                      unit('কাঠা', katha),
                      unit('বিঘা', bigha),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: actionButton(
                          Icons.add_box_outlined,
                          'প্লট তৈরি করে বণ্টন করুন',
                          () => divisionDialog(
                            'প্লট তৈরি করে বণ্টন',
                          ),
                        ),
                      ),
                      Expanded(
                        child: actionButton(
                          Icons.call_split,
                          'সরাসরি বণ্টন',
                          () => divisionDialog(
                            'সরাসরি বণ্টন',
                          ),
                        ),
                      ),
                      Expanded(
                        child: actionButton(
                          Icons.auto_awesome,
                          'অটোমেটিক বণ্টন',
                          () => divisionDialog(
                            'অটোমেটিক বণ্টন',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget summary(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget unit(String label, double value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        Text(
          value.toStringAsFixed(2),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget toolButton(
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Icon(icon, color: const Color(0xFF087A55)),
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

  Widget actionButton(
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.all(3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        onTapDown: (_) {},
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 10,
            horizontal: 3,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFE6F3EC),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: const Color(0xFF075D43),
                size: 25,
              ),
              const SizedBox(height: 5),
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
        ),
      ),
    );
  }
}

class LandPainter extends CustomPainter {
  final List<Offset> points;
  final bool closed;

  LandPainter({
    required this.points,
    required this.closed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.shade200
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

    final actual = points.map((p) {
      return Offset(
        p.dx * size.width,
        p.dy * size.height,
      );
    }).toList();

    final linePaint = Paint()
      ..color = const Color(0xFF087A55)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = const Color(0x33087A55)
      ..style = PaintingStyle.fill;

    final path = Path()..moveTo(
      actual.first.dx,
      actual.first.dy,
    );

    for (int i = 1; i < actual.length; i++) {
      path.lineTo(actual[i].dx, actual[i].dy);
    }

    if (closed && actual.length >= 3) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    canvas.drawPath(path, linePaint);

    final pointPaint = Paint()
      ..color = const Color(0xFFE67E22);

    for (int i = 0; i < actual.length; i++) {
      canvas.drawCircle(
        actual[i],
        6,
        pointPaint,
      );

      final text = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      );

      text.layout();
      text.paint(
        canvas,
        actual[i] - Offset(
          text.width / 2,
          text.height / 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant LandPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.closed != closed;
  }
}
