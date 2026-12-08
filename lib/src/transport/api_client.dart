import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Rect, Size;
import '../core/locale.dart';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:http/http.dart' as http;

import '../core/config.dart';
import '../core/followups.dart';
import '../core/log.dart';
import '../core/pairing.dart';
import '../protocol/protocol.dart';

/// What `GET /v1/apps/config` answered, as far as the SDK acts on it.
class RendelConfigAnswer {
  const RendelConfigAnswer.config(String this.body, this.etag)
      : refusal = null,
        unreachable = false;
  const RendelConfigAnswer.unchanged()
      : body = null,
        etag = null,
        refusal = null,
        unreachable = false;
  const RendelConfigAnswer.refused(String this.refusal)
      : body = null,
        etag = null,
        unreachable = false;

  /// The API could not be reached: no network, a timeout, or a server
  /// error. The launcher hides until it can be reached again, so nobody
  /// presses a button whose every press fails (resilience plan §1.2).
  const RendelConfigAnswer.unreachable()
      : body = null,
        etag = null,
        refusal = null,
        unreachable = true;

  /// The envelope, on a 200. Null on a 304 and on a refusal.
  final String? body;
  final String? etag;

  /// `app_not_live` — a live key before the app has gone live — or
  /// `app_suspended`. Either way the copilot is not this app's to show.
  final String? refusal;

  /// True when the request failed rather than being answered.
  final bool unreachable;
}

/// How long the config may take on launch before the launcher is hidden.
const Duration rendelConfigTimeout = Duration(seconds: 8);

/// What the config request names as the platform: `ios`, `android`,
/// `macos`, `windows`, `linux`, `fuchsia`, or `web`.
String rendelPlatformName() =>
    kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase();

/// Why an identify did not land: its HTTP status (0 when no answer came), the
/// server's error code and message, and whether trying again can help.
typedef RendelIdentifyFailure = ({int status, bool retry, String? code, String? message});

/// Hand-rolled SSE over POST — deliberately no extra dependency. The server
/// closes the stream whenever it needs client input (continuation-POST model),
/// so a "connection" here is one turn, not a held socket.
class RendelApiClient {
  RendelApiClient({
    required this.appKey,
    required this.deviceId,
    required this.config,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final String appKey;
  final String deviceId;
  final RendelConfig config;

  /// The language the SDK's own words are drawn in once a conversation has
  /// one, when it is not the phone's: the server's lines on the team's page
  /// follow `Accept-Language`, so they read in it too. Over a Turkish
  /// conversation on an English phone the team's page said "Away" and "The
  /// team will reply as soon as they can…" under its Turkish header (Yusuf,
  /// F2150). Null: the spoken locale, as before.
  String? Function()? drawnLanguage;

  /// Injectable so the SSE parser can be driven from a test. It is the one
  /// piece of this SDK that turns bytes into protocol, and it had no coverage
  /// at all: the scripted client every other suite uses replaces `chat`
  /// wholesale and never reaches the parser.
  final http.Client _http;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Rendel-Key': appKey,
        'X-Rendel-Device': deviceId,
        // The language the chrome is drawn in, so a sentence the server puts
        // in the error bar arrives in it too. The turn body already carries
        // `client.locale`; an upload has no body of ours, only the file.
        'Accept-Language': drawnLanguage?.call() ?? resolveSpokenLocale(config.locale, config.languages),
      };

  /// The signed-in person's token from the host, asked for fresh each turn.
  ///
  /// A host whose token call throws still gets an answer — one that cannot
  /// reach their API as the person — rather than a failed turn.
  Future<String?> _userToken() async {
    final provider = config.userToken;
    if (provider == null) return null;
    try {
      final token = (await provider())?.trim();
      return token == null || token.isEmpty ? null : token;
    } catch (error) {
      RendelLog.warn('user_token_failed', 'userToken threw', error: error);
      return null;
    }
  }

  /// POST /v1/chat → parsed RDUI events until the server ends the turn.
  Stream<RendelWireEvent> chat(Map<String, dynamic> body) async* {
    final token = await _userToken();
    final request = http.Request('POST', Uri.parse('${config.apiBaseUrl}/v1/chat'))
      ..headers.addAll({
        ..._headers,
        'Accept': 'text/event-stream',
        if (token != null) 'X-Rendel-User-Token': token,
      })
      ..body = jsonEncode(body);

    final response = await _http.send(request);
    if (response.statusCode != 200) {
      final text = await response.stream.bytesToString();
      String code = 'internal';
      String message = 'Request failed (${response.statusCode})';
      try {
        final parsed = jsonDecode(text) as Map<String, dynamic>;
        final error = parsed['error'] as Map<String, dynamic>?;
        code = error?['code'] as String? ?? code;
        message = error?['message'] as String? ?? message;
      } catch (_) {
        // The body was not the JSON error envelope. The status line already
        // carries enough to report, so fall through to the defaults above.
      }
      yield RendelError(code: code, message: message, retryable: response.statusCode >= 500);
      return;
    }

    String eventName = 'message';
    final dataLines = <String>[];
    await for (final line in response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          try {
            final data = jsonDecode(dataLines.join('\n')) as Map<String, dynamic>;
            final event = RendelWireEvent.tryParse(eventName, data);
            // Pings are yielded, not filtered. The idle timeout is applied to
            // this stream by the caller, so swallowing the server's 15s
            // keepalive here turned a connection-liveness check into a hard
            // cap on model latency: a turn that thinks for more than
            // `streamIdleTimeout` before its first block was killed with "the
            // assistant stopped responding" while the server was still
            // working. The controller drops them after the timer is reset.
            if (event != null) yield event;
          } catch (_) {
            // A frame the SDK cannot parse is skipped, never fatal: a server
            // that learns a new event type must not break an old build. Note
            // that nothing recovers the dropped frame — there is no gap
            // detection — so the turn's own settle pass at the end of `_run`
            // is what stops a half-arrived block pulsing forever.
          }
        }
        eventName = 'message';
        dataLines.clear();
      } else if (line.startsWith('event:')) {
        eventName = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }
  }

