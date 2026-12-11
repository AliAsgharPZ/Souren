import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/physics.dart';
import 'lucide.dart';
import 'scroll_header.dart';
import 'data/ario_curriculum.dart';

double _radius90(double maximumRadius) => maximumRadius * 0.9;
class ArioBackAction extends StatefulWidget {
  final Color color;
  const ArioBackAction({super.key, required this.color});

  @override
  State<ArioBackAction> createState() => _ArioBackActionState();
}

class _ArioBackActionState extends State<ArioBackAction>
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


Widget _arioWritingHeader(String title, Color color) => SizedBox(
  height: 56,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(children: [
      Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w700))),
      ArioBackAction(color: color),
    ]),
  ),
);

class ArioWritingLessonResult {
  final Set<String> reviewedExerciseIds, missedExerciseIds;
  final int correctAnswers, totalQuestions;
  const ArioWritingLessonResult({required this.reviewedExerciseIds, required this.missedExerciseIds, required this.correctAnswers, required this.totalQuestions});
}
class ArioWritingReviewResult {
  final Set<String> reviewedExerciseIds, missedExerciseIds;
  const ArioWritingReviewResult({required this.reviewedExerciseIds, required this.missedExerciseIds});
}

class ArioWritingPage extends StatefulWidget {
  final List<ArioWritingCoursePlan> courses;
  final Set<String> completedLessonIds;
  final Map<String, int> reviewDue;
  final Future<void> Function(String, Set<String>, Set<String>) onLessonCompleted;
  final Future<void> Function(Set<String>, Set<String>) onReviewCompleted;
  final Color backgroundColor, cardColor, pillColor, textColor, mutedColor, selectedColor, accentColor, dividerColor;
  const ArioWritingPage({super.key, required this.courses, required this.completedLessonIds, required this.reviewDue, required this.onLessonCompleted, required this.onReviewCompleted, required this.backgroundColor, required this.cardColor, required this.pillColor, required this.textColor, required this.mutedColor, required this.selectedColor, required this.accentColor, required this.dividerColor});
  @override
  State<ArioWritingPage> createState() => _ArioWritingPageState();
}

class _ArioWritingPageState extends State<ArioWritingPage> {
  late final Set<String> _completed = {...widget.completedLessonIds};
  late final Map<String, int> _reviewDue = {...widget.reviewDue};
  List<ArioWritingExercisePlan> get _catalog => [
    for (final c in widget.courses) for (final u in c.units) for (final l in u.lessons) for (final s in l.sections) ...s.exercises,
  ];
  List<ArioWritingExercisePlan> get _queued {
    final now = DateTime.now().millisecondsSinceEpoch;
    final byId = {for (final e in _catalog) e.id: e};
    return [
      for (final entry in _reviewDue.entries)
        if (entry.value <= now && byId[entry.key] != null) byId[entry.key]!,
    ];
  }

  Future<void> _openLesson(ArioWritingCoursePlan course, ArioWritingUnitPlan unit, ArioWritingLessonPlan lesson) async {
    final result = await Navigator.of(context).push<ArioWritingLessonResult>(MaterialPageRoute(
      builder: (_) => ArioWritingLessonPage(courseTitle: course.title, unitTitle: unit.title, lesson: lesson,
        backgroundColor: widget.backgroundColor, cardColor: widget.cardColor, pillColor: widget.pillColor,
        textColor: widget.textColor, mutedColor: widget.mutedColor, selectedColor: widget.selectedColor,
        accentColor: widget.accentColor, dividerColor: widget.dividerColor),
    ));
    if (result == null || !mounted) return;
    await widget.onLessonCompleted(lesson.id, result.reviewedExerciseIds, result.missedExerciseIds);
    if (!mounted) return;
    setState(() {
      _completed.add(lesson.id);
      final due = DateTime.now().millisecondsSinceEpoch;
      for (final id in result.reviewedExerciseIds) {
        if (result.missedExerciseIds.contains(id)) {
          _reviewDue[id] = due;
        } else {
          _reviewDue.remove(id);
        }
      }
    });
  }

