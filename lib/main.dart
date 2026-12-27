
import 'package:flutter/material.dart';

void main() {
  runApp(const AminBhumiJoripApp());
}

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
          seedColor: const Color(0xFF123D32),
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F6F4),
      ),
      home: const SurveyHomePage(),
    );
  }
}

class SurveyHomePage extends StatefulWidget {
  const SurveyHomePage({super.key});

  @override
  State<SurveyHomePage> createState() => _SurveyHomePageState();
}

class _SurveyHomePageState extends State<SurveyHomePage> {
  final List<Offset> points = [];
  bool isClosed = false;

  void addPoint(Offset position) {
    if (isClosed) return;

    setState(() {
      points.add(Offset(
        position.dx.clamp(0.0, 1.0),
        position.dy.clamp(0.0, 1.0),
      ));
    });
  }

  void undoPoint() {
    if (points.isEmpty || isClosed) return;

    setState(() {
      points.removeLast();
    });
  }

  void closePlot() {
    if (points.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('জমির সীমানা বন্ধ করতে কমপক্ষে ৩টি বিন্দু দিন।'),
        ),
      );
      return;
    }

    setState(() {
      isClosed = true;
    });
  }

  void resetPlot() {
    setState(() {
      points.clear();
      isClosed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF123D32),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'আমিন ভূমি জরিপ',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Professional Land Survey System',
              style: TextStyle(fontSize: 10),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'সেটিংস',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('সেটিংস সুবিধা পরবর্তী ধাপে যুক্ত হবে।'),
                ),
              );
            },
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  summaryCard(
                    'মোট বিন্দু',
                    '${points.length}',
                    Icons.location_on,
                  ),
                  const SizedBox(width: 8),
                  summaryCard(
                    'সীমানা',
                    isClosed ? 'বন্ধ' : 'অসম্পূর্ণ',
                    Icons.polyline,
                  ),
                  const SizedBox(width: 8),
                  summaryCard(
                    'জরিপ অবস্থা',
                    'স্কেচ',
                    Icons.architecture,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'যেকোনো আকৃতির জমি আঁকুন',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    isClosed ? 'সীমানা সম্পন্ন' : 'আঁকতে ট্যাপ করুন',
                    style: TextStyle(
                      color: isClosed ? Colors.green : Colors.blueGrey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                clipBehavior: Clip.antiAlias,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) {
                        addPoint(Offset(
                          details.localPosition.dx / size.width,
                          details.localPosition.dy / size.height,
                        ));
                      },
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: PlotPainter(
                          points: points,
                          isClosed: isClosed,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: actionButton(
                      icon: Icons.undo,
                      label: 'শেষ বিন্দু মুছুন',
                      color: Colors.blueGrey,
                      onPressed: undoPoint,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: actionButton(
                      icon: Icons.check_circle,
                      label: 'সীমানা বন্ধ',
                      color: const Color(0xFF176B45),
                      onPressed: closePlot,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: actionButton(
                      icon: Icons.delete_outline,
                      label: 'মুছুন',
                      color: Colors.red.shade700,
                      onPressed: resetPlot,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: const Color(0xFFE4ECE7),
              child: const Column(
                children: [
                  Text(
                    'পরিমাপ ও জমি বণ্টন',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'প্রকৃত মাপ নির্ধারণ না হওয়া পর্যন্ত '
                    'ক্ষেত্রফল ও বণ্টনের ফলাফল দেখানো হবে না।',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget summaryCard(String title, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: 12,
          horizontal: 5,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFF176B45), size: 21),
            const SizedBox(height: 5),
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(
          horizontal: 4,
          vertical: 12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 21),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class PlotPainter extends CustomPainter {
  final List<Offset> points;
  final bool isClosed;

  PlotPainter({
    required this.points,
    required this.isClosed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFE8EEEA)
      ..strokeWidth = 0.7;

    const spacing = 25.0;

    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        gridPaint,
      );
    }

    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        gridPaint,
      );
    }

    if (points.isEmpty) return;

    final scaledPoints = points.map((point) {
      return Offset(
        point.dx * size.width,
        point.dy * size.height,
      );
    }).toList();

    final linePaint = Paint()
      ..color = const Color(0xFF176B45)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..color = const Color(0x33176B45)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(scaledPoints.first.dx, scaledPoints.first.dy);

    for (int i = 1; i < scaledPoints.length; i++) {
      path.lineTo(
        scaledPoints[i].dx,
        scaledPoints[i].dy,
      );
    }

    if (isClosed) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    canvas.drawPath(path, linePaint);

    final pointPaint = Paint()
      ..color = const Color(0xFF123D32)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < scaledPoints.length; i++) {
      final point = scaledPoints[i];

      canvas.drawCircle(point, 7, pointPaint);
      canvas.drawCircle(
        point,
        3,
        Paint()..color = Colors.white,
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Color(0xFF123D32),
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      );

      textPainter.layout();
      textPainter.paint(
        canvas,
        point + const Offset(8, -17),
      );
    }
  }

  @override
  bool shouldRepaint(covariant PlotPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.isClosed != isClosed;
  }
}