  /// `GET /v1/apps/config` → what the server said, or null when it said
  /// nothing the SDK acts on.
  ///
  /// Null on an error status other than the two refusals below, and on any
  /// transport failure: keep what you already have, because from the
  /// device's point of view that is no new config today.
  ///
  /// Sends which build this is and what it runs on (§9.7), so the console can
  /// say "Flutter 0.45.0 · iOS connected" and notice a build drifting behind.
  ///
  /// [launcher] is which launcher the app draws (`own` or `rendel`), for
  /// Appearance to say when its launcher look is not the one on screen.
  Future<RendelConfigAnswer?> fetchConfig({String? etag, String? launcher}) async {
    try {
      final response = await _http
          .get(
            Uri.parse('${config.apiBaseUrl}/v1/apps/config'),
            headers: {
              ..._headers,
              'X-Rendel-SDK': config.sdkVersion,
              'X-Rendel-Platform': rendelPlatformName(),
              if (launcher != null) 'X-Rendel-Launcher': launcher,
              if (etag != null) 'If-None-Match': etag,
            },
          )
          .timeout(config.requestTimeout < rendelConfigTimeout ? config.requestTimeout : rendelConfigTimeout);
      /* The first call every launch makes, so the one place to say a key the
         server does not know is the reason nothing works — rather than a
         network error on the first question. */
      if (response.statusCode == 401) {
        RendelLog.error('invalid_key', 'The Rendel server does not know this appKey. $rendelKeyHelp');
        // Hidden, as for a refusal: the developer's to fix, never a box in
        // the sheet for the person (Kaan, a mistyped key, F1386).
        return const RendelConfigAnswer.refused('invalid_key');
      }
      if (response.statusCode == 304) return const RendelConfigAnswer.unchanged();
      if (response.statusCode == 403) {
        final code = _errorCode(response.body);
        if (code == 'app_not_live' || code == 'app_suspended') {
          return RendelConfigAnswer.refused(code!);
        }
        // A web build on a website the key does not list: hidden too, with the server's sentence naming the site
        // and where to add it, for the developer and never the person (Melek F2380, Mira F2220).
        if (code == 'origin_not_allowed') {
          RendelLog.error(code!, '${_errorText(response.body) ?? ''} Rendel is hidden on this page.'.trim());
          return RendelConfigAnswer.refused(code);
        }
      }
      if (response.statusCode >= 500) return const RendelConfigAnswer.unreachable();
      if (response.statusCode != 200) return null;
      return RendelConfigAnswer.config(response.body, response.headers['etag']);
    } catch (_) {
      // No network, a timeout, or the API down.
      return const RendelConfigAnswer.unreachable();
    }
  }

  static String? _errorCode(String body) => _errorField(body, 'code');

  static String? _errorText(String body) => _errorField(body, 'message');

  static String? _errorField(String body, String field) {
    try {
      final error = (jsonDecode(body) as Map<String, dynamic>)['error'];
      return error is Map && error[field] is String ? error[field] as String : null;
    } catch (_) {
      return null;
    }
  }

