import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable, defaultTargetPlatform, listEquals;
import 'package:flutter/material.dart';

import '../engine/conversation_controller.dart';
import 'handoff.dart';
import '../protocol/protocol.dart';
import '../transport/api_client.dart';
import '../ui/lab/lab.dart' show RendelLook;
import '../ui/memory_sheet.dart';
import '../ui/support_sheet.dart';
import '../ui/presentation.dart';
import '../ui/theme.dart';
import '../ui/thread_screen.dart';
import 'action.dart';
import 'analytics.dart';
import 'audience.dart';
import 'batteries.dart';
import 'read_aloud.dart';
import 'config.dart';
import 'device_id.dart';
import 'events.dart';
import 'followups.dart';
import 'locale.dart';
import 'log.dart';
import 'memory.dart';
import 'pairing.dart';
import 'platform.dart';
import 'route.dart';
import 'screens.dart';
import 'taps.dart';
import 'templates.dart' show rendelCardTemplates;
import 'strings.dart';
import 'support.dart';
import 'remote_config.dart';

/// The SDK facade. One init per app run:
///
/// ```dart
/// await Rendel.init(
///   // Your app's key: Rendel console → Settings → API keys → Copy.
///   appKey: 'rd_pk_test_...',
///   theme: RendelTheme.paper(),
///   actions: [...],
/// );
/// ```
class Rendel {
  Rendel._();

  static RendelApiClient? _api;
  static ConversationController? _controller;
  static RendelTheme _theme = RendelTheme.paper();
  static RendelConfig _config = const RendelConfig();
  static final Map<String, RendelAction> _actions = {};
  static final Map<String, Future<String?> Function(Map<String, dynamic> params)> _cardSources = {};
  static final Map<String, RendelRoute> _routes = {};
  static final Map<String, Future<Map<String, dynamic>> Function()> _providers = {};
  static final StreamController<RendelEvent> _events = StreamController.broadcast();
  static final StreamController<RendelChange> _changes = StreamController.broadcast();
  static String? _appKey;
  static bool _manifestSynced = false;

  /// Bumped by every registration, so a sync knows whether what it sent is
  /// still what is registered when its answer comes back.
  static int _manifestEdits = 0;
  static Future<void>? _manifestSyncing;

  /// Who is signed in, as the last [identify] said, until [reset]. Sent on
  /// every turn: the server no longer keeps it for the phone, because two
  /// people can use one phone.
  static Map<String, String>? _user;

  /// Where [_user] is kept between launches. 0.13 held it in memory only, so
  /// every host had to write a second `identify` into its session-restore
  /// path or a relaunch talked as nobody; a copilot that needs code the docs
  /// do not show is not one that works when the dependency is in.
  static RendelConfigStore? _userStore;
  static RendelConfigStore get _users => _userStore ??= _defaultStore('nc_user');

  /// Who sees Rendel ([RendelAudience]): whether this person gets the
  /// launcher, by the rule the config carries. Its verdict is kept beside the
  /// user, read once at launch.
  static RendelConfigStore? _audienceStore;
  static RendelConfigStore get _audiences => _audienceStore ??= _defaultStore('nc_audience');
  static RendelAudience _audience = _newAudience();

  static RendelAudience _newAudience() => RendelAudience(
        user: () => _user?['id'],
        ask: () async {
          final api = _api;
          final user = _user;
          return api == null || user == null ? null : api.audience(user: user);
        },
        read: () => _audiences.read(),
        write: (value) => _audiences.write(value),
        changed: _audienceChanged,
      );

  /// A person the rule leaves out: the launcher goes, and an open sheet closes, unless the team's page is up over it.
  static void _audienceChanged() {
    if (!_audience.shows && supportOnScreen.value == null) _presentation?.dismiss();
    configRevision.value++;
  }

  /// The conversation the last turn was on, who asked it and when, so a
  /// relaunch opens on its last answer. QA, 2026-10-29: a person asked which
  /// store is closest to Bondi and when it opens, the app was killed two
  /// seconds later, the server finished the answer — and after the relaunch
  /// the assistant opened fresh, so the person never saw it.
  static RendelConfigStore? _conversationStore;
  static RendelConfigStore get _conversations => _conversationStore ??= _defaultStore('nc_conversation');

  /// How old the last turn may be for a relaunch to open on it. Past that the
  /// person has moved on, and an old thread is a surprise rather than help.
  @visibleForTesting
  static Duration restoreWithin = const Duration(hours: 1);

  /// Whether this run has looked for the conversation to open on. Once: after
  /// the first `open` the thread lives in memory.
  static bool _restoreAsked = false;

  /// Where the analytics switch, the super properties and the session are
  /// kept: the same kind of store as the device id, under its own key.
  /// The manifest this install last sent, for which key, by which SDK and
  /// when: a launch does not post an unchanged one again, and once a day it
  /// does, so the server's view never goes stale for good.
  static RendelConfigStore? _manifestSentStore;
  static RendelConfigStore get _manifestSent => _manifestSentStore ??= _defaultStore('nc_manifest_sent');

  static RendelConfigStore? _analyticsStore;
  static RendelConfigStore get _analytics => _analyticsStore ??= _defaultStore('nc_analytics');

  /// The last [identify] body, for an [identify] that arrived before [init]
  /// had a client to send it with.
  static Map<String, dynamic>? _identity;

  /// A [reset] that ran before [init] had a client to tell the server with.
  static bool _signOutUnsent = false;

  /// [pair] calls that ran before [init] had a client, waiting for one.
  static final List<Completer<RendelApiClient?>> _awaitingClient = [];

  /// The theme and config the host passed in, kept so a later remote config
  /// is always layered over the ORIGINAL rather than over the last applied
  /// one. Layering twice is how a radius drifts a point per launch.
  static RendelTheme _codeTheme = RendelTheme.paper();
  static RendelTheme _codeDarkTheme = RendelTheme.deep();
  static RendelConfig _codeConfig = const RendelConfig();

  /// The theme a device in dark mode draws: the host's `darkTheme`, or the
  /// one [RendelTheme.darkFrom] derives from its light theme, with the
  /// published `themeDark` over it.
  static RendelTheme _darkTheme = RendelTheme.deep();

  /// [RendelConfig.themeMode] until [setThemeMode] says otherwise.
  static RendelThemeMode _themeMode = RendelThemeMode.system;

  /// `app_not_live` or `app_suspended` while the server refuses this app its
  /// copilot (design/AI-SETUP.md §2.6); null otherwise.
  static String? _refusal;

  /// Why a new conversation cannot start now (the organization's credit
  /// spent, its budget paused, a daily ceiling), or null. Tuna, 2026-10-12:
  /// "yarım kalan sohbetler için devam eder, diğerleri için asistan butonu
  /// kalkar" — reversed 2026-11-01: "kendini gizlememeli hiç". The launcher
  /// stays and a question asked meanwhile is answered with a calm notice;
  /// this only drives [available], asked again every few minutes and when
  /// the app comes back to the foreground.
  static String? _unavailable;
  static Timer? _recheck;
  static AppLifecycleListener? _lifecycle;

  /// False while the app config says `parallel_reads: false`: the server's
  /// switch for running context providers and device reads side by side.
  static bool _parallelReads = true;

  /// Whether a new conversation can start now. False while the
  /// organization's usage is paused or the API cannot be reached. The
  /// launcher stays on screen either way; a question asked meanwhile is
  /// answered with a calm notice, or fails with a retry.
  static final ValueNotifier<bool> available = ValueNotifier<bool>(true);

  /// Whether the thread is shrunk into its bubble while a screen it opened is
  /// in front. The bubble is then the way back, so there is one entry point
  /// on screen (Tuna, 2026-10-13): [RendelLauncher] hides itself, and an app
  /// with its own button should hide it too, listening here.
  static final ValueNotifier<bool> minimised = ValueNotifier<bool>(false);

  /// The team's lines this person has not read yet (human support), for a
  /// badge on your own "Contact us"; [RendelLauncher] shows it on itself.
  /// Read on init, on a push and when the support page closes, never polled.
  static final ValueNotifier<int> supportUnread = ValueNotifier<int>(0);

  /// What waits for the person while the sheet is closed, for the dot on
  /// [RendelLauncher]: an answer that finished with the sheet closed and has
  /// not been seen, or a confirmation card waiting for them. None while the
  /// sheet is up; opening it sees the answer.
  static final ValueNotifier<RendelWaiting> waiting = ValueNotifier<RendelWaiting>(RendelWaiting.none);

  /// An answer finished while the sheet was closed and has not been seen.
  static bool _answerUnseen = false;

  /// Whether the conversation was busy when the controller last moved.
  static bool _wasBusy = false;

  static void _controllerMoved() {
    final c = _controller;
    if (c == null) return;
    // An answer, not a thread cleared under a turn (a sign-out) nor a failure.
    final answered = c.messages.isNotEmpty && c.messages.last.role == 'assistant';
    if (_wasBusy && !c.busy && _presenting == 0 && c.errorText == null && answered) _answerUnseen = true;
    _wasBusy = c.busy;
    _sayWaiting();
  }

  static void _sayWaiting() {
    final c = _controller;
    waiting.value = c == null || _presenting > 0
        ? RendelWaiting.none
        : c.cardWaiting
            ? RendelWaiting.approval
            : _answerUnseen
                ? RendelWaiting.answer
                : RendelWaiting.none;
  }

  /// The conversation the server was last told the person left, and whether
  /// that still holds.
  static ({String id, bool away})? _awaySaid;

  /// Tells the server the person left the conversation (the sheet closed,
  /// the app put away) or came back to it, so an answer that finishes
  /// meanwhile is known to be unseen (`/v1/conversations/:id/away`). Back is
  /// said only after an away for the same conversation.
  static void _sayAway(bool away) {
    final api = _api;
    final id = _controller?.conversationId;
    if (api == null || id == null) return;
    final last = _awaySaid?.id == id ? _awaySaid!.away : false;
    if (last == away) return;
    _awaySaid = (id: id, away: away);
    unawaited(api.away(id, away: away));
  }

  /// The app put away and brought back, while a thread exists.
  static AppLifecycleListener? _presence;

  static void _resumed() {
    if (_presenting > 0) _sayAway(false);
    // An answer whose stream was cut while the app was away may be whole on the server now.
    final c = _controller;
    if (c == null) return;
    unawaited(c.recover().then((drawn) {
      if (drawn && _presenting == 0 && identical(c, _controller)) {
        _answerUnseen = true;
        _sayWaiting();
      }
    }));
  }

  /// Whether this person has an open conversation with the team.
  static bool get supportOpen => _support?.open ?? false;

  /// Whether this person has a conversation with your team open, and how many
  /// of the team's lines wait unread: for your own Ask button, a dot while one
  /// is open and the count while their reply waits.
  static final ValueNotifier<({bool open, int unread})> supportStatus = ValueNotifier<({bool open, int unread})>((open: false, unread: 0));

  /// The team's reply that came while Rendel was closed, for the banner
  /// [RendelLauncher] puts across the top; null when there is none to show.
  static final ValueNotifier<RendelSupportReply?> supportReply = ValueNotifier<RendelSupportReply?>(null);
  static Timer? _replyGone;
  static DateTime? _supportTicked;

  /// The half-minute beat of [supportTick], kept by the SDK while the app has
  /// Support on, whether or not the app shows a [RendelLauncher].
  static Timer? _supportBeat;

