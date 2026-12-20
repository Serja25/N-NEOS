import 'package:flutter_test/flutter_test.dart';
import 'package:neos/features/vpn/presentation/screens/android_update.dart';

void main() {
  test('Android update accepts only newer well-formed releases', () {
    final data = <String, dynamic>{
      'version': '1.0.7',
      'build': 23,
      'size': 1024,
      'sha256': 'a' * 64,
    };
    expect(validUpdate(data, 22), isTrue);
    expect(validUpdate(data, 23), isFalse);
    expect(validUpdate(data, 24), isFalse);
    expect(validUpdate({...data, 'sha256': 'invalid'}, 22), isFalse);
    expect(validUpdate({...data, 'size': 0}, 22), isFalse);
    expect(validUpdate({...data, 'size': 999999999}, 22), isFalse);
    expect(validUpdate({}, 22), isFalse);
    expect(validUpdate(null, 22), isFalse);
  });
}
