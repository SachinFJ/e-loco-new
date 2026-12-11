import 'dart:async';

import 'package:flutter/material.dart';

import 'design.dart';
import 'state.dart';
import 'tsd.dart';

class DirectoryQuizScreen extends StatefulWidget {
  const DirectoryQuizScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DirectoryQuizScreen> createState() => _DirectoryQuizScreenState();
}

class _DirectoryQuizScreenState extends State<DirectoryQuizScreen> {
  static const levels = ['easy', 'medium', 'tough'];
  int _count = 20;
  String _level = 'medium';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final questions = state.entries
          .map((entry) => entry.quiz)
          .whereType<DirectoryQuizQuestion>()
          .where((question) => question.level == _level)
          .toList();
      return Scaffold(
        appBar: handbookAppBar(
          title: Text(state.label('3 Phase Loco Quiz', 'तीन फेज़ लोको क्विज़')),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AspectRatio(
                      aspectRatio: 2.05,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/locomotive-hero.png',
                              fit: BoxFit.cover,
                              excludeFromSemantics: true,
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    paper,
                                    Color(0xDDF7F5EF),
                                    Color(0x00F7F5EF),
                                  ],
                                  stops: [0, 0.42, 0.75],
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(
                                  appName,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      state.label('Number of questions', 'सवालों की संख्या'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final count in [20, 30, 50])
                          Expanded(
                            child: _QuizChoice(
                              label: '$count',
                              selected: count == _count,
                              onTap: () => setState(() => _count = count),
                            ),
                          ),
                      ],
                    ),
                    const Divider(height: 24),
                    Text(
                      state.label('Difficulty', 'कठिनाई'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final (index, level) in levels.indexed)
                          Expanded(
                            child: _QuizChoice(
                              label: state.label(
                                ['Easy', 'Medium', 'Tough'][index],
                                ['आसान', 'मध्यम', 'कठिन'][index],
                              ),
                              selected: _level == level,
                              onTap: () => setState(() => _level = level),
                            ),
                          ),
                      ],
                    ),
                    if (questions.length < _count)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Text(
                          state.label(
                            'Download the directory to load its quiz bank.',
                            'सवालों के लिए निर्देशिका डाउनलोड करें।',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: questions.length < _count
                        ? null
                        : () {
                            questions.shuffle();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => _QuizRun(
                                  state: state,
                                  questions: questions.take(_count).toList(),
                                ),
                              ),
                            );
                          },
                    child: Text(state.label('Start Quiz', 'क्विज़ शुरू करें')),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _QuizChoice extends StatelessWidget {
  const _QuizChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? amber : paper,
          foregroundColor: ink,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
          side: BorderSide(color: selected ? amber : hairline),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    ),
  );
}

class _QuizRun extends StatefulWidget {
  const _QuizRun({required this.state, required this.questions});
  final AppState state;
  final List<DirectoryQuizQuestion> questions;

  @override
  State<_QuizRun> createState() => _QuizRunState();
}

class _QuizRunState extends State<_QuizRun> {
  final _answers = <int>[];
  late final DateTime _deadline;
  late final Timer _timer;
  int? _selected;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _seconds = widget.questions.length * 30;
    _deadline = DateTime.now().add(Duration(seconds: _seconds));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final seconds = _deadline.difference(DateTime.now()).inSeconds;
      setState(() => _seconds = seconds < 0 ? 0 : seconds);
      if (_seconds == 0) _timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final questions = widget.questions;
    if (_seconds == 0 || _answers.length == questions.length) {
      final score = _answers.indexed
          .where((item) => questions[item.$1].correct == item.$2)
          .length;
      return Scaffold(
        appBar: handbookAppBar(
          title: Text(state.label('Quiz result', 'क्विज़ का परिणाम')),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: hairline.withAlpha(110),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.train_rounded, color: headerInk, size: 37),
                    const SizedBox(width: 18),
                    Flexible(
                      child: Text(
                        '$score / ${questions.length}',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                state.label('Review questions', 'सवालों की समीक्षा'),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              for (final (index, question) in questions.indexed)
                ListTile(
                  shape: const Border(bottom: BorderSide(color: hairline)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text('${index + 1}. ${question.question}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _AnswerMark(
                        answer: index < _answers.length
                            ? _answers[index]
                            : null,
                        correct: question.correct,
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _QuizReview(
                        state: state,
                        question: question,
                        index: index,
                        total: questions.length,
                        answer: index < _answers.length
                            ? _answers[index]
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    final number = _answers.length + 1;
    final current = questions[_answers.length];
    final clock =
        '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';
    return Scaffold(
      appBar: handbookAppBar(
        title: Text(state.label('3 Phase Loco Quiz', 'तीन फेज़ लोको क्विज़')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    state.label(
                      'Question $number of ${questions.length}',
                      'सवाल $number / ${questions.length}',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                FaultCode(clock, stamp: true),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: number / questions.length,
              color: amber,
              backgroundColor: hairline,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 24),
            Text(
              current.question,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            for (final (index, option) in current.options.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    backgroundColor: _selected == index ? paleAmber : paper,
                    foregroundColor: ink,
                    padding: const EdgeInsets.all(14),
                    side: const BorderSide(color: hairline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  onPressed: () => setState(() => _selected = index),
                  child: Row(
                    children: [
                      Icon(
                        _selected == index
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(option)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _selected == null
                  ? null
                  : () => setState(() {
                      _answers.add(_selected!);
                      _selected = null;
                      if (_answers.length == questions.length) _timer.cancel();
                    }),
              child: Text(state.label('Submit', 'जमा करें')),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerMark extends StatelessWidget {
  const _AnswerMark({required this.answer, required this.correct});
  final int? answer;
  final int correct;

  @override
  Widget build(BuildContext context) => switch (answer) {
    null => const Icon(Icons.remove_circle_outline, color: outline, size: 20),
    _ when answer == correct => const Icon(
      Icons.check_circle,
      color: Color(0xFF397236),
      size: 20,
    ),
    _ => const Icon(Icons.cancel, color: Color(0xFFAE3F31), size: 20),
  };
}

class _QuizReview extends StatelessWidget {
  const _QuizReview({
    required this.state,
    required this.question,
    required this.index,
    required this.total,
    required this.answer,
  });
  final AppState state;
  final DirectoryQuizQuestion question;
  final int index, total;
  final int? answer;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: handbookAppBar(
      title: Text(state.label('Review question', 'सवाल की समीक्षा')),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            state.label(
              'Q${index + 1} of $total',
              'सवाल ${index + 1} / $total',
            ),
          ),
          const Divider(height: 22),
          Text(
            question.question,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          for (final (option, text) in question.options.indexed)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: option == question.correct ? paleAmber : paper,
                border: Border.all(color: hairline),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text('${String.fromCharCode(65 + option)}. $text'),
            ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _AnswerCard(
                  title: state.label('Your answer', 'आपका जवाब'),
                  answer: answer == null
                      ? state.label('Unanswered', 'जवाब नहीं दिया')
                      : question.options[answer!],
                  color: answer == question.correct
                      ? statusPaper
                      : const Color(0xFFF7DED6),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AnswerCard(
                  title: state.label('Correct answer', 'सही जवाब'),
                  answer: question.options[question.correct],
                  color: statusPaper,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.title,
    required this.answer,
    required this.color,
  });
  final String title, answer;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 5),
        Text(answer, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );
}