  /// Every half minute while the app has Support on and is in front of the
  /// person: the team's reply is told in the app, a banner while Rendel is
  /// closed, and the server holds its push (`?here=1`). On a fixed beat, not
  /// only while a conversation is known to be open: a read that failed would
  /// otherwise stop every later one.
  static Future<void> supportTick() async {
    final support = _support;
    if (support == null || _supportTeam == null) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    final at = _supportTicked;
    if (at != null && DateTime.now().difference(at) < const Duration(seconds: 25)) return;
    _supportTicked = DateTime.now();
    final before = support.value.value.unread;
    final unread = await support.refreshUnread(here: true);
    final reply = support.lastReply;
    if (unread > before && reply != null && !isOpen && supportOnScreen.value == null) {
      supportReply.value = reply;
      _replyGone?.cancel();
      _replyGone = Timer(const Duration(seconds: 12), () => supportReply.value = null);
    }
  }

  /// The thread with the team on screen right now, or null. `rendel_push`
  /// reads it so a reply the person is already watching makes no banner.
  static final ValueNotifier<String?> supportOnScreen = ValueNotifier<String?>(null);

  /// Whether the app has Support on in its console: people can reach its
  /// team from inside the app, with [openSupport] or by asking for someone.
  static bool get supportOn => _supportTeam != null;

  /// The team's name while Support is on, from the app's config.
  static String? _supportTeam;

  /// Whether the menu offers the team during a conversation, from the app's config (the console's switch, B7).
  static bool _supportMenu = true;

  /// The team's name, kept on this phone once it has had a conversation with them (D4): with Support off, that
  /// conversation stays reachable and named, so the person reads why it closed and how to reach the team.
  static String? _keptTeam;
  static RendelConfigStore? _keptTeamStore;
  static RendelConfigStore get _keptTeams => _keptTeamStore ??= _defaultStore('rendel_support_team');

  /// A store that fails or hangs costs only the kept name: the conversation then waits for Support to be on.
  static Future<void> _loadKeptTeam() async {
    try {
      final team = await _keptTeams.read().timeout(RendelDeviceId.storeTimeout);
      if (team != null && team.isNotEmpty) _keptTeam ??= team;
    } catch (_) {
      // No storage: kept for as long as the app runs.
    }
  }

  /// Told by the session whenever it reads a conversation of this phone's with the team.
  static void _keepTeam() {
    final team = _supportTeam;
    if (team == null || _keptTeam == team) return;
    _keptTeam = team;
    unawaited(_keptTeams.write(team).catchError((Object _) {}));
  }

  /// The person's own conversations with the team can be reached: Support is on, or it is off and this phone has
  /// had one (D4). Nothing new starts while it is off.
  static String? get _reachTeam => _supportTeam ?? _keptTeam;

  /// This person's thread with the team, made with the client.
  static RendelSupport? _support;

  /// The config is being read again because the server said Support is off: the team's page draws it as off meanwhile.
  static bool _supportRecheck = false;

  /// The conversation a read since its close found Support on for (D4): not read again for it.
  static String? _supportCheckedFor;

  /// Support was switched off since this app saw it on (qa4-k1-02): the config is read again every few minutes, when
  /// the app comes back and when Rendel or Contact us opens, so Support switched back on reaches it without a restart.
  static bool _supportWentOff = false;

  /// What the team's page reads for whether Support is on: off while the config is read again (qa3-k1-01).
  static bool _supportOnForPage() => supportOn && !_supportRecheck;

  /// The server said Support is off (qa3-k1-01): a conversation its switch closed, or something refused with
  /// `support_unavailable`. A page opened while it was on reads the config again, so it draws the app's channels and
  /// no box. A conversation closed before Support came back on reads it once ([threadId]); a refusal always does.
  static void _supportOffSeen(String? threadId) {
    if (!supportOn || _supportRecheck || (threadId != null && threadId == _supportCheckedFor)) return;
    _supportRecheck = true;
    unawaited(_refreshConfig().whenComplete(() {
      _supportRecheck = false;
      if (supportOn) _supportCheckedFor = threadId;
      _support?.redraw();
    }));
  }

  static RendelSupport _supportOf(RendelApiClient api) {
    final made = _support;
    if (made != null) return made;
    final support = RendelSupport(api, user: () => _user, locale: () => resolveLocale(_config.locale))
      ..onKnown = _keepTeam
      ..onOff = _supportOffSeen;
    var open = false;
    support.value.addListener(() {
      supportUnread.value = support.value.value.unread;
      supportStatus.value = (open: support.open, unread: support.value.value.unread);
      // The launcher shows for an open conversation even with the assistant paused.
      if (support.open != open) {
        open = support.open;
        configRevision.value++;
      }
    });
    support.onScreen.addListener(() => supportOnScreen.value = support.onScreen.value);
    return _support = support;
  }
  static RendelConfigStore _store = RendelMemoryConfigStore();
  static String? _configEtag;

  /// Which launcher the app draws, as it was last sent with the config:
  /// `own` with a [RendelLauncher.builder], `rendel` without, null unknown.
  /// Kept on the device, so a launch says it before its launcher is built.
  static String? _launcherKind;

  /// Which launcher this run has drawn so far; one of the app's own makes it `own`.
  static String? _launcherThisRun;

  /// Fires when a published config lands and changes what is on screen, so a
  /// host embedding the thread itself can rebuild. The launcher listens to
  /// it; nothing else in the SDK needs to.
  static final ValueNotifier<int> configRevision = ValueNotifier<int>(0);

  static Stream<RendelEvent> get events => _events.stream;

  /// What Rendel changed in the app's own data, so the app can refresh what
  /// it holds of it: once per write the server carried out for the person,
  /// and once more when one is undone. Broadcast. See [RendelChange].
  ///
  /// ```dart
  /// Rendel.changes.listen((change) {
  ///   if (change.action.contains('list')) savedLists.reload();
  /// });
  /// ```
  static Stream<RendelChange> get changes => _changes.stream;

  /// The theme the copilot is drawn in right now: the light one or the dark
  /// one, by [RendelConfig.themeMode] and the device's own setting.
  ///
  /// Inside a widget, prefer [themeOf], which also rebuilds the widget when
  /// the device switches.
  static RendelTheme get theme =>
      themeFor(ui.PlatformDispatcher.instance.platformBrightness);

  /// [theme] for a widget: read through `MediaQuery`, so a phone switched to
  /// dark mode while the copilot is on screen repaints it there and then.
  static RendelTheme themeOf(BuildContext context) => themeFor(
        MediaQuery.maybePlatformBrightnessOf(context) ??
            ui.PlatformDispatcher.instance.platformBrightness,
      );

  /// The light or the dark theme, for a device whose setting is [platform].
  static RendelTheme themeFor(Brightness platform) => switch (_themeMode) {
        RendelThemeMode.light => _theme,
        RendelThemeMode.dark => _darkTheme,
        RendelThemeMode.system =>
          platform == Brightness.dark ? _darkTheme : _theme,
      };

  /// Changes [RendelConfig.themeMode] while the app runs: for an app with an
  /// appearance switch of its own. The launcher and an open thread repaint.
  static void setThemeMode(RendelThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    configRevision.value++;
  }

  static RendelConfig get config => _config;

  /// False when the host turned the copilot off in code, when the customer
  /// published a kill switch, or when the server refuses this app its
  /// copilot — a live key before the app has gone live, or a suspended app.
  /// [RendelLauncher] draws nothing and [open] returns without presenting.
  /// A pause or an outage is not one of these: the launcher never comes and
  /// goes with them ([available]).
  ///
  /// Also false for a person the app's "Who sees Rendel" rule leaves out, and
  /// for up to 3 s while their verdict is asked for; [RendelLauncher] still
  /// shows while they have a conversation with the team open ([supportOpen]).
  static bool get isEnabled => _config.enabled && _refusal == null && _audience.shows;
  static bool get isInitialized => _api != null;

  /// Starts the copilot. [darkTheme] is drawn while the device is in dark mode (see
  /// [RendelConfig.themeMode]). Left out, it is [RendelTheme.darkFrom] of
  /// [theme]: [RendelTheme.deep] for the default, and for a brand of your own
  /// a dark ground with your accent kept wherever it reads on one.
  static Future<void> init({
    required String appKey,
    RendelTheme? theme,
    RendelTheme? darkTheme,
    List<RendelAction> actions = const [],
    RendelConfig config = const RendelConfig(),
  }) async {
    // Wired before anything can fail, so the first thing the host hears about
    // is reported through the channel they asked for.
    RendelLog.sink = config.onLog;

    // An example's placeholder — `rd_pk_test_...` — starts like a key, so
    // the prefix alone let it through to fail later as a network error.
    final placeholder = RegExp(r'\.\.\.|…|YOUR|<|>|XXXX').hasMatch(appKey);
    // nc_pk_ is how keys began before the rename; those keep working.
    final prefixed = appKey.startsWith('rd_pk_') || appKey.startsWith('nc_pk_');
    if (!prefixed || placeholder) {
      // Loud in debug, reported in release. This used to be a debugPrint and a
      // silent return: the launcher then drew nothing, `open()` did nothing,
      // and the developer had a copilot that was simply absent with no failure
      // anywhere to explain it. A key typo should cost a red screen in
      // development, not an afternoon.
      final why = placeholder
          ? 'appKey is still the example\'s placeholder ("$appKey"), not your app\'s key.'
          : 'appKey must start with rd_pk_ (got "$appKey").';
      RendelLog.error('invalid_key', '$why $rendelKeyHelp Rendel is disabled for this run.');
      assert(false, 'rendel: $why $rendelKeyHelp');
      _handOverClient(null);
      return;
    }
    _appKey = appKey;
    _codeConfig = config;
    _config = config;
    if (theme != null) _theme = theme;
    /* The host's family, under whatever the console publishes: a font fetched
       at runtime is registered under a name only the app's own font object
       can give (`RendelConfig.fontFamily`). Applied to the base so the first
       frame is already in it, rather than the frame after the config fetch. */
    _theme = _theme.withFont(config.fontFamily, display: config.displayFontFamily);
    _codeTheme = _theme;
    _darkTheme = _codeDarkTheme = (darkTheme ?? RendelTheme.darkFrom(_theme))
        .withFont(config.fontFamily, display: config.displayFontFamily);
    _themeMode = config.themeMode;
    // The SDK's own storage unless the host brought one — see `batteries.dart`.
    _store = config.configStore ?? _defaultStore('nc_config');
    auditContrast(_theme);
    if (darkTheme != null) auditContrast(darkTheme);
    for (final action in actions) {
      _actions[action.name] = action;
    }
    // Awaited, unlike the config fetch: the client cannot be built without an
    // id, and every caller of `init()` already awaits it. A store that hangs
    // is bounded below rather than allowed to stall launch.
    _api = RendelApiClient(
      appKey: appKey,
      deviceId: await _resolveDeviceId(
        config.deviceIdStore ?? _defaultStore('nc_device_id'),
      ),
      config: config,
      httpClient: config.httpClient,
    );
    // The language the team's page is drawn in (`openSupport`), so the server's lines on it match.
    _api!.drawnLanguage = () => switch (_controller?.answerLanguage) {
          final language? when _config.strings == null && RendelStrings.ships(language) => language,
          _ => null,
        };
    _handOverClient(_api);
    if (_signOutUnsent) {
      _signOutUnsent = false;
      unawaited(_sendSignOut());
    }
    RendelFollowups.instance.send = (event) => unawaited(_api?.sendEvent(event));
    // Whether this device counts at all, and what it registered, before
    // anything counted since launch leaves.
    await RendelAnalytics.instance.load(_analytics);
    // The screens, events and taps since launch go now that there is a device
    // to count them against, as whoever is signed in when they leave.
    RendelScreens.instance.send = (items) => unawaited(_api?.sendEvents(items, user: _user, consent: RendelAnalytics.instance.consent == true));
    RendelTaps.instance
      ..deviceId = (() => _deviceId)
      ..attach();
    unawaited(_syncManifest());
    // An app that restores its session before initialising the copilot calls
    // `identify` first. That call used to go nowhere, silently.
    final identity = _identity;
    if (identity != null) unawaited(_sendIdentity(identity));
    // Asked now so a missing usage string is in the log at launch, not only
    // the first time somebody opens the copilot.
    unawaited(RendelPlatform.microphoneReady());
    if (config.onPickAttachment == null) unawaited(RendelPlatform.cameraReady());
    // Otherwise, whoever was signed in when the app last closed. Read first
    // and assigned after, so an `identify` that lands during the read wins.
    final recalled = await _recallUser();
    _user ??= recalled;
    // The team this phone has had a conversation with, for while Support is off (D4): read meanwhile, never waited on.
    unawaited(_loadKeptTeam());

    if (!config.remoteConfig) {
      unawaited(_checkFollowup());
      return;
    }
    // The cached payload is applied BEFORE the fetch is even started, and
    // awaited, so launch two paints the customer's own look in the first
    // frame rather than flashing the code default and then correcting. The
    // network then runs unawaited: `init()` must not be slower than the
    // launcher it precedes, and an unreachable API must not delay it at all.
    // The verdict on who sees Rendel this device kept, for the cached config's rule to decide with.
    await _audience.load(timeout: RendelDeviceId.storeTimeout);
    await _applyCachedConfig();
    // A follow-up once the app knows whether Rendel is on here at all, for this person too.
    unawaited(_recallLauncherKind().then((_) => _refreshConfig()).then((_) => _audience.settled).then((_) => _checkFollowup()));
  }

