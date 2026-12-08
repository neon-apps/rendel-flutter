import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

/// "Who sees Rendel" (Özlem, 2026-12-08; the contract is
/// `packages/protocol/src/audience.ts`): the brand chooses who gets the
/// launcher, and those it did not choose do not. The config says only whether
/// a rule applies to this device (`audience`, absent when everyone sees
/// Rendel); the rest is decided here.
///
/// - Whether the person is signed in (the app named them with `identify`) is
///   decided at once: `login` "in" hides a signed-out person, "out" a
///   signed-in one.
/// - With `check`, the rule reads the brand's own API: a signed-out person is
///   hidden, a signed-in one asks `GET /v1/audience`.
/// - Never hidden by a failure: no answer, an error, a refusal or a timeout is
///   "show".
/// - The verdict is kept per person and rule (`v`) for the next launch's first
///   frame, and asked again when it is ten minutes old and when another person
///   signs in. With none kept, the launcher waits up to 3 s for it, then shows.
/// - Decided once per launch: a "hide" that comes after this decision showed
///   the launcher is kept for the next decision (the next launch, another
///   person, a sign-out, a new rule), never taking away a launcher the person
///   saw. A "show" shows at once.
@immutable
class RendelAudienceHint {
  const RendelAudienceHint({required this.v, required this.login, required this.check});

  /// Changes with the rule, so a verdict kept for an older one is not used.
  final String v;

  /// `in`, `out` or `any`.
  final String login;

  /// The rule reads the brand's API: a signed-in person asks for the verdict.
  final bool check;

  /// The config's `audience`, or null when there is none or it does not read
  /// (everyone sees Rendel, the safe way).
  static RendelAudienceHint? tryParse(Object? value) {
    if (value is! Map) return null;
    final v = value['v'];
    final login = value['login'];
    final check = value['check'];
    if (v is! String || v.isEmpty || v.length > 64 || check is! bool) return null;
    if (login != 'in' && login != 'out' && login != 'any') return null;
    return RendelAudienceHint(v: v, login: login as String, check: check);
  }

  Map<String, dynamic> toJson() => {'v': v, 'login': login, 'check': check};

  @override
  bool operator ==(Object other) => other is RendelAudienceHint && other.v == v && other.login == login && other.check == check;

  @override
  int get hashCode => Object.hash(v, login, check);
}

/// `GET /v1/audience`'s answer.
typedef RendelAudienceVerdict = ({bool show, String v});

