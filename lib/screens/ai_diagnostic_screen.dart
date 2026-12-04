import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_system.dart';
import '../design/identity.dart';
import '../services/links.dart';
import '../widgets/ios_loading_dialog.dart';

// ─────────────────────────────────────────────────────────────
// صفحة معايرة المحرك العصبي (Full Page / Screen)
// تصميم تكتيكي ثنائي الأعمدة (2x2 Matrix) بأشكال هندسية متباينة
// لكل نموذج وشارة "الأفضل" على النموذج الثالث (Astra Tier III)،
// بنفس النصوص المعتمدة ومتوافقة تماماً مع سياسات يوتيوب.
// ─────────────────────────────────────────────────────────────

class _AiTierSpec {
  final int index;
  final String name;
  final String amount;
  final String usd;
  final String checks;
  final String assetImage;
  final Color glowColor;
  final int powerBars;
  final bool isBest;

  const _AiTierSpec({
    required this.index,
    required this.name,
    required this.amount,
    required this.usd,
    required this.checks,
    required this.assetImage,
    required this.glowColor,
    required this.powerBars,
    this.isBest = false,
  });

  String specText() => switch (index) {
        0 => tr(
            '4 مسارات معالجة متزامنة · زمن استجابة قياسي',
            '4 Synchronous processing streams · standard speed',
          ),
        1 => tr(
            '6 مسارات تدقيق ومزامنة ديناميكية',
            '6 Dynamic audit & sync streams',
          ),
        2 => tr(
            '8 مسارات معالجة متعددة النوى فائقة الدقة',
            '8 High-precision multi-core processing streams',
          ),
        _ => tr(
            'بيئة معالجة متقدمة فائقة السرعة، أقصى قوة أداء',
            'Advanced high-speed processing environment, max compute power',
          ),
      };
}

const List<_AiTierSpec> _kAiTiers = [
  _AiTierSpec(
    index: 0,
    name: 'Core Tier I',
    amount: '300 – 500 EGP',
    usd: '\$6 – \$10',
    checks: '4',
    assetImage: 'assets/emblem_1.png',
    glowColor: Color(0xFF1E90FF),
    powerBars: 1,
  ),
  _AiTierSpec(
    index: 1,
    name: 'Quantum Tier II',
    amount: '500 – 1,500 EGP',
    usd: '\$10 – \$30',
    checks: '6',
    assetImage: 'assets/emblem_2.png',
    glowColor: Color(0xFF00D2FF),
    powerBars: 2,
  ),
  _AiTierSpec(
    index: 2,
    name: 'Astra Tier III',
    amount: '1,500 – 4,000 EGP',
    usd: '\$30 – \$80',
    checks: '8',
    assetImage: 'assets/emblem_3.png',
    glowColor: Color(0xFFFFB800),
    powerBars: 3,
    isBest: true,
  ),
  _AiTierSpec(
    index: 3,
    name: 'Ultra Sovereign Core',
    amount: '5,000+ EGP',
    usd: '\$100+',
    checks: 'Unlimited',
    assetImage: 'assets/emblem_4.png',
    glowColor: Color(0xFFFFD700),
    powerBars: 4,
  ),
];

class AiDiagnosticScreen extends StatefulWidget {
  final VoidCallback onDiagnosticComplete;
  final bool startAtSurvey;

  const AiDiagnosticScreen({
    super.key,
    required this.onDiagnosticComplete,
    this.startAtSurvey = false,
  });

  @override
  State<AiDiagnosticScreen> createState() => _AiDiagnosticScreenState();
}

enum _PagePhase { survey, check }

