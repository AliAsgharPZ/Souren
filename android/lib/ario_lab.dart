import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/physics.dart';
import 'lucide.dart';
import 'scroll_header.dart';
import 'popup_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'data/ario_lab.dart';
import 'data/store.dart';
import 'answer_celebration.dart';

class _ArioSheetSpringCurve extends Curve {
  final SpringDescription spring;
  final double durationSeconds;
  const _ArioSheetSpringCurve(this.spring, this.durationSeconds);

  @override
  double transformInternal(double t) =>
      SpringSimulation(spring, 0, 1, 0).x(t * durationSeconds);
}

const _arioSheetEnterCurve = _ArioSheetSpringCurve(
  SpringDescription(mass: 1, stiffness: 157.9, damping: 17.6),
  0.62,
);
const _arioSheetExitCurve = _ArioSheetSpringCurve(
  SpringDescription(mass: 1, stiffness: 157.9, damping: 21.4),
  0.52,
);

Widget _arioLabHeader(String title, Color color) => SizedBox(
  height: 56,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(children: [
      Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w700))),
      ArioLabBackAction(color: color),
    ]),
  ),
);

double _radius90(double maximumRadius) => maximumRadius * 0.9;

typedef ArioLabRatedCallback = Future<void> Function(String wordId, ArioReviewRating rating);

class ArioLabBackAction extends StatefulWidget {
  final Color color;
  const ArioLabBackAction({super.key, required this.color});

  @override
  State<ArioLabBackAction> createState() => _ArioLabBackActionState();
}

class _ArioLabBackActionState extends State<ArioLabBackAction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scale = AnimationController(
    vsync: this,
    lowerBound: .92,
    upperBound: 1.02,
    value: 1,
  );

  void _springTo(double target) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _scale.value = 1;
      return;
    }
    _scale.animateWith(SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 1755, damping: 72),
      _scale.value,
      target,
      _scale.velocity,
    ));
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _springTo(.975),
    onTapUp: (_) => _springTo(1),
    onTapCancel: () => _springTo(1),
    onTap: () => Navigator.of(context).maybePop(),
    child: Semantics(
      button: true,
      label: 'بازگشت',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: AnimatedBuilder(
          animation: _scale,
          builder: (context, child) => Transform.scale(
            scale: MediaQuery.maybeOf(context)?.disableAnimations ?? false
                ? 1
                : _scale.value,
            child: child,
          ),
          child: Icon(LucideIcons.arrowLeft, color: widget.color, size: 24),
        ),
      ),
    ),
  );
}

class ArioWordAudioButton extends StatelessWidget {
  final String wordId;
  final bool enabled;
  final Color color;
  final double size;

  const ArioWordAudioButton({
    super.key,
    required this.wordId,
    required this.enabled,
    required this.color,
    this.size = 21,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'پخش تلفظ واژه',
    onPressed: enabled && SettingsStore.current.soundEnabled
        ? () async {
            await SharedFiles.playWordAudio(wordId);
          }
        : null,
    icon: Icon(LucideIcons.volume2, color: enabled && SettingsStore.current.soundEnabled ? color : color.withValues(alpha: .35), size: size),
    visualDensity: VisualDensity.compact,
    padding: const EdgeInsets.all(6),
    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
  );
}

class ArioLabQuizPage extends StatefulWidget {
  final List<Entry> entries;
  final String title;
  final bool mixedChallenge;
  final bool soundEnabled;
  final void Function(Entry entry, bool correct) onAnswered;
  final Future<void> Function(int answers, int correct, bool mixed) onFinished;
  final Color backgroundColor, cardColor, pillColor, textColor, mutedColor, selectedColor, accentColor, dividerColor;
  const ArioLabQuizPage({super.key, required this.entries, required this.title, this.mixedChallenge = false, this.soundEnabled = true, required this.onAnswered, required this.onFinished, required this.backgroundColor, required this.cardColor, required this.pillColor, required this.textColor, required this.mutedColor, required this.selectedColor, required this.accentColor, required this.dividerColor});
  @override
  State<ArioLabQuizPage> createState() => _ArioLabQuizPageState();
}

class _ArioLabQuestion {
  final Entry entry;
  final String instruction, prompt, answer;
  final List<String> options;
  final bool listening;
  const _ArioLabQuestion(this.entry, this.instruction, this.prompt, this.answer, this.options, {this.listening = false});
}

class _ArioLabQuizPageState extends State<ArioLabQuizPage> {
  int _mode = 0, _index = 0, _correct = 0, _streak = 0;
  bool _started = false, _finished = false, _reported = false;
  String? _selected;
  List<_ArioLabQuestion> _questions = [];

