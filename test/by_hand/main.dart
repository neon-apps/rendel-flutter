// The console's by-hand main.dart, word for word, with the example keys
// (apps/web/src/console/lib/snippets.ts, flutterPasteFiles). CI's flutter
// analyze keeps it compiling against this package; snippets.test.ts keeps it
// equal to the console's. Change both together.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rendel/rendel.dart';

// A whole main.dart that runs as it is. Already have one? Keep yours and
// add the lines marked Rendel.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Rendel: release builds carry the live key, debug builds the test key.
  await Rendel.init(
    appKey: kReleaseMode ? 'rd_pk_live_…' : 'rd_pk_test_…',
    config: RendelConfig(
      // With sign-in: the signed-in user's current token, null when signed out.
      userToken: () async => null,
    ),
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Rendel: each question carries the screen it was asked on.
      navigatorObservers: [Rendel.navigatorObserver],
      home: const Scaffold(
        // Rendel: its button, on a screen that shows it.
        floatingActionButton: RendelLauncher(),
      ),
    );
  }
}
