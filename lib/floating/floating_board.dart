import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_system.dart';
import '../screens/apple_screen.dart' show PathCell;

// ─────────────────────────────────────────────────────────────
// النافذة العائمة: تظهر فوق اي تطبيق (اندرويد فقط)
// فيها الصفوف العشرة وزرّان فقط: «جولة جديدة» والاعادة، وسطر صغير ان
// الخانات عشوائية (fb-note).
// × يحولها ايقونة عائمة تبقى فوق التطبيقات، والضغط على الايقونة يرجعها كما
// كانت. اللوحة محفوظة في pick_state نفسها التي تقرأها صفحة السكريبت.
// تُسحب من اي مكان فيها، وسحبها الى × في قاع الشاشة يغلقها تمامًا.
// تعمل في محرك منفصل يبدأ من overlayMain في main.dart.
// ─────────────────────────────────────────────────────────────

/// مقاس النافذة المفتوحة والايقونة، بالـ dp
const double kFloatPanelW = 252;
const double kFloatPanelH = 448;
const double kFloatBubble = 64;

const int _kRows = 10;
const int _kCells = 5;
const int _kScanStepMs = 45;
const int _kRowPauseMs = 140;
const String _kStateKey = 'pick_state';

const Color _okC = Color(0xFF2FBF5A);

/// ما تحتاجه النافذة من النظام: تغيير مقاسها، ورسائل التطبيق
abstract class FloatingHost {
  Future<void> resize(double width, double height);
  Stream<dynamic> get messages;
}

class PluginFloatingHost implements FloatingHost {
  const PluginFloatingHost();

  @override
  Future<void> resize(double width, double height) async {
    try {
      await FlutterOverlayWindow.resizeOverlay(
        width.round(),
        height.round(),
        true,
      );
    } catch (_) {
      // النافذة لم تظهر بعد
    }
  }

  @override
  Stream<dynamic> get messages => FlutterOverlayWindow.overlayListener;
}

/// جذر محرك النافذة: خلفية شفافة، والباقي FloatingBoard
class FloatingBoardApp extends StatelessWidget {
  final FloatingHost host;
  const FloatingBoardApp({super.key, this.host = const PluginFloatingHost()});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      color: Colors.transparent,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.transparent,
        canvasColor: Colors.transparent,
      ),
      home: Material(
        type: MaterialType.transparency,
        child: FloatingBoard(host: host),
      ),
    );
  }
}

class FloatingBoard extends StatefulWidget {
  final FloatingHost host;
  const FloatingBoard({super.key, required this.host});

  @override
  State<FloatingBoard> createState() => _FloatingBoardState();
}