  List<String>? _listeningChoices(String word) {
    final value = word.trim();
    if (value.isEmpty || !'\u0633\u062b\u0635'.contains(value[0])) return null;
    return ['س', 'ث', 'ص']
        .map((letter) => '$letter${value.substring(1)}')
        .toList(growable: false);
  }

  Future<void> _playQuestionAudio() async {
    if (!widget.soundEnabled || _questions.isEmpty) return;
    final question = _questions[_index];
    if (question.listening) await SharedFiles.playWordAudio(question.entry.ar);
  }

  void _start() {
    final pool = widget.entries
        .where((entry) =>
            entry.hasFa && (_mode != 3 || _listeningChoices(entry.ar) != null))
        .toList()
      ..shuffle(math.Random());
    if (!SettingsStore.current.soundEnabled && _mode == 3) return;
    if (pool.isEmpty || (_mode != 3 && pool.length < 2)) return;
    final random = math.Random();
    final count = math.min(widget.mixedChallenge ? 12 : 10, pool.length);
    final questions = <_ArioLabQuestion>[];
    for (var i = 0; i < count; i++) {
      var kind = widget.mixedChallenge ? i % 3 : (_mode == 2 ? i % 2 : _mode);
      final entry = pool[i];
      if (kind == 3) {
        final options = _listeningChoices(entry.ar)!..shuffle(random);
        questions.add(_ArioLabQuestion(
          entry,
          'واژه را گوش کن و املای درست را انتخاب کن',
          '',
          entry.ar,
          options,
          listening: true,
        ));
        continue;
      }
      if (kind == 2 && entry.concept.trim().isEmpty) kind = 1;
      final arabicAnswers = kind != 0;
      final instruction = kind == 0
          ? 'برابر فارسی این واژه را انتخاب کن'
          : kind == 1
              ? 'این معنی به کدام واژهٔ عربی مربوط است؟'
              : 'این تعریف به کدام واژه مربوط است؟';
      final prompt = kind == 0 ? entry.ar : kind == 1 ? entry.fa.first : entry.concept.trim();
      final answer = arabicAnswers ? entry.ar : entry.fa.first;
      final choices = <String>{answer};
      final distractors = pool.where((e) => e.ar != entry.ar).toList()..shuffle(random);
      for (final other in distractors) {
        choices.add(arabicAnswers ? other.ar : other.fa.first);
        if (choices.length == 4) break;
      }
      final options = choices.toList()..shuffle(random);
      questions.add(_ArioLabQuestion(entry, instruction, prompt, answer, options));
    }
    setState(() {
      _questions = questions;
      _started = true;
      _finished = false;
      _reported = false;
      _index = 0;
      _correct = 0;
      _streak = 0;
      _selected = null;
    });
    if (_mode == 3) unawaited(_playQuestionAudio());
  }

  void _answer(String choice) {
    if (_selected != null || _finished) return;
    final question = _questions[_index];
    final correct = choice == question.answer;
    setState(() {
      _selected = choice;
      if (correct) {
        _correct++;
        _streak++;
      } else {
        _streak = 0;
      }
    });
    widget.onAnswered(question.entry, correct);
  }

  Future<void> _next() async {
    if (_selected == null) return;
    if (_index + 1 < _questions.length) {
      setState(() { _index++; _selected = null; });
      if (_questions[_index].listening) unawaited(_playQuestionAudio());
      return;
    }
    setState(() => _finished = true);
    if (!_reported) {
      _reported = true;
      await widget.onFinished(_questions.length, _correct, widget.mixedChallenge);
    }
  }