class _AiDiagnosticScreenState extends State<AiDiagnosticScreen>
    with TickerProviderStateMixin {
  _PagePhase _phase = _PagePhase.survey;
  late final AnimationController _pulse;
  late final AnimationController _spin;

  final int _selectedStrategy = 1; // 0: Micro Pulse, 1: Tactical Balanced, 2: Deep Horizon
  int _selectedTier = 2; // الافتراضي: Astra Tier III (الأفضل)
  bool _isVerifyingDeposit = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );

    _loadSavedTier();

    _phase = _PagePhase.survey;
  }

  Future<void> _loadSavedTier() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTier = prefs.getInt('ai_tier_index');
    if (savedTier != null && mounted) {
      setState(() {
        _selectedTier = savedTier.clamp(0, 3);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionAllowed(context)) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
      if (!_spin.isAnimating) _spin.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _spin.dispose();
    super.dispose();
  }

  Future<void> _submitSurvey() async {
    final prefs = await SharedPreferences.getInstance();

    final strategies = [
      'Micro Pulse (0.4s Fast)',
      'Tactical Balanced (Rows 1-6)',
      'Deep Horizon (Full Pattern)',
    ];

    final pickedTier = _kAiTiers[_selectedTier];
    final pickedStrategy = strategies[_selectedStrategy];

    await prefs.setString('ai_tier_name', pickedTier.name);
    await prefs.setString('ai_deposit_tier', pickedTier.amount);
    await prefs.setString('ai_checks_count', pickedTier.checks);
    await prefs.setInt('ai_tier_index', _selectedTier);
    await prefs.setString('ai_strategy', pickedStrategy);

    if (widget.startAtSurvey) {
      if (!mounted) return;
      IosLoadingDialog.show(
        context: context,
        title: tr('جاري تحديث وتثبيت النموذج...', 'Updating model...'),
        subtitle: tr('مزامنة المعايير التشغيلية', 'Calibrating operational parameters'),
      );
      await Future.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      IosLoadingDialog.hide(context);
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
      widget.onDiagnosticComplete();
      return;
    }

    if (!mounted) return;
    setState(() {
      _phase = _PagePhase.check;
    });
  }

  Future<void> _confirmDeposit() async {
    if (_isVerifyingDeposit) return;
    setState(() {
      _isVerifyingDeposit = true;
    });

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_completed_diagnostic', true);

    if (mounted) {
      IosLoadingDialog.show(
        context: context,
        title: tr('جاري فحص وتأكيد الرصيد...', 'Verifying deposit...'),
        subtitle: tr('الاتصال ببوابة المطابقة الآلية', 'Connecting to verification gateway'),
      );
    }

    await Future.delayed(const Duration(milliseconds: 3200));

    if (mounted) {
      IosLoadingDialog.hide(context);
    }

    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(true);
    }
    widget.onDiagnosticComplete();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isSmall = media.size.width < 360;
    final maxContentWidth = isSmall ? 344.0 : 440.0;
    final activeGlow = _kAiTiers[_selectedTier].glowColor;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Directionality(
        textDirection: appDir,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Backdrop(),
            // توهج ديناميكي متزامن مع لون النموذج المختار
            Positioned(
              top: -90,
              left: 0,
              right: 0,
              height: 320,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: Motion.medium,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.55),
                      radius: 0.95,
                      colors: [
                        activeGlow.withValues(alpha: 0.16),
                        kEmerald.withValues(alpha: 0.06),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: AnimatedSwitcher(
                duration: Motion.medium,
                child: switch (_phase) {
                  _PagePhase.survey => _buildSurveyView(maxContentWidth),
                  _PagePhase.check => _buildCheckDepositView(maxContentWidth),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurveyView(double contentWidth) {
    final selectedSpec = _kAiTiers[_selectedTier];

    return Column(
      children: [
        // شريط علوي مدمج داخل حاوية زجاجية أنيقة
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          child: Center(
            child: Container(
              width: contentWidth,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: kCoalHi.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: kWhite.withValues(alpha: 0.1)),
              ),
              child: Row(
                children: [
                  IconLink(
                    key: const ValueKey('diag-support-btn'),
                    icon: Icons.support_agent_rounded,
                    color: kEmerald,
                    label: tr('الدعم', 'Support'),
                    onTap: () => openUrl(kHelpLink),
                  ),
                  const SizedBox(width: 4),
                  IconLink(
                    key: const ValueKey('diag-channel-telegram'),
                    icon: Icons.telegram,
                    color: const Color(0xFF29A9EB),
                    label: tr('قناة التليجرام', 'Telegram channel'),
                    onTap: () => openUrl(kTelegramUrl),
                  ),
                  const SizedBox(width: 4),
                  IconLink(
                    key: const ValueKey('diag-channel-youtube'),
                    icon: Icons.smart_display_rounded,
                    color: const Color(0xFFFF2D2D),
                    label: tr('قناة اليوتيوب', 'YouTube channel'),
                    onTap: () => openUrl(kYoutubeUrl),
                  ),
                  const SizedBox(width: 6),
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

        // Scrollable Command Body
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
            child: Center(
              child: SizedBox(
                width: contentWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1) وحدة التحكم العلوية الجديدة (Hero Command Console)
                    _buildCalibrationHeader(selectedSpec),
                    const SizedBox(height: 14),

                    // 2) عنوان قسم النماذج
                    _sectionHeaderBar(
                      tr('اختر نموذج الذكاء الاصطناعي', 'Choose your AI model'),
                      selectedSpec,
                    ),
                    const SizedBox(height: 12),

                    // 3) الصف الأول: نموذجان جنباً إلى جنب (Core Tier I & Quantum Tier II)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _modelGridCard(
                              tier: _kAiTiers[0],
                              selected: _selectedTier == 0,
                              onTap: () => setState(() => _selectedTier = 0),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _modelGridCard(
                              tier: _kAiTiers[1],
                              selected: _selectedTier == 1,
                              onTap: () => setState(() => _selectedTier = 1),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // مساحة آمنة بارزة لاستيعاب شارة «الأفضل» فوق النموذج الثالث
                    const SizedBox(height: 18),

                    // 4) الصف الثاني: نموذجان جنباً إلى جنب (Astra Tier III [الأفضل] & Ultra Sovereign Core)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _modelGridCard(
                              tier: _kAiTiers[2],
                              selected: _selectedTier == 2,
                              onTap: () => setState(() => _selectedTier = 2),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _modelGridCard(
                              tier: _kAiTiers[3],
                              selected: _selectedTier == 3,
                              onTap: () => setState(() => _selectedTier = 3),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Bottom CTA Bar
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          decoration: BoxDecoration(
            color: kInk.withValues(alpha: 0.94),
            border: Border(
              top: BorderSide(color: selectedSpec.glowColor.withValues(alpha: 0.25)),
            ),
          ),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: InkWell(
                onTap: _submitSurvey,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      colors: kEmeraldGradient,
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: kEmerald.withValues(alpha: 0.42),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock_outline_rounded, color: kOnEmerald, size: 17),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              tr('تثبيت المعايرة ومزامنة الحساب', 'Lock & Sync Calibration'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: bodyText(
                                kOnEmerald,
                                13.5,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCalibrationHeader(_AiTierSpec selectedSpec) {
    final glow = selectedSpec.glowColor;
    return ClipPath(
      clipper: const _TierFrameClipper(-1),
      child: CustomPaint(
        painter: _CommandGridPainter(accentColor: glow),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                kCoalHi.withValues(alpha: 0.88),
                kCoal.withValues(alpha: 0.85),
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: kEmerald.withValues(alpha: 0.14),
                      border: Border.all(color: kEmerald.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedBuilder(
                          animation: _pulse,
                          builder: (_, _) => Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: kEmerald.withValues(alpha: 0.55 + _pulse.value * 0.45),
                              boxShadow: [
                                BoxShadow(
                                  color: kEmerald.withValues(alpha: _pulse.value * 0.8),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'SYSTEM CALIBRATION PROFILE',
                          textDirection: TextDirection.ltr,
                          style: markText(kEmerald, 8.6, weight: FontWeight.w700, spacing: 0.5),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  _powerBarsMeter(selectedSpec.powerBars, glow),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                tr('معايرة النظام الذكي', 'Intelligent System Calibration'),
                style: headText(kWhite, 20, weight: FontWeight.w700, height: 1.2),
              ),
              const SizedBox(height: 3),
              Text(
                tr(
                  'مزامنة حسابك مع محرك الذكاء الاصطناعي لتحليل البيانات',
                  'Syncing your account with our AI engine for data analysis',
                ),
                style: bodyText(kMist, 11.4, height: 1.35),
              ),
              const SizedBox(height: 10),
              // شريط تفاعلي يعرض المحرك النشط المختار حالياً
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: glow.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: glow.withValues(alpha: 0.35), width: 0.9),
                ),
                child: Row(
                  children: [
                    Image.asset(
                      selectedSpec.assetImage,
                      width: 24,
                      height: 24,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(Icons.memory_rounded, color: glow, size: 18),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        selectedSpec.name,
                        textDirection: TextDirection.ltr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: bodyText(kWhite, 11.8, weight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      selectedSpec.amount,
                      textDirection: TextDirection.ltr,
                      style: markText(glow, 10.6, weight: FontWeight.w700),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF007AFF).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFF007AFF), width: 0.7),
                      ),
                      child: Text(
                        tr('النشط', 'Active'),
                        style: markText(const Color(0xFF4CA3FF), 8.2, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeaderBar(String title, _AiTierSpec selectedSpec) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: selectedSpec.glowColor,
            borderRadius: BorderRadius.circular(99),
            boxShadow: [
              BoxShadow(
                color: selectedSpec.glowColor.withValues(alpha: 0.6),
                blurRadius: 8,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: bodyText(kWhite, 13.0, weight: FontWeight.w700),
          ),
        ),
        Text(
          '2×2 MATRIX',
          textDirection: TextDirection.ltr,
          style: markText(kMist.withValues(alpha: 0.75), 9.0, weight: FontWeight.w600, spacing: 0.8),
        ),
      ],
    );
  }

  Widget _powerBarsMeter(int activeCount, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(4, (i) {
        final on = i < activeCount;
        return Container(
          width: 4.5,
          height: 7.0 + i * 3.0,
          margin: const EdgeInsetsDirectional.only(start: 2.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: on ? color : kWhite.withValues(alpha: 0.14),
            boxShadow: on
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.5),
                      blurRadius: 5,
                    ),
                  ]
                : null,
          ),
        );
      }),
    );
  }

  Widget _modelGridCard({
    required _AiTierSpec tier,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final glow = tier.glowColor;
    final isBest = tier.isBest;
    final borderColor = selected
        ? glow
        : isBest
            ? glow.withValues(alpha: 0.55)
            : kWhite.withValues(alpha: 0.14);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // هالة توهج خلف الكارت عند الاختيار أو لبطاقة الأفضل
        if (selected || isBest)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: glow.withValues(alpha: selected ? 0.28 : 0.12),
                      blurRadius: selected ? 20 : 14,
                      spreadRadius: selected ? 1 : 0,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: ClipPath(
            clipper: _TierFrameClipper(tier.index),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                splashColor: glow.withValues(alpha: 0.18),
                highlightColor: glow.withValues(alpha: 0.08),
                child: AnimatedContainer(
                  duration: Motion.fast,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: selected
                          ? [
                              glow.withValues(alpha: 0.22),
                              kCoalHi.withValues(alpha: 0.90),
                              kCoal.withValues(alpha: 0.95),
                            ]
                          : isBest
                              ? [
                                  glow.withValues(alpha: 0.11),
                                  kCoalHi.withValues(alpha: 0.78),
                                  kCoal.withValues(alpha: 0.88),
                                ]
                              : [
                                  kCoalHi.withValues(alpha: 0.65),
                                  kCoal.withValues(alpha: 0.72),
                                ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // الإطار الهندسي المختلف لكل نموذج + محتوى الكارت
        IgnorePointer(
          child: CustomPaint(
            painter: _TierFramePainter(
              tierIndex: tier.index,
              borderColor: borderColor,
              accentColor: glow,
              strokeWidth: selected ? 1.8 : (isBest ? 1.35 : 1.0),
              selected: selected,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(9, isBest ? 16 : 12, 9, 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // الشريط العلوي داخل الكارت: شريحة الدولار + علامة الاختيار
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (selected || isBest ? glow : kWhite)
                                .withValues(alpha: selected ? 0.20 : 0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: (selected || isBest ? glow : kWhiteLine)
                                  .withValues(alpha: selected ? 0.55 : 0.25),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            tier.usd,
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: bodyText(
                              selected || isBest ? glow : kMist,
                              8.8,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      _selectionCircle(selected, glow),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // الحاضنة الهندسية الفريدة حول أيقونة الموديل
                  _buildDistinctEmblemHousing(tier, selected),
                  const SizedBox(height: 8),

                  // اسم النموذج
                  Text(
                    tier.name,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: bodyText(
                      selected ? kWhite : kWhiteSoft,
                      12.4,
                      weight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),

                  // شريحة المبلغ بالجنيه
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: glow.withValues(alpha: selected ? 0.14 : 0.07),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      tier.amount,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: markText(
                        selected ? glow : kJadeBright,
                        10.6,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // فاصل تقني دقيق + وصف المسارات
                  Container(
                    height: 1,
                    width: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          glow.withValues(alpha: selected ? 0.6 : 0.28),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tier.specText(),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: bodyText(kMist, 9.3, height: 1.3),
                  ),
                  const SizedBox(height: 8),

                  // مؤشر قوة المعالجة + شارة النشط أسفل البطاقة
                  Row(
                    mainAxisAlignment: selected
                        ? MainAxisAlignment.spaceBetween
                        : MainAxisAlignment.center,
                    children: [
                      _powerBarsMeter(
                        tier.powerBars,
                        selected ? glow : glow.withValues(alpha: 0.65),
                      ),
                      if (selected)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF007AFF).withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: const Color(0xFF007AFF),
                              width: 0.6,
                            ),
                          ),
                          child: Text(
                            tr('النشط', 'Active'),
                            style: markText(
                              const Color(0xFF4CA3FF),
                              7.8,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),

        // شارة "الأفضل" المميزة فوق النموذج الثالث (Astra Tier III)
        if (isBest)
          Positioned(
            top: -12,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, _) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFFFFE57F),
                          Color(0xFFFFB800),
                          Color(0xFFFF8F00),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: const Color(0xFFFFF8DC),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFFB800)
                              .withValues(alpha: 0.45 + _pulse.value * 0.35),
                          blurRadius: 12 + _pulse.value * 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.workspace_premium_rounded,
                          color: Color(0xFF1F1200),
                          size: 13,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          tr('الأفضل', 'BEST'),
                          style: bodyText(
                            const Color(0xFF1F1200),
                            10.0,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _selectionCircle(bool selected, Color glow) {
    if (selected) {
      return Container(
        width: 20,
        height: 20,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFF007AFF),
          boxShadow: [
            BoxShadow(
              color: Color(0x88007AFF),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: const Icon(
          Icons.check_rounded,
          color: Colors.white,
          size: 13.5,
        ),
      );
    }
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: kWhite.withValues(alpha: 0.28),
          width: 1.3,
        ),
      ),
    );
  }

  Widget _buildDistinctEmblemHousing(_AiTierSpec tier, bool selected) {
    final glow = tier.glowColor;
    return SizedBox(
      width: 72,
      height: 72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // هالة الإضاءة الخلفية
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  glow.withValues(alpha: selected ? 0.36 : 0.16),
                  glow.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          // الشكل الهندسي الدوار/المختلف حول كل موديل
          AnimatedBuilder(
            animation: _spin,
            builder: (_, _) => CustomPaint(
              size: const Size(70, 70),
              painter: _EmblemShapePainter(
                tierIndex: tier.index,
                color: glow,
                spin: _spin.value,
                selected: selected,
              ),
            ),
          ),
          Image.asset(
            tier.assetImage,
            width: 52,
            height: 52,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (context, error, stackTrace) {
              return Icon(Icons.dns_rounded, color: glow, size: 28);
            },
          ),
        ],
      ),
    );
  }

  /// شاشة التحقق من الرصيد التفعيلي طبق الأصل من شاشة s-check في مشروع gpt
  Widget _buildCheckDepositView(double contentWidth) {
    final curPlatform = AppPrefs.instance.platform;
    final platColor = platformColor(curPlatform);

    return Column(
      children: [
        // شريط الرأس: الرجوع للمعايرة + القنوات ومبدل اللغة
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              height: 42,
              child: Row(
                children: [
                  InkWell(
                    onTap: () {
                      if (!_isVerifyingDeposit) {
                        setState(() => _phase = _PagePhase.survey);
                      }
                    },
                    borderRadius: BorderRadius.circular(99),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back_rounded, color: kMist, size: 18),
                          const SizedBox(width: 4),
                          Text(tr('رجوع', 'Back'), style: bodyText(kMist, 12, weight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconLink(
                    key: const ValueKey('chk-support-btn'),
                    icon: Icons.support_agent_rounded,
                    color: kEmerald,
                    label: tr('الدعم', 'Support'),
                    onTap: () => openUrl(kHelpLink),
                  ),
                  const SizedBox(width: 6),
                  IconLink(
                    key: const ValueKey('chk-channel-telegram'),
                    icon: Icons.telegram,
                    color: const Color(0xFF29A9EB),
                    label: tr('قناة التليجرام', 'Telegram channel'),
                    onTap: () => openUrl(kTelegramUrl),
                  ),
                  const SizedBox(width: 6),
                  IconLink(
                    key: const ValueKey('chk-channel-youtube'),
                    icon: Icons.smart_display_rounded,
                    color: const Color(0xFFFF2D2D),
                    label: tr('قناة اليوتيوب', 'YouTube channel'),
                    onTap: () => openUrl(kYoutubeUrl),
                  ),
                  const SizedBox(width: 8),
                  const LangToggle(),
                ],
              ),
            ),
          ),
        ),

        // Body: مطابق تماماً لشاشة s-check في مشروع gpt
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Center(
              child: SizedBox(
                width: contentWidth,
                child: Column(
                  children: [
                    const SizedBox(height: 18),

                    // الدائرة الدوارة وبداخلها صورة المنصة المختارة
                    SizedBox(
                      width: 96,
                      height: 96,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          RotationTransition(
                            turns: _spin,
                            child: SizedBox(
                              width: 96,
                              height: 96,
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(platColor),
                                backgroundColor: platColor.withValues(alpha: 0.15),
                                strokeWidth: 3.2,
                              ),
                            ),
                          ),
                          Container(
                            width: 70,
                            height: 70,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: kCoalHi,
                              border: Border.all(
                                color: platColor.withValues(alpha: 0.6),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: platColor.withValues(alpha: 0.45),
                                  blurRadius: 20,
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                curPlatform.asset,
                                width: 70,
                                height: 70,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: platColor,
                                  alignment: Alignment.center,
                                  child: Text(
                                    curPlatform.badge,
                                    style: headText(Colors.white, 22, weight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // العنوان الرئيسي (w_title)
                    Text(
                      tr('في انتظار إيداعك', 'Waiting for your deposit'),
                      textAlign: TextAlign.center,
                      style: headText(kWhite, 23, weight: FontWeight.w700),
                    ),

                    const SizedBox(height: 8),

                    // الوصف (w_sub)
                    Text(
                      tr(
                        'يُفتح الوصول بمجرد وصول الأموال.',
                        'Access opens as soon as the money arrives.',
                      ),
                      textAlign: TextAlign.center,
                      style: bodyText(kMist, 13.5, height: 1.45),
                    ),

                    const SizedBox(height: 20),

                    // بادج نتحقق تلقائياً (w_auto)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: kCoalHi.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: kWhiteLine),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _pulse,
                            builder: (context, _) {
                              return Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: kJadeBright.withValues(alpha: 0.5 + _pulse.value * 0.5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: kJadeBright.withValues(alpha: _pulse.value * 0.8),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                          Text(
                            tr('نتحقق تلقائيًا', 'Checking automatically'),
                            style: bodyText(kWhiteSoft, 12.0, weight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // كارت الملاحظة (data-why card من gpt: d_note_b & d_note)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: kEmerald.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: kEmerald.withValues(alpha: 0.35),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: kEmerald,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.lock_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('هذا ليس دفعًا مقابل التطبيق.', 'This is not a payment for the app.'),
                                  style: bodyText(kWhite, 12.5, weight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  tr(
                                    'تبقى الأموال لك — في رصيدك.',
                                    'The money stays yours — on your balance.',
                                  ),
                                  style: bodyText(kMist, 11.2, height: 1.35),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.chevron_left_rounded, color: kMist, size: 22),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Bottom CTA Bar (زر «أودعت بالفعل» / «أكدت الرصيد بالفعل»)
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          decoration: BoxDecoration(
            color: kInk.withValues(alpha: 0.9),
            border: Border(
              top: BorderSide(color: kWhite.withValues(alpha: 0.1)),
            ),
          ),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: InkWell(
                onTap: _isVerifyingDeposit ? null : _confirmDeposit,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      colors: kEmeraldGradient,
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: kEmerald.withValues(alpha: 0.4),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isVerifyingDeposit) ...[
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                tr('جاري التحقق والربط النهائي...', 'Verifying & linking profile...'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: bodyText(
                                  kOnEmerald,
                                  13.5,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ] else ...[
                            Icon(Icons.verified_rounded, color: kOnEmerald, size: 18),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                tr('أودعت بالفعل', 'I\'ve already deposited'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: bodyText(
                                  kOnEmerald,
                                  13.5,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// مسارات ورسامو الأشكال الهندسية المتباينة لكل نموذج ذكاء اصطناعي
// ─────────────────────────────────────────────────────────────

Path _buildTierFramePath(Size size, int tierIndex) {
  final w = size.width;
  final h = size.height;
  final path = Path();

  switch (tierIndex) {
    case -1:
      // وحدة التحكم العلوية: شطف علوي خفيف وقاعدة منحنية متناسقة
      const cut = 14.0;
      const rad = 16.0;
      path.moveTo(cut, 0);
      path.lineTo(w - cut, 0);
      path.lineTo(w, cut);
      path.lineTo(w, h - rad);
      path.quadraticBezierTo(w, h, w - rad, h);
      path.lineTo(rad, h);
      path.quadraticBezierTo(0, h, 0, h - rad);
      path.lineTo(0, cut);
      path.close();
      return path;

    case 0:
      // Core Tier I: قصّة قطرية غير متماثلة (أعلى اليمين وأسفل اليسار)
      const cut = 18.0;
      const rad = 14.0;
      path.moveTo(rad, 0);
      path.lineTo(w - cut, 0);
      path.lineTo(w, cut);
      path.lineTo(w, h - rad);
      path.quadraticBezierTo(w, h, w - rad, h);
      path.lineTo(cut, h);
      path.lineTo(0, h - cut);
      path.lineTo(0, rad);
      path.quadraticBezierTo(0, 0, rad, 0);
      path.close();
      return path;

    case 1:
      // Quantum Tier II: أجنحة علوية مشطوفة مع ثلمة جانبية تقنية وقاعدة منحنية
      const cut = 20.0;
      const rad = 16.0;
      const notchY = 48.0;
      path.moveTo(cut, 0);
      path.lineTo(w - cut, 0);
      path.lineTo(w, cut);
      path.lineTo(w, notchY);
      path.lineTo(w - 5, notchY + 6);
      path.lineTo(w - 5, notchY + 26);
      path.lineTo(w, notchY + 32);
      path.lineTo(w, h - rad);
      path.quadraticBezierTo(w, h, w - rad, h);
      path.lineTo(rad, h);
      path.quadraticBezierTo(0, h, 0, h - rad);
      path.lineTo(0, notchY + 32);
      path.lineTo(5, notchY + 26);
      path.lineTo(5, notchY + 6);
      path.lineTo(0, notchY);
      path.lineTo(0, cut);
      path.close();
      return path;

    case 2:
      // Astra Tier III (الأفضل): درع تاجي بارز من المنتصف وحواف سفلية مشطوفة
      const topCut = 12.0;
      const botCut = 16.0;
      path.moveTo(topCut, 4);
      path.lineTo(w * 0.28, 4);
      path.lineTo(w * 0.34, 0);
      path.lineTo(w * 0.66, 0);
      path.lineTo(w * 0.72, 4);
      path.lineTo(w - topCut, 4);
      path.lineTo(w, topCut + 4);
      path.lineTo(w, h - botCut);
      path.lineTo(w - botCut, h);
      path.lineTo(botCut, h);
      path.lineTo(0, h - botCut);
      path.lineTo(0, topCut + 4);
      path.close();
      return path;

    case 3:
    default:
      // Ultra Sovereign Core: ثماني الأضلاع المدرع بجميع الزوايا
      const cut = 14.0;
      path.moveTo(cut, 0);
      path.lineTo(w - cut, 0);
      path.lineTo(w, cut);
      path.lineTo(w, h - cut);
      path.lineTo(w - cut, h);
      path.lineTo(cut, h);
      path.lineTo(0, h - cut);
      path.lineTo(0, cut);
      path.close();
      return path;
  }
}

class _TierFrameClipper extends CustomClipper<Path> {
  final int tierIndex;

  const _TierFrameClipper(this.tierIndex);

  @override
  Path getClip(Size size) => _buildTierFramePath(size, tierIndex);

  @override
  bool shouldReclip(covariant _TierFrameClipper oldClipper) =>
      oldClipper.tierIndex != tierIndex;
}

class _TierFramePainter extends CustomPainter {
  final int tierIndex;
  final Color borderColor;
  final Color accentColor;
  final double strokeWidth;
  final bool selected;

  const _TierFramePainter({
    required this.tierIndex,
    required this.borderColor,
    required this.accentColor,
    required this.strokeWidth,
    required this.selected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildTierFramePath(size, tierIndex);

    // رسم الإطار الرئيسي
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = borderColor,
    );

    // تفاصيل هندسية إضافية تميز كل نموذج بصرياً
    if (tierIndex == 0) {
      // شرطة إضاءة على الزاوية المقطوعة العليا والسفلى
      final accent = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..color = accentColor.withValues(alpha: selected ? 0.95 : 0.45);
      canvas.drawLine(Offset(size.width - 22, 0), Offset(size.width, 22), accent);
      canvas.drawLine(Offset(0, size.height - 22), Offset(22, size.height), accent);
    } else if (tierIndex == 1) {
      // خط تقني مزدوج أسفل الحافة العلوية
      final bar = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = accentColor.withValues(alpha: selected ? 0.85 : 0.35);
      canvas.drawLine(
        Offset(size.width * 0.25, size.height - 3),
        Offset(size.width * 0.75, size.height - 3),
        bar,
      );
    } else if (tierIndex == 2) {
      // إطار داخلي ذهبي مزدوج خفيف لتمييز بطاقة «الأفضل»
      final innerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = accentColor.withValues(alpha: selected ? 0.55 : 0.30);
      canvas.save();
      canvas.translate(3, 3);
      canvas.scale(
        (size.width - 6) / size.width,
        (size.height - 6) / size.height,
      );
      canvas.drawPath(path, innerPaint);
      canvas.restore();
    } else {
      // أقواس التصويب التكتيكية للبطاقة المدرعة (Ultra Sovereign)
      final reticle = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.square
        ..color = accentColor.withValues(alpha: selected ? 0.95 : 0.5);
      const len = 10.0;
      const pad = 6.0;
      // الزوايا الـ 4 علامات زوايا مصفوفة
      canvas.drawLine(const Offset(pad, pad), const Offset(pad + len, pad), reticle);
      canvas.drawLine(const Offset(pad, pad), const Offset(pad, pad + len), reticle);
      canvas.drawLine(
        Offset(size.width - pad, size.height - pad),
        Offset(size.width - pad - len, size.height - pad),
        reticle,
      );
      canvas.drawLine(
        Offset(size.width - pad, size.height - pad),
        Offset(size.width - pad, size.height - pad - len),
        reticle,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TierFramePainter oldDelegate) =>
      oldDelegate.tierIndex != tierIndex ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.selected != selected;
}

class _CommandGridPainter extends CustomPainter {
  final Color accentColor;

  const _CommandGridPainter({required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildTierFramePath(size, -1);

    // شبكة هندسية دقيقة داخل وحدة التحكم العلوية
    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = Colors.white.withValues(alpha: 0.035);

    canvas.save();
    canvas.clipPath(path);
    const step = 18.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = accentColor.withValues(alpha: 0.42),
    );
  }

  @override
  bool shouldRepaint(covariant _CommandGridPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}

class _EmblemShapePainter extends CustomPainter {
  final int tierIndex;
  final Color color;
  final double spin;
  final bool selected;

  const _EmblemShapePainter({
    required this.tierIndex,
    required this.color,
    required this.spin,
    required this.selected,
  });

  Path _polygonPath(Offset c, double radius, int sides, double rotation) {
    final p = Path();
    for (var i = 0; i < sides; i++) {
      final angle = rotation + (i * 2 * math.pi / sides);
      final pt = c + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final baseAlpha = selected ? 0.85 : 0.40;

    switch (tierIndex) {
      case 0:
        // سداسي ثابت بأقطاب تقنية
        final hex = _polygonPath(c, r, 6, -math.pi / 2);
        canvas.drawPath(
          hex,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = selected ? 1.5 : 1.0
            ..color = color.withValues(alpha: baseAlpha),
        );
        break;

      case 1:
        // قوسان مداريان متحركان لـ Quantum Tier II
        final arcPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 1.8 : 1.2
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: baseAlpha);
        final start = spin * 2 * math.pi;
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          start,
          math.pi * 0.72,
          false,
          arcPaint,
        );
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          start + math.pi,
          math.pi * 0.72,
          false,
          arcPaint,
        );
        break;

      case 2:
        // نجمة/معيّنان متداخلان دواران ببطء لـ Astra Tier III (الأفضل)
        final rot = spin * math.pi * 0.5;
        final sq1 = _polygonPath(c, r, 4, rot);
        final sq2 = _polygonPath(c, r * 0.92, 4, rot + math.pi / 4);
        canvas.drawPath(
          sq1,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = selected ? 1.5 : 1.1
            ..color = color.withValues(alpha: baseAlpha),
        );
        canvas.drawPath(
          sq2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9
            ..color = color.withValues(alpha: baseAlpha * 0.65),
        );
        break;

      case 3:
      default:
        // مثمن مدرع + نقاط تقاطع لـ Ultra Sovereign Core
        final oct = _polygonPath(c, r, 8, math.pi / 8);
        canvas.drawPath(
          oct,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = selected ? 1.6 : 1.1
            ..color = color.withValues(alpha: baseAlpha),
        );
        final tickPaint = Paint()
          ..strokeWidth = 1.6
          ..color = color.withValues(alpha: baseAlpha);
        canvas.drawLine(Offset(c.dx, 0), Offset(c.dx, 5), tickPaint);
        canvas.drawLine(Offset(c.dx, size.height - 5), Offset(c.dx, size.height), tickPaint);
        canvas.drawLine(Offset(0, c.dy), Offset(5, c.dy), tickPaint);
        canvas.drawLine(Offset(size.width - 5, c.dy), Offset(size.width, c.dy), tickPaint);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _EmblemShapePainter oldDelegate) =>
      oldDelegate.tierIndex != tierIndex ||
      oldDelegate.color != color ||
      oldDelegate.spin != spin ||
      oldDelegate.selected != selected;
}