/// The decision for this device, kept in memory and read once from [read].
class RendelAudience {
  RendelAudience({
    required this.user,
    required this.ask,
    required this.read,
    required this.write,
    required this.changed,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The id `identify` named, or null for a signed-out person.
  final String? Function() user;

  /// `GET /v1/audience` as that person: the verdict, or null on any failure.
  final Future<RendelAudienceVerdict?> Function() ask;
  final Future<String?> Function() read;
  final Future<void> Function(String value) write;

  /// Whether the launcher shows moved.
  final void Function() changed;
  final DateTime Function() _now;

  /// How long the launcher waits for a verdict when none is kept, before it shows.
  static const wait = Duration(seconds: 3);

  /// How old a kept verdict is before it is asked again.
  static const every = Duration(minutes: 10);

  RendelAudienceHint? _hint;
  String _state = 'show';

  /// Bumped by every decision: an answer or a clock from an older one changes
  /// nothing on screen.
  int _round = 0;
  Timer? _timer;
  final List<Completer<void>> _waiters = [];
  ({String u, String v, bool show, DateTime at})? _kept;

  /// When this run last asked, for a person with nothing kept (a failure keeps nothing).
  DateTime? _askedAt;

  /// Whether this person gets the launcher now. False while it waits for a verdict.
  bool get shows => _state == 'show';

  /// Whether the launcher waits for a verdict, at most [wait].
  bool get waiting => _state == 'wait';

  /// Once the launcher no longer waits for a verdict: at once, or within [wait].
  Future<void> get settled {
    if (_state != 'wait') return Future.value();
    final done = Completer<void>();
    _waiters.add(done);
    return done.future;
  }

  /// Reads the verdict this device kept, once, before the first decision. A
  /// store that fails or hangs costs only the kept verdict.
  Future<void> load({Duration timeout = const Duration(seconds: 2)}) async {
    try {
      final raw = await read().timeout(timeout);
      if (raw == null || raw.isEmpty) return;
      final kept = jsonDecode(raw);
      if (kept is Map && kept['u'] is String && kept['v'] is String && kept['show'] is bool && kept['at'] is int) {
        _kept ??= (
          u: kept['u'] as String,
          v: kept['v'] as String,
          show: kept['show'] as bool,
          at: DateTime.fromMillisecondsSinceEpoch(kept['at'] as int),
        );
      }
    } catch (_) {
      // Nothing kept: the launcher waits for the verdict.
    }
  }

  /// The config's hint, null for none. Another rule is a new decision.
  void setHint(RendelAudienceHint? hint) {
    if (hint == _hint) return;
    _hint = hint;
    _decide(again: false);
  }

  /// Another person signed in, or nobody is signed in now: decided again, and asked again.
  void personChanged() => _decide(again: true);

  /// The app back in front: a verdict ten minutes old is asked again, under the rule above.
  void recheck() {
    final hint = _hint;
    final who = user();
    if (hint == null || !hint.check || who == null || _state == 'wait' || !_loginLets(hint, who)) return;
    final at = _keptFor(who, hint.v)?.at ?? _askedAt;
    if (at != null && _now().difference(at) < every) return;
    unawaited(_ask(_round, who));
  }

  void _decide({required bool again}) {
    final round = ++_round;
    _timer?.cancel();
    final hint = _hint;
    final who = user();
    if (hint == null) return _set('show');
    if (!_loginLets(hint, who)) return _set('hide');
    if (!hint.check) return _set('show');
    // A condition is about a signed-in person: a signed-out one meets none.
    if (who == null) return _set('hide');
    final kept = _keptFor(who, hint.v);
    if (kept != null) {
      _set(kept.show ? 'show' : 'hide');
      if (again || _now().difference(kept.at) >= every) unawaited(_ask(round, who));
      return;
    }
    _set('wait');
    _timer = Timer(wait, () {
      if (round == _round && _state == 'wait') _set('show');
    });
    unawaited(_ask(round, who));
  }

  bool _loginLets(RendelAudienceHint hint, String? who) => switch (hint.login) {
        'in' => who != null,
        'out' => who == null,
        _ => true,
      };

  Future<void> _ask(int round, String who) async {
    _askedAt = _now();
    RendelAudienceVerdict? verdict;
    try {
      verdict = await ask();
    } catch (_) {
      verdict = null;
    }
    if (verdict != null) {
      final v = verdict.v.isNotEmpty ? verdict.v : (_hint?.v ?? '');
      final kept = (u: who, v: v, show: verdict.show, at: _now());
      _kept = kept;
      unawaited(write(jsonEncode({'u': kept.u, 'v': kept.v, 'show': kept.show, 'at': kept.at.millisecondsSinceEpoch}))
          .catchError((Object _) {}));
    }
    if (round != _round) return;
    // A failure is "show", but never over a verdict kept for this person.
    if (verdict == null) {
      if (_state == 'wait') _set('show');
      return;
    }
    if (verdict.show) {
      _set('show');
    } else if (_state == 'wait') {
      _set('hide');
    }
  }

  void _set(String state) {
    final before = shows;
    _state = state;
    if (state != 'wait') {
      _timer?.cancel();
      for (final done in _waiters) {
        if (!done.isCompleted) done.complete();
      }
      _waiters.clear();
    }
    if (shows != before) changed();
  }

  ({String u, String v, bool show, DateTime at})? _keptFor(String who, String v) {
    final kept = _kept;
    return kept != null && kept.u == who && kept.v == v ? kept : null;
  }
}
