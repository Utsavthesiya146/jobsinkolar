import 'package:flutter_test/flutter_test.dart';

import 'package:jobs_in_kolar/config/app_config.dart';

void main() {
  test('AppConfig routes internal, normalized, and external URLs correctly', () {
    expect(
      AppConfig.isInternalWebUri(Uri.parse('https://www.jobsinkolar.com/jobs')),
      isTrue,
    );
    expect(
      AppConfig.isInternalWebUri(Uri.parse('https://jobsinkolar.com/login')),
      isTrue,
    );
    expect(
      AppConfig.normalizeInternalUri(Uri.parse('https://jobsinkolar.com/jobs'))
          .toString(),
      'https://www.jobsinkolar.com/jobs',
    );
    expect(
      AppConfig.isInternalWebUri(Uri.parse('https://google.com')),
      isFalse,
    );
    expect(
      AppConfig.shouldOpenExternalApp(Uri.parse('tel:+919876543210')),
      isTrue,
    );
    expect(
      AppConfig.shouldOpenExternalApp(Uri.parse('https://wa.me/919876543210')),
      isTrue,
    );
  });
}
