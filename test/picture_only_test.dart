import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rendel/rendel.dart';
import 'package:rendel/src/engine/conversation_controller.dart';
import 'package:rendel/src/transport/api_client.dart';
import 'package:rendel/src/ui/thread_screen.dart';

/// A 1×1 PNG, so the thumbnail decodes.
final _png = Uint8List.fromList(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='));

String _sse(List<(String, Map<String, dynamic>)> frames) => frames
    .map((f) => 'event: ${f.$1}\ndata: ${jsonEncode({'v': 1, 'seq': 0, 'type': f.$1, ...f.$2})}\n\n')
    .join();

/// Özlem, 2026-11-30 (Blushy): a photo sent with nothing typed was written
/// over the screen and over its answer as `image_picker_4607…jpg`. The name
/// still goes to the server, which needs a sentence; the screen shows the
/// picture alone.
void main() {
  const name = 'image_picker_46073619-8EDC-40C9-853B-1A97D8F22A66.jpg';

  testWidgets('a picture sent with nothing typed never shows its file name', (tester) async {
    final sent = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/v1/uploads')) return http.Response(jsonEncode({'id': 'u1'}), 201);
      if (!request.url.path.endsWith('/v1/chat')) return http.Response('{}', 200);
      sent.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        _sse([
          ('turn.start', {'conversation_id': 'c1', 'message_id': 'm1', 'request_id': 'r1'}),
          ('block.start', {'index': 0, 'id': 'b0', 'block_type': 'text'}),
          ('block.ready', {
            'index': 0,
            'block': {'id': 'b0', 'type': 'text', 'fallback_text': 'Pembe bir elbise', 'props': {'markdown': 'Pembe bir elbise'}},
          }),
          ('turn.end', {'status': 'completed', 'pending': <String>[]}),
        ]),
        200,
        headers: {'content-type': 'text/event-stream'},
      );
    });
    final c = ConversationController(
      api: RendelApiClient(appKey: 'nc_pk_test_x', deviceId: 'd', config: const RendelConfig(), httpClient: client),
      actions: const {},
      sdkVersion: 'flutter/test',
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(MaterialApp(
      home: RendelThemeScope(
        theme: RendelTheme.paper(),
        child: Scaffold(
          body: ThreadScreen(
            controller: c,
            attachSources: const [RendelAttachSource.photos],
            onPickAttachment: (_) async => RendelAttachment(bytes: _png, name: name, mediaType: 'image/jpeg'),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Attach a file'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.bySemanticsLabel('Send message'));
    await tester.pump(const Duration(milliseconds: 50));
    // Over the screen while it is asked: the picture, not the name.
    expect(find.text(name), findsNothing);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(sent, hasLength(1));
    expect((sent.single['message'] as Map)['text'], name);
    expect(sent.single['attachments'], ['u1']);
    expect(find.text('Pembe bir elbise'), findsOneWidget);
    // Over its answer too.
    expect(find.textContaining('image_picker'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage), findsWidgets);
  });
}