  Widget _panel(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(25.2)),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final poolCount = widget.entries
        .where((entry) => entry.hasFa && (_mode != 3 || _listeningChoices(entry.ar) != null))
        .length;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ScrollCollapsingHeader(safeArea: true, header: _arioLabHeader(widget.title, widget.textColor), body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              if (!_started)
                _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.mixedChallenge ? 'آزمون چندمهارته' : 'تمرین مستقل واژگان', style: TextStyle(color: widget.textColor, fontSize: 19, fontWeight: FontWeight.w800)),
                  if (!widget.mixedChallenge) ...[
                    const SizedBox(height: 18),
                    Text('شیوهٔ تمرین', style: TextStyle(color: widget.textColor, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 9),
                    Wrap(spacing: 7, runSpacing: 7, children: [
                      _modeChip(0, 'عربی به فارسی'),
                      _modeChip(1, 'فارسی به عربی'),
                      _modeChip(2, 'دوطرفه'),
                      _modeChip(3, 'شنیداری'),
                    ]),
                  ],
                  const SizedBox(height: 16),
                  Text('$poolCount واژهٔ دارای معنی در دسترس است.', style: TextStyle(color: widget.mutedColor, fontSize: 12)),
                ]))
              else if (_finished)
                _panel(Column(children: [
                  Icon(Icons.assessment_outlined, size: 38, color: widget.selectedColor),
                  const SizedBox(height: 12),
                  Text('نتیجهٔ دور', style: TextStyle(color: widget.textColor, fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text('$_correct از ${_questions.length} پاسخ درست', style: TextStyle(color: widget.selectedColor, fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text('دقت ${(_correct * 100 / _questions.length).round()}٪', style: TextStyle(color: widget.mutedColor)),
                  const SizedBox(height: 12),
                  Text(widget.mixedChallenge ? 'بهترین درصد آزمون ترکیبی در گزارش آزمایشگاه ذخیره می‌شود.' : 'واژه‌هایی که اشتباه پاسخ دادی به صف مرور هوشمند اضافه شدند.', textAlign: TextAlign.center, style: TextStyle(color: widget.mutedColor, height: 1.7)),
                ]))
              else ...[
                Row(children: [
                  Expanded(child: Text('پرسش ${_index + 1} از ${_questions.length}', style: TextStyle(color: widget.mutedColor, fontWeight: FontWeight.w700))),
                  Text('درست: $_correct', style: TextStyle(color: widget.selectedColor, fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 9),
                ClipRRect(borderRadius: BorderRadius.circular(_radius90(3.5)), child: LinearProgressIndicator(value: (_index + (_selected == null ? 0 : 1)) / _questions.length, minHeight: 7, backgroundColor: widget.dividerColor, color: widget.selectedColor)),
                const SizedBox(height: 16),
                AnswerCelebration(
                  trigger: _selected == _questions[_index].answer ? _index + 1 : 0,
                  streak: _streak,
                  accent: widget.accentColor, secondary: widget.selectedColor,
                  foreground: widget.textColor, surface: widget.backgroundColor,
                  child: _panel(Column(children: [
                  Text(_questions[_index].instruction, textAlign: TextAlign.center, style: TextStyle(color: widget.mutedColor, fontSize: 13)),
                  const SizedBox(height: 16),
                  if (_questions[_index].listening) ...[
                    Text('برای شنیدن دوباره، دکمهٔ بلندگو را لمس کن', textAlign: TextAlign.center, style: TextStyle(color: widget.mutedColor, fontSize: 12)),
                    const SizedBox(height: 8),
                    ArioWordAudioButton(wordId: _questions[_index].entry.ar, enabled: widget.soundEnabled, color: widget.selectedColor, size: 30),
                  ] else
                    Text(_questions[_index].prompt, textAlign: TextAlign.center, style: TextStyle(color: widget.textColor, fontSize: _questions[_index].prompt.length > 55 ? 20 : 28, fontWeight: FontWeight.w800, height: 1.8)),
                ]))),
                const SizedBox(height: 13),
                for (final option in _questions[_index].options)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      onPressed: _selected == null ? () => _answer(option) : null,
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerRight,
                        foregroundColor: widget.textColor,
                        disabledForegroundColor: widget.textColor,
                        side: BorderSide(color: _selected == option ? (_selected == _questions[_index].answer ? widget.selectedColor : widget.accentColor) : widget.dividerColor),
                        backgroundColor: _selected == option ? (_selected == _questions[_index].answer ? widget.selectedColor.withValues(alpha: .12) : widget.accentColor.withValues(alpha: .12)) : widget.cardColor,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                      child: Row(children: [
                        Expanded(child: Text(option, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                        if (_selected != null && option == _questions[_index].answer) Icon(Icons.check_circle_outline, color: widget.selectedColor, size: 19),
                        if (_selected == option && option != _questions[_index].answer) Icon(Icons.cancel_outlined, color: widget.accentColor, size: 19),
                      ]),
                    ),
                  ),
                if (_selected != null) ...[
                  const SizedBox(height: 4),
                  Text(_selected == _questions[_index].answer ? 'پاسخ درست است.' : 'پاسخ درست: ${_questions[_index].answer}', style: TextStyle(color: _selected == _questions[_index].answer ? widget.selectedColor : widget.accentColor, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: FilledButton(onPressed: _next, style: FilledButton.styleFrom(backgroundColor: widget.selectedColor, foregroundColor: widget.backgroundColor, padding: const EdgeInsets.symmetric(vertical: 14)), child: Text(_index + 1 == _questions.length ? 'دیدن نتیجه' : 'پرسش بعدی'))),
                ],
              ],
              if (!_started || _finished) ...[
                const SizedBox(height: 14),
                SizedBox(width: double.infinity, child: FilledButton(onPressed: poolCount < (_mode == 3 ? 1 : 2) ? null : _start, style: FilledButton.styleFrom(backgroundColor: widget.selectedColor, foregroundColor: widget.backgroundColor, padding: const EdgeInsets.symmetric(vertical: 14)), child: Text(_finished ? 'یک دور دیگر' : (widget.mixedChallenge ? 'شروع آزمون' : 'شروع تمرین')))),
              ],
            ],
          ),
        )),
      ),
    );
  }

  Widget _modeChip(int value, String label) => ChoiceChip(
    label: Text(label),
    selected: _mode == value,
    onSelected: value == 3 && (!widget.soundEnabled || !SettingsStore.current.soundEnabled)
        ? null
        : (_) => setState(() => _mode = value),
    selectedColor: widget.selectedColor.withValues(alpha: .18),
    backgroundColor: widget.pillColor,
    labelStyle: TextStyle(
      color: value == 3 && (!widget.soundEnabled || !SettingsStore.current.soundEnabled)
          ? widget.mutedColor
          : _mode == value
              ? widget.selectedColor
              : widget.textColor,
      fontWeight: FontWeight.w700,
    ),
    side: BorderSide(color: _mode == value ? widget.selectedColor : widget.dividerColor),
  );
}

