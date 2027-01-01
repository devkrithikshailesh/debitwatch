import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth.dart';
import 'device.dart';
import 'format.dart';
import 'l10n.dart';
import 'motion.dart';
import 'reminders.dart';
import 'screens/tabs.dart';
import 'sms_channel.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kDebugMode) {
    FlutterError.onError = (details) {
      debugPrint('Flutter error: ${details.exceptionAsString()}');
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('Unhandled error: $error');
      return true;
    };
    ErrorWidget.builder = (_) => Material(
          color: Brand.ground,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Something went wrong showing this screen. Please reopen DebitWatch.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Brand.ink),
              ),
            ),
          ),
        );
  }
  final auth = Auth();
  final store = Store();
  await Future.wait([auth.init(), store.load()]);
  runApp(DebitWatchApp(auth: auth, store: store));
}

/// Keeps reminders, screen security and the home-screen widget in step with
/// the payments. Called a moment after the last change so a burst of edits
/// syncs once.
Future<void> syncDevice(Store store) async {
  await Device.setSecure(store.settings.lock);
  final next = store.nextDue;
  await Device.updateWidget(
    label: 'Going out in {month}'.trp({'month': monthName(store.today)}),
    total: rupees(store.monthTotal),
    next: next == null
        ? 'Nothing due soon'.tr
        : '${'Next'.tr}: ${next.name} ${rupees(next.share)}, ${dueLabel(next.nextDate, store.today)}',
  );
  await Reminders.sync(store);
}

class DebitWatchApp extends StatefulWidget {
  const DebitWatchApp({super.key, required this.auth, required this.store});
  final Auth auth;
  final Store store;

  @override
  State<DebitWatchApp> createState() => _DebitWatchAppState();
}

class _DebitWatchAppState extends State<DebitWatchApp> with WidgetsBindingObserver {
  Timer? _syncTimer;
  String _look = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applyLook();
    widget.store.addListener(_onStoreChanged);
    _scheduleSync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.removeListener(_onStoreChanged);
    _syncTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _onStoreChanged();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Roll forward any debits whose due dates passed while backgrounded.
      widget.store.refreshDates();
    }
  }

  /// Sets the colour set and language. Returns true when either changed.
  bool _applyLook() {
    final s = widget.store.settings;
    final system = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    Brand.dark = s.theme == 'dark' || (s.theme == 'system' && system);
    L.code = s.lang;
    final look = '${Brand.dark}-${L.code}';
    final changed = look != _look;
    _look = look;
    return changed;
  }

  void _onStoreChanged() {
    _scheduleSync();
    if (!_applyLook() || !mounted) return;
    // Colours and words are read while widgets build, so every widget has
    // to build again; this keeps the open screens where they are.
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    setState(() {});
    (context as Element).visitChildren(rebuild);
  }

  void _scheduleSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 900), () => syncDevice(widget.store));
  }

  @override
  Widget build(BuildContext context) {
    final overlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brand.dark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: Brand.surface,
      systemNavigationBarIconBrightness: Brand.dark ? Brightness.light : Brightness.dark,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: MaterialApp(
        title: 'DebitWatch',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        builder: (context, child) => LockGate(store: widget.store, child: child ?? const SizedBox()),
        home: ListenableBuilder(
          listenable: widget.auth,
          builder: (context, _) => AnimatedSwitcher(
            duration: Motion.normal,
            switchInCurve: Motion.curve,
            child: widget.auth.signedIn
                ? Shell(key: const ValueKey('app'), auth: widget.auth, store: widget.store)
                : WelcomePage(key: const ValueKey('welcome'), auth: widget.auth, store: widget.store),
          ),
        ),
      ),
    );
  }
}

