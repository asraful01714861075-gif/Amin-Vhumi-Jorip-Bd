import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() => runApp(const AminBhumiApp());

class AminBhumiApp extends StatelessWidget {
  const AminBhumiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'আমিন ভূমি জরিপ',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0757A5)),
        scaffoldBackgroundColor: const Color(0xFFF2F6FA),
        fontFamily: 'Roboto',
      ),
      home: const SurveyHome(),
    );
  }
}

enum ToolMode { select, point, move, delete, snap }

class SurveyHome extends StatefulWidget {
  const SurveyHome({super.key});

  @override
  State<SurveyHome> createState() => _SurveyHomeState();
}

class _SurveyHomeState extends State<SurveyHome> {
  final List<Offset> _points = [];
  final List<List<Offset>> _history = [];
  ToolMode _mode = ToolMode.point;
  bool _closed = false;
  bool _showGrid = true;
  bool _snap = true;
  double _zoom = 1;
  int? _selectedPoint;
  int? _selectedEdge;
  Offset? _lastDrag;
  final TextEditingController _nameController = TextEditingController();
  String _landName = 'নতুন জমি';

  double get _perimeter {
    if (_points.length < 2) return 0;
    double total = 0;
    for (int i = 0; i < _points.length - 1; i++) {
      total += (_points[i + 1] - _points[i]).distance;
    }
    if (_closed && _points.length > 2) {
      total += (_points.first - _points.last).distance;
    }
    return total;
  }

