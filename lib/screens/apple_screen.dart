import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_system.dart';
import '../design/glass.dart';
import '../design/identity.dart';
import '../services/links.dart';
import '../widgets/neural_study_tiles.dart';
import 'ai_diagnostic_screen.dart';

// ─────────────────────────────────────────────────────────────
// صفحة السكريبت — لوحة الصفوف العشرة
// فوق: رأس صفحة الدخول (الدعم وقناتانا ايقونات، واللغة)، ثم كارت المستوى.
// ثم كارت اللوحة: عشرة صفوف مرقمة، الاول تحت والعاشر فوق. في اول كل صف
// تفاحة واضحة واسم الصف، ثم خمس خانات في واحدة منها علامة صح.
// «جولة جديدة» تمسح اللوحة ثم تملؤها صفًا صفًا من الاول طالعًا: ضوء يمر على
// خانات الصف ثم تثبت علامة الصح باطار تثبيت، والزر يمتلئ مع الصفوف، وفي
// النهاية لمعة تصعد على اللوحة.
// الخانات عشوائية، وسطر تحت اللوحة يقول ذلك (pk-note).
// وزر «انضم لقناة التليجرام» صغير عائم في القاع على اليمين.
// ─────────────────────────────────────────────────────────────

const int _kRows = 10;
const int _kCells = 5;

/// خطوة الضوء على كل خانة اثناء مروره على الصف
const int _kScanStepMs = 45;

/// وقفة بعد تثبيت الصح قبل الصف التالي
const int _kRowPauseMs = 140;

const Color _okC = Color(0xFF2FBF5A);
const Color _okC2 = Color(0xFF1C7F3B);

/// اسماء الصفوف، الاول تحت
const List<String> _kOrdAr = [
  'الأول',
  'الثاني',
  'الثالث',
  'الرابع',
  'الخامس',
  'السادس',
  'السابع',
  'الثامن',
  'التاسع',
  'العاشر',
];
const List<String> _kOrdEn = [
  '1st',
  '2nd',
  '3rd',
  '4th',
  '5th',
  '6th',
  '7th',
  '8th',
  '9th',
  '10th',
];

class JoeXApplePage extends StatefulWidget {
  final VoidCallback? onLogout;
  const JoeXApplePage({super.key, this.onLogout});

  @override
  State<JoeXApplePage> createState() => _JoeXApplePageState();
}

