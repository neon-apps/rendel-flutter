import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rendel/rendel.dart';
import 'package:rendel/src/engine/conversation_controller.dart';
import 'package:rendel/src/transport/api_client.dart';
import 'package:rendel/src/ui/thread_screen.dart';

/// A field on the page that gets the keyboard is scrolled above it.
///
/// inSepo's dates (2026-12-03): the box under a long card was tapped, the
/// keyboard came up over it and the page stayed where it was. The page ran on
/// under the keyboard, so Flutter counted the box as on screen.
void main() {
  testWidgets('a card field low on the page rises above the keyboard', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;

    final c = ConversationController(
      api: RendelApiClient(appKey: 'nc_pk_test_x', deviceId: 'd', config: const RendelConfig()),
      actions: const {},
      sdkVersion: 'flutter/test',
    );
    addTearDown(c.dispose);
    final message = RendelMessage.assistant();
    message.blocks.addAll([
      WireBlock(
        id: 'b0',
        type: 'text',
        fallbackText: 'Dates',
        props: {'markdown': List.filled(14, 'Tabii, hangi tarihlere bakayım? Aşağıdan seçebilirsin.').join('\n\n')},
      )..ready = true,
      WireBlock(
        id: 'b1',
        type: 'form',
        fallbackText: 'Dates',
        props: {
          'form_id': 'dates',
          'title': 'Ocak\'ta hangi tarihler?',
          'fields': [
            {'kind': 'text', 'name': 'dates', 'label': 'Tarih'},
          ],
          'submit_label': 'Gönder',
        },
      )..ready = true,
    ]);
    c.messages.add(message);
    c.pages.add(message);
    c.page = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: RendelThemeScope(
          theme: RendelTheme.paper(),
          // No Scaffold: the copilot is a sheet, and a Scaffold would make the room itself.
          child: Material(child: ThreadScreen(controller: c, onDictate: (_) async => null)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final field = find.byType(TextField).first;
    // Brought onto the screen first, as a finger would, with nothing below it.
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    final screen = tester.view.physicalSize.height / 3;
    expect(tester.getBottomLeft(field).dy, greaterThan(screen - 336), reason: 'the field starts where the keyboard will be');

    await tester.tap(field);
    await tester.pump();
    // The keyboard comes up a frame at a time.
    for (final keyboard in [80.0, 200, 300, 336]) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(tester.getBottomLeft(field).dy, lessThanOrEqualTo(screen - 336));
  });
}
