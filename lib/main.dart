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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF087F5B)),
        scaffoldBackgroundColor: const Color(0xFFF3F6F5),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF075B45),
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
      ),
      home: const SurveyHomePage(),
    );
  }
}

enum DrawMode { free, rectangle, triangle, circle, polygon }

class SurveyHomePage extends StatefulWidget {
  const SurveyHomePage({super.key});

  @override
  State<SurveyHomePage> createState() => _SurveyHomePageState();
}

class _SurveyHomePageState extends State<SurveyHomePage> {
  final List<Offset> _points = [];
  DrawMode _mode = DrawMode.free;
  double _feetPerUnit = 1.0;
  String _projectName = 'নতুন জরিপ';
  int _selectedTab = 0;
  double? _targetShotok;

  static const double _sqftPerShotok = 435.6;
  static const double _sqftPerKatha = 720.0;
  static const double _sqftPerBigha = 14400.0;

  double get _areaSquareUnits {
    if (_points.length < 3) return 0;
    double sum = 0;
    for (int i = 0; i < _points.length; i++) {
      final a = _points[i];
      final b = _points[(i + 1) % _points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  double get _areaSqFt => _areaSquareUnits * _feetPerUnit * _feetPerUnit;
  double get _areaShotok => _areaSqFt / _sqftPerShotok;
  double get _areaKatha => _areaSqFt / _sqftPerKatha;
  double get _areaBigha => _areaSqFt / _sqftPerBigha;
  double get _areaAcre => _areaSqFt / 43560;

  String _fmt(double value, [int digits = 2]) =>
      value.isFinite ? value.toStringAsFixed(digits) : '0.00';

  void _addPoint(Offset point) {
    setState(() {
      if (_mode == DrawMode.rectangle) {
        if (_points.length >= 2) _points.clear();
        _points.add(point);
        if (_points.length == 2) {
          final a = _points[0];
          final b = _points[1];
          _points
            ..clear()
            ..addAll([a, Offset(b.dx, a.dy), b, Offset(a.dx, b.dy)]);
        }
      } else if (_mode == DrawMode.circle) {
        if (_points.length >= 2) _points.clear();
        _points.add(point);
        if (_points.length == 2) {
          final center = _points[0];
          final radius = (point - center).distance;
          _points.clear();
          for (int i = 0; i < 48; i++) {
            final angle = 2 * math.pi * i / 48;
            _points.add(Offset(center.dx + radius * math.cos(angle), center.dy + radius * math.sin(angle)));
          }
        }
      } else if (_mode == DrawMode.triangle) {
        if (_points.length >= 3) _points.clear();
        _points.add(point);
      } else {
        _points.add(point);
      }
    });
  }

  void _undo() {
    if (_points.isEmpty) return;
    setState(() => _points.removeLast());
  }

  void _clear() {
    setState(() {
      _points.clear();
      _targetShotok = null;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _editScale() async {
    final controller = TextEditingController(text: _feetPerUnit.toString());
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('স্কেচের স্কেল নির্ধারণ'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'প্রতি ১ স্কেচ ইউনিটে কত ফুট?',
            hintText: 'যেমন: 1',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(controller.text.trim());
              if (parsed == null || parsed <= 0) return;
              Navigator.pop(context, parsed);
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
    if (value != null) setState(() => _feetPerUnit = value);
  }

  Future<void> _editProjectName() async {
    final controller = TextEditingController(text: _projectName);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('জরিপের নাম'),
        content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'প্রজেক্ট / জমির নাম')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('বাতিল')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('ঠিক আছে')),
        ],
      ),
    );
    if (value != null && value.isNotEmpty) setState(() => _projectName = value);
  }

  Future<void> _divideDialog() async {
    if (_points.length < 3 || _areaShotok <= 0) {
      _showMessage('বণ্টনের আগে কমপক্ষে ৩টি পয়েন্ট দিয়ে জমির সীমানা আঁকুন।');
      return;
    }
    final controller = TextEditingController();
    final target = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('নির্দিষ্ট শতাংশের বণ্টন হিসাব'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('মোট জমি: ${_fmt(_areaShotok)} শতাংশ'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'যে পরিমাণ জমি দিতে চান (শতাংশ)', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(controller.text.trim());
              if (v == null || v <= 0 || v > _areaShotok) return;
              Navigator.pop(context, v);
            },
            child: const Text('হিসাব করুন'),
          ),
        ],
      ),
    );
    if (target != null) setState(() => _targetShotok = target);
  }

  void _selectShape(DrawMode mode) {
    setState(() {
      _mode = mode;
      _points.clear();
    });
    _showMessage('এখন ক্যানভাসে ${_modeLabel(mode)}-এর পয়েন্ট দিন।');
  }

  String _modeLabel(DrawMode mode) {
    switch (mode) {
      case DrawMode.free: return 'মুক্ত আকৃতি';
      case DrawMode.rectangle: return 'আয়তক্ষেত্র';
      case DrawMode.triangle: return 'ত্রিভুজ';
      case DrawMode.circle: return 'বৃত্তের আনুমানিক রূপরেখা';
      case DrawMode.polygon: return 'বহুভুজ';
    }
  }

  void _openTool(String tool) {
    switch (tool) {
      case 'স্কেল': _editScale(); break;
      case 'Undo': _undo(); break;
      case 'মুছুন': _clear(); break;
      case 'আকৃতি': _showShapePicker(); break;
      case 'পরিমাপ': _showMeasurements(); break;
      case 'বণ্টন': _divideDialog(); break;
      case 'সেটিংস': _showSettings(); break;
      default: _showMessage('$tool টুলটি পরবর্তী উন্নয়ন ধাপে যুক্ত হবে।');
    }
  }

  Future<void> _showShapePicker() async {
    final mode = await showModalBottomSheet<DrawMode>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            _shapeTile(context, 'মুক্ত হাতে আঁকা', Icons.gesture, DrawMode.free),
            _shapeTile(context, 'আয়তক্ষেত্র', Icons.rectangle_outlined, DrawMode.rectangle),
            _shapeTile(context, 'ত্রিভুজ', Icons.change_history, DrawMode.triangle),
            _shapeTile(context, 'বৃত্ত', Icons.circle_outlined, DrawMode.circle),
            _shapeTile(context, 'বহুভুজ / অনিয়মিত', Icons.polyline, DrawMode.polygon),
          ],
        ),
      ),
    );
    if (mode != null) _selectShape(mode);
  }

  Widget _shapeTile(BuildContext context, String title, IconData icon, DrawMode mode) {
    return ListTile(leading: Icon(icon), title: Text(title), onTap: () => Navigator.pop(context, mode));
  }

  void _showMeasurements() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('পরিমাপের সারাংশ', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text('পয়েন্ট: ${_points.length}টি'),
            Text('স্কেল: ১ স্কেচ ইউনিট = ${_fmt(_feetPerUnit, 3)} ফুট'),
            Text('পরিসীমা: ${_fmt(_perimeterFeet())} ফুট'),
            Text('ক্ষেত্রফল: ${_fmt(_areaSqFt)} বর্গফুট'),
            const SizedBox(height: 8),
            const Text('নোট: স্কেচের স্কেল সঠিকভাবে না দিলে বাস্তব জমির পরিমাপও সঠিক হবে না।', style: TextStyle(color: Colors.deepOrange)),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  double _perimeterFeet() {
    if (_points.length < 2) return 0;
    double total = 0;
    for (int i = 0; i < _points.length; i++) {
      final a = _points[i];
      final b = _points[(i + 1) % _points.length];
      total += (a - b).distance;
    }
    return total * _feetPerUnit;
  }

  void _showSettings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.edit), title: const Text('প্রজেক্টের নাম পরিবর্তন'), onTap: () { Navigator.pop(context); _editProjectName(); }),
            ListTile(leading: const Icon(Icons.straighten), title: const Text('স্কেল নির্ধারণ'), onTap: () { Navigator.pop(context); _editScale(); }),
            ListTile(leading: const Icon(Icons.info_outline), title: const Text('একক রূপান্তরের ভিত্তি'), subtitle: const Text('১ শতাংশ = ৪৩৫.৬ বর্গফুট; ১ কাঠা = ৭২০ বর্গফুট (ডিফল্ট)'), onTap: () {}),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value, String unit, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFDCE7E2))),
        child: Column(
          children: [Icon(icon, color: const Color(0xFF087F5B), size: 19),
            const SizedBox(height: 5), Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
            const SizedBox(height: 3), Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            Text(unit, style: const TextStyle(fontSize: 10, color: Colors.black54)),
          ],
        ),
      ),
    );
  }

  Widget _toolButton(IconData icon, String label, {bool active = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Tooltip(
        message: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openTool(label),
          child: Container(
            width: 54,
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
            decoration: BoxDecoration(color: active ? const Color(0xFFD9F2E8) : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: active ? const Color(0xFF087F5B) : const Color(0xFFDCE7E2))),
            child: Column(children: [Icon(icon, size: 21, color: const Color(0xFF075B45)), const SizedBox(height: 3), Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600))]),
          ),
        ),
      ),
    );
  }

  Widget _bottomAction(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: FilledButton.tonal(
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 11), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 22), const SizedBox(height: 4), Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10))]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('আমিন ভূমি জরিপ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          Text(_projectName, style: const TextStyle(fontSize: 11, color: Colors.white70)),
        ]),
        actions: [IconButton(tooltip: 'প্রজেক্টের নাম', onPressed: _editProjectName, icon: const Icon(Icons.folder_open)), IconButton(tooltip: 'সেটিংস', onPressed: _showSettings, icon: const Icon(Icons.settings))],
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 9, 8, 7),
            child: Row(children: [
              _metric('মোট জমি', _fmt(_areaShotok), 'শতাংশ', Icons.landscape),
              _metric('বর্গফুট', _fmt(_areaSqFt, 1), 'sq ft', Icons.square_foot),
              _metric('পয়েন্ট', '${_points.length}', 'টি', Icons.place_outlined),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFDCE7E2))),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(children: [
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (details) => _addPoint(details.localPosition),
                          child: CustomPaint(painter: SurveyPainter(points: _points, mode: _mode)),
                        ),
                      ),
                      Positioned(left: 9, top: 9, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(color: Colors.white.withOpacity(0.9), borderRadius: BorderRadius.circular(8)), child: Text(_modeLabel(_mode), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)))),
                      if (_points.isEmpty)
                        const Center(child: IgnorePointer(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.touch_app, size: 38, color: Colors.black38), SizedBox(height: 8), Text('এখানে জমির সীমানার পয়েন্ট দিন', style: TextStyle(color: Colors.black54)), Text('কমপক্ষে ৩টি পয়েন্ট দিন', style: TextStyle(fontSize: 11, color: Colors.black38))]))),
                    ]),
                  ),
                ),
                const SizedBox(width: 6),
                SingleChildScrollView(child: Column(children: [
                  _toolButton(Icons.category_outlined, 'আকৃতি', active: true),
                  _toolButton(Icons.straighten, 'স্কেল'),
                  _toolButton(Icons.analytics_outlined, 'পরিমাপ'),
                  _toolButton(Icons.undo, 'Undo'),
                  _toolButton(Icons.delete_outline, 'মুছুন'),
                  _toolButton(Icons.call_split, 'বণ্টন'),
                  _toolButton(Icons.tune, 'সেটিংস'),
                  _toolButton(Icons.my_location, 'GPS'),
                  _toolButton(Icons.picture_as_pdf, 'রিপোর্ট'),
                ])),
              ]),
            ),
          ),
          if (_targetShotok != null)
            Container(width: double.infinity, margin: const EdgeInsets.fromLTRB(9, 0, 9, 6), padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFE2F3EB), borderRadius: BorderRadius.circular(10)), child: Text('নির্ধারিত অংশ: ${_fmt(_targetShotok!)} শতাংশ   •   অবশিষ্ট: ${_fmt(_areaShotok - _targetShotok!)} শতাংশ', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
            child: Row(children: [
              _bottomAction(Icons.add_box_outlined, 'প্লট তৈরি করে\nবণ্টন করুন', () => _showMessage('প্লটের সীমানা ও উপ-প্লট তৈরির টুল পরবর্তী ধাপে যুক্ত হবে।')),
              _bottomAction(Icons.call_split, 'সরাসরি\nবণ্টন', _divideDialog),
              _bottomAction(Icons.auto_awesome, 'অটোমেটিক\nবণ্টন', _divideDialog),
            ]),
          ),
          Container(color: Colors.white, child: NavigationBar(
            height: 62,
            selectedIndex: _selectedTab,
            onDestinationSelected: (index) {
              setState(() => _selectedTab = index);
              if (index == 1) _showShapePicker();
              if (index == 2) _showMeasurements();
              if (index == 3) _showSettings();
            },
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), label: 'হোম'),
              NavigationDestination(icon: Icon(Icons.draw_outlined), label: 'স্কেচ'),
              NavigationDestination(icon: Icon(Icons.square_foot), label: 'হিসাব'),
              NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'সেটিংস'),
            ],
          )),
        ]),
      ),
    );
  }
}

class SurveyPainter extends CustomPainter {
  final List<Offset> points;
  final DrawMode mode;
  SurveyPainter({required this.points, required this.mode});

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()..color = const Color(0xFFEAF0ED)..strokeWidth = 0.7;
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (points.isEmpty) return;

    final linePaint = Paint()
      ..color = const Color(0xFF087F5B)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fillPaint = Paint()
      ..color = const Color(0x33087F5B)
      ..style = PaintingStyle.fill;

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    if (points.length >= 3) {
      path.close();
      canvas.drawPath(path, fillPaint);
    }
    canvas.drawPath(path, linePaint);

    final pointPaint = Paint()..color = const Color(0xFF075B45);
    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 5, Paint()..color = Colors.white);
      canvas.drawCircle(points[i], 3.2, pointPaint);
      final text = TextPainter(
        text: TextSpan(text: '${i + 1}', style: const TextStyle(color: Color(0xFF075B45), fontSize: 10, fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, points[i] + const Offset(6, -17));
    }
  }

  @override
  bool shouldRepaint(covariant SurveyPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.mode != mode;
}
