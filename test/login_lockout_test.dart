import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:simrs_mobile/services/login_lockout.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  test('locks after three failures then clears', () async {
    final lockout = LoginLockout();
    const email = 'dokter@rsud.local';

    expect(await lockout.registerFailure(email), isNull);
    expect(await lockout.registerFailure(email), isNull);
    final locked = await lockout.registerFailure(email);
    expect(locked, isNotNull);
    expect(locked!.inSeconds, greaterThanOrEqualTo(110));
    expect(await lockout.isLocked(email), isTrue);

    await lockout.clear(email);
    expect(await lockout.isLocked(email), isFalse);
  });
}