class ArioLabReviewPage extends StatefulWidget {
  final List<Entry> entries;
  final ArioLabState reviewState;
  final ArioLabRatedCallback onRated;
  final VoidCallback? onFinished;
  final bool soundEnabled;
  final Color backgroundColor, cardColor, textColor, mutedColor, selectedColor, accentColor, dividerColor;
  const ArioLabReviewPage({super.key, required this.entries, required this.reviewState, required this.onRated, this.onFinished, this.soundEnabled = true, required this.backgroundColor, required this.cardColor, required this.textColor, required this.mutedColor, required this.selectedColor, required this.accentColor, required this.dividerColor});
  @override
  State<ArioLabReviewPage> createState() => _ArioLabReviewPageState();
}

class _ArioLabReviewPageState extends State<ArioLabReviewPage> {
  late final Map<String, Entry> _byId = {for (final e in widget.entries) e.ar: e};
  late final List<String> _queue = widget.reviewState.dueWordIds(_byId.keys);
  int _index = 0;
  bool _revealed = false, _busy = false;
  Entry? get _current => _index < _queue.length ? _byId[_queue[_index]] : null;

  @override
  Widget build(BuildContext context) {
    final entry = _current;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ScrollCollapsingHeader(safeArea: true, header: _arioLabHeader('مرور هوشمند', widget.textColor), body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              if (entry == null) ...[
                Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(_radius90(24.5))), child: Column(children: [
                  Icon(Icons.event_available_outlined, color: widget.selectedColor, size: 30),
                  const SizedBox(height: 9),
                  Text('برنامهٔ مرور', style: TextStyle(color: widget.textColor, fontWeight: FontWeight.w800)),
                ])),
                const SizedBox(height: 12),
                Text(_queue.isEmpty ? 'فعلاً واژهٔ سررسیدشده‌ای نداری.' : 'مرور این نوبت تمام شد.', textAlign: TextAlign.center, style: TextStyle(color: widget.textColor, fontSize: 18, fontWeight: FontWeight.w800)),
              ] else ...[
                Row(children: [
                  Expanded(child: Text('کارت ${_index + 1} از ${_queue.length}', style: TextStyle(color: widget.mutedColor, fontWeight: FontWeight.w700))),
                  Text('مرور فاصله‌دار', style: TextStyle(color: widget.selectedColor, fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 9),
                ClipRRect(borderRadius: BorderRadius.circular(_radius90(3.5)), child: LinearProgressIndicator(value: (_index + 1) / _queue.length, minHeight: 7, backgroundColor: widget.dividerColor, color: widget.selectedColor)),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(_radius90(27.8))),
                  child: Column(children: [
                    Text('معنی این واژه را به خاطر بیاور', style: TextStyle(color: widget.mutedColor, fontSize: 13)),
                    const SizedBox(height: 18),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(child: Text(entry.ar, textAlign: TextAlign.center, style: TextStyle(color: widget.textColor, fontSize: 33, fontWeight: FontWeight.w800))),
                      ArioWordAudioButton(wordId: entry.ar, enabled: widget.soundEnabled, color: widget.selectedColor),
                    ]),
                    if (_revealed) ...[
                      const SizedBox(height: 18),
                      Divider(color: widget.dividerColor),
                      Text(entry.fa.join('، '), textAlign: TextAlign.center, style: TextStyle(color: widget.selectedColor, fontSize: 18, fontWeight: FontWeight.w700, height: 1.8)),
                      if (entry.concept.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(entry.concept, textAlign: TextAlign.center, style: TextStyle(color: widget.mutedColor, height: 1.8)),
                      ],
                    ],
                  ]),
                ),
                const SizedBox(height: 14),
                if (!_revealed)
                  FilledButton(onPressed: () => setState(() => _revealed = true), style: FilledButton.styleFrom(backgroundColor: widget.selectedColor, foregroundColor: widget.backgroundColor, padding: const EdgeInsets.symmetric(vertical: 14)), child: const Text('نمایش پاسخ'))
                else ...[
                  Text('چقدر راحت پاسخ را به یاد آوردی؟', textAlign: TextAlign.center, style: TextStyle(color: widget.mutedColor, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 7, runSpacing: 7, alignment: WrapAlignment.center, children: [
                    _ratingButton('دوباره', ArioReviewRating.again, widget.accentColor),
                    _ratingButton('سخت', ArioReviewRating.hard, widget.mutedColor),
                    _ratingButton('خوب', ArioReviewRating.good, widget.selectedColor),
                    _ratingButton('آسان', ArioReviewRating.easy, widget.selectedColor),
                  ]),
                ],
              ],
            ],
          ),
        )),
      ),
    );
  }

  Widget _ratingButton(String label, ArioReviewRating rating, Color color) => OutlinedButton(
    onPressed: _busy ? null : () async {
      final entry = _current;
      if (entry == null) return;
      setState(() => _busy = true);
      await widget.onRated(entry.ar, rating);
      if (!mounted) return;
      setState(() { _index++; _revealed = false; _busy = false; });
      if (_index >= _queue.length) widget.onFinished?.call();
    },
    style: OutlinedButton.styleFrom(foregroundColor: color, side: BorderSide(color: color.withValues(alpha: .65)), padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11)),
    child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
  );
}

