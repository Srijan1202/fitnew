import 'package:fitos/core/config/device_time_zone.dart';
import 'package:fitos/core/format/fit_format.dart';
import 'package:fitos/features/profile/presentation/screens/profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.0 emulator check: Profile showed the targets' reason code as is
/// ("goal-change") and called Asia/Calcutta and Asia/Kolkata two zones.
void main() {
  test(
      'the targets line says why in words, with the date as FITOS writes dates',
      () {
    final d = FitFormat.isoDate('2026-09-22');
    expect(d, startsWith('Tue 22 Sep'));
    expect(
      targetsLine('2026-09-22', 'goal-change'),
      'Since $d · after your goal changed',
    );
    expect(
      targetsLine('2026-09-22', 'onboarding'),
      'Since $d · set when you joined',
    );
    expect(targetsLine('2026-09-22', 'something-new'), 'Since $d');
  });

  test("the phone's old zone name is read as the current one", () {
    expect(DeviceTimeZone.current('Asia/Calcutta'), 'Asia/Kolkata');
    expect(DeviceTimeZone.current('Europe/Kiev'), 'Europe/Kyiv');
    expect(DeviceTimeZone.current('Asia/Kolkata'), 'Asia/Kolkata');
    expect(DeviceTimeZone.current(null), isNull);
  });
}
