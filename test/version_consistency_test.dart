import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/core/constants/app_constants.dart';

void main() {
  test('AppConstants.appVersion matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final line = pubspec
        .split('\n')
        .firstWhere((l) => l.trimLeft().startsWith('version:'));
    final v = line.split(':')[1].trim().split('+').first;
    expect(AppConstants.appVersion, v,
        reason: 'the version the app compares against must be the version it is');
  });
}
