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
        body: ReaderBody(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        color: headerInk,
                        borderRadius: radius,
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          const IconBlock(
                            Icons.quiz_outlined,
                            tone: Colors.white,
                            size: 48,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  state.label('Practice quiz', 'अभ्यास क्विज़'),
                                  style: sectionStyle.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  state.label(
                                    '$_count questions · ${_count ~/ 2} minutes',
                                    '$_count सवाल · ${_count ~/ 2} मिनट',
                                  ),
                                  style: smallStyle.copyWith(
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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
          backgroundColor: selected ? linkInk : Colors.white,
          foregroundColor: selected ? Colors.white : ink,
          shape: RoundedRectangleBorder(borderRadius: radius),
          side: BorderSide(color: selected ? linkInk : hairline),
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
        body: ReaderBody(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: statusPaper,
                  borderRadius: radius,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.emoji_events_rounded,
                      color: linkInk,
                      size: 37,
                    ),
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
      body: ReaderBody(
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
              color: linkInk,
              backgroundColor: hairline,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 24),
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: Text(
                current.question,
                key: ValueKey(number),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final (index, option) in current.options.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    backgroundColor: _selected == index
                        ? statusPaper
                        : Colors.white,
                    foregroundColor: ink,
                    padding: const EdgeInsets.all(14),
                    side: BorderSide(
                      color: _selected == index ? linkInk : hairline,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: radius),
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
      color: mint,
      size: 20,
    ),
    _ => const Icon(Icons.cancel, color: danger, size: 20),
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
    body: ReaderBody(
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
                color: option == question.correct ? successBg : Colors.white,
                border: Border.all(color: hairline),
                borderRadius: radius,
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
                      ? successBg
                      : const Color(0xffffe9ec),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AnswerCard(
                  title: state.label('Correct answer', 'सही जवाब'),
                  answer: question.options[question.correct],
                  color: successBg,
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
    decoration: BoxDecoration(color: color, borderRadius: radius),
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