/// Covers the app with an unlock screen when the app lock is on: at launch,
/// and after the app has been in the background for half a minute.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.store, required this.child});
  final Store store;
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late bool _locked = widget.store.settings.lock && Device.supported;
  bool _asking = false;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      // A file picker opened by the app itself is not "leaving".
      if (left == null || Device.busy || _asking) return;
      if (widget.store.settings.lock &&
          Device.supported &&
          DateTime.now().difference(left) > const Duration(seconds: 30)) {
        setState(() => _locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await Device.unlock('Unlock DebitWatch'.tr);
    _asking = false;
    if (ok && mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        widget.child,
        if (_locked)
          Positioned.fill(
            child: Material(
              color: Brand.ground,
              child: SafeArea(
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    DebitWatchLogo(size: 56),
                    SizedBox(height: 16),
                    Text('DebitWatch is locked'.tr, style: heading(20, weight: FontWeight.w700)),
                    SizedBox(height: 6),
                    Text('Use your fingerprint, face or screen lock.'.tr, style: TextStyle(color: Brand.muted)),
                    SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _unlock,
                      icon: Icon(Icons.lock_open_outlined, size: 18),
                      label: Text('Unlock'.tr),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]);
}

/// The four tabs.
class Shell extends StatefulWidget {
  const Shell({super.key, required this.auth, required this.store});
  final Auth auth;
  final Store store;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  void _goTo(int tab) {
    if (tab == _tab) return;
    Motion.tick();
    setState(() => _tab = tab);
  }

  @override
  void initState() {
    super.initState();
    _autoScan();
  }

  /// Quietly checks for new bank SMS when the app opens. It never asks for
  /// access; it runs only once the user has granted it from the Add tab.
  Future<void> _autoScan() async {
    final store = widget.store;
    if (!store.settings.autoScan || !SmsChannel.supported) return;
    final last = store.lastScan;
    if (last != null && DateTime.now().difference(last) < const Duration(hours: 1)) return;
    try {
      if (!await SmsChannel.hasPermission()) return;
      await store.ingest(await SmsChannel.readInbox());
    } catch (_) {
      // A background check that fails is retried on the next open.
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final store = widget.store;
          final alerts = store.alerts.length;
          return Scaffold(
            body: IndexedStack(
              index: _tab,
              children: [
                for (final (i, tab) in [
                  HomeTab(store: store, auth: widget.auth, goTo: _goTo),
                  PaymentsTab(store: store, goTo: _goTo),
                  AlertsTab(store: store, auth: widget.auth),
                  AddTab(store: store),
                ].indexed)
                  // The tab coming forward fades and rises into place.
                  AnimatedOpacity(
                    opacity: i == _tab ? 1 : 0,
                    duration: Motion.normal,
                    curve: Motion.curve,
                    child: AnimatedSlide(
                      offset: i == _tab ? Offset.zero : const Offset(0, 0.015),
                      duration: Motion.normal,
                      curve: Motion.curve,
                      child: tab,
                    ),
                  ),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _goTo,
              destinations: [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'.tr),
                NavigationDestination(icon: Icon(Icons.list), label: L.tab('Payments')),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: alerts > 0,
                    label: Text('$alerts'),
                    backgroundColor: Brand.gold,
                    textColor: Brand.onGold,
                    child: Icon(Icons.notifications_none),
                  ),
                  label: L.tab('Alerts'),
                ),
                NavigationDestination(icon: Icon(Icons.add_circle_outline), label: L.tab('Add')),
              ],
            ),
          );
        },
      );
}

/// First screen: says what the app does and asks only for a name. There is
/// no account, no password and nothing to pay for.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key, required this.auth, required this.store});
  final Auth auth;
  final Store store;

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _ready => _name.text.trim().isNotEmpty;

  void _start() {
    if (!_ready) return;
    Motion.thump();
    widget.auth.start(_name.text);
  }

  @override
  Widget build(BuildContext context) {
    Widget point(IconData icon, String title, String text) => Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Brand.greenTint, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 20, color: Brand.greenDark),
            ),
            SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Brand.ink)),
                SizedBox(height: 2),
                Text(text, style: TextStyle(fontSize: 13, color: Brand.muted, height: 1.35)),
              ]),
            ),
          ]),
        );
    final lang = widget.store.settings.lang;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 440),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.fromLTRB(24, 16, 24, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: staggered([
                Row(children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.6, end: 1),
                    duration: Motion.slow,
                    curve: Curves.easeOutBack,
                    builder: (context, v, child) => Transform.scale(scale: v, child: child),
                    child: DebitWatchLogo(size: 40),
                  ),
                  SizedBox(width: 10),
                  Text('DebitWatch', style: heading(28, weight: FontWeight.w700)),
                ]),
                SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final e in L.languages.entries)
                    Pill(e.value,
                        selected: lang == e.key,
                        onTap: () => widget.store.updateSettings((x) => x.lang = e.key)),
                ]),
                SizedBox(height: 28),
                // Tamil and Hindi run longer than English, so they are set smaller.
                Text('See everything that leaves your account on repeat'.tr,
                    style: L.code == 'en'
                        ? heading(28, weight: FontWeight.w700).copyWith(height: 1.15, letterSpacing: -0.4)
                        : heading(22, weight: FontWeight.w700).copyWith(height: 1.3)),
                SizedBox(height: 24),
                point(Icons.sms_outlined, 'Found for you'.tr,
                    'Subscriptions, SIPs, EMIs and premiums, read from your bank SMS.'.tr),
                point(Icons.lock_outline, 'Stays on this phone'.tr,
                    'No sign-up and no bank login. Nothing is uploaded.'.tr),
                point(Icons.volunteer_activism_outlined, 'Free, all of it'.tr,
                    'Reminders, alerts, backup and every other feature are open to everyone.'.tr),
                SizedBox(height: 10),
                Text('What should we call you?'.tr,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Brand.ink)),
                SizedBox(height: 8),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  autofillHints: [AutofillHints.givenName],
                  maxLength: 30,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _start(),
                  decoration: InputDecoration(
                    hintText: 'Your name'.tr,
                    counterText: '',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: Size.fromHeight(54)),
                  onPressed: _ready ? _start : null,
                  child: Text('Get started'.tr),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