class _FloatingBoardState extends State<FloatingBoard>
    with TickerProviderStateMixin {
  /// وهج علامات الصح، يعمل والنافذة مفتوحة فقط
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );
  final math.Random _rand = math.Random.secure();
  StreamSubscription<dynamic>? _sub;

  bool _bubble = false;
  int _round = 0;
  List<int> _path = const [];
  int _shown = 0;
  int _scanRow = -1;
  int _scan = -1;
  bool _busy = false;
  double _fill = 1;
  int _req = 0;
  int _spin = 0;

  @override
  void initState() {
    super.initState();
    _sub = widget.host.messages.listen((m) {
      // التطبيق فتح النافذة من جديد: تقرأ اللوحة واللغة وتبدأ مفتوحة
      if (m is Map && m['cmd'] == 'open') _expand();
    });
    _load();
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _glow(true);
  }

  @override
  void dispose() {
    _req++;
    _sub?.cancel();
    _idle.dispose();
    super.dispose();
  }

  void _glow(bool on) {
    if (on && motionAllowed(context)) {
      if (!_idle.isAnimating) _idle.repeat();
    } else {
      _idle.stop();
    }
  }

  // ── اللوحة محفوظة مع صفحة السكريبت ─────────────────────────
  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // المحرك الآخر ربما غيّرها
      await prefs.reload();
      await AppPrefs.instance.load();
      var path = const <int>[];
      var round = 0;
      final raw = prefs.getString(_kStateKey);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final p = [
          for (final e in (m['path'] as List? ?? const [])) (e as num).toInt(),
        ];
        if (p.length == _kRows && p.every((c) => c >= 0 && c < _kCells)) {
          path = p;
        }
        round = math.max(0, (m['round'] as num?)?.toInt() ?? 0);
      }
      if (!mounted) return;
      setState(() {
        if (!_busy) {
          _path = path;
          _shown = path.length;
          _round = math.max(_round, round);
        }
      });
    } catch (_) {
      // تبقى كما هي
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kStateKey,
        jsonEncode({'round': _round, 'path': _path}),
      );
    } catch (_) {}
  }

  // ── × تحولها ايقونة، والايقونة ترجعها ───────────────────────
  Future<void> _collapse() async {
    if (_bubble) return;
    setState(() => _bubble = true);
    _glow(false);
    await widget.host.resize(kFloatBubble, kFloatBubble);
  }

  Future<void> _expand() async {
    await widget.host.resize(kFloatPanelW, kFloatPanelH);
    if (!mounted) return;
    setState(() => _bubble = false);
    _glow(true);
    await _load();
  }

  // ── جولة جديدة: تمسح الصفوف ثم تملؤها صفًا صفًا من الاول طالعًا ──
  Future<void> _newRound() async {
    if (_busy) return;
    final my = ++_req;
    final path = [for (var r = 0; r < _kRows; r++) _rand.nextInt(_kCells)];
    final hadMarks = _shown > 0;
    setState(() {
      _busy = true;
      _round++;
      _path = path;
      _shown = 0;
      _scanRow = -1;
      _scan = -1;
      _fill = 0;
    });
    if (hadMarks) {
      await Future<void>.delayed(const Duration(milliseconds: 260));
    }
    for (var r = 0; r < _kRows; r++) {
      for (var i = 0; i < _kCells; i++) {
        if (!mounted || my != _req) return;
        setState(() {
          _scanRow = r;
          _scan = i;
        });
        await Future<void>.delayed(const Duration(milliseconds: _kScanStepMs));
      }
      if (!mounted || my != _req) return;
      setState(() {
        _scan = -1;
        _shown = r + 1;
        _fill = (r + 1) / _kRows;
      });
      await Future<void>.delayed(const Duration(milliseconds: _kRowPauseMs));
    }
    if (!mounted || my != _req) return;
    setState(() {
      _busy = false;
      _scanRow = -1;
      _fill = 1;
    });
    _save();
  }

  bool get _canRestart => _busy || _shown > 0;

  /// ابدأ من جديد: يوقف الجولة الجارية ويرجع الصفوف فاضية
  void _restart() {
    if (!_canRestart) return;
    _req++;
    setState(() {
      _busy = false;
      _round++;
      _path = const [];
      _shown = 0;
      _scanRow = -1;
      _scan = -1;
      _fill = 1;
      _spin++;
    });
    _save();
  }

  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    // مقاس النافذة يتغير بعد لحظة من تبديل الشكل: كل شكل بمقاسه الثابت
    // من الركن الاعلى، وما يزيد عن النافذة يُقص
    final size = _bubble
        ? const Size(kFloatBubble, kFloatBubble)
        : const Size(kFloatPanelW, kFloatPanelH);
    return Directionality(
      textDirection: appDir,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: size.width,
          maxWidth: size.width,
          minHeight: size.height,
          maxHeight: size.height,
          child: _bubble ? _bubbleView() : _panel(),
        ),
      ),
    );
  }

  /// الايقونة العائمة: شعار التطبيق وحوله حلقة بعدد الصفوف الظاهرة
  Widget _bubbleView() {
    return Semantics(
      key: const ValueKey('fb-bubble'),
      button: true,
      label: tr('افتح الصفوف', 'Open the rows'),
      child: GestureDetector(
        onTap: _expand,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: SizedBox(
            width: kFloatBubble - 6,
            height: kFloatBubble - 6,
            child: CustomPaint(
              painter: _RingPainter(
                progress: _shown / _kRows,
                track: kWhite.withValues(alpha: 0.16),
                color: _okC,
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0B0F14),
                    border: Border.all(
                      color: kEmerald.withValues(alpha: 0.7),
                      width: 1.2,
                    ),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/joex_pro_logo.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.apple, color: _okC, size: 26),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel() {
    return Container(
      key: const ValueKey('fb-panel'),
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // معتمة تمامًا: ما تحت النافذة لا يظهر من خلالها
          colors: [
            Color.alphaBlend(
              kEmerald.withValues(alpha: 0.18),
              const Color(0xFF0E131A),
            ),
            const Color(0xFF070A0E),
          ],
        ),
        border: Border.all(color: kEmerald.withValues(alpha: 0.5), width: 1.2),
      ),
      child: Column(
        children: [
          // مقبض السحب، و× يحولها ايقونة
          SizedBox(
            height: 26,
            child: Stack(
              children: [
                Center(
                  child: Container(
                    width: 34,
                    height: 4,
                    decoration: BoxDecoration(
                      color: kWhite.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                PositionedDirectional(
                  end: -4,
                  top: 0,
                  bottom: 0,
                  child: _closeButton(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // الصفوف: العاشر فوق والاول تحت
          Expanded(
            child: Column(
              children: [
                for (var r = _kRows - 1; r >= 0; r--) ...[
                  if (r < _kRows - 1) const SizedBox(height: 4),
                  Expanded(child: _row(r)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 42,
            child: Row(
              children: [
                Expanded(child: _newButton()),
                const SizedBox(width: 8),
                _restartButton(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _closeButton() {
    return Semantics(
      key: const ValueKey('fb-close'),
      button: true,
      label: tr('صغّر النافذة', 'Minimize'),
      child: GestureDetector(
        onTap: _collapse,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 34,
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kWhite.withValues(alpha: 0.08),
                border: Border.all(color: kWhite.withValues(alpha: 0.14)),
              ),
              child: const Icon(Icons.close_rounded, size: 15, color: kWhite),
            ),
          ),
        ),
      ),
    );
  }

  /// صف: التفاحة ورقمه في اوله، ثم الخانات الخمس كما في صفحة السكريبت
  Widget _row(int r) {
    final shown = r < _shown;
    final scanning = _busy && r == _scanRow && !shown;
    final pending = !shown && !scanning;
    return AnimatedContainer(
      key: ValueKey('fb-row-${r + 1}'),
      duration: scanning ? const Duration(milliseconds: 120) : Motion.medium,
      curve: Motion.standard,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        color: scanning
            ? kEmerald.withValues(alpha: 0.12)
            : kWhite.withValues(alpha: shown ? 0.045 : 0.025),
        border: Border.all(
          color: scanning
              ? kEmerald.withValues(alpha: 0.7)
              : (shown
                    ? _okC.withValues(alpha: 0.3)
                    : kWhite.withValues(alpha: 0.07)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 38,
            child: Row(
              children: [
                AnimatedOpacity(
                  opacity: pending ? 0.5 : 1,
                  duration: Motion.medium,
                  child: ClipOval(
                    child: Image.asset(
                      'assets/cell_apple.png',
                      width: 18,
                      height: 18,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.apple, color: _okC, size: 14),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    '${r + 1}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: headText(
                      kWhite.withValues(alpha: pending ? 0.45 : 1),
                      11.5,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 2),
          for (var i = 0; i < _kCells; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: PathCell(
                key: ValueKey('fb-cell-${r + 1}-$i'),
                lit: scanning && _scan == i,
                picked: shown && _path.length == _kRows && _path[r] == i,
                dim: pending,
                compact: true,
                round: _round,
                glow: _idle,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// «جولة جديدة»: يمتلئ بلون المنصة مع ظهور الصفوف
  Widget _newButton() {
    final label = _busy
        ? tr('جاري الاختيار…', 'Picking…')
        : tr('جولة جديدة', 'New round');
    final dark = _fill > 0.55;
    return Semantics(
      key: const ValueKey('fb-new'),
      button: true,
      enabled: !_busy,
      child: GestureDetector(
        onTap: _busy ? null : _newRound,
        behavior: HitTestBehavior.opaque,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            color: kWhite.withValues(alpha: 0.07),
            border: Border.all(color: kWhite.withValues(alpha: 0.12)),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 260),
                    curve: Motion.standard,
                    widthFactor: _fill.clamp(0.0, 1.0),
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [kEmeraldDeep, kEmerald],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 1,
                child: ColoredBox(color: kWhite.withValues(alpha: 0.2)),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: headText(
                        dark ? kOnEmerald : kWhite,
                        14,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// الاعادة: ايقونة فقط، باهتة حين لا يوجد ما يُمسح
  Widget _restartButton() {
    final on = _canRestart;
    return Semantics(
      key: const ValueKey('fb-restart'),
      button: true,
      enabled: on,
      label: tr('ابدأ من جديد', 'Start over'),
      child: GestureDetector(
        onTap: on ? _restart : null,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: Motion.medium,
          width: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                kEmerald.withValues(alpha: on ? 0.22 : 0.08),
                kWhite.withValues(alpha: on ? 0.06 : 0.03),
              ],
            ),
            border: Border.all(
              color: on
                  ? kEmerald.withValues(alpha: 0.5)
                  : kWhite.withValues(alpha: 0.08),
              width: 1.2,
            ),
          ),
          child: Center(
            child: AnimatedRotation(
              turns: _spin.toDouble(),
              duration: const Duration(milliseconds: 560),
              curve: Motion.emphasized,
              child: AnimatedOpacity(
                duration: Motion.medium,
                opacity: on ? 1 : 0.3,
                child: const Icon(
                  Icons.refresh_rounded,
                  size: 22,
                  color: kWhite,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// حلقة حول الايقونة: كم صفًا ظهر من العشرة
class _RingPainter extends CustomPainter {
  final double progress;
  final Color track;
  final Color color;
  const _RingPainter({
    required this.progress,
    required this.track,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const w = 3.0;
    final rect = (Offset.zero & size).deflate(w / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, p..color = track);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        p..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}
