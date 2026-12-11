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
  String _level = 'easy';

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
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                state.label('Number of questions', 'सवालों की संख्या'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final count in [20, 30, 50])
                    ChoiceChip(
                      label: Text('$count'),
                      selected: count == _count,
                      onSelected: (_) => setState(() => _count = count),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                state.label('Difficulty', 'कठिनाई'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final (index, level) in levels.indexed)
                    ChoiceChip(
                      label: Text(
                        state.label(
                          ['Easy', 'Medium', 'Tough'][index],
                          ['आसान', 'मध्यम', 'कठिन'][index],
                        ),
                      ),
                      selected: _level == level,
                      onSelected: (_) => setState(() => _level = level),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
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
              if (questions.length < _count)
                Text(
                  state.label(
                    'Download the directory to load its quiz bank.',
                    'सवालों के लिए निर्देशिका डाउनलोड करें।',
                  ),
                ),
            ],
          ),
        ),
      );
    },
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
              Text(
                '$score / ${questions.length}',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              for (final (index, question) in questions.indexed)
                ExpansionTile(
                  leading: Icon(
                    index >= _answers.length
                        ? Icons.remove_circle_outline
                        : _answers[index] == question.correct
                        ? Icons.check_circle_outline
                        : Icons.cancel_outlined,
                  ),
                  title: Text(question.question),
                  children: [
                    if (index < _answers.length)
                      ListTile(
                        title: Text(state.label('Your answer', 'आपका जवाब')),
                        subtitle: Text(question.options[_answers[index]]),
                      ),
                    ListTile(
                      title: Text(state.label('Correct answer', 'सही जवाब')),
                      subtitle: Text(question.options[question.correct]),
                    ),
                  ],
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
        title: Text(
          state.label(
            'Question $number of ${questions.length}',
            'सवाल $number / ${questions.length}',
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text(
                clock,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              current.question,
              style: Theme.of(context).textTheme.titleLarge,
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
                  ),
                  onPressed: () => setState(() => _selected = index),
                  child: Text(option),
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