  Future<void> _openReview() async {
    final items = _queued;
    if (items.isEmpty) return;
    final result = await Navigator.of(context).push<ArioWritingReviewResult>(MaterialPageRoute(
      builder: (_) => ArioWritingReviewPage(exercises: items, backgroundColor: widget.backgroundColor,
        cardColor: widget.cardColor, pillColor: widget.pillColor, textColor: widget.textColor,
        mutedColor: widget.mutedColor, selectedColor: widget.selectedColor, accentColor: widget.accentColor,
        dividerColor: widget.dividerColor),
    ));
    if (result == null || !mounted) return;
    await widget.onReviewCompleted(result.reviewedExerciseIds, result.missedExerciseIds);
    if (!mounted) return;
    setState(() {
      for (final id in result.reviewedExerciseIds) {
        if (result.missedExerciseIds.contains(id)) {
          _reviewDue[id] = DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch;
        } else {
          _reviewDue.remove(id);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.courses.fold<int>(0, (sum, c) => sum + c.units.fold<int>(0, (s, u) => s + u.lessons.length));
    final progress = total == 0 ? 0.0 : (_completed.length / total).clamp(0.0, 1.0).toDouble();
    final queued = _queued.length;
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: widget.backgroundColor,
      body: ScrollCollapsingHeader(safeArea: true, header: _arioWritingHeader('فارسی‌نویسی و ادبیات', widget.textColor), body: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 28), children: [
        Text('مهارت‌های نوشتن و شناخت آرایه‌ها', style: TextStyle(color: widget.textColor, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(_radius90(24.5))), child: Column(children: [
          Row(children: [Expanded(child: Text('پیشرفت این مسیر', style: TextStyle(color: widget.textColor, fontWeight: FontWeight.w700))), Text('${_completed.length} از $total درس', style: TextStyle(color: widget.mutedColor, fontSize: 12))]),
          const SizedBox(height: 10),
          ClipRRect(borderRadius: BorderRadius.circular(_radius90(4)), child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: widget.dividerColor, color: widget.selectedColor)),
        ])),
        const SizedBox(height: 12),
        Card(color: widget.cardColor, elevation: 0, child: ListTile(
          leading: Icon(Icons.history_rounded, color: widget.selectedColor),
          title: Text('مرور پاسخ‌های دشوار', style: TextStyle(color: widget.textColor, fontWeight: FontWeight.w700)),
          trailing: Icon(Icons.chevron_left, color: widget.mutedColor), onTap: queued == 0 ? null : _openReview,
        )),
        const SizedBox(height: 14),
        for (final course in widget.courses)
          Card(color: widget.cardColor, elevation: 0, margin: const EdgeInsets.only(bottom: 10), child: ExpansionTile(
            iconColor: widget.selectedColor, collapsedIconColor: widget.mutedColor,
            trailing: Icon(LucideIcons.chevronLeft, color: widget.mutedColor),
            title: Text(course.title, style: TextStyle(color: widget.textColor, fontWeight: FontWeight.w800)),
            childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
            children: [for (final unit in course.units) ExpansionTile(
              iconColor: widget.selectedColor, collapsedIconColor: widget.mutedColor,
              trailing: Icon(LucideIcons.chevronLeft, color: widget.mutedColor),
              title: Text(unit.title, style: TextStyle(color: widget.textColor, fontWeight: FontWeight.w700)),
              children: [for (final lesson in unit.lessons) ListTile(
                title: Text(lesson.title, style: TextStyle(color: widget.textColor)),
                leading: Icon(_completed.contains(lesson.id) ? Icons.check_circle_rounded : Icons.menu_book_rounded, color: _completed.contains(lesson.id) ? widget.selectedColor : widget.mutedColor),
                trailing: Icon(Icons.chevron_left, color: widget.mutedColor),
                onTap: () => _openLesson(course, unit, lesson),
              )],
            )],
          )),
      ])),
    ));
  }
}

class ArioWritingLessonPage extends StatefulWidget {
  final String courseTitle, unitTitle;
  final ArioWritingLessonPlan lesson;
  final Color backgroundColor, cardColor, pillColor, textColor, mutedColor, selectedColor, accentColor, dividerColor;
  const ArioWritingLessonPage({super.key, required this.courseTitle, required this.unitTitle, required this.lesson, required this.backgroundColor, required this.cardColor, required this.pillColor, required this.textColor, required this.mutedColor, required this.selectedColor, required this.accentColor, required this.dividerColor});
  @override
  State<ArioWritingLessonPage> createState() => _ArioWritingLessonPageState();
}

class _ArioWritingLessonPageState extends State<ArioWritingLessonPage> {
  int _sectionIndex = 0, _questionIndex = 0, _correctAnswers = 0, _totalQuestions = 0;
  String? _selected;
  bool? _correct;
  final Set<String> _reviewed = {};
  final Set<String> _missed = {};
  final Map<String, List<String>> _optionOrders = {};
  ArioWritingSectionPlan get _section => widget.lesson.sections[_sectionIndex];
  bool get _learning => _section.type == 'learn';

