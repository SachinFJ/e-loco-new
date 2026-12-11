import 'package:blank_app_name/tsd.dart';
import 'package:flutter_test/flutter_test.dart';

TsdEntry _entry(
  String id,
  String title,
  String locale,
  String code, [
  String? key,
  String family = 'three-phase',
]) => TsdEntry(
  id: id,
  articleKey: key ?? id,
  locale: locale,
  family: family,
  section: 'faults',
  title: title,
  code: code,
  html: '',
  searchText: '',
  source: '',
  sourceFile: '',
);

void main() {
  final search = TsdSearch([
    _entry('vcb', 'VCB stuck in ON position', 'en', 'F0101 P1', 'vcb'),
    _entry('vcb-hi', 'वीसीबी की स्थिति', 'hi', 'F0101 P1', 'vcb'),
    _entry('pressure', 'Pantograph pressure', 'en', '', 'pressure'),
    _entry('brake', 'ब्रेक लीकेज', 'hi', '', 'brake'),
    _entry('dop3', 'Disturbance in processor VCU2 DOP3', 'en', 'F1407 P2'),
    _entry('dop3-hi', 'Disturbance in processor VCU2 DOP3', 'hi', 'F1407 P2'),
    _entry(
      'conv-vcb',
      'Conventional example',
      'en',
      'F0101 P1',
      null,
      'conventional',
    ),
  ]);

  test('normalizes fault numbers and uses the selected language', () {
    expect(search.find('f०१०१-p1', 'hi').single.id, 'vcb-hi');
    expect(
      search.find('F 0101 P1', 'en').map((entry) => entry.id),
      contains('vcb'),
    );
  });

  test('3 Phase fault-number search accepts the number with or without F', () {
    const scope = TsdSearchScope.threePhaseFaultNumber;
    expect(search.find('F0101P1', 'en', scope: scope).single.id, 'vcb');
    expect(search.find('0101', 'en', scope: scope).single.id, 'vcb');
    expect(search.find('०१०१ P1', 'hi', scope: scope).single.id, 'vcb-hi');
    expect(search.find('VCB', 'en', scope: scope), isEmpty);
  });

  test(
    'excludes other-language articles, even with matching English titles',
    () {
      expect(search.find('F1407P2', 'en').single.id, 'dop3');
      expect(search.find('F1407P2', 'hi').single.id, 'dop3-hi');
      expect(search.find('ब्रेक लीक', 'en'), isEmpty);
      expect(search.find('pantograhp', 'hi'), isEmpty);
    },
  );

  test('finds transposed letters in an equipment name', () {
    expect(search.find('pantograhp', 'en').first.id, 'pressure');
  });

  test('retains Hindi characters for search', () {
    expect(search.find('ब्रेक लीक', 'hi').first.id, 'brake');
  });

  test('rejects an unrelated search', () {
    expect(search.find('invoice', 'en'), isEmpty);
  });
}
