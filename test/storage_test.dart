import 'package:alpha_mail/storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('받을 게 없으면 막지 않음', () {
    expect(spaceProblem(0, 0), isNull);
    expect(spaceProblem(1, 0), isNull);
  });
  test('공간을 모르면 막지 않음', () => expect(spaceProblem(null, 1 << 30), isNull));
  test('충분하면 null', () => expect(spaceProblem(4 << 30, 2 << 30), isNull));
  test('모자라면 더 필요한 GB를 알려 줌', () {
    expect(spaceProblem(1000000000, 2588147712), '저장 공간이 2.1GB 더 필요해요. (M-01)');
  });
}