  double get _area {
    if (!_closed || _points.length < 3) return 0;
    double sum = 0;
    for (int i = 0; i < _points.length; i++) {
      final a = _points[i];
      final b = _points[(i + 1) % _points.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  double get _shotok => _area / 435.6;

  void _saveHistory() {
    _history.add(List<Offset>.from(_points));
    if (_history.length > 40) _history.removeAt(0);
  }

  void _undo() {
    if (_history.isEmpty) return;
    setState(() {
      _points
        ..clear()
        ..addAll(_history.removeLast());
      _closed = false;
      _selectedPoint = null;
      _selectedEdge = null;
    });
  }

  Offset _snapPoint(Offset p) {
    if (!_snap) return p;
    const step = 20.0;
    return Offset((p.dx / step).round() * step, (p.dy / step).round() * step);
  }

  int? _nearestPoint(Offset p) {
    for (int i = _points.length - 1; i >= 0; i--) {
      if ((_points[i] - p).distance < 22 / _zoom) return i;
    }
    return null;
  }

  int? _nearestEdge(Offset p) {
    if (_points.length < 2) return null;
    final count = _closed ? _points.length : _points.length - 1;
    for (int i = 0; i < count; i++) {
      final a = _points[i];
      final b = _points[(i + 1) % _points.length];
      final ab = b - a;
      final length2 = ab.dx * ab.dx + ab.dy * ab.dy;
      if (length2 == 0) continue;
      final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / length2)
          .clamp(0.0, 1.0);
      final projection = a + ab * t;
      if ((projection - p).distance < 16 / _zoom) return i;
    }
    return null;
  }

  void _handleTap(Offset raw) {
    final p = raw / _zoom;
    if (_mode == ToolMode.point) {
      _saveHistory();
      setState(() {
        _points.add(_snapPoint(p));
        _closed = false;
      });
      return;
    }
    if (_mode == ToolMode.delete) {
      final point = _nearestPoint(p);
      if (point != null) {
        _saveHistory();
        setState(() {
          _points.removeAt(point);
          _closed = false;
          _selectedPoint = null;
        });
      }
      return;
    }
    final point = _nearestPoint(p);
    final edge = _nearestEdge(p);
    setState(() {
      _selectedPoint = point;
      _selectedEdge = edge;
    });
    if (edge != null) _editEdge(edge);
  }

  void _handlePanStart(DragStartDetails d) {
    final p = d.localPosition / _zoom;
    _lastDrag = p;
    if (_mode == ToolMode.move) {
      _saveHistory();
      return;
    }
    if (_mode == ToolMode.select || _mode == ToolMode.snap) {
      final found = _nearestPoint(p);
      setState(() => _selectedPoint = found);
      if (found != null) _saveHistory();
    }
  }

  void _handlePanUpdate(DragUpdateDetails d) {
    if (_lastDrag == null) return;
    final p = d.localPosition / _zoom;
    final delta = p - _lastDrag!;
    if (_mode == ToolMode.move) {
      setState(() {
        for (int i = 0; i < _points.length; i++) {
          _points[i] += delta;
        }
      });
    } else if ((_mode == ToolMode.select || _mode == ToolMode.snap) &&
        _selectedPoint != null) {
      setState(() {
        _points[_selectedPoint!] =
            _snapPoint(_points[_selectedPoint!] + delta);
      });
    }
    _lastDrag = p;
  }

  void _handlePanEnd(DragEndDetails d) => _lastDrag = null;

  void _closeBoundary() {
    if (_points.length < 3) {
      _message('সীমানা বন্ধ করতে কমপক্ষে ৩টি পয়েন্ট দিন।');
      return;
    }
    setState(() {
      _closed = true;
      _selectedEdge = null;
    });
    _message('সীমানা বন্ধ হয়েছে। বাহুতে চাপ দিয়ে মাপ সম্পাদনা করুন।');
  }

  Future<void> _editEdge(int index) async {
    if (_points.length < 2) return;
    final next = (index + 1) % _points.length;
    final current = (_points[next] - _points[index]).distance;
    final controller = TextEditingController(text: current.toStringAsFixed(2));
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('বাহু ${index + 1}-এর দৈর্ঘ্য'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'দৈর্ঘ্য (ফুট)',
            hintText: 'যেমন ৫০.৫',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(controller.text.trim());
              if (v == null || v <= 0) return;
              Navigator.pop(context, v);
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
    if (value == null) return;
    _saveHistory();
    setState(() {
      final a = _points[index];
      final b = _points[next];
      final vector = b - a;
      final length = vector.distance;
      if (length > 0) {
        _points[next] = a + vector / length * value;
      }
    });
  }

  void _zoomBy(double factor) {
    setState(() => _zoom = (_zoom * factor).clamp(0.35, 3.5));
  }

  void _rotate(double degrees) {
    if (_points.isEmpty) return;
    _saveHistory();
    final center = _points.reduce((a, b) => a + b) / _points.length.toDouble();
    final angle = degrees * math.pi / 180;
    setState(() {
      for (int i = 0; i < _points.length; i++) {
        final v = _points[i] - center;
        _points[i] = center +
            Offset(v.dx * math.cos(angle) - v.dy * math.sin(angle),
                v.dx * math.sin(angle) + v.dy * math.cos(angle));
      }
    });
  }

  Future<void> _rotateDialog() async {
    final c = TextEditingController(text: '15');
    final v = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('চিত্র ঘোরান'),
        content: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(
              decimal: true, signed: true),
          decoration: const InputDecoration(labelText: 'ডিগ্রি (যেমন ১৫ বা -১৫)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(context, double.tryParse(c.text)),
              child: const Text('ঘোরান')),
        ],
      ),
    );
    if (v != null) _rotate(v);
  }

