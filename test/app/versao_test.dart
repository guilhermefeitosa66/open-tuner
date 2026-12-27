import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_tuner/app/app.dart';

void main() {
  test('a versão mostrada no app é a do pubspec', () {
    final linha = File(
      'pubspec.yaml',
    ).readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(linha.split(':')[1].trim().split('+').first, versaoApp);
  });
}
