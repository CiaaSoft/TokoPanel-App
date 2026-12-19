import 'package:ciaatopup/core/utils/json.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('asInt toleran terhadap tipe', () {
    expect(asInt(5), 5);
    expect(asInt(5.6), 6);
    expect(asInt('42'), 42);
    expect(asInt('abc', 7), 7);
    expect(asInt(null), 0);
  });

  test('asIntOrNull', () {
    expect(asIntOrNull(null), isNull);
    expect(asIntOrNull('x'), isNull);
    expect(asIntOrNull('9'), 9);
  });

  test('asBool', () {
    expect(asBool(true), isTrue);
    expect(asBool('1'), isTrue);
    expect(asBool('false'), isFalse);
    expect(asBool(null, true), isTrue);
  });

  test('asDate selalu UTC', () {
    final a = asDate('2026-12-19T10:00:00+00:00');
    final b = asDate('2026-12-19T10:00:00');
    expect(a, isNotNull);
    expect(a!.isUtc, isTrue);
    expect(b!.isUtc, isTrue);
    expect(b.hour, 10);
    expect(asDate('bukan tanggal'), isNull);
    expect(asDate(null), isNull);
  });

  test('asMap dan asList aman', () {
    expect(asMap('x'), isEmpty);
    expect(asMap(<dynamic, dynamic>{1: 2})['1'], 2);
    expect(asList(null), isEmpty);
  });
}