  Future<void> _subdivision(String type) async {
    if (!_closed || _points.length < 3) {
      _message('বণ্টনের আগে জমির সীমানা বন্ধ করুন।');
      return;
    }
    final c = TextEditingController(text: '2');
    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(type),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('মোট জমি: ${_shotok.toStringAsFixed(3)} শতাংশ'),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'কতটি অংশ করতে চান?',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'এই সংস্করণে অংশের সংখ্যা ও সমান ক্ষেত্রফলের হিসাব দেখানো হবে। '
              'সীমানা কেটে পৃথক প্লট তৈরির জ্যামিতিক বণ্টন পরবর্তী পরীক্ষিত ধাপে যুক্ত হবে।',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () {
                final n = int.tryParse(c.text);
                if (n != null && n >= 2 && n <= 100) {
                  Navigator.pop(context, n);
                }
              },
              child: const Text('হিসাব করুন')),
        ],
      ),
    );
    if (result != null) {
      final each = _shotok / result;
      _message('$resultটি সমান অংশের প্রাথমিক হিসাব: প্রতিটি ${each.toStringAsFixed(3)} শতাংশ।');
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  Widget _tool(String label, IconData icon, VoidCallback onTap,
      {bool active = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Tooltip(
        message: label,
        child: Material(
          color: active ? const Color(0xFFDCEBFA) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: SizedBox(
              width: 46,
              height: 44,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon,
                      size: 19,
                      color: active
                          ? const Color(0xFF0757A5)
                          : const Color(0xFF34495E)),
                  Text(label,
                      maxLines: 1,
                      style: const TextStyle(fontSize: 8.5)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolbar() {
    return Container(
      width: 54,
      margin: const EdgeInsets.all(6),
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: Color(0x18000000), blurRadius: 8)
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          children: [
            _tool('নির্বাচন', Icons.ads_click,
                () => setState(() => _mode = ToolMode.select),
                active: _mode == ToolMode.select),
            _tool('পয়েন্ট', Icons.add_location_alt,
                () => setState(() => _mode = ToolMode.point),
                active: _mode == ToolMode.point),
            _tool('সরান', Icons.open_with,
                () => setState(() => _mode = ToolMode.move),
                active: _mode == ToolMode.move),
            _tool('মুছুন', Icons.delete_outline,
                () => setState(() => _mode = ToolMode.delete),
                active: _mode == ToolMode.delete),
            const Divider(height: 8),
            _tool('বন্ধ', Icons.polyline, _closeBoundary),
            _tool('বাহুর মাপ', Icons.straighten, () {
              if (_selectedEdge != null) {
                _editEdge(_selectedEdge!);
              } else {
                _message('যে বাহুর মাপ দিতে চান, সেই বাহুতে চাপ দিন।');
              }
            }),
            _tool('জুম +', Icons.zoom_in, () => _zoomBy(1.2)),
            _tool('জুম −', Icons.zoom_out, () => _zoomBy(0.83)),
            _tool('গ্রিড', Icons.grid_on,
                () => setState(() => _showGrid = !_showGrid),
                active: _showGrid),
            _tool('স্ন্যাপ', Icons.center_focus_strong,
                () => setState(() {
                      _snap = !_snap;
                      _mode = ToolMode.snap;
                    }),
                active: _snap),
            _tool('ঘোরান', Icons.rotate_right, _rotateDialog),
            _tool('Undo', Icons.undo, _undo),
            _tool('সব মুছুন', Icons.delete_sweep, () {
              if (_points.isEmpty) return;
              _saveHistory();
              setState(() {
                _points.clear();
                _closed = false;
                _selectedPoint = null;
              });
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _renameLand() async {
    _nameController.text = _landName;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('জমির নাম'),
        content: TextField(
          controller: _nameController,
          decoration: const InputDecoration(
              hintText: 'জমি/মালিকের নাম', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(context, _nameController.text),
              child: const Text('সংরক্ষণ')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      setState(() => _landName = name.trim());
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0757A5),
        foregroundColor: Colors.white,
        title: const Text('আমিন ভূমি জরিপ',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
              tooltip: 'জমির নাম',
              onPressed: _renameLand,
              icon: const Icon(Icons.edit_note)),
          IconButton(
              tooltip: 'সেটিংস',
              onPressed: () => _message('সেটিংস প্যানেল পরবর্তী ধাপে যুক্ত হবে।'),
              icon: const Icon(Icons.settings)),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Expanded(
                  child: Text(_landName,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                _summary('মোট', '${_shotok.toStringAsFixed(3)} শতাংশ'),
                const SizedBox(width: 10),
                _summary('বাহু', '${_perimeter.toStringAsFixed(1)} ফুট'),
                const SizedBox(width: 10),
                _summary('জুম', '${(_zoom * 100).round()}%'),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) => _handleTap(d.localPosition),
                      onPanStart: _handlePanStart,
                      onPanUpdate: _handlePanUpdate,
                      onPanEnd: _handlePanEnd,
                      child: CustomPaint(
                        size: Size(constraints.maxWidth, constraints.maxHeight),
                        painter: SurveyPainter(
                          points: _points,
                          closed: _closed,
                          showGrid: _showGrid,
                          zoom: _zoom,
                          selectedPoint: _selectedPoint,
                          selectedEdge: _selectedEdge,
                          landName: _landName,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
                _toolbar(),
              ],
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(6, 7, 6, 9),
            child: Row(
              children: [
                Expanded(
                  child: _bottomAction(
                    'প্লট তৈরি করে\nবণ্টন করুন',
                    Icons.account_tree_outlined,
                    () => _subdivision('প্লট তৈরি করে বণ্টন'),
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: _bottomAction(
                    'সরাসরি\nবণ্টন',
                    Icons.call_split,
                    () => _subdivision('সরাসরি বণ্টন'),
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: _bottomAction(
                    'অটোমেটিক\nবণ্টন',
                    Icons.auto_awesome,
                    () => _subdivision('অটোমেটিক বণ্টন'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(String title, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(title, style: const TextStyle(fontSize: 10, color: Colors.grey)),
          Text(value,
              style:
                  const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      );

  Widget _bottomAction(String title, IconData icon, VoidCallback onTap) {
    return FilledButton.tonal(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 3),
          Text(title,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class SurveyPainter extends CustomPainter {
  final List<Offset> points;
  final bool closed;
  final bool showGrid;
  final double zoom;
  final int? selectedPoint;
  final int? selectedEdge;
  final String landName;

  SurveyPainter({
    required this.points,
    required this.closed,
    required this.showGrid,
    required this.zoom,
    required this.selectedPoint,
    required this.selectedEdge,
    required this.landName,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFFFBFDFF), BlendMode.src);
    canvas.save();
    canvas.scale(zoom);

    if (showGrid) {
      final gridPaint = Paint()
        ..color = const Color(0xFFE4EBF2)
        ..strokeWidth = 0.7 / zoom;
      for (double x = 0; x < size.width / zoom; x += 20) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height / zoom), gridPaint);
      }
      for (double y = 0; y < size.height / zoom; y += 20) {
        canvas.drawLine(Offset(0, y), Offset(size.width / zoom, y), gridPaint);
      }
    }

    if (points.isNotEmpty) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      if (closed && points.length > 2) path.close();

      if (closed) {
        canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0x332B91D1)
            ..style = PaintingStyle.fill,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF0757A5)
          ..strokeWidth = 2.4 / zoom
          ..style = PaintingStyle.stroke,
      );

      if (closed && points.length > 2) {
        canvas.drawLine(
          points.last,
          points.first,
          Paint()
            ..color = const Color(0xFF0757A5)
            ..strokeWidth = 2.4 / zoom,
        );
      }

      for (int i = 0; i < points.length; i++) {
        final p = points[i];
        canvas.drawCircle(
          p,
          (i == selectedPoint ? 7 : 5) / zoom,
          Paint()
            ..color = i == selectedPoint
                ? const Color(0xFFFF8A00)
                : const Color(0xFF0757A5),
        );
        _text(canvas, '${i + 1}', p + Offset(7 / zoom, -15 / zoom),
            10 / zoom, const Color(0xFF18344D));
      }

      if (closed) {
        for (int i = 0; i < points.length; i++) {
          final a = points[i];
          final b = points[(i + 1) % points.length];
          final mid = (a + b) / 2;
          final length = (b - a).distance;
          _text(canvas, '${length.toStringAsFixed(1)} ft', mid,
              11 / zoom, selectedEdge == i ? Colors.deepOrange : Colors.black87);
        }
        final center =
            points.reduce((a, b) => a + b) / points.length.toDouble();
        _text(canvas, landName, center, 14 / zoom, const Color(0xFF0757A5));
      }
    } else {
      _text(canvas, 'পয়েন্ট টুল নির্বাচন করে জমির কোণগুলোতে চাপ দিন',
          Offset(18, size.height / zoom / 2), 13, Colors.blueGrey);
    }
    canvas.restore();
  }

  void _text(Canvas canvas, String value, Offset at, double fontSize, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          backgroundColor: const Color(0xCCFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at);
  }

  @override
  bool shouldRepaint(covariant SurveyPainter oldDelegate) => true;
}