class _JoeXApplePageState extends State<JoeXApplePage>
    with TickerProviderStateMixin {
  static const String _key = 'pick_state';

  /// وهج علامات الصح يتنفس بهدوء كل 3.6 ثانية
  late final AnimationController _idle;

  final math.Random _rand = math.Random.secure();

  int _round = 0;

  /// خانة كل صف (0..4)، الصف الاول اولا. فارغة قبل اول جولة
  List<int> _path = const [];

  /// عدد الصفوف التي ظهرت علامتها
  int _shown = 0;

  /// الصف الذي يمر عليه الضوء الآن (0..9) والخانة المضيئة فيه
  int _scanRow = -1;
  int _scan = -1;

  bool _busy = false;
  double _fill = 1;
  int _req = 0;

  /// لمعة تصعد على اللوحة في نهاية كل جولة
  int _sweep = 0;

  int _aiTierIndex = 1;
  String _aiTierName = 'Quantum Tier II';
  int _tileStep = -1;

  Color get _tierColor => switch (_aiTierIndex) {
    0 => const Color(0xFF1E90FF),
    1 => const Color(0xFF00D2FF),
    2 => const Color(0xFFFFB800),
    3 => const Color(0xFFFFD700),
    _ => kEmerald,
  };

  String get _tierEmblem => switch (_aiTierIndex) {
    0 => 'assets/emblem_1.png',
    1 => 'assets/emblem_2.png',
    2 => 'assets/emblem_3.png',
    3 => 'assets/emblem_4.png',
    _ => 'assets/emblem_2.png',
  };

  String get _tierSpec => switch (_aiTierIndex) {
    0 => tr(
      '4 فحوصات · أفضل 3 · استجابة قياسية',
      '4 Checks · Top 3 · Standard Speed',
    ),
    1 => tr(
      '6 فحوصات · تفصيل متقدم · مزامنة فورية',
      '6 Checks · Detailed analysis · Instant sync',
    ),
    2 => tr(
      '8 فحوصات · تفصيل · مرشح السوق',
      '8 Checks · Breakdown · Market Filter',
    ),
    3 => tr(
      'أقصى فحص متعدد النوى · أولوية معالجة',
      'Full Multi-Core Scan · Dedicated Priority',
    ),
    _ => tr(
      '8 فحوصات · تفصيل · مرشح السوق',
      '8 Checks · Breakdown · Market Filter',
    ),
  };

  @override
  void initState() {
    super.initState();
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    _load();
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (motionAllowed(context)) _idle.repeat();
  }

  @override
  void dispose() {
    _req++;
    _idle.dispose();
    super.dispose();
  }

  // ── محفوظ على الموبايل: المستوى، وآخر جولة كاملة ─────────────────
  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final aiTier = prefs.getString('ai_tier_name') ?? 'Quantum Tier II';
      final aiIdx = prefs.getInt('ai_tier_index') ?? 1;
      var path = const <int>[];
      var round = 0;
      final raw = prefs.getString(_key);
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
        _aiTierIndex = aiIdx;
        _aiTierName = aiTier;
        if (!_busy) {
          _path = path;
          _shown = path.length;
          _round = math.max(_round, round);
        }
      });
    } catch (_) {
      // تبدأ اللوحة فارغة
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({'round': _round, 'path': _path}),
      );
    } catch (_) {}
  }

  // ── جولة جديدة: تمسح اللوحة ثم تملؤها صفًا صفًا من الاول طالعًا ──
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
      _tileStep = 0;
    });
    // علامات الجولة السابقة تذوب اولا
    if (hadMarks) {
      await Future<void>.delayed(const Duration(milliseconds: 260));
    }
    for (var r = 0; r < _kRows; r++) {
      // الضوء يمر على خانات الصف
      for (var i = 0; i < _kCells; i++) {
        if (!mounted || my != _req) return;
        setState(() {
          _scanRow = r;
          _scan = i;
        });
        await Future<void>.delayed(const Duration(milliseconds: _kScanStepMs));
      }
      if (!mounted || my != _req) return;
      // ثم تثبت علامة الصح على خانته
      setState(() {
        _scan = -1;
        _shown = r + 1;
        _fill = (r + 1) / _kRows;
        _tileStep = math.min(7, ((r + 1) / _kRows * 8).floor());
      });
      await Future<void>.delayed(const Duration(milliseconds: _kRowPauseMs));
    }
    if (!mounted || my != _req) return;
    setState(() {
      _busy = false;
      _scanRow = -1;
      _fill = 1;
      _tileStep = 7;
      _sweep++;
    });
    _save();
  }

  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final side = size.width < 360 ? 14.0 : 18.0;
    final content = math.min(size.width - side * 2, 460.0);

    return Scaffold(
      key: const ValueKey('script-page'),
      backgroundColor: Colors.black,
      // الخلفية: تدرج زجاجي متحرك بلون المنصة المختارة، كصفحة الدخول
      body: GlassBackdrop(
        child: Directionality(
          textDirection: appDir,
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(media, content),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      // مسافة تحت المحتوى حتى لا يغطي زر التليجرام العائم آخره
                      padding: EdgeInsets.fromLTRB(
                        0,
                        16,
                        0,
                        74 + media.padding.bottom,
                      ),
                      child: Center(
                        child: SizedBox(
                          width: content,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _aiEngineBar(),
                              _card(content),
                              const SizedBox(height: 16),
                              _button(),
                              const SizedBox(height: 18),
                              NeuralStudyTiles(
                                activeRow: (_busy ? _scanRow + 1 : _shown).clamp(
                                  1,
                                  _kRows,
                                ),
                                activeTileStep: _tileStep,
                                isBusy: _busy,
                                themeColor: _tierColor,
                              ),
                              const SizedBox(height: 24),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // زر التليجرام العائم: صغير، في القاع على اليمين
              Positioned(
                right: 16,
                bottom: 16 + media.padding.bottom,
                child: _TelegramFloat(onTap: () => openUrl(kTelegramUrl)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// كارت المستوى المقتبس طبق الأصل من كارت gpt (#pro-tierbar.metal)
  Widget _aiEngineBar() {
    final tc = _tierColor;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF050C1C).withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tc.withValues(alpha: 0.5), width: 1.0),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topEnd,
          end: AlignmentDirectional.bottomStart,
          colors: [
            tc.withValues(alpha: 0.32),
            const Color(0xFF050C1C).withValues(alpha: 0.88),
          ],
          stops: const [0.0, 0.65],
        ),
        boxShadow: [
          BoxShadow(
            color: tc.withValues(alpha: 0.38),
            blurRadius: 26,
            spreadRadius: -4,
            offset: const Offset(0, 8),
          ),
          BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 10),
        ],
      ),
      child: Row(
        children: [
          // كوكب / أيقونة المستوى (pro-tier-orb)
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: tc.withValues(alpha: 0.45),
                  blurRadius: 14,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                _tierEmblem,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    Icon(Icons.stars_rounded, color: tc, size: 28),
              ),
            ),
          ),
          const SizedBox(width: 11),

          // اسم المستوى وتفاصيله (pro-tier-name & pro-tier-sub)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('المستوى «$_aiTierName»', 'Level “$_aiTierName”'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: bodyText(kWhite, 14.0, weight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  _tierSpec,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: bodyText(kMist, 11.2, weight: FontWeight.w400),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // زر الترقية (pro-up upbtn)
          InkWell(
            onTap: () async {
              await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (ctx) => AiDiagnosticScreen(
                    startAtSurvey: true,
                    onDiagnosticComplete: () {
                      if (Navigator.of(ctx).canPop()) {
                        Navigator.of(ctx).pop(true);
                      }
                    },
                  ),
                ),
              );
              if (mounted) {
                await _load();
              }
            },
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 7.5,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [tc, tc.withValues(alpha: 0.65)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: tc.withValues(alpha: 0.45),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                tr('ترقية', 'Upgrade'),
                style: bodyText(Colors.white, 12.0, weight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// نفس رأس صفحة الدخول: الدعم وقناتانا ايقونات، واللغة على النهاية
  Widget _header(MediaQueryData media, double content) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        border: Border(
          bottom: BorderSide(color: kWhite.withValues(alpha: 0.08)),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, media.padding.top + 10, 14, 12),
        child: Center(
          child: SizedBox(
            width: content,
            height: 42,
            child: Row(
              children: [
                IconLink(
                  key: const ValueKey('support-btn'),
                  icon: Icons.support_agent_rounded,
                  color: kEmerald,
                  label: tr('الدعم', 'Support'),
                  onTap: () => openUrl(kHelpLink),
                ),
                const SizedBox(width: 6),
                IconLink(
                  key: const ValueKey('channel-telegram'),
                  icon: Icons.telegram,
                  color: const Color(0xFF29A9EB),
                  label: tr('قناة التليجرام', 'Telegram channel'),
                  onTap: () => openUrl(kTelegramUrl),
                ),
                const SizedBox(width: 6),
                IconLink(
                  key: const ValueKey('channel-youtube'),
                  icon: Icons.smart_display_rounded,
                  color: const Color(0xFFFF2D2D),
                  label: tr('قناة اليوتيوب', 'YouTube channel'),
                  onTap: () => openUrl(kYoutubeUrl),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: LangToggle(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── كارت اللوحة: الشارات، ثم الصفوف العشرة (العاشر فوق)، ثم سطر العشوائية ──
  Widget _card(double content) {
    final done = !_busy && _shown == _kRows;
    final c = done ? _okC : kEmerald;
    final compact = content < 320;
    final br = BorderRadius.circular(24);
    // زجاج: يغبّش التدرج خلفه. بلا ظل، فالظل يظهر عبر الزجاج مستطيلا داكنا
    return ClipRRect(
      borderRadius: br,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: AnimatedContainer(
          duration: Motion.slow,
          curve: Motion.standard,
          decoration: BoxDecoration(
            borderRadius: br,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                c.withValues(alpha: 0.2),
                const Color(0xFF0E131A).withValues(alpha: 0.5),
                const Color(0xFF070A0E).withValues(alpha: 0.62),
              ],
              stops: const [0, 0.45, 1.0],
            ),
            border: Border.all(color: c.withValues(alpha: 0.45), width: 1.4),
          ),
            child: Stack(
              key: const ValueKey('pk-card'),
              children: [
                // خط ضوء على رأس الكارت
                Positioned(
                  top: 0,
                  left: 20,
                  right: 20,
                  height: 1.2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          c.withValues(alpha: 0.8),
                          c.withValues(alpha: 0.9),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(compact ? 12 : 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _cardTop(c),
                      SizedBox(height: compact ? 10 : 12),
                      for (var r = _kRows - 1; r >= 0; r--) ...[
                        _rowTile(r, compact),
                        if (r > 0) SizedBox(height: compact ? 4 : 5),
                      ],
                    ],
                  ),
                ),
                // لمعة تصعد على اللوحة في نهاية الجولة
                if (_sweep > 0 && motionAllowed(context))
                  Positioned.fill(
                    child: IgnorePointer(
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey('pk-sweep-$_sweep'),
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 1100),
                        curve: Curves.easeInOut,
                        builder: (context, v, _) {
                          if (v >= 1) return const SizedBox.shrink();
                          final y = lerp(1.4, -1.4, v);
                          return DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment(0, y + 0.3),
                                end: Alignment(0, y - 0.3),
                                colors: [
                                  _okC.withValues(alpha: 0),
                                  _okC.withValues(alpha: 0.14),
                                  _okC.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
        ),
      ),
    );
  }

  /// شارة المستوى بنقطة مضيئة، وعدد الصفوف التي ظهرت
  Widget _cardTop(Color c) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: c.withValues(alpha: 0.4), width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c,
                    boxShadow: [
                      BoxShadow(color: c.withValues(alpha: 0.8), blurRadius: 6),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    _aiTierName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: markText(
                      c,
                      10,
                      weight: FontWeight.w700,
                      spacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          key: const ValueKey('pk-row'),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
          decoration: BoxDecoration(
            color: kWhite.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: kWhite.withValues(alpha: 0.12),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.layers_outlined, color: kMist, size: 13),
              const SizedBox(width: 5),
              Text(
                tr('الصفوف $_shown / $_kRows', 'ROWS $_shown / $_kRows'),
                style: bodyText(
                  kWhiteSoft,
                  11,
                  weight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// صف من اللوحة: التفاحة واسم الصف في اوله، ثم الخانات الخمس. الصف الذي
  /// يمر عليه الضوء يضيء بلون المنصة، والذي ظهرت علامته اطاره اخضر خفيف
  Widget _rowTile(int r, bool compact) {
    final shown = r < _shown;
    final scanning = _busy && r == _scanRow && !shown;
    final pending = !shown && !scanning;
    final apple = compact ? 28.0 : 32.0;
    final accent = scanning ? kEmerald : _okC;
    return AnimatedContainer(
      key: ValueKey('pk-row-${r + 1}'),
      duration: scanning ? const Duration(milliseconds: 120) : Motion.medium,
      curve: Motion.standard,
      height: compact ? 36 : 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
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
        boxShadow: [
          if (scanning)
            BoxShadow(color: kEmerald.withValues(alpha: 0.35), blurRadius: 16),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // التفاحة واضحة في اول الصف
          Center(
            child: AnimatedScale(
              scale: scanning ? 1.1 : 1,
              duration: Motion.medium,
              curve: Motion.overshoot,
              child: AnimatedOpacity(
                opacity: pending ? 0.5 : 1,
                duration: Motion.medium,
                child: Container(
                  width: apple,
                  height: apple,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      if (!pending)
                        BoxShadow(
                          color: accent.withValues(alpha: 0.5),
                          blurRadius: 12,
                        ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/cell_apple.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          Icon(Icons.apple, color: _okC, size: apple * 0.7),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 7),
          // اسم الصف
          SizedBox(
            width: compact ? 44 : 52,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('الصف', 'ROW'),
                  maxLines: 1,
                  style: bodyText(
                    kWhite.withValues(alpha: pending ? 0.3 : 0.5),
                    9,
                    weight: FontWeight.w500,
                    height: 1.1,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    tr(_kOrdAr[r], _kOrdEn[r]),
                    maxLines: 1,
                    style: headText(
                      kWhite.withValues(alpha: pending ? 0.5 : 1),
                      compact ? 11.5 : 12.5,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          for (var i = 0; i < _kCells; i++) ...[
            if (i > 0) SizedBox(width: compact ? 4 : 5),
            Expanded(
              child: _PathCell(
                key: ValueKey('pk-cell-${r + 1}-$i'),
                lit: scanning && _scan == i,
                picked: shown && _path.length == _kRows && _path[r] == i,
                dim: pending,
                compact: compact,
                round: _round,
                glow: _idle,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// الزر: يمتلئ بلون المنصة مع ظهور الصفوف، و«جولة جديدة» خارج ذلك
  Widget _button() {
    final label = _busy
        ? tr('جاري التحليل عبر $_aiTierName...', 'Analyzing via $_aiTierName...')
        : tr('جولة جديدة', 'New round');
    final dark = _fill > 0.55;
    return Semantics(
      key: const ValueKey('pk-btn'),
      button: true,
      enabled: !_busy,
      child: GestureDetector(
        onTap: _busy ? null : _newRound,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 58,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: kWhite.withValues(alpha: 0.07),
            border: Border.all(color: kWhite.withValues(alpha: 0.12)),
          ),
          child: Stack(
            children: [
              // الامتلاء من البداية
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
              // خط ضوء رفيع اعلى الزر
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 1,
                child: ColoredBox(color: kWhite.withValues(alpha: 0.2)),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: headText(
                            dark ? kOnEmerald : kWhite,
                            15.5,
                            height: 1.2,
                          ),
                        ),
                      ),
                      if (_busy) ...[
                        const SizedBox(width: 8),
                        _Dots(color: dark ? kOnEmerald : kWhite),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// اطار التثبيت حول الخانة المختارة: اربع زوايا بيضاء
class _LockPainter extends CustomPainter {
  const _LockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xF2FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const l = 9.0;
    final w = size.width, h = size.height;
    for (final c in [
      [Offset.zero, const Offset(1, 0), const Offset(0, 1)],
      [Offset(w, 0), const Offset(-1, 0), const Offset(0, 1)],
      [Offset(0, h), const Offset(1, 0), const Offset(0, -1)],
      [Offset(w, h), const Offset(-1, 0), const Offset(0, -1)],
    ]) {
      canvas.drawLine(c[0], c[0] + c[1] * l, p);
      canvas.drawLine(c[0], c[0] + c[2] * l, p);
    }
  }

  @override
  bool shouldRepaint(covariant _LockPainter old) => false;
}

// ═══════════════════════════════════════════════════════════════
// خانة في صف اللوحة
// ═══════════════════════════════════════════════════════════════

/// زجاج خافت بنقطة صغيرة. الضوء يرفعها ويلونها بلون المنصة، والمختارة خضراء
/// بعلامة صح تظهر بارتداد واطار تثبيت يذوب، ووهجها يتنفس بهدوء.
/// علامة الجولة السابقة تذوب حين تبدأ جولة جديدة.
class _PathCell extends StatelessWidget {
  final bool lit;
  final bool picked;
  final bool dim;
  final bool compact;
  final int round;
  final Animation<double> glow;
  const _PathCell({
    super.key,
    required this.lit,
    required this.picked,
    required this.dim,
    required this.compact,
    required this.round,
    required this.glow,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, ?current],
      ),
      child: picked
          ? KeyedSubtree(key: ValueKey('on-$round'), child: _on())
          : KeyedSubtree(key: const ValueKey('off'), child: _off()),
    );
  }

  Widget _off() {
    return AnimatedContainer(
      duration: lit ? const Duration(milliseconds: 60) : Motion.medium,
      curve: Motion.standard,
      alignment: Alignment.center,
      transform: Matrix4.translationValues(0, lit ? -2 : 0, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: lit
              ? [
                  kEmerald.withValues(alpha: 0.95),
                  kEmerald.withValues(alpha: 0.45),
                ]
              : [
                  kWhite.withValues(alpha: dim ? 0.05 : 0.08),
                  kWhite.withValues(alpha: dim ? 0.015 : 0.03),
                ],
        ),
        border: Border.all(
          color: lit ? kEmerald : kWhite.withValues(alpha: dim ? 0.07 : 0.13),
        ),
        boxShadow: [
          if (lit)
            BoxShadow(color: kEmerald.withValues(alpha: 0.8), blurRadius: 16),
        ],
      ),
      child: AnimatedContainer(
        duration: Motion.medium,
        width: lit ? 7 : 5,
        height: lit ? 7 : 5,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: lit
              ? Colors.white
              : kWhite.withValues(alpha: dim ? 0.12 : 0.22),
        ),
      ),
    );
  }

  Widget _on() {
    final box = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_okC, _okC2],
        ),
        border: Border.all(color: const Color(0xFF7BEAA5), width: 1.2),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // لمعة على رأس الخانة
          Positioned(
            top: 3,
            left: 6,
            right: 6,
            height: 1.6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
          ),
          Icon(
            Icons.check_rounded,
            color: Colors.white,
            size: compact ? 18 : 21,
            shadows: const [
              Shadow(
                color: Color(0x66000000),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: glow,
      builder: (context, child) {
        final g = 0.5 - 0.5 * math.cos(glow.value * 2 * math.pi);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: _okC.withValues(alpha: lerp(0.3, 0.55, g)),
                blurRadius: lerp(8, 16, g),
              ),
            ],
          ),
          child: child,
        );
      },
      // ظهور بارتداد، واطار تثبيت يضيق ثم يذوب
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 650),
        builder: (context, v, child) {
          final s = Motion.overshoot.transform((v / 0.6).clamp(0.0, 1.0));
          final lock = math.sin(math.pi * v);
          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              Transform.scale(scale: lerp(0.6, 1, s), child: child),
              if (lock > 0.02)
                IgnorePointer(
                  child: Transform.scale(
                    scale: lerp(1.5, 1.12, v),
                    child: Opacity(
                      opacity: lock.clamp(0.0, 1.0),
                      child: const CustomPaint(painter: _LockPainter()),
                    ),
                  ),
                ),
            ],
          );
        },
        child: box,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// زر قناة التليجرام العائم
// ═══════════════════════════════════════════════════════════════

/// كبسولة صغيرة بلون تليجرام: الايقونة في دائرة بيضاء و«انضم لقناة
/// التليجرام». تطلع من تحت عند فتح الصفحة، وتنضغط قليلا عند اللمس
class _TelegramFloat extends StatefulWidget {
  final VoidCallback onTap;
  const _TelegramFloat({required this.onTap});

  @override
  State<_TelegramFloat> createState() => _TelegramFloatState();
}

class _TelegramFloatState extends State<_TelegramFloat> {
  static const Color _tg = Color(0xFF29A9EB);
  bool _down = false;

  void _press(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final label = tr('انضم لقناة التليجرام', 'Join our Telegram');
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motionAllowed(context)
          ? const Duration(milliseconds: 700)
          : Duration.zero,
      curve: Motion.emphasized,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - v)),
          child: child,
        ),
      ),
      child: Semantics(
        key: const ValueKey('tg-float'),
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _down ? 0.94 : 1,
            duration: const Duration(milliseconds: 120),
            child: Container(
              height: 40,
              padding: const EdgeInsetsDirectional.fromSTEB(6, 0, 14, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF37B4F0), Color(0xFF1C8FD0)],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                boxShadow: [
                  BoxShadow(
                    color: _tg.withValues(alpha: 0.45),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                    ),
                    child: const Icon(Icons.telegram, color: _tg, size: 26),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    maxLines: 1,
                    style: headText(Colors.white, 12.5, height: 1.2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ثلاث نقاط تنبض اثناء الاختيار
class _Dots extends StatefulWidget {
  final Color color;
  const _Dots({required this.color});

  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (motionAllowed(context)) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Opacity(
                opacity:
                    0.35 +
                    0.65 *
                        (0.5 +
                            0.5 * math.sin((_c.value - i / 3) * 2 * math.pi)),
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