  /// POST /v1/uploads → the id a turn carries to put this file in front of
  /// the model.
  ///
  /// The bytes are the whole body and `Content-Type` says what they are. No
  /// multipart: there is one file and no fields to go with it, and a boundary
  /// parser would be a parser both ends would have to own.
  ///
  /// Uploaded before the turn rather than on it, because `/v1/chat` streams —
  /// a file on that request would mean buffering an upload before the first
  /// token could leave. It also makes a failed upload something the composer
  /// can say out loud and the user can retry, instead of a turn that failed
  /// for a reason nobody can see.
  Future<String> upload(Uint8List bytes, String mediaType, {String? fileName}) async {
    final name = fileNameHeader(fileName);
    final response = await _http
        .post(
          Uri.parse('${config.apiBaseUrl}/v1/uploads'),
          headers: {
            'Content-Type': mediaType,
            'X-Rendel-Key': appKey,
            'X-Rendel-Device': deviceId,
            if (name != null) 'X-Rendel-Filename': name,
          },
          body: bytes,
        )
        .timeout(config.requestTimeout);

    if (response.statusCode == 201) {
      final id = (jsonDecode(response.body) as Map<String, dynamic>)['id'] as String;
      _keepUploaded(id, RendelAttachment(bytes: bytes, name: fileName ?? 'file', mediaType: mediaType));
      return id;
    }

    // The server's own words, not ours. It is the end that knows the ceiling
    // and the accepted types, and "that file is over 20 MB" is a sentence a
    // user can act on in a way that "upload failed" is not. Null when the
    // reply was not the server's envelope: the thread has a sentence for that
    // in the app's language, and this layer has none.
    String? message;
    try {
      final error = (jsonDecode(response.body) as Map<String, dynamic>)['error']
          as Map<String, dynamic>?;
      final given = error?['message'] as String?;
      if (given != null && given.isNotEmpty) message = given;
    } catch (_) {
      // Not the JSON envelope.
    }
    throw RendelUploadFailure(message);
  }

  /// The files this run uploaded, newest last, for an action handed one of
  /// their ids ([Rendel.attachment]): the bytes are already here, so the
  /// common case (attach, ask, confirm) asks the server for nothing.
  static final Map<String, RendelAttachment> _uploaded = {};
  static const int _uploadedKept = 8;

  static void _keepUploaded(String id, RendelAttachment file) {
    _uploaded.remove(id);
    _uploaded[id] = file;
    while (_uploaded.length > _uploadedKept) {
      _uploaded.remove(_uploaded.keys.first);
    }
  }

  /// GET /v1/uploads/:id → a file this device attached, by the id an action
  /// was handed. From this run's own uploads when it has them; else the
  /// server's copy, which it returns only to the device that attached it.
  /// Null when there is no such file for this device or it cannot be read now.
  Future<RendelAttachment?> attachment(String id) async {
    final kept = _uploaded[id];
    if (kept != null) return kept;
    try {
      final response = await _http
          .get(
            Uri.parse('${config.apiBaseUrl}/v1/uploads/${Uri.encodeComponent(id)}'),
            headers: {'X-Rendel-Key': appKey, 'X-Rendel-Device': deviceId},
          )
          .timeout(config.requestTimeout);
      if (response.statusCode != 200) return null;
      final type = (response.headers['content-type'] ?? 'application/octet-stream').split(';').first.trim();
      final header = response.headers['x-rendel-filename'];
      final file = RendelAttachment(
        bytes: response.bodyBytes,
        name: header != null && header.isNotEmpty ? Uri.decodeComponent(header) : 'file',
        mediaType: type,
      );
      _keepUploaded(id, file);
      return file;
    } catch (_) {
      return null;
    }
  }