  /// Re-reads the published config. Call it when your app returns to the
  /// foreground if you want a publish to land without a relaunch; the SDK
  /// does not hook the lifecycle itself, because an SDK that installs an app
  /// lifecycle observer in someone else's app is a surprise.
  static Future<void> refreshConfig() => _refreshConfig();

  /// The text an action's [RendelAction.fullText] parameter replaces, for the
  /// card to show what changes; called with the card's parameters. Null
  /// removes it.
  static void setCardSource(String action, Future<String?> Function(Map<String, dynamic> params)? source) {
    if (source == null) {
      _cardSources.remove(action);
    } else {
      _cardSources[action] = source;
    }
  }

  /// The file the person attached in the conversation, for an action's
  /// [RendelSchema.file] parameter: its bytes, name and type. Null for a null
  /// or empty [id] (nobody attached one), and where the file cannot be had
  /// (another device's, or the network is down), so the action can ask for
  /// the file itself instead.
  static Future<RendelAttachment?> attachment(String? id) async {
    if (id == null || id.trim().isEmpty) return null;
    final api = await _whenClient();
    return api?.attachment(id.trim());
  }

  static void registerAction(RendelAction action) {
    _actions[action.name] = action;
    _manifestSynced = false;
    _manifestEdits++;
    unawaited(_syncManifest());
  }

  /// A screen of your app the copilot may open from an answer
  /// (`design/NAVIGATE.md`).
  ///
  /// ```dart
  /// Rendel.registerRoute(
  ///   'order_detail',
  ///   title: 'Orders › Order',
  ///   description: 'One order: its items, delivery and payment.',
  ///   params: {'order_id': RendelRouteParam.string(required: true, fromActions: true)},
  ///   open: (params) => navigatorKey.currentState!.push(
  ///     MaterialPageRoute(builder: (_) => OrderScreen(id: '${params['order_id']}')),
  ///   ),
  /// );
  /// ```
  ///
  /// [title] is drawn under the model's title on the card, so it is your
  /// app's own name for the screen; [description] tells the model when the
  /// screen is the right one. [open] runs your own navigation once the
  /// copilot's sheet is out of the way, so it pushes onto your navigator; the
  /// copilot waits in a bubble meanwhile, and a tap on it brings the answer
  /// back as it was. The server checks every param against [params] before a
  /// card is drawn. Like an action, a route goes into the manifest, which is
  /// synced again. Safe to call before [init].
  static void registerRoute(
    String name, {
    required String title,
    required String description,
    Map<String, RendelRouteParam> params = const {},
    required RendelRouteOpener open,
  }) {
    _routes[name] = RendelRoute(
      name: name,
      title: title,
      description: description,
      params: params,
      open: open,
    );
    _manifestSynced = false;
    _manifestEdits++;
    unawaited(_syncManifest());
  }

  /// Call right after sign-in. Every turn from here until [reset] belongs to
  /// this user, whatever phone it is sent from — across relaunches too, so a
  /// restored session needs no second call. Safe to call before [init].
  static Future<void> identify({
    required String userId,
    Map<String, dynamic>? traits,
    String? userHmac,
  }) async {
    /* "null" is what a missing field becomes in '${user['id']}': every user
       of an app was one person to Rendel, and on a shared phone the next
       one opened on the last one's thread and notes (Vitalo, 13 November).
       Not an id: the person is treated as signed out, loudly. */
    if (_notAnId(userId)) {
      RendelLog.error('invalid_user',
          'identify needs the signed-in user\'s own id, not "$userId": a missing field gives every user the same one. Treated as signed out.');
      reset();
      return;
    }
    final previous = _user?['id'];
    // Another person from here on: what waits goes as who it was, and a new
    // session starts.
    if (previous != userId) _rotateSession();
    final user = {'id': userId, if (userHmac != null) 'hmac': userHmac};
    _user = user;
    unawaited(_storeUser(jsonEncode(user)));
    // Who sees Rendel is decided again for the person now signed in.
    if (previous != userId) _audience.personChanged();
    // Somebody else's thread is not this person's to read, on a phone they
    // share, nor one asked signed out: its answers said "sign in to see your
    // orders" to whoever signs in next (sdkkaza, T38). Nor somebody else's
    // follow-ups; what this phone was told signed out stays.
    if (previous != userId) _controller?.reset();
    if (previous != null && previous != userId) {
      RendelFollowups.instance.clear();
      _inboxAsked = null;
    }
    final identity = {
      'external_user_id': userId,
      if (traits != null) 'traits': traits,
      if (userHmac != null) 'user_hmac': userHmac,
    };
    _identity = identity;
    await _sendIdentity(identity);
  }

  /// Whether [userId] is what a missing or empty value turns into rather than
  /// a person's id: empty, "null", "undefined", "none", "nil", "nan".
  static bool _notAnId(String userId) =>
      RegExp(r'^(?:|null|undefined|none|nil|nan|\[object object\])$').hasMatch(userId.trim().toLowerCase());

  /// The waits before each further try of an identify that did not land: a
  /// network that dropped or a server that was busy, never a refusal. Without
  /// them one failed call lost the person's name and email for good, and the
  /// console showed them by id (P3-020, Tabak, 14 November).
  @visibleForTesting
  static List<Duration> identifyRetry = const [
    Duration(seconds: 2),
    Duration(seconds: 10),
    Duration(seconds: 30),
    Duration(minutes: 2),
  ];

  /// The traits, and the anonymous history this phone had before the sign-in.
  /// The turns carry the user themselves, so a failure here costs neither.
  /// The first try is awaited and the rest are not: a sign-in never waits for
  /// a retry.
  static Future<void> _sendIdentity(Map<String, dynamic> identity, [int attempt = 0]) async {
    final api = _api;
    // Another identify, or a reset, since: this one is no longer who is signed in.
    if (api == null || !identical(_identity, identity)) return;
    RendelIdentifyFailure? failure;
    Object? error;
    try {
      failure = await api.identify(identity);
    } catch (err) {
      error = err;
      failure = (status: 0, retry: true, code: null, message: null);
    }
    if (failure == null) return;
    final what = [
      failure.status == 0 ? 'no answer' : '${failure.status}',
      if (failure.code != null) failure.code!,
    ].join(' ');
    final said = failure.message == null ? '' : ': ${failure.message}';
    if (!failure.retry) {
      RendelLog.error('identify_refused', 'identify was refused ($what)$said');
      return;
    }
    if (attempt >= identifyRetry.length) {
      RendelLog.warn('transport_failed', 'identify did not reach the server after ${attempt + 1} tries ($what)$said', error: error);
      return;
    }
    final wait = identifyRetry[attempt];
    RendelLog.warn('transport_failed', 'identify did not reach the server ($what)$said; trying again in ${wait.inSeconds} s', error: error);
    Timer(wait, () => unawaited(_sendIdentity(identity, attempt + 1)));
  }

  /// Pairs this device with the console: pass the code the console shows
  /// (`K7Q2-M9XD`, dash and case optional). From then on the console watches
  /// this device's conversation for two hours, read only; the copilot behaves
  /// exactly as before. Test keys only; a code works once, for ten minutes.
  ///
  /// Never throws for anything the server says, or for a network that
  /// failed: the result carries a sentence a pairing screen can show as it
  /// is. Safe to call before [init]; it waits for it, briefly.
  static Future<RendelPairResult> pair(String code) async {
    final given = code.trim();
    final RendelPairResult result;
    if (given.isEmpty) {
      result = const RendelPairResult.failed(
        RendelPairFailure.failed,
        'Type the code the console shows, like K7Q2-M9XD.',
      );
    } else {
      final api = await _whenClient();
      result = api == null
          ? const RendelPairResult.failed(
              RendelPairFailure.failed,
              'Rendel has not started; call init with the app\'s test key first.',
            )
          : await api.pair(given);
    }
    final reason = result.reason;
    if (reason == null) {
      RendelLog.report(RendelLogLevel.debug, 'paired',
          'the console can watch this conversation until ${result.endsAt}');
    } else {
      RendelLog.warn(_pairCodes[reason]!, result.message!);
    }
    return result;
  }

  /// The web SDK's codes, so one log pipeline reads both.
  static const _pairCodes = {
    RendelPairFailure.testOnly: 'pair_test_only',
    RendelPairFailure.notFound: 'pair_not_found',
    RendelPairFailure.rateLimited: 'pair_rate_limited',
    RendelPairFailure.failed: 'pair_failed',
  };

  /// How long a [pair] made before [init] waits for it.
  static const _clientWait = Duration(seconds: 10);

  /// The client, now or once [init] builds it. Bounded, unlike [identify]'s
  /// hand-over, because a future the host awaits must complete: an app that
  /// never calls [init] gets an answer saying so rather than a spinner.
  static Future<RendelApiClient?> _whenClient() {
    final api = _api;
    if (api != null) return Future.value(api);
    final waiting = Completer<RendelApiClient?>();
    _awaitingClient.add(waiting);
    return waiting.future.timeout(_clientWait, onTimeout: () {
      _awaitingClient.remove(waiting);
      return null;
    });
  }

  static void _handOverClient(RendelApiClient? client) {
    for (final waiting in _awaitingClient) {
      if (!waiting.isCompleted) waiting.complete(client);
    }
    _awaitingClient.clear();
  }

