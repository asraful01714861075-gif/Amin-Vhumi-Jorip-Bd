import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() => runApp(const AminApp());

class AminApp extends StatelessWidget {
  const AminApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'আমিন ভূমি জরিপ',
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF087F70)),
        home: const SurveyPage(),
      );
}

enum Tool { select, point, freehand, line, rectangle, triangle, polygon, circle, arc, dimension }

class Mark {
  Mark(this.tool, this.points, {this.closed = false});
  final Tool tool;
  final List<Offset> points;
  final bool closed;
  Mark copy() => Mark(tool, List<Offset>.from(points), closed: closed);
}

class SurveyPage extends StatefulWidget {
  const SurveyPage({super.key});
  @override
  State<SurveyPage> createState() => _SurveyPageState();
}

class _SurveyPageState extends State<SurveyPage> {
  final List<Mark> marks = [];
  final List<List<Mark>> undo = [];
  final List<List<Mark>> redo = [];
  final List<Offset> polygonDraft = [];
  Tool tool = Tool.select;
  Mark? active;
  double feetPerPixel = 1;
  double zoom = 1;
  int? selectedIndex;

  static const names = <Tool, String>{
    Tool.select: 'নির্বাচন', Tool.point: 'পয়েন্ট', Tool.freehand: 'ফ্রি-হ্যান্ড',
    Tool.line: 'সীমানা লাইন', Tool.rectangle: 'আয়তক্ষেত্র', Tool.triangle: 'ত্রিভুজ',
    Tool.polygon: 'অনিয়মিত জমি', Tool.circle: 'বৃত্ত', Tool.arc: 'বাঁকা রেখা',
    Tool.dimension: 'দৈর্ঘ্য মাপ',
  };
  static const icons = <Tool, IconData>{
    Tool.select: Icons.ads_click, Tool.point: Icons.location_on_outlined,
    Tool.freehand: Icons.gesture, Tool.line: Icons.show_chart,
    Tool.rectangle: Icons.rectangle_outlined, Tool.triangle: Icons.change_history,
    Tool.polygon: Icons.polyline, Tool.circle: Icons.circle_outlined,
    Tool.arc: Icons.rounded_corner, Tool.dimension: Icons.straighten,
  };

  void snapshot() {
    undo.add(marks.map((m) => m.copy()).toList());
    if (undo.length > 60) undo.removeAt(0);
    redo.clear();
  }
  void undoAction() {
    if (undo.isEmpty) return;
    redo.add(marks.map((m) => m.copy()).toList());
    setState(() { marks..clear()..addAll(undo.removeLast().map((m) => m.copy())); selectedIndex = null; });
  }
  void redoAction() {
    if (redo.isEmpty) return;
    undo.add(marks.map((m) => m.copy()).toList());
    setState(() { marks..clear()..addAll(redo.removeLast().map((m) => m.copy())); selectedIndex = null; });
  }
  void addMark(Mark m) { snapshot(); setState(() { marks.add(m); selectedIndex = marks.length - 1; active = null; }); }
  void choose(Tool t) { setState(() { tool = t; active = null; polygonDraft.clear(); }); }

  void tapCanvas(Offset p) {
    if (tool == Tool.point) { addMark(Mark(Tool.point, [p])); return; }
    if (tool == Tool.polygon || tool == Tool.triangle) {
      setState(() => polygonDraft.add(p));
      if (tool == Tool.triangle && polygonDraft.length == 3) finishPolygon();
      return;
    }
    if (tool == Tool.select) {
      int? found;
      for (int i = marks.length - 1; i >= 0; i--) {
        if (marks[i].points.any((q) => (q - p).distance < 18 / zoom)) { found = i; break; }
      }
      setState(() => selectedIndex = found);
    }
  }
  void finishPolygon() {
    if (polygonDraft.length < 3) return;
    addMark(Mark(tool, List.of(polygonDraft), closed: true));
    polygonDraft.clear();
  }
  void panStart(Offset p) {
    if (tool == Tool.freehand) { active = Mark(tool, [p]); setState(() {}); }
    else if ([Tool.line, Tool.rectangle, Tool.circle, Tool.arc, Tool.dimension].contains(tool)) {
      active = Mark(tool, [p, p]); setState(() {});
    }
  }
  void panUpdate(Offset p) {
    if (active == null) return;
    setState(() {
      if (tool == Tool.freehand) { active!.points.add(p); }
      else { active!.points[1] = p; }
    });
  }
  void panEnd() { if (active != null) addMark(active!); }