  List<String> _optionsFor(ArioWritingExercisePlan exercise) {
    return _optionOrders.putIfAbsent(exercise.id, () {
      return List<String>.from(exercise.options)..shuffle(math.Random());
    });
  }

  void _answer(ArioWritingExercisePlan exercise, String choice) {
    if (_selected != null) return;
    final correct = choice == exercise.answer;
    setState(() {
      _selected = choice; _correct = correct; _totalQuestions++;
      _reviewed.add(exercise.id);
      if (correct) { _correctAnswers++; } else { _missed.add(exercise.id); }
    });
  }

  void _advance() {
    if (_learning) {
      setState(() { _sectionIndex = 1; _questionIndex = 0; _selected = null; _correct = null; });
      return;
    }
    final questions = _section.exercises;
    if (_questionIndex + 1 < questions.length) {
      setState(() { _questionIndex++; _selected = null; _correct = null; });
      return;
    }
    if (_sectionIndex + 1 < widget.lesson.sections.length) {
      setState(() { _sectionIndex++; _questionIndex = 0; _selected = null; _correct = null; });
      return;
    }
    Navigator.of(context).pop(ArioWritingLessonResult(reviewedExerciseIds: {..._reviewed}, missedExerciseIds: {..._missed}, correctAnswers: _correctAnswers, totalQuestions: _totalQuestions));
  }

  @override
  Widget build(BuildContext context) {
    final questions = _section.exercises;
    final exercise = _learning || questions.isEmpty ? null : questions[_questionIndex];
    final partProgress = _learning ? 1.0 : (_questionIndex + (_selected == null ? 0 : 1)) / questions.length;
    final progress = ((_sectionIndex + partProgress) / widget.lesson.sections.length).clamp(0.0, 1.0).toDouble();
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: widget.backgroundColor,
      body: ScrollCollapsingHeader(safeArea: true, header: _arioWritingHeader(widget.lesson.title, widget.textColor), body: SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${widget.courseTitle} · ${widget.unitTitle}', style: TextStyle(color: widget.mutedColor, fontSize: 12)),
          const SizedBox(height: 7),
          Row(children: [Expanded(child: Text(_section.title, style: TextStyle(color: widget.textColor, fontWeight: FontWeight.w800))), Text('${_sectionIndex + 1} از ${widget.lesson.sections.length}', style: TextStyle(color: widget.mutedColor))]),
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(_radius90(3.5)), child: LinearProgressIndicator(value: progress, minHeight: 7, backgroundColor: widget.dividerColor, color: widget.selectedColor)),
        ])),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 16), child: _learning ? _learningContent() : _questionContent(exercise!))),
        Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 18), child: SizedBox(width: double.infinity, child: FilledButton(
          onPressed: _learning || _selected != null ? _advance : null,
          child: Text(_learning ? 'رفتن به یادآوری' : _questionIndex + 1 < questions.length ? 'سؤال بعدی' : _sectionIndex + 1 < widget.lesson.sections.length ? 'رفتن به تمرین' : 'پایان درس'),
        ))),
      ]))),
    ));
  }

  Widget _learningContent() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(_radius90(24.5))),
      child: Text(_section.content, style: TextStyle(color: widget.textColor, fontSize: 15, height: 2))),
    const SizedBox(height: 14),
    Text('نمونه‌ها', style: TextStyle(color: widget.textColor, fontWeight: FontWeight.w800, fontSize: 16)),
    const SizedBox(height: 8),
    for (final example in _section.examples) Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(_radius90(18)), border: Border.all(color: widget.dividerColor)),
      child: Text(example, style: TextStyle(color: widget.selectedColor, fontWeight: FontWeight.w700, height: 1.6))),
  ]);

  Widget _questionContent(ArioWritingExercisePlan exercise) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(_radius90(24.5))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_section.type == 'recall' ? 'یادآوری از حافظه' : 'به‌کارگیری آموخته', style: TextStyle(color: widget.mutedColor, fontSize: 12)),
      const SizedBox(height: 12),
      Text(exercise.prompt, style: TextStyle(color: widget.textColor, fontSize: 17, fontWeight: FontWeight.w800, height: 1.8)),
    ])),
    const SizedBox(height: 14),
    for (final option in _optionsFor(exercise)) Padding(padding: const EdgeInsets.only(bottom: 9), child: Material(color: Colors.transparent, child: InkWell(
      borderRadius: BorderRadius.circular(_radius90(18)), onTap: _selected == null ? () => _answer(exercise, option) : null,
      child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(color: _selected != option ? widget.pillColor : (_correct == true ? widget.selectedColor : widget.accentColor),
          borderRadius: BorderRadius.circular(_radius90(18)), border: Border.all(color: _selected == option ? (_correct == true ? widget.selectedColor : widget.accentColor) : widget.dividerColor)),
        child: Text(option, style: TextStyle(color: _selected == option ? widget.backgroundColor : widget.textColor, fontWeight: FontWeight.w600, height: 1.5))),
    ))),
    if (_selected != null) Container(margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(_radius90(18))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_correct == true ? 'پاسخ درست است.' : 'پاسخ درست: ${exercise.answer}', style: TextStyle(color: _correct == true ? widget.selectedColor : widget.accentColor, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6), Text(exercise.explanation, style: TextStyle(color: widget.mutedColor, height: 1.7)),
      ])),
  ]);
}

