import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/core/constants/app_constants.dart';

void main() {
  test('unconfigured debug web builds default to local demo mode', () {
    expect(
      AppConstants.shouldEnableLocalDemoMode(
        debugBuild: true,
        web: true,
        firebaseConfigured: false,
        demoModeSetting: '',
      ),
      isTrue,
    );
  });

  test('explicit false disables automatic local demo mode', () {
    expect(
      AppConstants.shouldEnableLocalDemoMode(
        debugBuild: true,
        web: true,
        firebaseConfigured: false,
        demoModeSetting: 'false',
      ),
      isFalse,
    );
  });

  test('configured debug web builds do not enable demo mode by default', () {
    expect(
      AppConstants.shouldEnableLocalDemoMode(
        debugBuild: true,
        web: true,
        firebaseConfigured: true,
        demoModeSetting: '',
      ),
      isFalse,
    );
  });

  test('explicit true enables demo only in debug builds', () {
    expect(
      AppConstants.shouldEnableLocalDemoMode(
        debugBuild: true,
        web: true,
        firebaseConfigured: true,
        demoModeSetting: 'true',
      ),
      isTrue,
    );
    expect(
      AppConstants.shouldEnableLocalDemoMode(
        debugBuild: false,
        web: true,
        firebaseConfigured: false,
        demoModeSetting: 'true',
      ),
      isFalse,
    );
  });

  test('missing web Firebase config does not auto-enable native demos', () {
    expect(
      AppConstants.shouldEnableLocalDemoMode(
        debugBuild: true,
        web: false,
        firebaseConfigured: false,
        demoModeSetting: '',
      ),
      isFalse,
    );
  });
}
