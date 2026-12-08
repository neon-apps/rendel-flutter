// "Who sees Rendel" (Özlem, 2026-12-08): the brand chooses who gets the
// launcher. Signed in or not is decided at once; a rule that reads the
// brand's API asks `GET /v1/audience` for a signed-in person. A failure never
// hides, a verdict is kept per person and rule for the next launch's first
// frame, and a "hide" that comes after the launcher showed waits for the next
// decision. The launcher stays while a conversation with the team is open.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rendel/rendel.dart';
import 'package:rendel/src/core/audience.dart';

const _key = 'rd_pk_live_example_000000000000000000000000';

RendelAudienceHint _rule(String login, bool check, [String v = 'r1']) => RendelAudienceHint(v: v, login: login, check: check);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the device decision', () {
    late String? user;
    late String? stored;
    late List<Object?> answers;
    late int asked;
    late int changes;
    late DateTime now;

    RendelAudience make({Future<RendelAudienceVerdict?> Function()? ask}) => RendelAudience(
          user: () => user,
          ask: ask ??
              () async {
                asked++;
                final next = answers.isEmpty ? null : answers.removeAt(0);
                if (next is Exception) throw next;
                return next as RendelAudienceVerdict?;
              },
          read: () async => stored,
          write: (value) async => stored = value,
          changed: () => changes++,
          now: () => now,
        );

    String keep(String u, String v, bool show, DateTime at) => jsonEncode({'u': u, 'v': v, 'show': show, 'at': at.millisecondsSinceEpoch});

    setUp(() {
      user = null;
      stored = null;
      answers = [];
      asked = 0;
      changes = 0;
      now = DateTime(2026, 12, 8, 10);
    });

    test('shows everyone when the config carries no rule', () {
      final audience = make()..setHint(null);
      expect(audience.shows, isTrue);
      expect(asked, 0);
    });

    test('"in" hides a signed-out person and shows a signed-in one, at once, asking nobody', () {
      final audience = make()..setHint(_rule('in', false));
      expect(audience.shows, isFalse);
      user = 'ayse';
      audience.personChanged();
      expect(audience.shows, isTrue);
      user = null;
      audience.personChanged();
      expect(audience.shows, isFalse);
      expect(asked, 0);
      expect(changes, 3);
    });

    test('"out" hides a signed-in person and shows a signed-out one', () {
      user = 'ayse';
      final audience = make()..setHint(_rule('out', false));
      expect(audience.shows, isFalse);
      user = null;
      audience.personChanged();
      expect(audience.shows, isTrue);
      expect(asked, 0);
    });

    test('with a check, hides a signed-out person without asking', () {
      final audience = make()..setHint(_rule('any', true));
      expect(audience.shows, isFalse);
      expect(asked, 0);
    });

    test('with a check, a signed-in person waits for the verdict: show shows, hide hides', () async {
      user = 'ayse';
      answers = [(show: true, v: 'r1')];
      final shown = make()..setHint(_rule('any', true));
      expect(shown.shows, isFalse);
      expect(shown.waiting, isTrue);
      await pumpEventQueue();
      expect(shown.shows, isTrue);

      stored = null;
      answers = [(show: false, v: 'r1')];
      final hidden = make();
      await hidden.load();
      hidden.setHint(_rule('any', true));
      await pumpEventQueue();
      expect(hidden.shows, isFalse);
      expect(hidden.waiting, isFalse);
      expect(asked, 2);
    });

    test('never hides because of a failure: no answer, or a throw, is show', () async {
      user = 'ayse';
      answers = [null];
      final failed = make()..setHint(_rule('in', true));
      await pumpEventQueue();
      expect(failed.shows, isTrue);
      expect(stored, isNull);

      answers = [Exception('offline')];
      final threw = make()..setHint(_rule('in', true));
      await pumpEventQueue();
      expect(threw.shows, isTrue);
    });

    testWidgets('waits at most 3 s, then shows; a late hide is kept for the next launch, never taking the launcher away', (tester) async {
      user = 'ayse';
      final answer = Completer<RendelAudienceVerdict?>();
      final audience = make(ask: () => answer.future)..setHint(_rule('any', true));
      var settled = false;
      unawaited(audience.settled.then((_) => settled = true));
      await tester.pump(RendelAudience.wait - const Duration(milliseconds: 1));
      expect(audience.shows, isFalse);
      expect(settled, isFalse);
      await tester.pump(const Duration(milliseconds: 1));
      expect(audience.shows, isTrue);
      expect(settled, isTrue);

      answer.complete((show: false, v: 'r1'));
      await tester.pump();
      expect(audience.shows, isTrue);

      // The next launch: the kept "hide" is its first frame, asked nothing.
      final next = make();
      await next.load();
      next.setHint(_rule('any', true));
      expect(next.shows, isFalse);
      expect(asked, 0);
    });

    test('keeps a verdict per person and rule: the same pair paints at once, another waits', () async {
      user = 'ayse';
      answers = [(show: true, v: 'r1')];
      make().setHint(_rule('any', true));
      await pumpEventQueue();
      expect(asked, 1);

      final again = make();
      await again.load();
      again.setHint(_rule('any', true));
      expect(again.shows, isTrue);
      expect(asked, 1);

      // Another rule: nothing kept for it.
      final newRule = make();
      await newRule.load();
      newRule.setHint(_rule('any', true, 'r2'));
      expect(newRule.waiting, isTrue);
      expect(asked, 2);

      // Another person: nothing kept for them.
      stored = keep('ayse', 'r1', true, now);
      user = 'mehmet';
      final other = make();
      await other.load();
      other.setHint(_rule('any', true));
      expect(other.waiting, isTrue);
    });

    test('asks again once the kept verdict is ten minutes old, and a fresh show applies at once', () async {
      user = 'ayse';
      stored = keep('ayse', 'r1', false, now);
      now = now.add(RendelAudience.every - const Duration(milliseconds: 1));
      final fresh = make();
      await fresh.load();
      fresh.setHint(_rule('any', true));
      expect(fresh.shows, isFalse);
      expect(asked, 0);

      now = now.add(const Duration(milliseconds: 1));
      answers = [(show: true, v: 'r1')];
      final old = make();
      await old.load();
      old.setHint(_rule('any', true));
      expect(old.shows, isFalse);
      await pumpEventQueue();
      expect(asked, 1);
      expect(old.shows, isTrue);
      expect(jsonDecode(stored!), {'u': 'ayse', 'v': 'r1', 'show': true, 'at': now.millisecondsSinceEpoch});
    });

    test('a failure never undoes a verdict kept for this person', () async {
      user = 'ayse';
      stored = keep('ayse', 'r1', false, now.subtract(RendelAudience.every));
      answers = [null];
      final audience = make();
      await audience.load();
      audience.setHint(_rule('any', true));
      await pumpEventQueue();
      expect(asked, 1);
      expect(audience.shows, isFalse);
    });

    test('decides again when another person signs in, asking even with a fresh verdict kept, and on sign-out', () async {
      user = 'ayse';
      stored = keep('ayse', 'r1', true, now);
      final audience = make();
      await audience.load();
      audience.setHint(_rule('any', true));
      expect(audience.shows, isTrue);
      expect(asked, 0);

      user = 'mehmet';
      answers = [(show: false, v: 'r1')];
      audience.personChanged();
      expect(audience.shows, isFalse);
      await pumpEventQueue();
      expect(asked, 1);
      expect(audience.shows, isFalse);

      user = null;
      audience.personChanged();
      expect(audience.shows, isFalse);
      expect(asked, 1);
    });

    test('drops an answer an older decision asked for', () async {
      user = 'ayse';
      final answer = Completer<RendelAudienceVerdict?>();
      final audience = make(ask: () => answer.future)..setHint(_rule('any', true));
      user = null;
      audience.personChanged();
      answer.complete((show: true, v: 'r1'));
      await pumpEventQueue();
      expect(audience.shows, isFalse);
    });
  });

  group('the hint', () {
    test('reads only a whole one, and keeps it through the cache', () {
      expect(RendelAudienceHint.tryParse({'v': 'r1', 'login': 'in', 'check': true}), _rule('in', true));
      for (final bad in [
        {'v': '', 'login': 'in', 'check': true},
        {'v': 'x' * 65, 'login': 'in', 'check': true},
        {'v': 'r1', 'login': 'maybe', 'check': true},
        {'v': 'r1', 'login': 'in', 'check': 'yes'},
        'r1',
        null,
      ]) {
        expect(RendelAudienceHint.tryParse(bad), isNull, reason: '$bad');
      }
      final config = RendelRemoteConfig.tryParse(jsonEncode({
        'channel': 'published',
        'config': <String, Object>{},
        'audience': {'v': 'r1', 'login': 'any', 'check': true},
      }))!;
      expect(config.audience, _rule('any', true));
      expect(RendelRemoteConfig.tryParse(config.toCache())!.audience, _rule('any', true));
      expect(RendelRemoteConfig.tryParse(jsonEncode({'channel': 'published', 'config': <String, Object>{}}))!.audience, isNull);
    });
  });

  group('in the app', () {
    tearDown(Rendel.resetForTest);

    late Map<String, dynamic>? hint;
    late Future<http.Response> Function() verdict;
    late bool supportOpen;
    late List<http.Request> asks;

    setUp(() {
      hint = null;
      verdict = () async => http.Response(jsonEncode({'show': true, 'v': 'r1'}), 200);
      supportOpen = false;
      asks = [];
    });

    http.Client server() => MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/v1/apps/config')) {
            return http.Response(
              jsonEncode({
                'channel': 'published',
                'version': 1,
                'config': <String, Object>{},
                if (hint != null) 'audience': hint,
                if (supportOpen) 'support': {'enabled': true, 'team': 'Grove'},
              }),
              200,
            );
          }
          if (path.endsWith('/v1/audience')) {
            asks.add(request);
            return verdict();
          }
          if (path.endsWith('/v1/support/unread')) return http.Response(jsonEncode({'unread': 0, 'open': supportOpen}), 200);
          return http.Response('{}', 200);
        });

    Future<void> start({RendelConfigStore? store}) async {
      await Rendel.init(
        appKey: _key,
        config: RendelConfig(httpClient: server(), configStore: store, userToken: () async => 'tok-1'),
      );
      await pumpEventQueue();
    }

    test('"in": nothing while signed out; there once identify names them; gone again on reset', () async {
      hint = {'v': 'r1', 'login': 'in', 'check': false};
      await start();
      expect(Rendel.isEnabled, isFalse);
      await Rendel.identify(userId: 'ayse');
      expect(Rendel.isEnabled, isTrue);
      Rendel.reset();
      expect(Rendel.isEnabled, isFalse);
      expect(asks, isEmpty);
    });

    test('with a check, asks as the person with their token, and hides on the brand\'s no', () async {
      hint = {'v': 'r1', 'login': 'any', 'check': true};
      verdict = () async => http.Response(jsonEncode({'show': false, 'v': 'r1'}), 200);
      await Rendel.identify(userId: 'ayse');
      await start();
      expect(Rendel.isEnabled, isFalse);
      expect(asks, hasLength(1));
      expect(asks.single.headers['X-Rendel-User'], 'ayse');
      expect(asks.single.headers['X-Rendel-User-Token'], 'tok-1');
      expect(asks.single.headers['X-Rendel-Key'], _key);
      // The server reads the channel from the build's name.
      expect(asks.single.headers['X-Rendel-SDK'], const RendelConfig().sdkVersion);
      expect(asks.single.headers['X-Rendel-Device'], isNotEmpty);
    });

    test('with a check, shows when the API fails', () async {
      hint = {'v': 'r1', 'login': 'any', 'check': true};
      verdict = () async => http.Response('{"error":{"code":"unauthorized"}}', 401);
      await Rendel.identify(userId: 'ayse');
      await start();
      expect(Rendel.isEnabled, isTrue);
    });

    test('the verdict kept on the last launch draws the first frame of the next, before any answer', () async {
      hint = {'v': 'r1', 'login': 'any', 'check': true};
      verdict = () async => http.Response(jsonEncode({'show': false, 'v': 'r1'}), 200);
      final store = RendelMemoryConfigStore();
      await Rendel.identify(userId: 'ayse');
      await start(store: store);
      expect(Rendel.isEnabled, isFalse);

      Rendel.resetForTest(relaunch: true);
      final never = Completer<http.Response>();
      verdict = () => never.future;
      await Rendel.init(appKey: _key, config: RendelConfig(httpClient: server(), configStore: store, userToken: () async => 'tok-1'));
      // Straight after init, from the cached config and the kept verdict: no wait, and nothing asked.
      expect(Rendel.isEnabled, isFalse);
      expect(asks, hasLength(1));
    });

    for (final open in [true, false]) {
      testWidgets('a person the rule leaves out ${open ? 'keeps the' : 'gets no'} launcher while a conversation with the team is ${open ? '' : 'not '}open', (tester) async {
        hint = {'v': 'r1', 'login': 'in', 'check': false};
        supportOpen = open;
        await tester.runAsync(() async {
          await start();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        expect(Rendel.isEnabled, isFalse);
        expect(Rendel.supportOpen, open);
        await tester.pumpWidget(const MaterialApp(home: Scaffold(floatingActionButton: RendelLauncher())));
        await tester.pump();
        expect(find.text(Rendel.config.launcherLabel), open ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('an open thread closes when the rule leaves the person out', (tester) async {
      hint = {'v': 'r1', 'login': 'in', 'check': false};
      await tester.runAsync(() async {
        await Rendel.identify(userId: 'ayse');
        await start();
      });
      await tester.pumpWidget(const MaterialApp(home: Scaffold(floatingActionButton: RendelLauncher())));
      await tester.pump();
      await tester.tap(find.byType(RendelLauncher));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(Rendel.isOpen, isTrue);

      Rendel.reset();
      await tester.pumpAndSettle();
      expect(Rendel.isOpen, isFalse);
      expect(find.text(Rendel.config.launcherLabel), findsNothing);
      // And nothing opens it again.
      await Rendel.open(tester.element(find.byType(Scaffold)));
      await tester.pumpAndSettle();
      expect(Rendel.isOpen, isFalse);
    });
  });
}
