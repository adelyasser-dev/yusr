import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/core/constants/app_constants.dart';

void main() {
  test('on-screen version matches pubspec versionName', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$',
            multiLine: true)
        .firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec has no version: x.y.z+n line');
    expect(AppConstants.appVersion, match!.group(1),
        reason: 'AppConstants.appVersion is what Settings shows; bump it with pubspec');
  });
}