  static void addContextProvider(
    String key,
    Future<Map<String, dynamic>> Function() provider,
  ) {
    _providers[key] = provider;
  }

  /// Presents the thread as a full-height modal sheet.
  ///
  /// Returns without presenting when the copilot is disabled, so a kill
  /// switch published mid-session closes the entry point even where a host
  /// calls `open()` from its own menu rather than from [RendelLauncher].
  static Future<void> open(BuildContext context) async {
    // Whether this person sees Rendel, while it is still being asked (at most 3 s).
    if (_audience.waiting) {
      await _audience.settled;
      if (!context.mounted) return;
    }
    final api = _api;
    if (api == null || !isEnabled) return;
    // The messages waiting for this person, as cards at the top of what opens.
    unawaited(_refreshInbox());
    // And their conversation with the team, if one is open: its row says what came since.
    if (_supportTeam != null) unawaited(_supportOf(api).refreshUnread());
    // Support switched off since this app saw it on: it may be on again (qa4-k1-02).
    if (_supportWentOff) unawaited(_refreshConfig());
    // Already presented: in the bubble while a screen it opened is in front,
    // the launcher does what the bubble does. Over the app, a second sheet of
    // the same thread is not drawn.
    final presented = _presentation;
    if (presented != null) {
      presented.restore();
      return presented.done;
    }
    // The SDK's own microphone only where iOS will not close the app for it.
    // A host that brought its own recogniser answers for its own Info.plist.
    final microphone = _config.onDictate != null || await RendelPlatform.microphoneReady();
    // And Camera only where iOS will not close the app for it either.
    final camera = _config.onPickAttachment == null && await RendelPlatform.cameraReady();
    if (!context.mounted) return;
    // The manifest sync at init() may have lost its network — an app launched
    // in airplane mode, a cold start on a flaky link. Without this, every turn
    // of the session fails `manifest_unknown` and the error's own advice
    // ("close and reopen it") could never work. Unawaited on purpose: the sync
    // usually wins the race against the user's first send, and losing it once
    // costs one retryable error, not the session.
    if (!_manifestSynced) unawaited(_syncManifest());
    // The adoption funnel's middle step (analytics-roi T4); the server keeps
    // one a device a day.
    unawaited(api.sendEvent({'type': 'assistant_open'}));
    final controller = _ensureController(api);
    _presence ??= AppLifecycleListener(
      onHide: () {
        if (_presenting > 0) _sayAway(true);
      },
      onResume: _resumed,
    );
    // A block or a warning the app's team left for this person (0345), told as it opens.
    unawaited(api.standing(user: _user, locale: resolveLocale(_config.locale)).then((standing) {
      if (identical(api, _api)) controller.applyStanding(standing);
    }));
    // The last conversation, if this person had one within the hour and the
    // app has been relaunched since.
    unawaited(_restoreConversation(api, controller));
    // An answer whose stream was cut may have finished on the server since.
    unawaited(controller.recover());
    _events.add(RendelEvent.opened);
    // One recogniser per presentation, for the built-in dictation. It listens
    // in the app's locale or the phone's, never narrowed to `languages`: a
    // recogniser hears one language only, and a Turkish-only app made a
    // Russian phone's speaker into Turkish nonsense (Tuna 2026-10-22). The
    // answer follows whatever the words turn out to be.
    final speech = RendelSpeech(locale: resolveLocale(_config.locale));
    late final RendelPresentation presentation;
    presentation = _presentation = RendelPresentation(
      context: context,
      theme: themeOf,
      label: strings.backToAssistant,
      bubbleOffset: _config.bubbleOffset,
      openRoute: controller.tapAction,
      // The theme is chosen where the thread is drawn rather than here: it
      // depends on the device's dark mode, which can change while the thread
      // is open, and on [setThemeMode].
      thread: () => ValueListenableBuilder<int>(
        valueListenable: configRevision,
        builder: (context, _, thread) =>
            RendelThemeScope(theme: themeOf(context), child: thread!),
        child: ThreadScreen(
          strings: strings,
          // The host's own words win whole; the SDK's follow the language
          // the conversation is answered in.
          followAnswerLanguage: _config.strings == null,
          controller: controller,
          title: _config.assistantName,
          logoUrl: logoUrl,
          logoHeaders: logoHeaders,
          headline: _config.emptyStateTitle,
          subtitle: _config.emptyStateBody,
          suggestions: _config.suggestions,
          composerHint: _config.composerHint,
          attachIcon: _config.attachIcon,
          voiceIcon: _config.voiceIcon,
          sendIcon: _config.sendIcon,
          voiceFirst: _config.voiceFirst,
          feedback: _config.feedback,
          // The host's own picker and recogniser when it has them, the SDK's
          // when it does not — see `batteries.dart`. The stop control belongs
          // to whichever recogniser is listening.
          onPickAttachment: switch (_config.onPickAttachment) {
            final pick? => (_) => pick(),
            null => pickFrom,
          },
          // A host's picker stands in for all three, so the "+" opens it.
          attachSources: _config.onPickAttachment != null
              ? const [RendelAttachSource.files]
              : [
                  RendelAttachSource.photos,
                  if (camera) RendelAttachSource.camera,
                  RendelAttachSource.files,
                ],
          onDictate: _config.onDictate ?? (microphone ? speech.dictate : null),
          onStopDictating: _config.onDictate == null
              ? (microphone ? speech.stop : null)
              : _config.onStopDictating,
          // The built-in reports how loud the speaker is; voice mode's glow
          // swells with it.
          dictationLevel: _config.onDictate == null ? speech.level : null,
          dictationStarted: _config.onDictate == null ? speech.started : null,
          onNavigate: (action) => presentation.navigate(action),
          // Each answer's opening read aloud, on a test key as on a live one:
          // 0.58.4 silenced test keys on a misreading, and the owner testing
          // her own app heard nothing (Tuna 2026-10-23). Not at all where the
          // host or the app's console turned voice off.
          voice: _config.readAloud ? _voice : null,
          followups: RendelFollowups.instance.cards,
          onFollowupOpen: (id) => unawaited(openFollowup(context, id: id)),
          // An open conversation with the team waits at the top, for a host whose own button opens Rendel. With
          // Support off, the person's own conversations stay in Recent, to read why they closed (D4).
          support: _reachTeam != null ? _supportOf(api) : null,
          supportTeam: _reachTeam,
          supportMenu: supportOn && _supportMenu,
          onSupportOpen: () => unawaited(openSupport(presentation.origin)),
          onSupportThread: (id) => unawaited(openSupport(presentation.origin, thread: id)),
        ),
      ),
    );
    void syncMinimised() => minimised.value = presentation.minimised;
    presentation.addListener(syncMinimised);
    _presenting++;
    // Seen, and back in it.
    _answerUnseen = false;
    _sayWaiting();
    _sayAway(false);
    try {
      // Until it is closed, not until it shrinks into the bubble: the thread
      // is still mounted then, in the overlay.
      await presentation.done;
    } finally {
      _presenting--;
      presentation.removeListener(syncMinimised);
      minimised.value = false;
      if (identical(_presentation, presentation)) _presentation = null;
      // In the finally, so a sheet that throws on present does not leak an
      // `opened` with no `closed` into whatever the host wired this stream to.
      _events.add(RendelEvent.closed);
      if (_presenting == 0) {
        _sayAway(true);
        _sayWaiting();
      }
    }
  }

  /// The conversation, made the first time it is needed: on the first
  /// `open`, or by a follow-up opened before the thread ever was.
  static ConversationController _ensureController(RendelApiClient api) =>
      _controller ??= ConversationController(
        api: api,
        actions: _actions,
        cardSources: _cardSources,
        routes: _routes,
        sdkVersion: _config.sdkVersion,
        contextProviders: _providers,
        sandbox: _sandboxKey,
        onOpenUrl: _config.onOpenUrl ?? openLink,
        streamIdleTimeout: _config.streamIdleTimeout,
        locale: _config.locale,
        languages: _config.languages,
        onEvent: _events.add,
        onChange: _changes.add,
        onUnavailable: (reason) => _setAvailable(false, reason),
        user: () => _user,
        parallelReads: () => _parallelReads,
        readsAloud: () => _config.readAloud,
        supportOn: () => supportOn,
      )
        ..addListener(_controllerMoved)
        ..manifestHash = _currentManifestHash()
        ..onConversation = _rememberConversation
        ..onSupportHandoff = _onSupportHandoff
        ..onManifestUnknown = _resendManifest
        ..onOpenTeam = _onOpenTeam;

  /// The thread on screen, in its sheet or in the bubble. Null when the
  /// copilot is closed.
  static RendelPresentation? _presentation;

  /// The voice that reads each answer's opening aloud, one for the app's life.
  static final RendelVoice _voice = RendelVoice();

  /// A test key: the thread says so in its header.
  static bool get _sandboxKey => RegExp(r'^(rd|nc)_pk_test_').hasMatch(_appKey ?? '');

  /// Whether the server answered the last config on the draft channel: a test key, or a live key before
  /// Go live, which the server serves as the test key and never emails from (QA 2026-11-20 B4).
  static bool _servedDraft = false;

  /// How many thread sheets are on screen right now. `reset()` needs to know:
  /// a controller disposed under a mounted [ThreadScreen] leaves the composer
  /// ticking a disposed notifier on the next send.
  ///
  /// A counter, not a flag: a second `open()` over an already-open thread — a
  /// double-tapped launcher, a deep link — used to clear the flag when the
  /// inner sheet closed, while the outer one was still up.
  static int _presenting = 0;

  static void close(BuildContext context) => Navigator.of(context).maybePop();

  /// Opens "What I remember for you" as a sheet: the preferences Rendel
  /// keeps for the person signed in (signed out, for this device), each with
  /// Forget, and Forget all. For your app's own privacy or settings screen;
  /// the thread opens it from its chips too. Does nothing before [init].
  static Future<void> openMemory(BuildContext context) async {
    final api = _api;
    if (api == null) return;
    await showRendelMemory(
      context,
      memory: RendelMemory(api, user: () => _user),
      theme: themeOf(context),
      strings: strings,
    );
  }

  /// Opens the page where the person writes to your team (human support),
  /// for your app's own "Contact us": the thread they have, or, with none to
  /// go back to, a page whose first line starts one, so nobody who only looks
  /// leaves an empty conversation in your team's queue. Works while the
  /// assistant is paused too. While Support is off for this app, it opens
  /// only the conversation the person already has, to read why it closed and
  /// how to reach you, and starts none. False, with nothing shown, when
  /// Support is off and there is none, or the thread asked for by its id
  /// could not be read.
  static Future<bool> openSupport(BuildContext context, {String? thread}) => _openSupport(context, thread: thread);