class ArioLabFlashcardsPage extends StatefulWidget {
  final List<Entry> entries;
  final ArioLabRatedCallback onRated;
  final VoidCallback? onFinished;
  final bool soundEnabled;
  final Color backgroundColor, cardColor, textColor, mutedColor, selectedColor, accentColor, dividerColor;
  const ArioLabFlashcardsPage({super.key, required this.entries, required this.onRated, this.onFinished, this.soundEnabled = true, required this.backgroundColor, required this.cardColor, required this.textColor, required this.mutedColor, required this.selectedColor, required this.accentColor, required this.dividerColor});
  @override
  State<ArioLabFlashcardsPage> createState() => _ArioLabFlashcardsPageState();
}

class _ArioLabFlashcardsPageState extends State<ArioLabFlashcardsPage> {
  late final List<Entry> _order = [...widget.entries]..shuffle(math.Random());
  final Set<String> _ratedThisRound = <String>{};
  int _index = 0;
  bool _revealed = false;
  Entry? get _current => _order.isEmpty ? null : _order[_index % _order.length];

  @override
  Widget build(BuildContext context) {
    final entry = _current;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: widget.backgroundColor,
        body: ScrollCollapsingHeader(safeArea: true, header: _arioLabHeader('فلش‌کارت واژگان', widget.textColor), body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              if (entry == null)
                Text('واژه‌ای برای نمایش وجود ندارد.', style: TextStyle(color: widget.mutedColor))
              else ...[
                Row(children: [
                  Expanded(child: Text('کارت ${_index % _order.length + 1} از ${_order.length}', style: TextStyle(color: widget.mutedColor, fontWeight: FontWeight.w700))),
                  TextButton.icon(onPressed: () => setState(() { _order.shuffle(math.Random()); _index = 0; _revealed = false; _ratedThisRound.clear(); }), icon: Icon(Icons.shuffle, color: widget.selectedColor, size: 18), label: Text('درهم‌ریزی', style: TextStyle(color: widget.selectedColor))),
                ]),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () => setState(() => _revealed = !_revealed),
                  borderRadius: BorderRadius.circular(_radius90(27.8)),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 250),
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(_radius90(27.8))),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(_revealed ? 'معنی واژه' : 'واژه را به خاطر بیاور', style: TextStyle(color: widget.mutedColor, fontSize: 13)),
                      const SizedBox(height: 19),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Flexible(child: Text(entry.ar, textAlign: TextAlign.center, style: TextStyle(color: widget.textColor, fontSize: 34, fontWeight: FontWeight.w800))),
                        ArioWordAudioButton(wordId: entry.ar, enabled: widget.soundEnabled, color: widget.selectedColor),
                      ]),
                      if (_revealed) ...[
                        const SizedBox(height: 15),
                        Divider(color: widget.dividerColor),
                        Text(entry.fa.join('، '), textAlign: TextAlign.center, style: TextStyle(color: widget.selectedColor, fontSize: 18, fontWeight: FontWeight.w700, height: 1.8)),
                        if (entry.concept.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(entry.concept, textAlign: TextAlign.center, style: TextStyle(color: widget.mutedColor, height: 1.7)),
                        ],
                      ],
                      const SizedBox(height: 12),
                      Text(_revealed ? 'برای پنهان‌کردن پاسخ لمس کن' : 'برای دیدن پاسخ لمس کن', style: TextStyle(color: widget.mutedColor, fontSize: 11.5)),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                if (_revealed)
                  Row(children: [
                    Expanded(child: OutlinedButton(onPressed: () async { await widget.onRated(entry.ar, ArioReviewRating.again); if (!mounted) return; setState(() { _ratedThisRound.add(entry.ar); _index++; _revealed = false; }); if (_ratedThisRound.length == _order.length) { _ratedThisRound.clear(); widget.onFinished?.call(); } }, style: OutlinedButton.styleFrom(foregroundColor: widget.accentColor, side: BorderSide(color: widget.accentColor)), child: const Text('نیاز به تمرین'))),
                    const SizedBox(width: 9),
                    Expanded(child: FilledButton(onPressed: () async { await widget.onRated(entry.ar, ArioReviewRating.easy); if (!mounted) return; setState(() { _ratedThisRound.add(entry.ar); _index++; _revealed = false; }); if (_ratedThisRound.length == _order.length) { _ratedThisRound.clear(); widget.onFinished?.call(); } }, style: FilledButton.styleFrom(backgroundColor: widget.selectedColor, foregroundColor: widget.backgroundColor), child: const Text('بلدم'))),
                  ])
                else
                  OutlinedButton(onPressed: () => setState(() => _revealed = true), style: OutlinedButton.styleFrom(foregroundColor: widget.textColor, side: BorderSide(color: widget.dividerColor), padding: const EdgeInsets.symmetric(vertical: 13)), child: const Text('نمایش پاسخ')),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OutlinedButton(onPressed: _index == 0 ? null : () => setState(() { _index--; _revealed = false; }), child: const Text('قبلی'))),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton(onPressed: () => setState(() { _index++; _revealed = false; }), child: const Text('بعدی'))),
                ]),
              ],
            ],
          ),
        )),
      ),
    );
  }
}