class ArioWritingReviewPage extends StatefulWidget {
  final List<ArioWritingExercisePlan> exercises;
  final Color backgroundColor, cardColor, pillColor, textColor, mutedColor, selectedColor, accentColor, dividerColor;
  const ArioWritingReviewPage({super.key, required this.exercises, required this.backgroundColor, required this.cardColor, required this.pillColor, required this.textColor, required this.mutedColor, required this.selectedColor, required this.accentColor, required this.dividerColor});
  @override
  State<ArioWritingReviewPage> createState() => _ArioWritingReviewPageState();
}

class _ArioWritingReviewPageState extends State<ArioWritingReviewPage> {
  int _index = 0;
  String? _selected;
  bool? _correct;
  final Set<String> _missed = {}, _reviewed = {};
  final Map<String, List<String>> _optionOrders = {};

  List<String> _optionsFor(ArioWritingExercisePlan exercise) {
    return _optionOrders.putIfAbsent(exercise.id, () {
      return List<String>.from(exercise.options)..shuffle(math.Random());
    });
  }

  void _choose(String option) {
    if (_selected != null) return;
    final exercise = widget.exercises[_index];
    final correct = option == exercise.answer;
    setState(() { _selected = option; _correct = correct; _reviewed.add(exercise.id); if (!correct) _missed.add(exercise.id); });
  }
  void _next() {
    if (_selected == null) return;
    if (_index + 1 == widget.exercises.length) {
      Navigator.of(context).pop(ArioWritingReviewResult(reviewedExerciseIds: {..._reviewed}, missedExerciseIds: {..._missed}));
    } else {
      setState(() { _index++; _selected = null; _correct = null; });
    }
  }
  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercises[_index];
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: widget.backgroundColor,
      body: ScrollCollapsingHeader(safeArea: true, header: _arioWritingHeader('مرور پاسخ‌های دشوار', widget.textColor), body: SafeArea(child: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
        Row(children: [Expanded(child: Text('تمرین ${_index + 1} از ${widget.exercises.length}', style: TextStyle(color: widget.mutedColor)))]),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(_radius90(2)), child: LinearProgressIndicator(value: (_index + (_selected == null ? 0 : 1)) / widget.exercises.length, backgroundColor: widget.dividerColor, color: widget.selectedColor)),
        const SizedBox(height: 18),
        Expanded(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(_radius90(24.5))),
            child: Text(exercise.prompt, style: TextStyle(color: widget.textColor, fontSize: 17, fontWeight: FontWeight.w800, height: 1.8))),
          const SizedBox(height: 14),
          for (final option in _optionsFor(exercise)) Padding(padding: const EdgeInsets.only(bottom: 9), child: InkWell(
            borderRadius: BorderRadius.circular(_radius90(18)), onTap: _selected == null ? () => _choose(option) : null,
            child: Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(
              color: _selected != option ? widget.pillColor : (_correct == true ? widget.selectedColor : widget.accentColor),
              borderRadius: BorderRadius.circular(_radius90(18)), border: Border.all(color: widget.dividerColor)),
              child: Text(option, style: TextStyle(color: _selected == option ? widget.backgroundColor : widget.textColor))),
          )),
          if (_selected != null) ...[
            const SizedBox(height: 8),
            Text(_correct == true ? 'پاسخ درست است.' : 'پاسخ درست: ${exercise.answer}', style: TextStyle(color: _correct == true ? widget.selectedColor : widget.accentColor, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6), Text(exercise.explanation, style: TextStyle(color: widget.mutedColor, height: 1.7)),
          ],
        ]))),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: _selected == null ? null : _next, child: Text(_index + 1 == widget.exercises.length ? 'پایان مرور' : 'تمرین بعدی'))),
      ])))),
    ));
  }
}