  /// [openSupport], and the offer under an answer rated down (`trigger: 'offer'`),
  /// whose first line opens the thread with that answer's conversation.
  static Future<bool> _openSupport(BuildContext context, {String? thread, String trigger = 'open_support', String? conversationId}) async {
    final api = await _whenClient();
    // Switched off since this app saw it on: the config first, so Support on again opens the page as on (qa4-k1-02).
    if (_supportWentOff) await _refreshConfig();
    final on = _supportTeam != null;
    // Tapped before the launch's read of the kept team came back.
    if (!on && _keptTeam == null) await _loadKeptTeam();
    // With Support off, only a conversation this phone already had, and never the offer, which would start one (D4).
    final team = on || trigger == 'open_support' ? _reachTeam : null;
    void off() => RendelLog.warn('support_off', 'openSupport() was called but Support is off for this app');
    if (api == null || team == null) {
      off();
      return false;
    }
    final support = _supportOf(api);
    supportReply.value = null;
    // One of the person's conversations by its id (Recent, a push): a sorted one opens as it was.
    if (thread != null) {
      if (!await support.show(thread)) return false;
    } else if (on) {
      // The page opens at once and reads the thread the phone has; with none, the first line opens one (K3).
      support.begin(trigger, conversationId: conversationId);
    } else if (!await support.load() || support.value.value.threadId == null) {
      off();
      return false;
    }
    final camera = _config.onPickAttachment == null && await RendelPlatform.cameraReady();
    if (!context.mounted) return false;
    final controller = _ensureController(api);
    final exit = await showRendelSupport(
      context,
      support: support,
      team: team,
      assistant: _config.assistantName,
      onAction: controller.tapAction,
      canHandle: controller.handles,
      routeTitle: (route) => controller.routes[route]?.title,
      onPick: switch (_config.onPickAttachment) {
        final pick? => (_) => pick(),
        null => pickFrom,
      },
      onUpload: (file) => api.upload(file.bytes, file.mediaType, fileName: file.name),
      // The same sources as the assistant's +.
      sources: _config.onPickAttachment != null
          ? const [RendelAttachSource.files]
          : [
              RendelAttachSource.photos,
              if (camera) RendelAttachSource.camera,
              RendelAttachSource.files,
            ],
      theme: themeOf(context),
      // In the conversation's language, as the thread under it is drawn (`followAnswerLanguage`): over a Turkish
      // thread on an English phone the team's page was all English (Derya, F1132).
      strings: _config.strings ??
          switch (controller.answerLanguage) {
            final language? when RendelStrings.ships(language) => RendelStrings.forLocale(language),
            _ => strings,
          },
      language: _api?.drawnLanguage?.call(),
      supportOn: _supportOnForPage,
      // The team's page as the server sees it: a live key before Go live is the test key there, so no email goes.
      sandbox: _sandboxKey || _servedDraft,
    );
    // ✕ closes all of Rendel, as on the web.
    if (exit == SupportExit.closed) _presentation?.dismiss();
    // A thread opened by its id: the phone's current one is the session's again.
    await support.restore();
    // The count is read while Support is on; off, the server answers nothing for it.
    if (supportOn) unawaited(support.refreshUnread());
    // The way back is to Rendel's page, as on the web: opened now when the team's page came first (the launcher, a banner, a push, the app's "Contact us").
    if (exit == SupportExit.back && _presentation == null && isEnabled && context.mounted) unawaited(open(context));
    return true;
  }

  /// A turn handed the person to the team: the support page opens over the thread.
  static void _onSupportHandoff(String threadId) {
    final presentation = _presentation;
    if (presentation == null) return;
    // A new thread after a sorted one: the page starts from nothing, never under the last one's lines.
    _support?.handedTo(threadId);
    unawaited(openSupport(presentation.origin));
  }

  /// The team offered under an answer rated down, taken: the support page
  /// opens, and the person's first line opens the thread with this
  /// conversation, so the team sees the answer that failed.
  static void _onOpenTeam() {
    final presentation = _presentation;
    if (presentation == null) return;
    unawaited(_openSupport(presentation.origin, trigger: 'offer', conversationId: _controller?.conversationId));
  }

  /// Call on logout: clears the thread and the user. The next turn from this
  /// phone is anonymous until the next [identify], and the server is told, so
  /// the last person's follow-ups, inbox and push stop reaching this phone.
  static void reset() {
    // Somebody was signed in: what waits goes as them, and a new session starts.
    if (_user != null) _rotateSession();
    _endSession(forget: true);
    // Who sees Rendel is decided again, for a signed-out person.
    _audience.personChanged();
    if (_api != null) {
      unawaited(_sendSignOut());
    } else {
      _signOutUnsent = true;
    }
  }

  /// Told after the phone has forgotten the person: a failure here leaves the
  /// server's binding until the next turn, which says nobody is signed in.
  static Future<void> _sendSignOut() async {
    try {
      // Somebody signed in since: their identify has the device, and this would undo it.
      if (_user != null) return;
      await _api?.signOut();
    } catch (err) {
      RendelLog.warn('transport_failed', 'sign-out did not reach the server', error: err);
    }
  }

  static void _rotateSession() {
    RendelScreens.instance.flush();
    RendelAnalytics.instance.rotate();
  }

  // ————————————————————————— follow-ups —————————————————————————

  /// The "In the app" message waiting for this person, or null (design/plans/
  /// marketing-channels.md §3.10). [RendelLauncher] shows it on the app's
  /// screen while Rendel is closed, as a popup over itself or a banner across
  /// the top; an app with its own launcher can listen here and draw its own,
  /// with [openFollowup] and [dismissFollowup].
  static ValueListenable<RendelFollowup?> get followup => RendelFollowups.instance.current;

  /// Every message waiting for this person inside Rendel, whatever channel it
  /// went on: the thread shows them as cards at its top when it opens.
  static ValueListenable<List<RendelFollowup>> get followupCards => RendelFollowups.instance.cards;

  /// Whether the thread is on screen, in its sheet or in the bubble.
  static bool get isOpen => _presentation != null;

  /// Opens the conversation the server wrote for a follow-up: the waiting
  /// "In the app" one, or the card [id] from [followupCards]. False when there
  /// is none, or it could not be opened.
  static Future<bool> openFollowup(BuildContext context, {String? id}) async {
    final opening = id ?? RendelFollowups.instance.current.value?.id;
    if (opening == null) return false;
    return _openFollowupById(context, opening);
  }

  /// Puts a follow-up away, the waiting one or the card [id]; it is not shown again.
  static void dismissFollowup([String? id]) => RendelFollowups.instance.dismiss(id);

  /// A push from Rendel, tapped: opens the conversation it is about and
  /// returns true. False for a push that is not Rendel's, which the app
  /// handles itself.
  ///
  /// ```dart
  /// FirebaseMessaging.onMessageOpenedApp.listen(
  ///   (message) => Rendel.handlePush(context, message.data),
  /// );
  /// ```
  ///
  /// [context] is one below the app's navigator, a screen's, as for [open];
  /// `rendel_push` wires all of this for you.
  static Future<bool> handlePush(BuildContext context, Map<String, dynamic> data) async {
    // The team wrote back: their page opens on the thread.
    final thread = data['rendel_support'];
    if (data['rendel'] == '1' && thread is String && thread.isNotEmpty) {
      await _whenClient();
      if (!context.mounted) return false;
      // At the line itself: the page opens at "New", on the thread the push was for.
      return openSupport(context, thread: thread);
    }
    final id = data['rendel_followup'];
    if (data['rendel'] != '1' || id is! String || id.isEmpty) return false;
    // A cold start from a push can tap before init has its client.
    await _whenClient();
    if (!context.mounted) return false;
    return _openFollowupById(context, id);
  }

  /// An address your app was opened with: when it carries a conversation from
  /// another door (`rendel_handoff`, from "Continue in the app" on your link
  /// or website), opens the thread on that conversation and returns true.
  /// False for an address that is not Rendel's, which the app handles itself.
  ///
  /// ```dart
  /// // Wherever your app receives its deep links:
  /// if (await Rendel.handleLink(context, uri)) return;
  /// ```
  ///
  /// The address works once, for ten minutes, and carries the conversation,
  /// never who the person is: signed out here, they are signed out in it.
  static Future<bool> handleLink(BuildContext context, Uri uri) async {
    final token = handoffTokenOf(uri);
    if (token == null) return false;
    final api = await _whenClient();
    if (_audience.waiting) await _audience.settled;
    if (api == null || !isEnabled || !context.mounted) return false;
    final controller = _ensureController(api);
    if (controller.busy) return false;
    final conversationId = await api.redeemHandoff(token);
    var history = const <Map<String, dynamic>>[];
    if (conversationId != null) {
      try {
        history = await api.fetchMessages(conversationId);
      } catch (_) {
        // Taken, but not readable now: the thread opens as it was.
      }
    }
    final loaded = conversationId != null && history.isNotEmpty;
    if (loaded) {
      controller.loadHistory(conversationId, history);
    } else {
      RendelLog.warn('handoff_failed', 'the conversation this address carried could not be opened: it was used already, or more than ten minutes passed');
    }
    if (context.mounted) unawaited(open(context));
    return true;
  }

  /// This conversation, carried on at another door: `'web'` (your website) or
  /// `'link'` (your link). The address that continues it there, for your app
  /// to open, or null when there is no conversation yet or the app has no
  /// such door. It works once, for ten minutes.
  static Future<Uri?> continueIn(String to) async {
    final api = _api;
    final conversationId = _controller?.conversationId;
    if (api == null || conversationId == null || !const {'app', 'web', 'link'}.contains(to)) return null;
    final url = await api.createHandoff(conversationId, to);
    return url == null ? null : Uri.tryParse(url);
  }