class ArioLabExplorerPage extends StatefulWidget {
  final List<Entry> entries;
  final VoidCallback onSearch;
  final bool soundEnabled;
  final Color backgroundColor, cardColor, textColor, mutedColor, selectedColor, dividerColor;
  const ArioLabExplorerPage({super.key, required this.entries, required this.onSearch, this.soundEnabled = true, required this.backgroundColor, required this.cardColor, required this.textColor, required this.mutedColor, required this.selectedColor, required this.dividerColor});
  @override
  State<ArioLabExplorerPage> createState() => _ArioLabExplorerPageState();
}

class _ArioLabExplorerPageState extends State<ArioLabExplorerPage> {
  final TextEditingController _search = TextEditingController();
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final results = widget.entries.where((e) => query.isEmpty ||
      e.ar.toLowerCase().contains(query) ||
      e.fa.any((meaning) => meaning.toLowerCase().contains(query)) ||
      e.concept.toLowerCase().contains(query)
    ).take(80).toList(growable: false);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: widget.backgroundColor,
        body: ScrollCollapsingHeader(safeArea: true, header: _arioLabHeader('کاوشگر واژگان', widget.textColor), body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) { if (_search.text.trim().isNotEmpty) widget.onSearch(); },
                textDirection: TextDirection.rtl,
                decoration: InputDecoration(
                  hintText: 'جست‌وجوی عربی، فارسی یا تعریف',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: widget.cardColor,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(_radius90(28)), borderSide: BorderSide.none),
                ),
              ),
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Align(alignment: Alignment.centerRight, child: Text(results.length.toString() + (query.isNotEmpty ? ' نتیجهٔ نخست' : ' واژهٔ نخست'), style: TextStyle(color: widget.mutedColor, fontSize: 12)))),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                itemCount: results.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: widget.dividerColor),
                itemBuilder: (context, index) {
                  final entry = results[index];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    title: Text(entry.ar, style: TextStyle(color: widget.textColor, fontWeight: FontWeight.w800)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      ArioWordAudioButton(wordId: entry.ar, enabled: widget.soundEnabled, color: widget.selectedColor),
                      Icon(Icons.chevron_left, color: widget.mutedColor),
                    ]),
                    onTap: () => _showEntry(entry),
                  );
                },
              ),
            ),
          ]),
        )),
      ),
    );
  }

  void _showEntry(Entry entry) {
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
        curve: _arioSheetEnterCurve,
        reverseCurve: _arioSheetExitCurve,
        duration: Duration(milliseconds: 560),
        reverseDuration: Duration(milliseconds: 420),
      ),
      isScrollControlled: true,
      backgroundColor: widget.backgroundColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(_radius90(26.7)))),
      builder: (context) => PopupSheetFrame(child: (SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(child: Text(entry.ar, textAlign: TextAlign.center, style: TextStyle(color: widget.textColor, fontSize: 30, fontWeight: FontWeight.w800))),
              ArioWordAudioButton(wordId: entry.ar, enabled: widget.soundEnabled, color: widget.selectedColor),
            ]),
            const SizedBox(height: 10),
            Text(entry.fa.join('، '), textAlign: TextAlign.center, style: TextStyle(color: widget.selectedColor, fontSize: 17, fontWeight: FontWeight.w700, height: 1.8)),
            if (entry.concept.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(entry.concept, textAlign: TextAlign.right, style: TextStyle(color: widget.mutedColor, height: 1.9)),
            ],
            const SizedBox(height: 14),
            Divider(color: widget.dividerColor),
            Text('سطح واژه: ${entry.level} از ۱۰۰', style: TextStyle(color: widget.mutedColor)),
            const SizedBox(height: 6),
            Text('شاخص دشواری: ${entry.difficultyScore}', style: TextStyle(color: widget.mutedColor)),
            const SizedBox(height: 6),
            Text('رتبهٔ بسامد تخمینی: ${entry.frequencyRankEstimate}', style: TextStyle(color: widget.mutedColor)),
          ]),
        ),
      ))),
    );
  }
}