  double distanceFeet(Offset a, Offset b) => (a - b).distance * feetPerPixel;
  double polygonArea(List<Offset> p) {
    if (p.length < 3) return 0;
    double sum = 0;
    for (int i = 0; i < p.length; i++) {
      final a = p[i], b = p[(i + 1) % p.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2 * feetPerPixel * feetPerPixel;
  }
  double areaFeet(Mark m) {
    if (m.tool == Tool.rectangle && m.points.length >= 2) {
      final a = m.points[0], b = m.points[1];
      return (a.dx - b.dx).abs() * (a.dy - b.dy).abs() * feetPerPixel * feetPerPixel;
    }
    if (m.tool == Tool.circle && m.points.length >= 2) {
      final r = distanceFeet(m.points[0], m.points[1]) / math.sqrt2;
      return math.pi * r * r;
    }
    if (m.closed) return polygonArea(m.points);
    return 0;
  }
  double get totalSqFt => marks.fold(0, (s, m) => s + areaFeet(m));
  void deleteSelected() {
    final i = selectedIndex;
    if (i == null || i < 0 || i >= marks.length) { _msg('আগে নির্বাচন টুল দিয়ে একটি আকৃতি নির্বাচন করুন।'); return; }
    snapshot(); setState(() { marks.removeAt(i); selectedIndex = null; });
  }
  void _msg(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  Future<void> setScale() async {
    final c = TextEditingController(text: feetPerPixel.toStringAsFixed(4));
    final v = await showDialog<double>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('স্কেল নির্ধারণ'),
      content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'প্রতি পিক্সেল কত ফুট?', hintText: 'যেমন 0.25')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')), FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text)), child: const Text('সেট করুন'))],
    ));
    if (v != null && v > 0) setState(() => feetPerPixel = v);
  }
  Widget toolButton(Tool t) {
    final on = tool == t;
    return Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Tooltip(message: names[t]!, child: InkWell(
      onTap: () => choose(t), borderRadius: BorderRadius.circular(9),
      child: Container(width: 48, height: 45, decoration: BoxDecoration(color: on ? const Color(0xFF087F70) : Colors.white, borderRadius: BorderRadius.circular(9), border: Border.all(color: on ? const Color(0xFF087F70) : Colors.black12)),
        child: Icon(icons[t], color: on ? Colors.white : const Color(0xFF34545A), size: 23)),
    )));
  }
  Widget metric(String label, String value) => Expanded(child: Column(children: [Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)), Text(label, style: const TextStyle(fontSize: 9), textAlign: TextAlign.center)]));

  @override
  Widget build(BuildContext context) {
    final percent = totalSqFt / 435.6;
    return Scaffold(
      appBar: AppBar(backgroundColor: const Color(0xFF075D55), foregroundColor: Colors.white,
        title: const Text('আমিন ভূমি জরিপ', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [IconButton(tooltip: 'Undo', onPressed: undoAction, icon: const Icon(Icons.undo)), IconButton(tooltip: 'Redo', onPressed: redoAction, icon: const Icon(Icons.redo)),
          PopupMenuButton<String>(onSelected: (v) { if (v == 'scale') setScale(); if (v == 'finish') finishPolygon(); if (v == 'delete') deleteSelected(); if (v == 'clear') { if (marks.isNotEmpty) { snapshot(); setState(() { marks.clear(); selectedIndex = null; }); } } }, itemBuilder: (_) => const [PopupMenuItem(value: 'scale', child: Text('স্কেল নির্ধারণ')), PopupMenuItem(value: 'finish', child: Text('বহুভুজ সম্পন্ন করুন')), PopupMenuItem(value: 'delete', child: Text('নির্বাচিত আকৃতি মুছুন')), PopupMenuItem(value: 'clear', child: Text('সব মুছুন'))])],
      ),
      body: SafeArea(child: Column(children: [
        Container(color: Colors.white, padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 5), child: Row(children: [metric('মোট ক্ষেত্রফল', '${percent.toStringAsFixed(2)} শতাংশ'), metric('বর্গফুট', totalSqFt.toStringAsFixed(1)), metric('আকৃতি', '${marks.length}'), metric('স্কেল', '${feetPerPixel.toStringAsFixed(3)} ft/px') ])),
        Expanded(child: Row(children: [
          Expanded(child: Container(margin: const EdgeInsets.fromLTRB(7, 6, 2, 6), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.blueGrey.shade200), borderRadius: BorderRadius.circular(9)), clipBehavior: Clip.antiAlias,
            child: GestureDetector(behavior: HitTestBehavior.opaque,
              onTapUp: (d) => tapCanvas(d.localPosition / zoom),
              onDoubleTap: finishPolygon,
              onPanStart: (d) => panStart(d.localPosition / zoom),
              onPanUpdate: (d) => panUpdate(d.localPosition / zoom),
              onPanEnd: (_) => panEnd(),
              child: ClipRect(child: Transform.scale(scale: zoom, alignment: Alignment.topLeft, child: CustomPaint(painter: PlotPainter(marks: marks, draft: polygonDraft, active: active, selected: selectedIndex), child: const SizedBox.expand()))),
            )),
          Container(width: 60, margin: const EdgeInsets.fromLTRB(3, 6, 5, 6), padding: const EdgeInsets.symmetric(vertical: 5), decoration: BoxDecoration(color: const Color(0xFFE6EFED), borderRadius: BorderRadius.circular(10)),
            child: Column(children: [const Text('TOOLS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold)), const Divider(height: 9), Expanded(child: SingleChildScrollView(child: Column(children: Tool.values.map(toolButton).toList()))), const Divider(height: 8),
              IconButton(tooltip: 'জুম বাড়ান', onPressed: () => setState(() => zoom = (zoom + .2).clamp(.5, 3).toDouble()), icon: const Icon(Icons.zoom_in, size: 22)),
              IconButton(tooltip: 'জুম কমান', onPressed: () => setState(() => zoom = (zoom - .2).clamp(.5, 3).toDouble()), icon: const Icon(Icons.zoom_out, size: 22)),
              IconButton(tooltip: 'নির্বাচিত মুছুন', onPressed: deleteSelected, icon: const Icon(Icons.delete_outline, size: 22)),
            ])),
        ])),
        Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(8, 5, 8, 8), child: Column(children: [
          Row(children: [Expanded(child: Text('টুল: ${names[tool]}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))), TextButton.icon(onPressed: setScale, icon: const Icon(Icons.tune, size: 17), label: const Text('স্কেল'))]),
          if (polygonDraft.isNotEmpty) Row(children: [Text('অসম্পূর্ণ পয়েন্ট: ${polygonDraft.length}', style: const TextStyle(fontSize: 11)), const Spacer(), TextButton(onPressed: () => setState(() => polygonDraft.clear()), child: const Text('বাতিল')), FilledButton(onPressed: finishPolygon, child: const Text('আকৃতি সম্পন্ন'))]),
          Row(children: [Expanded(child: OutlinedButton.icon(onPressed: () => _msg('প্লট বণ্টন চালুর আগে নির্ভুল সীমানা ও মাপের ভিত্তিতে বণ্টন অ্যালগরিদম যুক্ত করতে হবে।'), icon: const Icon(Icons.add_box_outlined), label: const Text('প্লট বণ্টন', style: TextStyle(fontSize: 10)))), const SizedBox(width: 5), Expanded(child: OutlinedButton.icon(onPressed: () => _msg('সরাসরি বণ্টন মডিউল এখনো যুক্ত করা হয়নি।'), icon: const Icon(Icons.call_split), label: const Text('সরাসরি বণ্টন', style: TextStyle(fontSize: 10)))), const SizedBox(width: 5), Expanded(child: OutlinedButton.icon(onPressed: () => _msg('স্বয়ংক্রিয় বণ্টন মডিউল এখনো যুক্ত করা হয়নি।'), icon: const Icon(Icons.auto_awesome), label: const Text('অটো বণ্টন', style: TextStyle(fontSize: 10))))]),
          const SizedBox(height: 3), const Text('বহুভুজ শেষ করতে সম্পন্ন বাটন বা ক্যানভাসে ডাবল-ট্যাপ করুন।', style: TextStyle(fontSize: 9, color: Colors.blueGrey)),
        ])),
      ])),
    );
  }
}

class PlotPainter extends CustomPainter {
  PlotPainter({required this.marks, required this.draft, required this.active, required this.selected});
  final List<Mark> marks;
  final List<Offset> draft;
  final Mark? active;
  final int? selected;
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = const Color(0xFFE9EEEE)..strokeWidth = .6;
    for (double x = 0; x < size.width; x += 24) { canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid); }
    for (double y = 0; y < size.height; y += 24) { canvas.drawLine(Offset(0, y), Offset(size.width, y), grid); }
    for (int i = 0; i < marks.length; i++) { _draw(canvas, marks[i], i == selected); }
    if (draft.isNotEmpty) { final p = Paint()..color = Colors.deepOrange..strokeWidth = 2.5..style = PaintingStyle.stroke; for (int i=0; i<draft.length-1; i++) { canvas.drawLine(draft[i], draft[i+1], p); } for (final q in draft) { canvas.drawCircle(q, 4, Paint()..color = Colors.deepOrange); } }
    if (active != null) _draw(canvas, active!, false);
    final watermark = TextPainter(text: const TextSpan(text: 'AMIN BHUMI JORIP', style: TextStyle(color: Color(0x22075D55), fontWeight: FontWeight.bold, fontSize: 12)), textDirection: TextDirection.ltr)..layout();
    watermark.paint(canvas, const Offset(12, 12));
  }
  void _draw(Canvas canvas, Mark m, bool selected) {
    if (m.points.isEmpty) return;
    final stroke = Paint()..color = (selected ? Colors.deepOrange : const Color(0xFF087F70))..strokeWidth = (selected ? 3.5 : 2.5)..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = const Color(0x33087F70)..style = PaintingStyle.fill;
    final p = m.points;
    if (m.tool == Tool.point) { canvas.drawCircle(p.first, 5, Paint()..color = Colors.red); return; }
    if (m.tool == Tool.freehand) { if (p.length > 1) { final path = Path()..moveTo(p.first.dx, p.first.dy); for (final q in p.skip(1)) { path.lineTo(q.dx, q.dy); } canvas.drawPath(path, stroke); } return; }
    if (p.length < 2) return;
    if (m.tool == Tool.line || m.tool == Tool.dimension) { canvas.drawLine(p[0], p[1], stroke); if (m.tool == Tool.dimension) { final mid = (p[0] + p[1]) / 2; final tp = TextPainter(text: TextSpan(text: '${(p[1]-p[0]).distance.toStringAsFixed(1)} px', style: const TextStyle(color: Colors.black, fontSize: 11, backgroundColor: Colors.white)), textDirection: TextDirection.ltr)..layout(); tp.paint(canvas, mid + const Offset(4, -18)); } return; }
    final rect = Rect.fromPoints(p[0], p[1]);
    if (m.tool == Tool.rectangle) { canvas.drawRect(rect, fill); canvas.drawRect(rect, stroke); return; }
    if (m.tool == Tool.circle) { canvas.drawOval(rect, fill); canvas.drawOval(rect, stroke); return; }
    if (m.tool == Tool.arc) { canvas.drawArc(rect, math.pi, math.pi, false, stroke); return; }
    if (m.closed && p.length >= 3) { final path = Path()..moveTo(p[0].dx, p[0].dy); for (final q in p.skip(1)) { path.lineTo(q.dx, q.dy); } path.close(); canvas.drawPath(path, fill); canvas.drawPath(path, stroke); for (final q in p) { canvas.drawCircle(q, 3.5, Paint()..color = Colors.red); } }
  }
  @override
  bool shouldRepaint(covariant PlotPainter oldDelegate) => true;
}
