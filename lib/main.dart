import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AminBhumiJoripApp());
}

class AminBhumiJoripApp extends StatelessWidget {
  const AminBhumiJoripApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'আমিন ভূমি জরিপ',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF087A55)),
        scaffoldBackgroundColor: const Color(0xFFF4F7F5),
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
  static const _storageKey = 'amin_bhumi_jorip_project_v1';
  static const _sqftPerShotok = 435.6;
  static const _sqftPerKatha = 720.0;
  static const _sqftPerBigha = 14400.0;
  static const _sqftPerAcre = 43560.0;

  final List<Offset> _points = [];
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocus = FocusNode();

  bool _closed = false;
  double _feetPerPixel = 0;
  String _unit = 'শতাংশ';
  String _message = 'ক্যানভাসে ট্যাপ করে জমির সীমানার পয়েন্ট দিন';
  bool _loading = true;
  int? _selectedEdge;
  int _saveGeneration = 0;

  @override
  void initState() {
    super.initState();
    _restore();
    _nameController.addListener(_scheduleSave);
  }

  @override
  void dispose() {
    _nameController.removeListener(_scheduleSave);
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  double get _pixelArea {
    if (!_closed || _points.length < 3) return 0;
    var twiceArea = 0.0;
    for (var i = 0; i < _points.length; i++) {
      final a = _points[i];
      final b = _points[(i + 1) % _points.length];
      twiceArea += a.dx * b.dy - b.dx * a.dy;
    }
    return twiceArea.abs() / 2;
  }

  double get _areaSqft => _pixelArea * _feetPerPixel * _feetPerPixel;

  double get _areaValue {
    switch (_unit) {
      case 'বর্গফুট':
        return _areaSqft;
      case 'কাঠা':
        return _areaSqft / _sqftPerKatha;
      case 'বিঘা':
        return _areaSqft / _sqftPerBigha;
      case 'একর':
        return _areaSqft / _sqftPerAcre;
      default:
        return _areaSqft / _sqftPerShotok;
    }
  }

  double _distance(Offset a, Offset b) => (b - a).distance;

  String _lengthLabel(int edge) {
    if (_points.length < 2 || edge >= _points.length - (_closed ? 0 : 1)) {
      return '';
    }
    final next = (edge + 1) % _points.length;
    if (_feetPerPixel <= 0) return '${_distance(_points[edge], _points[next]).toStringAsFixed(1)} px';
    return '${(_distance(_points[edge], _points[next]) * _feetPerPixel).toStringAsFixed(2)} ft';
  }

  void _scheduleSave() {
    _saveGeneration++;
    final generation = _saveGeneration;
    Future<void>.delayed(const Duration(milliseconds: 350), () async {
      if (!mounted || generation != _saveGeneration) return;
      await _save();
    });
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = <String, Object>{
        'name': _nameController.text,
        'points': _points.map((p) => [p.dx, p.dy]).toList(),
        'closed': _closed,
        'feetPerPixel': _feetPerPixel,
      };
      await prefs.setString(_storageKey, jsonEncode(data));
    } catch (_) {
      if (mounted) setState(() => _message = 'সংরক্ষণ করা যায়নি');
    }
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        final rawPoints = data['points'] as List<dynamic>? ?? [];
        final restored = rawPoints.map((item) {
          final pair = item as List<dynamic>;
          return Offset(
            (pair[0] as num).toDouble(),
            (pair[1] as num).toDouble(),
          );
        }).toList();
        if (mounted) {
          setState(() {
            _nameController.text = data['name'] as String? ?? '';
            _points
              ..clear()
              ..addAll(restored);
            _closed = data['closed'] as bool? ?? false;
            _feetPerPixel =
                (data['feetPerPixel'] as num?)?.toDouble() ?? 0;
            _message = 'আগের নকশা পুনরুদ্ধার হয়েছে';
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'আগের নকশা পড়া যায়নি');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
  }

  void _addPoint(Offset point) {
    if (_closed) {
      _toast('নতুন পয়েন্ট দিতে আগে “নকশা খুলুন” চাপুন');
      return;
    }
    setState(() {
      _points.add(point);
      _selectedEdge = null;
      _message = '${_points.length}টি পয়েন্ট যোগ হয়েছে';
    });
    _save();
  }

  void _undo() {
    if (_points.isEmpty) return;
    setState(() {
      if (_closed) _closed = false;
      _points.removeLast();
      _selectedEdge = null;
      _message = 'শেষ পয়েন্টটি সরানো হয়েছে';
    });
    _save();
  }

  void _finishShape() {
    if (_points.length < 3) {
      _toast('নকশা বন্ধ করতে অন্তত ৩টি পয়েন্ট প্রয়োজন');
      return;
    }
    if (_hasSelfIntersection(_points)) {
      _toast('সীমানা নিজের সঙ্গে ছেদ করেছে। পয়েন্ট ঠিক করুন।');
      return;
    }
    setState(() {
      _closed = true;
      _message = 'নকশা বন্ধ হয়েছে';
    });
    _save();
  }

  void _reopenShape() {
    setState(() {
      _closed = false;
      _message = 'নকশা সম্পাদনার জন্য খুলেছে';
    });
    _save();
  }

  void _clear() {
    setState(() {
      _points.clear();
      _closed = false;
      _feetPerPixel = 0;
      _selectedEdge = null;
      _message = 'নতুন নকশা শুরু করুন';
    });
    _save();
  }

  bool _hasSelfIntersection(List<Offset> p) {
    if (p.length < 4) return false;
    bool intersects(Offset a, Offset b, Offset c, Offset d) {
      double cross(Offset x, Offset y, Offset z) =>
          (y.dx - x.dx) * (z.dy - x.dy) -
          (y.dy - x.dy) * (z.dx - x.dx);
      final abC = cross(a, b, c);
      final abD = cross(a, b, d);
      final cdA = cross(c, d, a);
      final cdB = cross(c, d, b);
      return abC * abD < 0 && cdA * cdB < 0;
    }

    for (var i = 0; i < p.length; i++) {
      final a = p[i];
      final b = p[(i + 1) % p.length];
      for (var j = i + 1; j < p.length; j++) {
        if (j == i || j == (i + 1) % p.length ||
            (j + 1) % p.length == i) {
          continue;
        }
        final c = p[j];
        final d = p[(j + 1) % p.length];
        if (intersects(a, b, c, d)) return true;
      }
    }
    return false;
  }

  Future<void> _calibrate() async {
    if (_points.length < 2) {
      _toast('আগে অন্তত দুটি পয়েন্ট দিন');
      return;
    }
    final controller = TextEditingController();
    final value = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('স্কেল নির্ধারণ'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'প্রথম বাহুর প্রকৃত দৈর্ঘ্য (ফুট)',
            hintText: 'যেমন ৫০.৫',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(controller.text.trim());
              if (parsed != null && parsed > 0) {
                Navigator.pop(dialogContext, parsed);
              }
            },
            child: const Text('নির্ধারণ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    final pixelLength = _distance(_points[0], _points[1]);
    if (pixelLength <= 0) {
      _toast('প্রথম দুই পয়েন্ট একই জায়গায়');
      return;
    }
    setState(() {
      _feetPerPixel = value / pixelLength;
      _message = 'স্কেল নির্ধারণ হয়েছে: প্রথম বাহু ${value.toStringAsFixed(2)} ফুট';
    });
    _save();
  }

  Future<void> _editEdgeLength(int edge) async {
    if (!_closed || _feetPerPixel <= 0 || _points.length < 3) {
      _toast('আগে নকশা বন্ধ করে প্রকৃত স্কেল নির্ধারণ করুন');
      return;
    }
    final next = (edge + 1) % _points.length;
    final currentLength = _distance(_points[edge], _points[next]) * _feetPerPixel;
    final controller = TextEditingController(text: currentLength.toStringAsFixed(2));
    final value = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('বাহু ${edge + 1} এর দৈর্ঘ্য'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'নতুন দৈর্ঘ্য (ফুট)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(controller.text.trim());
              if (parsed != null && parsed > 0) {
                Navigator.pop(dialogContext, parsed);
              }
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;

    final oldVector = _points[next] - _points[edge];
    final oldLength = oldVector.distance;
    if (oldLength == 0) return;
    final newVector = oldVector / oldLength * (value / _feetPerPixel);
    setState(() {
      _points[next] = _points[edge] + newVector;
      _selectedEdge = edge;
      _message = 'বাহুর দৈর্ঘ্য পরিবর্তন হয়েছে; সংলগ্ন বাহুগুলো পুনরায় যাচাই করুন';
    });
    _save();
  }

  void _loadPreset(String kind) {
    setState(() {
      _points.clear();
      _closed = true;
      _feetPerPixel = 0;
      _selectedEdge = null;
      if (kind == 'আয়তক্ষেত্র') {
        _points.addAll(const [
          Offset(55, 55), Offset(305, 55),
          Offset(305, 205), Offset(55, 205),
        ]);
      } else if (kind == 'ত্রিভুজ') {
        _points.addAll(const [
          Offset(180, 40), Offset(320, 220), Offset(40, 220),
        ]);
      } else {
        for (var i = 0; i < 48; i++) {
          final angle = 2 * math.pi * i / 48;
          _points.add(Offset(
            180 + 125 * math.cos(angle),
            145 + 105 * math.sin(angle),
          ));
        }
      }
      _message = '$kind নমুনা তৈরি হয়েছে। প্রকৃত স্কেল নির্ধারণ করুন।';
    });
    _save();
  }

  Future<void> _showProjectInfo() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('পরিমাপ সংক্রান্ত সতর্কতা'),
        content: const Text(
          'স্কেল নির্ধারণের জন্য প্রথম বাহুর প্রকৃত দৈর্ঘ্য সঠিকভাবে দিতে হবে। '
          'এই স্কেল পুরো নকশায় সমানভাবে প্রযোজ্য ধরা হয়। '
          'একটি বাহু বদলালে পাশের বাহু ও কোণও বদলাতে পারে। '
          'তাই মাঠের কাজে ব্যবহারের আগে সব বাহু, কোণ ও ক্ষেত্রফল স্বাধীনভাবে যাচাই করুন। '
          'এই সংস্করণে GPS, প্রকৃত প্লট বণ্টন এবং PDF/JPG রপ্তানি নেই।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বুঝেছি'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final areaReady = _closed && _feetPerPixel > 0 && _pixelArea > 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('আমিন ভূমি জরিপ',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'সংরক্ষণ',
            onPressed: () async {
              await _save();
              _toast('নকশা সংরক্ষণ করা হয়েছে');
            },
            icon: const Icon(Icons.save_outlined),
          ),
          IconButton(
            tooltip: 'সাহায্য ও সতর্কতা',
            onPressed: _showProjectInfo,
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: TextField(
                      controller: _nameController,
                      focusNode: _nameFocus,
                      decoration: const InputDecoration(
                        labelText: 'জমি / গ্রাহকের নাম',
                        prefixIcon: Icon(Icons.landscape_outlined),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  _summary(),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                      child: _drawingArea(),
                    ),
                  ),
                  _areaPanel(areaReady),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                    child: _presetButtons(),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      _message,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _summary() {
    return Card(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            _metric('পয়েন্ট', '${_points.length}'),
            _metric('স্কেল', _feetPerPixel > 0 ? 'সেট' : 'নেই'),
            _metric('নকশা', _closed ? 'বন্ধ' : 'খোলা'),
          ],
        ),
      ),
    );
  }

  Widget _metric(String title, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(title, style: const TextStyle(fontSize: 11, color: Colors.black54)),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _drawingArea() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.green.shade100),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    if (_closed) {
                      final edge = _nearestEdge(details.localPosition, 18);
                      if (edge != null) _editEdgeLength(edge);
                    } else {
                      _addPoint(details.localPosition);
                    }
                  },
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, constraints.maxHeight),
                    painter: _SurveyPainter(
                      points: List<Offset>.of(_points),
                      closed: _closed,
                      selectedEdge: _selectedEdge,
                      feetPerPixel: _feetPerPixel,
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            width: 58,
            color: const Color(0xFFEFF5F1),
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _tool(Icons.undo, 'ফেরত', _undo),
                  _tool(Icons.straighten, 'স্কেল', _calibrate),
                  _tool(Icons.check_circle_outline, 'বন্ধ', _finishShape),
                  _tool(Icons.edit_outlined, 'খুলুন', _reopenShape),
                  _tool(Icons.delete_outline, 'নতুন', _clear),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  int? _nearestEdge(Offset tap, double tolerance) {
    if (!_closed || _points.length < 3) return null;
    var bestDistance = tolerance;
    int? best;
    for (var i = 0; i < _points.length; i++) {
      final a = _points[i];
      final b = _points[(i + 1) % _points.length];
      final d = _pointSegmentDistance(tap, a, b);
      if (d < bestDistance) {
        bestDistance = d;
        best = i;
      }
    }
    return best;
  }

  double _pointSegmentDistance(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final length2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (length2 == 0) return (p - a).distance;
    final ap = p - a;
    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / length2)
        .clamp(0.0, 1.0)
        .toDouble();
    final projection = a + ab * t;
    return (p - projection).distance;
  }

  Widget _tool(IconData icon, String label, VoidCallback action) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: action,
            icon: Icon(icon, color: const Color(0xFF087A55)),
            tooltip: label,
          ),
          Text(label, style: const TextStyle(fontSize: 10)),
        ],
      ),
    );
  }

  Widget _areaPanel(bool ready) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            const Expanded(
              child: Text('ক্ষেত্রফল',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            DropdownButton<String>(
              value: _unit,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: 'শতাংশ', child: Text('শতাংশ')),
                DropdownMenuItem(value: 'বর্গফুট', child: Text('বর্গফুট')),
                DropdownMenuItem(value: 'কাঠা', child: Text('কাঠা')),
                DropdownMenuItem(value: 'বিঘা', child: Text('বিঘা')),
                DropdownMenuItem(value: 'একর', child: Text('একর')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _unit = value);
              },
            ),
            const SizedBox(width: 8),
            Text(
              ready ? _areaValue.toStringAsFixed(3) : '—',
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: Color(0xFF087A55),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _presetButtons() {
    return Row(
      children: [
        Expanded(child: _preset(Icons.crop_square, 'আয়তক্ষেত্র', 'আয়তক্ষেত্র')),
        const SizedBox(width: 5),
        Expanded(child: _preset(Icons.change_history, 'ত্রিভুজ', 'ত্রিভুজ')),
        const SizedBox(width: 5),
        Expanded(child: _preset(Icons.circle_outlined, 'বৃত্ত', 'বৃত্ত')),
      ],
    );
  }

  Widget _preset(IconData icon, String label, String kind) {
    return OutlinedButton(
      onPressed: () => _loadPreset(kind),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}

class _SurveyPainter extends CustomPainter {
  final List<Offset> points;
  final bool closed;
  final int? selectedEdge;
  final double feetPerPixel;

  const _SurveyPainter({
    required this.points,
    required this.closed,
    required this.selectedEdge,
    required this.feetPerPixel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFE9EFEB)
      ..strokeWidth = 0.7;
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (points.isEmpty) {
      _drawText(canvas, 'এখানে জমির সীমানা আঁকুন', Offset(12, size.height / 2 - 12),
          const TextStyle(color: Colors.black45, fontSize: 13));
      return;
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    if (closed && points.length >= 3) {
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF16A36B).withOpacity(0.14)
          ..style = PaintingStyle.fill,
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF087A55)
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );

    if (closed && points.length >= 3) {
      final last = points.length - 1;
      canvas.drawLine(
        points[last],
        points[0],
        Paint()
          ..color = const Color(0xFF087A55)
          ..strokeWidth = 2.5,
      );
    }

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      canvas.drawCircle(
        p,
        4,
        Paint()..color = const Color(0xFF087A55),
      );
      _drawText(
        canvas,
        '${i + 1}',
        p + const Offset(6, -19),
        const TextStyle(fontSize: 10, color: Colors.black87),
      );
    }

    if (closed && points.length >= 3) {
      for (var i = 0; i < points.length; i++) {
        final a = points[i];
        final b = points[(i + 1) % points.length];
        final midpoint = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
        final distance = (b - a).distance * feetPerPixel;
        final label = feetPerPixel > 0
            ? '${distance.toStringAsFixed(1)} ft'
            : '${(b - a).distance.toStringAsFixed(0)} px';
        _drawText(
          canvas,
          label,
          midpoint + const Offset(3, 3),
          const TextStyle(
            fontSize: 10,
            color: Color(0xFF174D38),
            fontWeight: FontWeight.w600,
          ),
        );
      }
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _SurveyPainter oldDelegate) {
    if (oldDelegate.closed != closed ||
        oldDelegate.selectedEdge != selectedEdge ||
        oldDelegate.feetPerPixel != feetPerPixel ||
        oldDelegate.points.length != points.length) {
      return true;
    }
    for (var i = 0; i < points.length; i++) {
      if (oldDelegate.points[i] != points[i]) return true;
    }
    return false;
  }
}
