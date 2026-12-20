import 'package:flutter_test/flutter_test.dart';
import 'package:novelis/features/chapters/presentation/paged_reader_screen.dart';

void main() {
  group('Paged reader paper formats', () {
    test('A4 and A5 use ISO portrait page proportions', () {
      expect(ReaderPageSize.a4.ratio, closeTo(210 / 297, 0.0001));
      expect(ReaderPageSize.a5.ratio, closeTo(148 / 210, 0.0001));
    });

    test('novel format is narrower than standard paper', () {
      expect(ReaderPageSize.novel.ratio, lessThan(ReaderPageSize.a4.ratio));
      expect(ReaderPageSize.novel.label, 'Roman');
    });

    test('all formats have labels and descriptions', () {
      for (final size in ReaderPageSize.values) {
        expect(size.label, isNotEmpty);
        expect(size.description, isNotEmpty);
        expect(size.ratio, greaterThan(0));
        expect(size.ratio, lessThan(1));
      }
    });
  });
}