  /// The device's push token, for follow-ups by push: the Firebase token, again
  /// on every refresh, and null when the person turns notifications off.
  /// [timezone] is the device's IANA zone where the app knows it
  /// (`rendel_push` does); without it, the offset is sent.
  ///
  /// [apns] says the token is an iOS device token, which Rendel sends
  /// straight to Apple with the app's key (no Firebase): `rendel_push` reads
  /// it, with the build's push environment, bundle id and Team ID.
  /// [androidPackage] names the Android app a Firebase token belongs to, so
  /// Settings › Channels can say when it is missing from the Firebase project.
  static Future<void> setPushToken(String? token, {String? timezone, RendelApnsToken? apns, String? androidPackage}) async {
    final api = await _whenClient();
    if (api == null) return;
    final platform = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => null,
    };
    if (platform == null) {
      RendelLog.warn('push_platform', 'setPushToken is for iOS and Android; nothing was sent');
      return;
    }
    await api.setPushToken(
      token: token,
      platform: platform,
      timezone: timezone ?? offsetZone(DateTime.now().timeZoneOffset),
      locale: resolveLocale(_config.locale),
      provider: apns == null ? null : 'apns',
      environment: apns?.environment,
      topic: apns?.bundleId ?? androidPackage,
      teamId: apns?.teamId,
    );
  }

  /// The Firebase options for this Android app, read by Rendel from the
  /// service account in Settings › Channels: what `rendel_push` starts
  /// Firebase with when the app has no Firebase of its own. Null while push
  /// is not set up there.
  static Future<Map<String, String>?> pushFirebaseOptions(String androidPackage) async {
    final api = await _whenClient();
    return api?.pushFirebaseOptions(androidPackage);
  }

  // ————————————————————————— screens and goals —————————————————————————

  /// Add to your app's navigator, and every screen it shows is counted as a
  /// screen view, and each question carries the screen it was asked on
  /// (design/plans/screens-goals.md):
  ///
  /// ```dart
  /// MaterialApp(navigatorObservers: [Rendel.navigatorObserver], ...);
  /// GoRouter(observers: [Rendel.navigatorObserver], ...);
  /// ```
  ///
  /// A page's name is its route's (`RouteSettings.name`), with its ids taken
  /// out: `/orders/8812?tab=2` is `/orders/:id`. A page Rendel opened from a
  /// screen registered with [registerRoute] is called by that screen's
  /// title. Dialogs, sheets and pages pushed without a name are not
  /// screens of their own; name those with [setScreen]. The same screen twice
  /// in a row is one view. Views are counted from launch, on every device,
  /// whether or not Rendel is opened, and sent once [init] has run: every 15
  /// seconds, at 40, and when the app goes to the background. One navigator:
  /// the app's root one.
  static final NavigatorObserver navigatorObserver = RendelNavigatorObserver();

  /// Names the screen on top yourself, where the route's name says too
  /// little: a page pushed without one, tabs inside one page. Holds for that
  /// page, back to it included, until the next call; null hands it back to
  /// the route's name. At most 120 characters. Safe to call before [init].
  static void setScreen(String? name) {
    if (name == null) return RendelScreens.instance.name(null);
    final given = name.trim();
    if (given.isEmpty) {
      RendelLog.warn('invalid_screen', 'setScreen needs a name, or null to name screens by their route again');
      return;
    }
    RendelScreens.instance.name(given.length > maxScreenName ? given.substring(0, maxScreenName) : given);
  }

  /// Something the person did that the app wants counted.
  ///
  /// `'purchase'` takes `{'value': 549.9, 'currency': 'TRY', 'items': [...]}`,
  /// which Follow-ups credits to the follow-up they last opened (R2). Any
  /// other name is an event: lowercase letters, digits and `_`, a letter
  /// first, at most 40 characters, with flat properties (product-analytics.md
  /// §2.2):
  ///
  /// ```dart
  /// Rendel.track('signup');
  /// Rendel.track('add_to_cart', {'product': 'Espresso', 'price': 3.5});
  /// Rendel.track('booking', {'value': 120, 'currency': 'TRY'});
  /// ```
  ///
  /// At most 20 properties, each a String (255 characters at most), a number,
  /// a bool or null; a string that looks like an email, a phone or a card
  /// number is sent as `[masked]`. `value` with its `currency` is the event's
  /// worth. The console marks which events are goals. Nothing is sent while
  /// [setAnalyticsEnabled] is off. Never a throw: a malformed call is logged,
  /// and a property that is not kept is named in the log.
  static void track(String name, [Map<String, dynamic> props = const {}]) {
    if (!RendelAnalytics.instance.enabled) return;
    if (name != 'purchase') return _trackEvent(name, props);
    final value = props['value'];
    final given = props['currency'];
    final currency = given is String ? given.trim().toUpperCase() : '';
    if (value is! num || !value.isFinite || value < 0 || !RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      RendelLog.warn(
        'invalid_purchase',
        'track("purchase") needs a value of 0 or more and a three-letter currency code such as "TRY"',
      );
      return;
    }
    final items = props['items'];
    // Checked again once init has read the switch this device kept.
    unawaited(_whenClient().then((api) => !RendelAnalytics.instance.enabled ? null : api?.sendEvent({
          'type': 'purchase',
          'value': value,
          'currency': currency,
          if (items is List) 'items': items.take(20).toList(),
        })));
  }

  static void _trackEvent(String name, Map<String, dynamic> props) {
    if (!analyticsName.hasMatch(name)) {
      RendelLog.warn(
        'invalid_goal',
        'track("$name") is not counted: an event\'s name is lowercase letters, digits and _, starting with a letter, at most 40 characters',
      );
      return;
    }
    final value = props['value'];
    final given = props['currency'];
    final currency = given is String ? given.trim().toUpperCase() : '';
    if (value != null &&
        (value is! num || !value.isFinite || value < 0 || value > 1000000000 || !RegExp(r'^[A-Z]{3}$').hasMatch(currency))) {
      RendelLog.warn(
        'invalid_goal',
        'track("$name") with a value needs a value of 0 or more and a three-letter currency code such as "TRY"',
      );
      return;
    }
    final dropped = <String>[];
    final clean = cleanProps({
      for (final MapEntry(:key, :value) in props.entries)
        if (key != 'value' && key != 'currency') key: value,
    }, dropped: dropped);
    if (dropped.isNotEmpty) {
      RendelLog.warn(
        'invalid_prop',
        'track("$name") kept no ${dropped.map((k) => '"$k"').join(', ')}: a name is lowercase letters, digits and _, '
            'a value a string, number, boolean or null, and 20 at most',
      );
    }
    RendelScreens.instance.add({
      'type': 'event',
      'name': name,
      if (clean.isNotEmpty) 'props': clean,
      if (value != null) ...{'value': value, 'currency': currency},
      'at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Super properties: sent once per session rather than on every event, and
  /// kept on the device across launches. Set or replace, at most 20 in all,
  /// the same rules as [track]'s properties. A change in the middle of a
  /// session applies to the whole of it.
  ///
  /// ```dart
  /// Rendel.register({'plan': 'pro', 'beta': true});
  /// ```
  static void register(Map<String, dynamic> props) => RendelAnalytics.instance.register(props);

  /// Removes one super property; see [register].
  static void unregister(String key) => RendelAnalytics.instance.unregister(key);

  /// Whether this device counts screen views, taps, events and sessions;
  /// on unless the app turns it off. Wire it to your consent setting: off
  /// drops what waits and sends nothing more, and the choice is kept across
  /// launches. The assistant keeps working either way.
  static void setAnalyticsEnabled(bool enabled) => RendelAnalytics.instance.setEnabled(enabled);

  /// The person's answer, for an app with "Wait for the user's consent" on in
  /// Settings: true starts taps and screen views, false stops them and drops
  /// what waits. Not kept: call it on every start, after reading your own
  /// record of it. Safe to call before [init].
  static void setAnalyticsConsent(bool given) {
    RendelAnalytics.instance.consent = given;
    RendelScreens.instance.consentChanged();
  }

  /// Whether this device counts screen views, taps, events and sessions.
  static bool get analyticsEnabled => RendelAnalytics.instance.enabled;

  static const _followupEvery = Duration(minutes: 10);
  static DateTime? _followupAsked;

  /// How often opening Rendel reads its cards again; a quick close and reopen does not.
  static const _inboxEvery = Duration(seconds: 30);
  static DateTime? _inboxAsked;

  /// The messages waiting inside Rendel for this person, read when it opens.
  static Future<void> _refreshInbox() async {
    final api = _api;
    if (api == null || !isEnabled) return;
    final now = DateTime.now();
    final asked = _inboxAsked;
    if (asked != null && now.difference(asked) < _inboxEvery) return;
    _inboxAsked = now;
    final cards = await api.followupInbox();
    if (identical(api, _api)) RendelFollowups.instance.setInbox(cards);
  }
  static AppLifecycleListener? _foreground;

  /// Asks whether there is a follow-up for this device: after init, and when
  /// the app comes back to the front, at most every ten minutes. One that is
  /// waiting is not asked over.
  static Future<void> _checkFollowup() async {
    try {
      _foreground ??= AppLifecycleListener(onResume: () {
        unawaited(_checkFollowup());
        // Who sees Rendel: a verdict ten minutes old is asked again.
        _audience.recheck();
      });
    } catch (_) {
      // No binding yet: init ran before runApp. The next launch asks again.
    }
    final api = _api;
    if (api == null || !isEnabled || RendelFollowups.instance.current.value != null) return;
    final now = DateTime.now();
    final asked = _followupAsked;
    if (asked != null && now.difference(asked) < _followupEvery) return;
    _followupAsked = now;
    final next = await api.nextFollowup();
    if (next != null && identical(api, _api)) RendelFollowups.instance.current.value = next;
  }

  /// The conversation the server opened on a follow-up, loaded as history,
  /// and the thread opened on it. A turn still running keeps its thread.
  static Future<bool> _openFollowupById(BuildContext context, String id) async {
    if (_audience.waiting) await _audience.settled;
    final api = _api;
    if (api == null || !isEnabled) return false;
    final controller = _ensureController(api);
    if (controller.busy) return false;
    final conversationId = await api.openFollowup(id);
    var history = const <Map<String, dynamic>>[];
    if (conversationId != null) {
      try {
        history = await api.fetchMessages(conversationId);
      } catch (_) {
        // Opened, but not readable now: the thread opens as it was.
      }
    }
    // Opened: gone from the app's screen and from Rendel's cards.
    RendelFollowups.instance.forget(id);
    final loaded = conversationId != null && history.isNotEmpty;
    if (loaded) {
      controller.loadHistory(conversationId, history);
    } else {
      RendelLog.warn('followup_open_failed', "the follow-up's conversation could not be loaded; the thread opens as it was");
    }
    if (context.mounted) unawaited(open(context));
    return loaded;
  }

  /// [forget] is the logout: the stored user goes too. Without it this is
  /// what a process ending does to the SDK, and the device keeps who it was.
  static void _endSession({required bool forget}) {
    _user = null;
    _identity = null;
    // The thread with the team was this person's.
    _support?.reset();
    _supportCheckedFor = null;
    supportUnread.value = 0;
    // And what waited for them.
    _answerUnseen = false;
    _awaySaid = null;
    waiting.value = RendelWaiting.none;
    if (forget) {
      unawaited(_storeUser(''));
      // And the conversation a relaunch would open on, with the thread or
      // without one open: two people with no id told apart shared it (Vitalo).
      _rememberConversation(null);
      // A follow-up was for whoever was signed in, on the app's screen and inside Rendel.
      RendelFollowups.instance.clear();
      _inboxAsked = null;
    }
    final controller = _controller;
    if (controller == null) return;
    // A process ending leaves the conversation a relaunch opens on; a logout
    // forgets it with the thread.
    if (!forget) controller.onConversation = null;
    controller.reset();
    // Dropping the reference without disposing leaked the controller's
    // notifier and every listener on it, one per logout. Disposing while the
    // sheet is still up would throw instead, so a reset that lands mid-session
    // clears the thread in place and the next `open()` reuses the same
    // controller — which is now empty, which is what reset promised.
    if (_presenting > 0) return;
    controller.dispose();
    _controller = null;
  }

  /// Puts the SDK back to the state a fresh process starts in.
  ///
  /// `reset()` is the logout call: it clears the thread and the user binding
  /// and deliberately leaves the client, the key and the registered actions
  /// alone, because the app is still the same app. A test suite needs the
  /// other thing — two `init()` calls in one process accumulated actions from
  /// the first into the second, so the second test saw a manifest the code
  /// under test never registered.
  ///
  /// [relaunch] keeps what the device stores — the signed-in user — so a test
  /// can check what a cold start restores.
  @visibleForTesting
  static void resetForTest({bool relaunch = false}) {
    _endSession(forget: !relaunch);
    if (!relaunch) _manifestSentStore = null;
    _launcherKind = null;
    _launcherThisRun = null;
    _launcherPictured = false;
    // A test that ends with the sheet up never pops it, so the count stayed
    // above zero, `_endSession` kept the controller, and the next test's
    // thread talked through the previous test's client. Dropped rather than
    // disposed: the tree that listened to it may not be torn down yet.
    _controller = null;
    _presenting = 0;
    _presentation = null;
    RendelPresentation.bubbleAt = null;
    minimised.value = false;
    _wasBusy = false;
    _presence?.dispose();
    _presence = null;
    RendelPlatform.resetForTest();
    _api = null;
    _signOutUnsent = false;
    _handOverClient(null);
    _appKey = null;
    _actions.clear();
    _routes.clear();
    _providers.clear();
    _manifestSynced = false;
    _manifestEdits = 0;
    _manifestSyncing = null;
    _configEtag = null;
    _servedDraft = false;
    // Support is off until a config says otherwise, and the thread was made with the last client.
    _supportTeam = null;
    _keptTeam = null;
    _support = null;
    _supportRecheck = false;
    _supportCheckedFor = null;
    _supportWentOff = false;
    _recheckConfig();
    _supportBeat?.cancel();
    _supportBeat = null;
    _supportTicked = null;
    rendelPublishedLanguages = const [];
    rendelOwnSites = const [];
    _store = RendelMemoryConfigStore();
    _theme = RendelTheme.paper();
    _codeTheme = _theme;
    _darkTheme = _codeDarkTheme = RendelTheme.deep();
    _themeMode = RendelThemeMode.system;
    _refusal = null;
    _appliedSignature = null;
    _parallelReads = true;
    _config = const RendelConfig();
    RendelLook.consoleLines = const {};
    _logoAssetId = null;
    _launcherIconAssetId = null;
    _codeConfig = _config;
    RendelFollowups.instance
      ..clear()
      ..send = null;
    _followupAsked = null;
    _inboxAsked = null;
    _foreground?.dispose();
    _foreground = null;
    RendelScreens.instance.resetForTest();
    RendelAnalytics.instance.resetForTest();
    RendelTaps.instance.resetForTest();
    // A relaunch keeps what the device kept, as for the signed-in user.
    if (!relaunch) _analyticsStore = null;
    if (!relaunch) _conversationStore = null;
    if (!relaunch) _keptTeamStore = null;
    _restoreAsked = false;
    restoreWithin = const Duration(hours: 1);
    // Everyone sees Rendel until a config says otherwise; a relaunch keeps the verdict the device kept.
    if (!relaunch) _audienceStore = null;
    _audience = _newAudience();
  }

  // ————————————————————————— remote config —————————————————————————

  /// Applies the last payload this device stored, if any. Never touches the
  /// network, so it is safe to await on the launch path.
  static Future<void> _applyCachedConfig() async {
    try {
      final cached = await _store.read();
      if (cached == null) return;
      final parsed = RendelRemoteConfig.tryParse(cached);
      if (parsed == null) return;
      _configEtag = parsed.etag;
      _apply(parsed);
    } catch (err) {
      // A corrupt cache is not a launch failure. The code config stands.
      RendelLog.warn('config_unreadable', 'cached config ignored', error: err);
    }
  }

  static Future<void> _refreshConfig() async {
    final api = _api;
    if (api == null || !_codeConfig.remoteConfig) return;
    final answer = await api.fetchConfig(etag: _configEtag, launcher: _launcherKind);
    // Null is an error status the SDK does not act on: no new config today.
    if (answer == null) return;
    // The API could not be reached: say so on [available], and look again
    // every minute. The launcher stays; a question fails with a retry.
    if (answer.unreachable) {
      _setAvailable(false, 'unreachable');
      return;
    }
    // Reached again. A 304 or a refusal carries no `available`, so the
    // unreachable state is cleared here; a 200 sets it from its body below.
    if (_unavailable == 'unreachable') _setAvailable(true);
    _refuse(answer.refusal);
    // A 304, or a refusal: nothing to apply.
    final body = answer.body;
    if (body == null) return;
    try {
      final said = jsonDecode(body);
      if (said is Map) {
        _setAvailable(said['available'] != false, said['unavailable_reason'] is String ? said['unavailable_reason'] as String : null);
      }
    } catch (_) {
      // Unreadable is handled below; availability stays as it was.
    }
    final parsed = RendelRemoteConfig.tryParse(body, etag: answer.etag);
    if (parsed == null) {
      RendelLog.warn('config_unreadable', 'published config was unreadable; ignoring it');
      return;
    }
    _configEtag = parsed.etag;
    _apply(parsed);
    try {
      await _store.write(parsed.toCache());
    } catch (err) {
      // A store that cannot write costs the next launch its head start and
      // nothing else.
      RendelLog.warn('config_cache_write_failed', 'config cache write failed', error: err);
    }
  }

  /// The server refusing this app its copilot, or no longer refusing it
  /// (design/AI-SETUP.md §2.6).
  ///
  /// `app_not_live` is a live key in a build made before anyone pressed Go
  /// live — the developer's own mistake, never the user's. So the launcher
  /// goes, nobody is shown an error they cannot act on, and the developer
  /// gets one line saying what to do, at warning rather than debug so a sink
  /// that drops debug still shows it. Once a later answer is a 200 or a 304
  /// the app is live and the launcher comes back.
  static void _setAvailable(bool yes, [String? reason]) {
    final next = yes ? null : (reason ?? 'unavailable');
    if (next == _unavailable) return;
    _unavailable = next;
    if (next != null) {
      RendelLog.warn(
        'unavailable',
        'New conversations are paused ($next); Rendel stays on screen and answers with a notice until they can start again.',
      );
    }
    _recheckConfig();
    available.value = next == null;
    configRevision.value++;
  }

  /// How often the config is being read again; null while it is not.
  static Duration? _recheckEvery;

  /// Read again on a beat and when the app comes back while new conversations are paused, back without a restart
  /// once credit is added, the budget raised or a new day begins; and while Support, switched off since this app saw
  /// it on, may be on again (qa4-k1-02).
  static void _recheckConfig() {
    final every = _unavailable == 'unreachable'
        ? const Duration(minutes: 1)
        : _unavailable != null || _supportWentOff
            ? const Duration(minutes: 5)
            : null;
    if (every == _recheckEvery) return;
    _recheckEvery = every;
    _recheck?.cancel();
    _recheck = every == null ? null : Timer.periodic(every, (_) => unawaited(_refreshConfig()));
    if (every != null) {
      _lifecycle ??= AppLifecycleListener(onResume: () {
        if (_unavailable != null || _supportWentOff) unawaited(_refreshConfig());
      });
    }
  }

  static void _refuse(String? code) {
    if (code == _refusal) return;
    _refusal = code;
    if (code == 'app_not_live') {
      RendelLog.warn(
        'app_not_live',
        'This app has not gone live, so the server refuses its live key and '
            'Rendel is hidden. Use the test key (rd_pk_test_…) while you '
            'build, or press Go live in the Rendel console.',
      );
    } else if (code == 'app_suspended') {
      RendelLog.report(
        RendelLogLevel.debug,
        'app_suspended',
        'This app is suspended in the Rendel console, so Rendel is hidden.',
      );
    }
    configRevision.value++;
  }

  /// Layers a payload over the ORIGINAL code config, never over the last
  /// applied one, and audits the result the same way `init()` audits a
  /// hand-mapped theme.
  static void _apply(RendelRemoteConfig remote) {
    _servedDraft = remote.channel == 'draft';
    // Before the empty check: an app that published no look can still be
    // switched to one read at a time.
    _parallelReads = remote.parallelReads;
    // Who sees Rendel: sent only when a rule applies to this device; absent, everyone does.
    _audience.setHint(remote.audience);
    RendelAnalytics.instance
      ..capture = remote.capture
      ..captureKnown = true;
    RendelScreens.instance.consentChanged();
    // The launcher's count is read with the config: at launch and when the app comes back.
    final wasOn = _supportTeam != null;
    _supportTeam = remote.supportTeam;
    _supportMenu = remote.supportMenu;
    // On again after this app saw it switched off: the team's page draws the box again (qa4-k1-02).
    if (_supportTeam != null && _supportWentOff) _support?.redraw();
    _supportWentOff = _supportTeam == null && (wasOn || _supportWentOff);
    _recheckConfig();
    if (_supportTeam != null) {
      if (_api case final api?) unawaited(_supportOf(api).refreshUnread());
      _supportBeat ??= Timer.periodic(const Duration(seconds: 30), (_) => unawaited(supportTick()));
    } else {
      supportUnread.value = 0;
      _supportBeat?.cancel();
      _supportBeat = null;
    }
    // The languages the persona answers in, which the SDK's own words follow
    // the phone into (`resolveSpokenLocale`): the launcher redraws in them.
    if (!listEquals(rendelPublishedLanguages, remote.publishedLanguages)) {
      rendelPublishedLanguages = remote.publishedLanguages;
      configRevision.value++;
    }
    // The app's own sites: a link anywhere else asks before it opens (decision 9).
    rendelOwnSites = remote.ownSites;
    if (remote.isEmpty) return;
    // Compared by PAYLOAD, not by object identity. `copyWith` always
    // allocates, so an identity check never held and the launcher rebuilt on
    // every refresh whether or not anything about it had moved.
    final signature = remote.toCache();
    if (signature == _appliedSignature) return;
    _appliedSignature = signature;
    _theme = remote.applyTo(_codeTheme);
    _darkTheme = remote.applyToDark(_codeTheme, _codeDarkTheme);
    _config = remote.applyToConfig(_codeConfig);
    RendelLook.consoleLines = remote.suggestionLines;
    _logoAssetId = remote.logoAssetId;
    _launcherIconAssetId = remote.launcherIconAssetId;
    rendelCardTemplates = remote.cardTemplates;
    auditContrast(_theme);
    auditContrast(_darkTheme);
    configRevision.value++;
  }

  /// The payload currently on screen, so an unchanged republish is a no-op.
  static String? _appliedSignature;

  /// The published logo's id, if the customer set one.
  static String? _logoAssetId;

  /// Where the thread fetches the logo from.
  ///
  /// Built here rather than carried in the payload: the base is the host's own
  /// `apiBaseUrl` and the id is a uuid, so the only host a device is ever sent
  /// to is the one it was already configured to talk to. The id is in the
  /// query as well as in the path so that a new logo is a new URL and the old
  /// one falls out of the image cache on its own.
  static String? get logoUrl {
    final id = _logoAssetId;
    if (id == null) return null;
    return '${_config.apiBaseUrl}/v1/apps/logo?v=$id';
  }

  /// The customer's own launcher icon's id, if one is published.
  static String? _launcherIconAssetId;

  /// Where the launcher fetches the customer's own icon from, while
  /// `launcherIcon` is `custom`: built like [logoUrl] and fetched with
  /// [logoHeaders], for the same reasons.
  static String? get launcherIconUrl {
    final id = _launcherIconAssetId;
    if (id == null || _config.launcherIcon != 'custom') return null;
    return '${_config.apiBaseUrl}/v1/apps/launcher-icon?v=$id';
  }

  /// Called by [RendelLauncher] as it draws: whether it is the app's own
  /// ([RendelLauncher.builder]). Appearance then says its launcher look is
  /// not what the app draws. Kept for the next launch, and sent at once
  /// when it changed. You need not call it.
  static void launcherDrawn({required bool own}) {
    final kind = own || _launcherThisRun == 'own' ? 'own' : 'rendel';
    if (kind == _launcherThisRun) return;
    _launcherThisRun = kind;
    final key = _appKey;
    if (kind == _launcherKind || key == null) return;
    _launcherKind = kind;
    unawaited(_defaultStore('rendel_launcher_kind_$key').write(kind).catchError((Object _) {}));
    unawaited(_refreshConfig());
  }

  /// Whether this run has sent, or tried to send, its own launcher's picture.
  static bool _launcherPictured = false;

  /// Called by [RendelLauncher] once the launcher has settled on screen: its
  /// picture and where it sits, in logical points. Appearance shows an app's
  /// own button ([RendelLauncher.builder]) as this picture and draws Rendel's
  /// at this place, where the app put it. Sent once a run, and only when it
  /// changed since this device last sent it. You need not call it.
  static Future<void> launcherPictured(Uint8List png, Rect rect, Size screen) async {
    if (_launcherPictured) return;
    _launcherPictured = true;
    final api = _api;
    final key = _appKey;
    if (api == null || key == null) return;
    final sign = _pictureSign(png, rect, screen);
    final store = _defaultStore('rendel_launcher_snapshot_$key');
    try {
      if (await store.read().timeout(RendelDeviceId.storeTimeout) == sign) return;
    } catch (_) {
      // Unknown: sent again, and the server keeps one picture.
    }
    if (!await api.sendLauncherSnapshot(png, rect, screen)) return;
    try {
      await store.write(sign);
    } catch (_) {
      // Sent again next launch; the server keeps one picture.
    }
  }

  /// A short sign of a picture and its place, to tell a changed one from the last.
  static String _pictureSign(Uint8List png, Rect rect, Size screen) {
    var hash = 0x811c9dc5;
    for (final byte in png) {
      hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
    }
    final place = [rect.left, rect.top, rect.width, rect.height, screen.width, screen.height].map((n) => n.toStringAsFixed(1)).join(',');
    return '${png.length}:$hash:$place';
  }

  /// [_launcherKind] as the last run left it, unless this one has drawn already.
  static Future<void> _recallLauncherKind() async {
    final key = _appKey;
    if (key == null) return;
    try {
      final kind = await _defaultStore('rendel_launcher_kind_$key').read().timeout(RendelDeviceId.storeTimeout);
      if (kind == 'own' || kind == 'rendel') _launcherKind ??= kind;
    } catch (_) {
      // Unknown this launch: the console keeps what it was told before.
    }
  }

  /// Where a dragged launcher's place is kept on this device, one per app
  /// key. Null before [init].
  static String? get launcherPlaceKey {
    final key = _appKey;
    return key == null ? null : 'rendel_launcher_place_$key';
  }

  /// The words the thread is drawn with.
  ///
  /// The host's set wins whole. Null means it never said, and the SDK answers
  /// with the language it is already answering in — the same tag the handshake
  /// sends, so "Confirm" and the sentence above it cannot disagree.
  /// The SDK's own words, in the app's locale, else the phone's language when
  /// the assistant answers in it, else English when it answers in English,
  /// else its first language ([resolveSpokenLocale]).
  /// The words the SDK is drawing in: the host's [RendelConfig.strings], or
  /// the shipped set for the language it answers in. The launcher sits in
  /// the host's tree, outside the thread's scope, and reads them here.
  static RendelStrings get strings =>
      _config.strings ??
      RendelStrings.forLocale(
        resolveSpokenLocale(_config.locale, _config.languages),
      );

  /// The key the logo request presents, the same one every other call sends.
  static Map<String, String> get logoHeaders {
    final key = _appKey;
    return key == null ? const {} : {'x-rendel-key': key};
  }

  // ————————————————————————— internals —————————————————————————

  static String? _cachedHash;

  static String? _currentManifestHash() {
    if (_actions.isEmpty && _routes.isEmpty) return null;
    return _cachedHash ??= hashManifest(_manifest());
  }

  static Map<String, dynamic> _manifest() =>
      buildManifest(_actions.values, routes: _routes.values);

  /// One manifest request at a time, the last one always the newest.
  ///
  /// Each registration asks for a sync, and an app registers several in a row
  /// right after `init`. Sent side by side, those requests raced: each carried
  /// the routes registered so far, the server keeps whichever arrived last,
  /// and a build could land with one screen missing (found by the AI setup
  /// eval, 0.45.0). So a sync asked for while one is in flight is folded into
  /// one more pass after it, with everything registered by then.
  static Future<void> _syncManifest() {
    final api = _api;
    if (api == null || _manifestSynced) return Future.value();
    final running = _manifestSyncing;
    if (running != null) return running.then((_) => _syncManifest());
    final pass = _sendManifest(api).whenComplete(() => _manifestSyncing = null);
    _manifestSyncing = pass;
    return pass;
  }

  static Future<void> _sendManifest(RendelApiClient api) async {
    // Sent with nothing registered too (§9.7): an empty manifest is how the
    // console tells "the SDK is in and has no screens yet" from "the SDK is
    // not in", which is a setup step of its own.
    // A microtask first, so registrations made in the same breath as the one
    // that asked are in this pass rather than the next.
    // A microtask, not a timer: a widget test's clock never advances a timer
    // it was not told about, and a pending one fails the test.
    await Future<void>.microtask(() {});
    final edits = _manifestEdits;
    _cachedHash = null;
    final sent = '$_appKey ${_config.sdkVersion} ${_currentManifestHash() ?? 'empty'}';
    final already = await _sentManifests();
    if (already.containsKey(sent)) {
      _manifestSynced = edits == _manifestEdits;
      _controller?.manifestHash = _currentManifestHash();
      return;
    }
    try {
      await api.syncManifest(_manifest(), _config.sdkVersion);
      final kept = ({...already, sent: DateTime.now().millisecondsSinceEpoch}.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value)))
          .take(8);
      unawaited(_manifestSent
          .write(jsonEncode({for (final entry in kept) entry.key: entry.value}))
          .timeout(RendelDeviceId.storeTimeout)
          .catchError((Object _) {}));
      // Only if nothing was registered while it was on the wire; otherwise
      // the queued pass sends the newer manifest.
      _manifestSynced = edits == _manifestEdits;
      _controller?.manifestHash = _currentManifestHash();
    } catch (err) {
      RendelLog.warn('manifest_sync_failed',
          'manifest sync failed; it is retried the next time open() runs',
          error: err);
    }
  }

  /// Sends the manifest again although this install remembers sending it:
  /// the server said it does not know it (`manifest_unknown`).
  static Future<void> _resendManifest() async {
    try {
      await _manifestSent.write('{}').timeout(RendelDeviceId.storeTimeout);
    } catch (_) {
      // A store that cannot be written is read as empty next time anyway.
    }
    _manifestSynced = false;
    await _syncManifest();
  }

  /// The manifests this install sent in the last day ("key sdk hash" → when).
  /// Several, because an app that registers after `init` sends the part
  /// before the whole.
  static Future<Map<String, int>> _sentManifests() async {
    try {
      final stored = await _manifestSent.read().timeout(RendelDeviceId.storeTimeout);
      if (stored == null || stored.isEmpty) return {};
      final now = DateTime.now().millisecondsSinceEpoch;
      return {
        for (final entry in (jsonDecode(stored) as Map).entries)
          if (entry.value is int &&
              now - (entry.value as int) >= 0 &&
              now - (entry.value as int) < const Duration(days: 1).inMilliseconds)
            entry.key as String: entry.value as int,
      };
    } catch (_) {
      return {};
    }
  }

  /// The anonymous per-install id this run is sending as `X-Rendel-Device`.
  ///
  /// Public because it is the one identifier that ties a user's report to the
  /// rows behind it: `/docs/resources/support` asks for it, and a host that
  /// runs its own support tooling should be able to attach it without
  /// guessing. Null before [init] completes.
  ///
  /// See [RendelConfig.deviceIdStore] for making it survive a relaunch.
  static String? get deviceId => _deviceId;
  static String? _deviceId;

  /// The preferences on a device; memory under `flutter test`.
  ///
  /// Under the test binding a platform channel nobody mocked never answers,
  /// and the two-second guard around the store is a timer the test clock
  /// does not advance — so a host's ordinary widget test that called `init`
  /// hung forever. `FLUTTER_TEST` is set by the test runner and by nothing
  /// else; a test that wants the real store mocks the plugin and passes one.
  static RendelConfigStore _defaultStore(String key) =>
      Platform.environment.containsKey('FLUTTER_TEST')
          ? RendelMemoryConfigStore()
          : RendelPreferencesStore(key);

  static Future<String> _resolveDeviceId(RendelConfigStore? store) async =>
      _deviceId ??= await RendelDeviceId.resolve(store);

  /// The user [identify] last stored, or null. A store that fails or hangs
  /// costs this launch its user, never its launch.
  static Future<Map<String, String>?> _recallUser() async {
    try {
      final stored = await _users.read().timeout(RendelDeviceId.storeTimeout);
      if (stored == null || stored.isEmpty) return null;
      final user = (jsonDecode(stored) as Map).cast<String, String>();
      return user['id'] == null ? null : user;
    } catch (err) {
      RendelLog.warn('user_store_failed', 'the signed-in user could not be read back', error: err);
      return null;
    }
  }

  /// Kept with whoever is signed in as the turn starts (null for nobody, which
  /// on one device is the same anonymous person), and when. Null forgets it:
  /// the store has no delete, so it writes the empty string.
  static void _rememberConversation(String? conversationId) {
    final value = conversationId == null
        ? ''
        : jsonEncode({
            'conversation_id': conversationId,
            'user': _user?['id'],
            'at': DateTime.now().millisecondsSinceEpoch,
          });
    unawaited(() async {
      try {
        await _conversations.write(value).timeout(RendelDeviceId.storeTimeout);
      } catch (err) {
        RendelLog.warn('conversation_store_failed', 'the conversation could not be stored', error: err);
      }
    }());
  }

  /// Opens the thread on the conversation [_rememberConversation] kept, when
  /// it was this person's (or this device's, signed out) and its last turn
  /// started within [restoreWithin]. Somebody else signed in, a thread
  /// started over, or an older one: the thread opens fresh, as it did. Never
  /// one person's thread to another on a phone they share: `identify` with
  /// a different user still resets the thread, and the check is made again
  /// after the read, which an `identify` can land during.
  static Future<void> _restoreConversation(RendelApiClient api, ConversationController controller) async {
    if (_restoreAsked) return;
    _restoreAsked = true;
    if (controller.conversationId != null || controller.messages.isNotEmpty) return;
    final String id;
    final Object? who;
    try {
      final stored = await _conversations.read().timeout(RendelDeviceId.storeTimeout);
      if (stored == null || stored.isEmpty) return;
      final saved = (jsonDecode(stored) as Map).cast<String, Object?>();
      final at = DateTime.fromMillisecondsSinceEpoch(saved['at'] as int);
      if (DateTime.now().difference(at) > restoreWithin) return;
      id = saved['conversation_id'] as String;
      who = saved['user'];
    } catch (err) {
      RendelLog.warn('conversation_store_failed', 'the last conversation could not be read back', error: err);
      return;
    }
    if (who != _user?['id']) return;
    List<Map<String, dynamic>> history;
    controller.restoring = true;
    try {
      history = await api.fetchMessages(id);
    } catch (_) {
      // Not readable now: the thread opens fresh, as it did before.
      return;
    } finally {
      controller.restoring = false;
    }
    final moved = !identical(controller, _controller) ||
        who != _user?['id'] ||
        controller.conversationId != null ||
        controller.messages.isNotEmpty;
    if (moved || history.isEmpty) return;
    controller.loadHistory(id, history);
  }

  /// Empty is signed out. The store has no delete, and an empty string is
  /// what [_recallUser] reads as nobody.
  static Future<void> _storeUser(String value) async {
    try {
      await _users.write(value).timeout(RendelDeviceId.storeTimeout);
    } catch (err) {
      RendelLog.warn('user_store_failed', 'the signed-in user could not be stored', error: err);
    }
  }
}
