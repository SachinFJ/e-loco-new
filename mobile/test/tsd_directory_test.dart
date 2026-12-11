import 'package:blank_app_name/tsd.dart';
import 'package:flutter_test/flutter_test.dart';

TsdEntry sample(
  String id,
  String title, {
  String group = '',
  String code = '',
}) => TsdEntry(
  id: id,
  articleKey: id,
  locale: 'en',
  family: 'three-phase',
  section: 'faults',
  title: title,
  code: code,
  html: '',
  searchText: title,
  source: '',
  sourceFile: '',
  directoryGroup: group,
);

void main() {
  final search = TsdSearch([
    sample('legacy-fault', 'VCB stuck', code: 'F0101 P1'),
    sample('directory-fault', 'VCB stuck', code: 'F0101 P1', group: 'faults'),
    sample('circuit', 'Cab activation circuit', group: 'circuits'),
    sample('test', 'CP efficiency test', group: 'tests'),
    sample(
      'quiz',
      'Which component supplies the traction motors?',
      group: 'quiz',
    ),
  ]);

  test('directory fault-number and legacy scopes stay separate', () {
    expect(
      search
          .find('F0101P1', 'en', scope: TsdSearchScope.directoryFaultNumber)
          .single
          .id,
      'directory-fault',
    );
    expect(
      search
          .find('F0101P1', 'en', scope: TsdSearchScope.threePhaseFaultNumber)
          .single
          .id,
      'legacy-fault',
    );
    expect(
      search.find('F0101P1', 'en').map((entry) => entry.id),
      containsAll(['legacy-fault', 'directory-fault']),
    );
  });

  test(
    'directory topics, diagrams and quiz questions can be searched offline',
    () {
      expect(
        search
            .find('cab activation', 'en', scope: TsdSearchScope.directoryImages)
            .single
            .id,
        'circuit',
      );
      expect(
        search
            .find('CP efficiency', 'en', scope: TsdSearchScope.directoryTopics)
            .single
            .id,
        'test',
      );
      expect(
        search
            .find('traction motors', 'hi', scope: TsdSearchScope.directory)
            .single
            .id,
        'quiz',
      );
      expect(search.find('traction motors', 'hi'), isEmpty);
    },
  );
}