  /// POST /v1/apps/launcher-snapshot → a picture of the launcher the app
  /// draws itself and where it sits, in logical points, for Appearance to
  /// show in place of Rendel's own button. True once the server has it, or
  /// already had it.
  Future<bool> sendLauncherSnapshot(Uint8List png, Rect rect, Size screen) async {
    String n(double value) => value.toStringAsFixed(1);
    try {
      final response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/apps/launcher-snapshot'),
            headers: {
              'Content-Type': 'image/png',
              'X-Rendel-Key': appKey,
              'X-Rendel-Device': deviceId,
              'X-Rendel-Launcher-Rect': [rect.left, rect.top, rect.width, rect.height, screen.width, screen.height].map(n).join(','),
            },
            body: png,
          )
          .timeout(config.requestTimeout);
      return response.statusCode == 201 || response.statusCode == 204;
    } catch (_) {
      // Tried again on a later launch.
      return false;
    }
  }

  Future<void> syncManifest(Map<String, dynamic> manifest, String sdkVersion) async {
    final response = await _http
        .post(
          Uri.parse('${config.apiBaseUrl}/v1/apps/manifest'),
          headers: _headers,
          body: jsonEncode({'manifest': manifest, 'sdk': sdkVersion}),
        )
        .timeout(config.requestTimeout);
    if (response.statusCode != 200) {
      // The server says WHICH action and WHICH field on a 400; this used to
      // throw the status code alone and drop the rest of the body, so the
      // developer got "manifest sync failed: 400" for a manifest with
      // fourteen actions in it. Everything the server was willing to explain
      // is carried into the message the host's logger receives.
      throw StateError(
        'manifest sync failed (${response.statusCode}): '
        '${_explain(response.body, response.statusCode)}',
      );
    }
  }

  /// The error envelope, flattened to one line. Falls back to the raw body,
  /// truncated, when the response was not the envelope at all — a proxy's
  /// HTML 502 is still more useful than nothing.
  static String _explain(String body, int status) {
    try {
      final parsed = jsonDecode(body) as Map<String, dynamic>;
      final error = parsed['error'] as Map<String, dynamic>?;
      final message = error?['message'] as String?;
      final details = error?['details'];
      final buffer = StringBuffer(message ?? error?['code'] as String? ?? 'no message');
      if (details is List && details.isNotEmpty) {
        for (final entry in details.whereType<Map>()) {
          buffer.write('\n  - ${entry['path']}: ${entry['message']}');
        }
      }
      return buffer.toString();
    } catch (_) {
      final trimmed = body.trim();
      if (trimmed.isEmpty) return 'empty response body';
      return trimmed.length > 400 ? '${trimmed.substring(0, 400)}…' : trimmed;
    }
  }

  /// POST /v1/invocations/:id/confirm — the user's answer, recorded by the
  /// server rather than asserted by this device.
  ///
  /// Called the moment the button is pressed and BEFORE the handler runs, so
  /// the record exists independently of what the handler does or reports.
  /// Until this existed, a write action succeeded because the client posted
  /// `confirmed: true` next to its result, and a device is not a trust
  /// boundary.
  ///
  /// Returns the status the server recorded, or null when the call could not
  /// be made at all. Null is not the same as a refusal: a customer who has not
  /// turned server-mediated confirmation on is served exactly as before, so a
  /// network blip here must not cost the user their tap. A 429 or a 5xx is
  /// null too, as pressing again can help; any other answer is the server's
  /// word on the card, for good (the app suspended, its key revoked, the card
  /// unknown here), and comes back as a [RendelError] (night review 5).
  ///
  /// A yes carries the signed-in person ([user]) and their token, as a turn
  /// does, in headers only: a write the server makes as them then runs at
  /// the tap (`succeeded` or `failed`), and is made even if the app is put
  /// away before the turn is continued.
  Future<Object?> recordDecision(
    String invocationId, {
    required bool confirm,
    String? typed,
    Map<String, String>? user,
  }) async {
    try {
      final token = confirm ? await _userToken() : null;
      final response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/invocations/$invocationId/confirm'),
            headers: confirm
                ? {..._personHeaders(user), if (token != null) 'X-Rendel-User-Token': token}
                : _headers,
            body: jsonEncode({
              'decision': confirm ? 'confirm' : 'decline',
              if (confirm && typed != null) 'typed': typed,
            }),
          )
          .timeout(config.requestTimeout);
      if (response.statusCode == 200) {
        final parsed = jsonDecode(response.body) as Map<String, dynamic>;
        return parsed['status'] as String?;
      }
      if (response.statusCode == 429 || response.statusCode >= 500) return null;
      Object? refused;
      try {
        refused = jsonDecode(response.body);
      } catch (_) {
        // Not the JSON envelope: the plain failure is all there is to say.
      }
      final error = refused is Map && refused['error'] is Map ? refused['error'] as Map : null;
      final code = error?['code'] ?? (refused is Map ? refused['code'] : null);
      // What the user typed did not match the stored value: the card stays open.
      if (code == 'typed_mismatch') return 'typed_mismatch';
      final message = error?['message'];
      return message is String
          ? RendelError(code: code is String ? code : 'turn_failed', message: message, retryable: false)
          : const RendelError(code: 'turn_failed', message: 'The server refused the confirmation.', retryable: false);
    } catch (_) {
      return null;
    }
  }

  /// POST /v1/invocations/:id/undo — the Undo on a line a write that ran
  /// with no card left in the answer. Empty to ask for it; with [report]
  /// once a handler the server handed back has run. The signed-in person's
  /// token goes too, for an undo the server runs as them.
  ///
  /// Returns the server's answer (`state`: run, undone, undoing, failed,
  /// expired), or null when the call could not be made at all.
  Future<Map<String, dynamic>?> undo(
    String invocationId, {
    Map<String, String>? user,
    Map<String, dynamic>? report,
  }) async {
    try {
      final token = await _userToken();
      final response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/invocations/$invocationId/undo'),
            headers: {..._headers, if (token != null) 'X-Rendel-User-Token': token},
            body: jsonEncode({if (user != null) 'user': user, if (report != null) 'report': report}),
          )
          .timeout(config.requestTimeout);
      final parsed = jsonDecode(response.body);
      return parsed is Map<String, dynamic> && parsed['state'] is String ? parsed : null;
    } catch (_) {
      return null;
    }
  }

  /// POST /v1/invocations/:id/edit — values the user changed on a
  /// confirmation card, checked by the server as it checks the model's call.
  ///
  /// `card`: the card redrawn with them, which is the one to confirm.
  /// `fields`: what was wrong, by parameter. Both null when the request could
  /// not be made, or the card is no longer open.
  Future<({Map<String, dynamic>? card, Map<String, String>? fields})> editInvocation(
    String invocationId,
    Map<String, dynamic> params,
  ) async {
    try {
      final response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/invocations/$invocationId/edit'),
            headers: _headers,
            body: jsonEncode({'params': params}),
          )
          .timeout(config.requestTimeout);
      final parsed = jsonDecode(response.body);
      if (response.statusCode == 200 && parsed is Map && parsed['card'] is Map) {
        return (card: (parsed['card'] as Map).cast<String, dynamic>(), fields: null);
      }
      if (response.statusCode == 422 && parsed is Map && parsed['error'] is Map) {
        final fields = (parsed['error'] as Map)['fields'];
        if (fields is Map) {
          return (card: null, fields: fields.map((k, v) => MapEntry('$k', '$v')));
        }
      }
    } catch (_) {
      // Nothing to show but the generic line.
    }
    return (card: null, fields: null);
  }

  /// POST /v1/feedback. Best effort by design: a thumb is a nicety, and a
  /// failed one must never surface an error over the answer it was about.
  /// Returns the server's answer once it accepted it (`offer_team` after a
  /// thumb down where the team is offered), else null.
  Future<Map<String, dynamic>?> sendFeedback(Map<String, dynamic> body) async {
    try {
      final response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/feedback'),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(config.requestTimeout);
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return null;
    }
  }

  /// POST /v1/ratings: the answer to a `rating` block, which the server
  /// records with no model turn. Sent as [sendFeedback] is, with one
  /// difference in who reads the result: a rating the user tapped and the
  /// server never got is said under the block, so the user can tap again.
  Future<bool> sendRating(Map<String, dynamic> body) async {
    try {
      final response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/ratings'),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(config.requestTimeout);
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// POST /v1/events with one event: a contact channel tapped, Rendel opened
  /// (analytics-roi T3, T4), a request's timing (optimisation 6.1). Never a throw, and nothing the user sees waits
  /// on it; the server ignores an event it does not know.
  Future<void> sendEvent(Map<String, dynamic> event) => sendEvents([event]);

  /// POST /v1/events with several, as [sendEvent] sends one: the analytics
  /// queue goes in batches (product-analytics.md §2.1), at most 50 to a
  /// request, with who is signed in as a turn carries them.
  Future<void> sendEvents(List<Map<String, dynamic>> events, {Map<String, String>? user, bool consent = false}) async {
    try {
      await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/events'),
            headers: _headers,
            body: jsonEncode({'events': events, if (user != null) 'user': user, if (consent) 'consent': true}),
          )
          .timeout(config.requestTimeout);
    } catch (_) {
      // A count that did not land is only a count.
    }
  }

  /// POST /v1/events: a screen of the app opened from a block in a reply
  /// (0073), for the app's Screens page to count against how often it was
  /// offered. Never a throw, and nothing the user sees waits on it.
  Future<void> sendScreenOpen(Map<String, String> open) async {
    try {
      await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/events'),
            headers: _headers,
            body: jsonEncode({
              'events': [
                {'type': 'screen_open', ...open},
              ],
            }),
          )
          .timeout(config.requestTimeout);
    } catch (_) {
      // A count that did not land is only a count.
    }
  }

  /// POST /v1/pairings/claim — this device answers the code the console
  /// shows, so the console can watch its conversation for the next two hours.
  ///
  /// Every answer is a result rather than a throw, a network that failed
  /// included: the caller is a developer's own pairing screen, and a sentence
  /// it can show is what they need from it. Read by error code, not status,
  /// so a 403 for a live key and a 403 for a suspended app are told apart.
  Future<RendelPairResult> pair(String code) async {
    final http.Response response;
    try {
      response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/pairings/claim'),
            headers: _headers,
            body: jsonEncode({'code': code}),
          )
          .timeout(config.requestTimeout);
    } catch (_) {
      return const RendelPairResult.failed(
        RendelPairFailure.failed,
        'The server could not be reached.',
      );
    }
    Map<String, dynamic>? parsed;
    try {
      parsed = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      // Not JSON at all — a proxy's error page. The status is reported below.
    }
    final endsAt = parsed?['ends_at'];
    if (response.statusCode == 200 && parsed?['paired'] == true && endsAt is String) {
      return RendelPairResult.paired(endsAt);
    }
    final error = parsed?['error'];
    final errorCode = error is Map ? error['code'] : null;
    final given = error is Map ? error['message'] : null;
    final reason = switch (errorCode) {
      'pairing_test_only' => RendelPairFailure.testOnly,
      'pairing_not_found' => RendelPairFailure.notFound,
      'rate_limited' => RendelPairFailure.rateLimited,
      _ when response.statusCode == 429 => RendelPairFailure.rateLimited,
      _ => RendelPairFailure.failed,
    };
    final message = given is String && given.isNotEmpty
        ? given
        : switch (reason) {
            RendelPairFailure.testOnly =>
              "Pairing works with the app's test key. A live build cannot be paired.",
            RendelPairFailure.notFound =>
              'That code is not valid any more. Ask the console for a new one.',
            RendelPairFailure.rateLimited => 'Too many tries. Wait a minute and try again.',
            RendelPairFailure.failed => 'Pairing failed (${response.statusCode}'
                '${errorCode is String ? ', $errorCode' : ''}).',
          };
    return RendelPairResult.failed(reason, message);
  }

  /// `/v1/memory`, or `/v1/memory/:id` with [id]: what Rendel keeps about
  /// the person [user] names (`identify`'s `id`, and its `hmac` when the app
  /// verifies identities), or about this install when nobody is signed in.
  /// The status and the body, or null when the request could not be made.
  Future<({int status, String body})?> memory(
    String method, {
    String? id,
    Map<String, String>? user,
  }) async {
    try {
      final path = id == null ? '' : '/${Uri.encodeComponent(id)}';
      final request = http.Request(method, Uri.parse('${config.apiBaseUrl}/v1/memory$path'))
        ..headers.addAll({
          ..._headers,
          if (user?['id'] case final who?) 'X-Rendel-User': who,
          if (user?['hmac'] case final hmac?) 'X-Rendel-User-Hmac': hmac,
        });
      final response = await http.Response.fromStream(
        await _http.send(request).timeout(config.requestTimeout),
      );
      return (status: response.statusCode, body: response.body);
    } catch (_) {
      return null;
    }
  }

  /// `GET /v1/standing`: a block or a warning the app's team left for the
  /// person [user] names, or this install (0345), asked as the assistant
  /// opens. Null for nearly everyone (204), and on any failure: the turn
  /// still refuses a blocked person itself.
  Future<RendelStanding?> standing({Map<String, String>? user, required String locale}) async {
    try {
      final uri = Uri.parse('${config.apiBaseUrl}/v1/standing').replace(queryParameters: {'locale': locale});
      final response = await _http.get(uri, headers: _personHeaders(user)).timeout(config.requestTimeout);
      if (response.statusCode != 200) return null;
      return RendelStanding.fromJson(jsonDecode(response.body));
    } catch (_) {
      return null;
    }
  }

  /// `GET /v1/audience`: whether the signed-in person [user] sees Rendel, by
  /// the brand's "Who sees Rendel" rule, asked as them with their token. The
  /// build names the channel (`X-Rendel-SDK`). Null on every failure, which
  /// the caller takes as "show".
  Future<({bool show, String v})?> audience({required Map<String, String> user}) async {
    try {
      final token = await _userToken();
      final response = await _http
          .get(
            Uri.parse('${config.apiBaseUrl}/v1/audience'),
            headers: {
              ..._personHeaders(user),
              'X-Rendel-SDK': config.sdkVersion,
              if (token != null) 'X-Rendel-User-Token': token,
            },
          )
          .timeout(config.requestTimeout);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      if (body is! Map || body['show'] is! bool) return null;
      return (show: body['show'] as bool, v: body['v'] is String ? body['v'] as String : '');
    } catch (_) {
      return null;
    }
  }

  /// Human support (design/plans/human-support.md §9): `/v1/support/[path]`,
  /// about the person [user] names or this install. The status and the JSON
  /// body (null for 204 or a body that is not JSON); status 0 when the
  /// request could not be made.
  ///
  /// [asPerson] sends the person's token too, for a call that runs a write as
  /// them (a confirm card the team sent, continued).
  Future<({int status, Map<String, dynamic>? json})> support(
    String method,
    String path, {
    Map<String, String>? user,
    Map<String, dynamic>? body,
    bool asPerson = false,
  }) async {
    try {
      final token = asPerson ? await _userToken() : null;
      final request = http.Request(method, Uri.parse('${config.apiBaseUrl}/v1/support/$path'))
        ..headers.addAll({..._supportHeaders(user), if (token != null) 'X-Rendel-User-Token': token});
      if (body != null) request.body = jsonEncode(body);
      final response = await http.Response.fromStream(
        await _http.send(request).timeout(config.requestTimeout),
      );
      Map<String, dynamic>? json;
      if (response.statusCode != 204 && response.body.isNotEmpty) {
        try {
          final parsed = jsonDecode(response.body);
          if (parsed is Map<String, dynamic>) json = parsed;
        } catch (_) {
          // Not the JSON the API answers with: the status says enough.
        }
      }
      return (status: response.statusCode, json: json);
    } catch (_) {
      return (status: 0, json: null);
    }
  }

  /// What the support stream and count say of the person's sign-in (add-10):
  /// true while the app hands over a token, false while it has none, and null
  /// for an app that gave no `userToken` at all, so the server knows whether a
  /// card or a read can run as the person.
  Future<bool?> signedIn() async => config.userToken == null ? null : (await _userToken()) != null;

  /// `GET /v1/support/threads/:id/stream?after=`: the thread live, each
  /// event's JSON as it comes. The server holds it about a minute and ends it
  /// with `support.reconnect`; cancelling the subscription ends it early.
  /// Throws when the server does not open it.
  Stream<Map<String, dynamic>> supportStream(String threadId, int after, {Map<String, String>? user}) async* {
    final signed = await signedIn();
    final request = http.Request(
      'GET',
      Uri.parse('${config.apiBaseUrl}/v1/support/threads/${Uri.encodeComponent(threadId)}/stream?after=$after${signed == null ? '' : '&signed_in=${signed ? 1 : 0}'}'),
    )..headers.addAll({..._supportHeaders(user), 'Accept': 'text/event-stream'});
    final response = await _http.send(request).timeout(config.requestTimeout);
    if (response.statusCode != 200) {
      await response.stream.drain<void>();
      throw StateError('support stream ${response.statusCode}');
    }
    final dataLines = <String>[];
    await for (final line in response.stream.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          try {
            final data = jsonDecode(dataLines.join('\n'));
            if (data is Map<String, dynamic> && data['type'] is String) yield data;
          } catch (_) {
            // A frame this build cannot read is skipped; the next open reads `current`.
          }
        }
        dataLines.clear();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }
  }

  /// The headers of a call about the person: who is signed in, and their
  /// `hmac` when the app verifies identities.
  Map<String, String> _personHeaders(Map<String, String>? user) => {
        ..._headers,
        if (user?['id'] case final who?) 'X-Rendel-User': who,
        if (user?['hmac'] case final hmac?) 'X-Rendel-User-Hmac': hmac,
      };

  /// A `/v1/support/*` call: about the person, and saying which build calls (D3), so a person who reaches the
  /// team before they ever ask the assistant is offered their own build's screens.
  Map<String, String> _supportHeaders(Map<String, String>? user) => {..._personHeaders(user), 'X-Rendel-SDK': config.sdkVersion};

  /// POST /v1/identify. Null when it landed; otherwise its status, the
  /// server's code and message, and whether trying again can help. A busy or
  /// unreachable server can; a refusal (a wrong `user_hmac`, an id that is no
  /// id, the wrong key) cannot. Throws when no answer came at all.
  Future<RendelIdentifyFailure?> identify(Map<String, dynamic> body) async {
    final response = await _http
        .post(
          Uri.parse('${config.apiBaseUrl}/v1/identify'),
          headers: _headers,
          body: jsonEncode(body),
        )
        .timeout(config.requestTimeout);
    final status = response.statusCode;
    // A 200 that bound nobody says why, as a refusal does: an unsigned id on an install that has not been that
    // person left a signed-in customer anonymous with nothing in the log (Mira F2348).
    final ok = status >= 200 && status < 300;
    String? code;
    String? message;
    try {
      final error = jsonDecode(response.body);
      if (ok) {
        if (error is! Map || !error.containsKey('end_user_id') || error['end_user_id'] != null) return null;
        if (error['code'] is String) code = error['code'] as String;
        if (error['message'] is String) message = error['message'] as String;
      } else if (error is Map && error['error'] is Map) {
        final e = error['error'] as Map;
        if (e['code'] is String) code = e['code'] as String;
        if (e['message'] is String) message = e['message'] as String;
      }
    } catch (_) {
      // Not the JSON the API answers with: the status says enough.
      if (ok) return null;
    }
    return (status: status, retry: status == 408 || status == 429 || status >= 500, code: code, message: message);
  }

  /// POST /v1/identify/reset: this device is nobody's until the next
  /// [identify], so the last person's follow-ups, inbox and push stop
  /// reaching it.
  Future<void> signOut() async {
    await _http
        .post(Uri.parse('${config.apiBaseUrl}/v1/identify/reset'), headers: _headers)
        .timeout(config.requestTimeout);
  }

  /// The whole conversation, newest `limit` messages. Not convergence: the
  /// route takes no `after_seq` and this has no callers yet. Kept because the
  /// console and any host that wants to rehydrate a thread need it.
  /// POST /v1/conversations/:id/away: the person left the conversation (the
  /// sheet closed, the app put away) or is back in it, so the server knows an
  /// answer that lands meanwhile went unseen. Nothing comes back, and a
  /// failure costs only the timing of a notice.
  Future<void> away(String conversationId, {required bool away}) async {
    try {
      await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/conversations/${Uri.encodeComponent(conversationId)}/away'),
            headers: _headers,
            body: jsonEncode({'away': away}),
          )
          .timeout(config.requestTimeout);
    } catch (_) {
      // Said again the next time the person leaves or comes back.
    }
  }

  Future<List<Map<String, dynamic>>> fetchMessages(String conversationId) async {
    final response = await _http
        .get(
          Uri.parse('${config.apiBaseUrl}/v1/conversations/$conversationId/messages'),
          headers: _headers,
        )
        .timeout(config.requestTimeout);
    if (response.statusCode != 200) return const [];
    final parsed = jsonDecode(response.body) as Map<String, dynamic>;
    return (parsed['messages'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
  }

  /// GET /v1/followups/next: the follow-up this device should show now
  /// (design/plans/marketing-channels.md §3.10), written by the server at the
  /// moment it is asked. Null when there is none (204), which is most of the
  /// time, and on any failure: a follow-up is never worth an error.
  Future<RendelFollowup?> nextFollowup() async {
    try {
      final response = await _http
          .get(Uri.parse('${config.apiBaseUrl}/v1/followups/next'), headers: _headers)
          .timeout(config.requestTimeout);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      return body is Map ? RendelFollowup.tryParse(body['followup']) : null;
    } catch (_) {
      return null;
    }
  }

  /// GET /v1/followups/inbox: the messages waiting inside Rendel for this
  /// person, whatever channel they went on, newest first. Empty on any
  /// failure: a card is never worth an error.
  Future<List<RendelFollowup>> followupInbox() async {
    try {
      final response = await _http
          .get(Uri.parse('${config.apiBaseUrl}/v1/followups/inbox'), headers: _headers)
          .timeout(config.requestTimeout);
      if (response.statusCode != 200) return const [];
      final body = jsonDecode(response.body);
      final cards = body is Map ? body['cards'] : null;
      if (cards is! List) return const [];
      return cards.map(RendelFollowup.tryParse).whereType<RendelFollowup>().toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// POST /v1/followups/:id/open: the conversation the server wrote for a
  /// tapped follow-up, or null. The server counts the tap itself.
  Future<String?> openFollowup(String id) async {
    try {
      final response = await _http
          .post(Uri.parse('${config.apiBaseUrl}/v1/followups/${Uri.encodeComponent(id)}/open'), headers: _headers)
          .timeout(config.requestTimeout);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      final conversationId = body is Map ? body['conversation_id'] : null;
      return conversationId is String ? conversationId : null;
    } catch (_) {
      return null;
    }
  }

  /// POST /v1/handoffs: the address that opens [conversationId] on another
  /// door (`app`, `web`, `link`), or null when the app has no such door or the
  /// conversation is not this device's. Never a throw.
  Future<String?> createHandoff(String conversationId, String to) async {
    try {
      final response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/handoffs'),
            headers: {..._headers, 'Content-Type': 'application/json'},
            body: jsonEncode({'conversation_id': conversationId, 'to': to}),
          )
          .timeout(config.requestTimeout);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      final url = body is Map ? body['url'] : null;
      return url is String ? url : null;
    } catch (_) {
      return null;
    }
  }

  /// POST /v1/handoffs/redeem: the conversation a handoff's [token] carries,
  /// opened on this device once, or null when it was used or has lapsed.
  Future<String?> redeemHandoff(String token) async {
    try {
      final response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/handoffs/redeem'),
            headers: {..._headers, 'Content-Type': 'application/json'},
            body: jsonEncode({'token': token}),
          )
          .timeout(config.requestTimeout);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      final conversationId = body is Map ? body['conversation_id'] : null;
      return conversationId is String ? conversationId : null;
    } catch (_) {
      return null;
    }
  }

  /// POST /v1/push/token: the device's push token (null when the permission
  /// is gone), with its zone and language for quiet hours and the language a
  /// follow-up is written in. Never a throw.
  Future<bool> setPushToken({
    required String? token,
    required String platform,
    String? timezone,
    String? locale,
    String? provider,
    String? environment,
    String? topic,
    String? teamId,
  }) async {
    try {
      final response = await _http
          .post(
            Uri.parse('${config.apiBaseUrl}/v1/push/token'),
            headers: _headers,
            body: jsonEncode({
              'token': token,
              'platform': platform,
              if (timezone != null) 'timezone': timezone,
              if (locale != null) 'locale': locale,
              if (provider != null) 'provider': provider,
              if (environment != null) 'environment': environment,
              if (topic != null) 'topic': topic,
              if (teamId != null) 'team_id': teamId,
            }),
          )
          .timeout(config.requestTimeout);
      return response.statusCode == 204 || response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// GET /v1/push/config: the Firebase options `rendel_push` starts Firebase
  /// with on an Android app that has none of its own, read by the server from
  /// the app's service account. Null while push is not set up, and on any
  /// failure.
  Future<Map<String, String>?> pushFirebaseOptions(String androidPackage) async {
    try {
      final response = await _http
          .get(
            Uri.parse('${config.apiBaseUrl}/v1/push/config').replace(queryParameters: {'package': androidPackage}),
            headers: _headers,
          )
          .timeout(config.requestTimeout);
      if (response.statusCode != 200) return null;
      final firebase = (jsonDecode(response.body) as Map<String, dynamic>)['firebase'];
      if (firebase is! Map) return null;
      return {for (final e in firebase.entries) if (e.value is String) e.key as String: e.value as String};
    } catch (_) {
      return null;
    }
  }

  void dispose() => _http.close();
}

/// An upload the server refused, carrying the sentence it refused with.
///
/// An exception rather than a null, because every caller has to say something
/// to the user: a paperclip that opens a picker and then quietly does nothing
/// is the failure mode this whole feature exists to avoid.
class RendelUploadFailure implements Exception {
  const RendelUploadFailure(this.message);

  /// The server's sentence, or null when there was none to pass on.
  final String? message;

  @override
  String toString() => message ?? 'upload failed';
}

/// The file's own name for the card that shows it ("name · TYPE · size"):
/// URL-encoded, at most 200 characters, cut before the encoding would split
/// a character. Null when there is none.
String? fileNameHeader(String? name) {
  var cut = name?.trim() ?? '';
  while (cut.isNotEmpty && Uri.encodeComponent(cut).length > 200) {
    cut = String.fromCharCodes(cut.runes.toList()..removeLast());
  }
  return cut.isEmpty ? null : Uri.encodeComponent(cut);
}
