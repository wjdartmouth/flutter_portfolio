import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Each test opens its own in-memory database.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  await _loadFonts();
  await _loadMaterialIcons();
  await testMain();
}

Future<void> _loadFonts() async {
  await _loadFamily('Figtree', <String>[
    'assets/fonts/Figtree-Variable.ttf',
    'assets/fonts/Figtree-Italic-Variable.ttf',
  ]);
  await _loadFamily('Fraunces', <String>[
    'assets/fonts/Fraunces-Variable.ttf',
    'assets/fonts/Fraunces-Italic-Variable.ttf',
  ]);
}

Future<void> _loadFamily(String family, List<String> assets) async {
  final FontLoader loader = FontLoader(family);
  for (final String asset in assets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}

Future<void> _loadMaterialIcons() async {
  final String flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
  final File file = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (!file.existsSync()) {
    return;
  }
  final Uint8List bytes = await file.readAsBytes();
  final FontLoader loader = FontLoader('MaterialIcons')
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}
