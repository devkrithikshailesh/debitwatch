import 'package:flutter/material.dart';

import '../auth.dart';
import '../format.dart';
import '../l10n.dart';
import '../models.dart';
import '../motion.dart';
import '../sms_channel.dart';
import '../sms_parser.dart';
import '../store.dart';
import '../theme.dart';
import 'calendar_page.dart';
import 'payment_pages.dart';
import 'settings_page.dart';

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

void _toast(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

const _pagePadding = EdgeInsets.fromLTRB(16, 8, 16, 24);

// ---------------------------------------------------------------- Home

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.store, required this.auth, required this.goTo});
  final Store store;
  final Auth auth;
  final void Function(int tab) goTo;

  static String _greeting() {
    final hour = DateTime.now().hour;
    return (hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening').tr;
  }

  @override
  Widget build(BuildContext context) {
    final today = store.today;
    final upcoming = store.upcoming(7);
    final dueSum = upcoming.fold(0.0, (s, p) => s + p.share);
    final next = store.nextDue;
    final risen = {
      for (final a in store.alerts)
        if (a.type == AlertType.priceRise) a.paymentId
    };
    return SafeArea(
      child: StaggerList(
        padding: _pagePadding,
        children: [
          Row(
            children: [
              DebitWatchLogo(size: 34),
              SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_greeting(), style: TextStyle(fontSize: 12, color: Brand.muted)),
                  Text(auth.name.isEmpty ? 'DebitWatch' : auth.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: heading(20, weight: FontWeight.w700)),
                ]),
              ),
              IconButton(
                tooltip: 'Calendar'.tr,
                icon: Icon(Icons.calendar_month_outlined),
                onPressed: () => _open(context, CalendarPage(store: store)),
              ),
              IconButton(
                tooltip: 'Settings'.tr,
                icon: Icon(Icons.settings_outlined),
                onPressed: () => _open(context, SettingsPage(store: store, auth: auth)),
              ),
            ],
          ),
          SizedBox(height: 12),
          if (store.payments.isEmpty && store.finds.isEmpty)
            _Welcome(goTo: goTo)
          else ...[
            _Summary(store: store),
            if (store.settings.budget != null) ...[
              SizedBox(height: 12),
              _Budget(store: store),
            ],
            if (store.finds.isNotEmpty) ...[
              SizedBox(height: 12),
              _Banner(
                icon: Icons.sms_outlined,
                title: store.finds.length == 1
                    ? '1 payment found in your SMS'.tr
                    : '{n} payments found in your SMS'.trp({'n': store.finds.length}),
                text: 'Review them to add to your list.'.tr,
                onTap: () => _open(context, ReviewPage(store: store)),
              ),
            ],
            SizedBox(height: 24),
            SectionHeader(
              'Next 7 days'.tr,
              trailing: upcoming.isEmpty
                  ? null
                  : Text('{n} due · {amount}'.trp({'n': upcoming.length, 'amount': rupees(dueSum)}),
                      style: TextStyle(fontSize: 12, color: Brand.muted)),
            ),
            if (upcoming.isEmpty)
              AppCard(
                child: Row(children: [
                  Icon(Icons.event_available_outlined, color: Brand.green),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(next == null
                        ? 'Nothing is due in the next 7 days.'.tr
                        : 'Nothing due this week. Next is {name}, {amount} on {date}.'.trp({'name': next.name, 'amount': rupees(next.share), 'date': shortDate(next.nextDate)})),
                  ),
                ]),
              )
            else
              TileGroup(children: [
                for (final p in upcoming)
                  PaymentTile(
                    payment: p,
                    detail: '${dueLabel(p.nextDate, today)} · ${p.rail.label.tr}',
                    tag: risen.contains(p.id)
                        ? Tag('Price up {amount}'.trp({'amount': rupees(p.amount - p.previousAmount!)}), tone: TagTone.warn)
                        : null,
                    onTap: () => _open(context, DetailPage(store: store, id: p.id)),
                  ),
              ]),
            if (store.active.isNotEmpty) ...[
              SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => goTo(1),
                  child: Text('See all {n} payments'.trp({'n': store.active.length})),
                ),
              ),
            ],
            if (store.monthTotal > 0) ...[
              SizedBox(height: 12),
              SectionHeader('Where it goes'.tr),
              _Breakdown(store: store),
            ],
          ],
        ],
      ),
    );
  }
}

/// First-run card: what the app does and the quickest way to start.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.goTo});
  final void Function(int tab) goTo;

  @override
  Widget build(BuildContext context) {
    Widget point(IconData icon, String text) => Padding(
          padding: EdgeInsets.only(top: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: Brand.mint),
            SizedBox(width: 10),
            Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: Brand.onDeep, height: 1.35))),
          ]),
        );
    return HeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('See everything that leaves your account on repeat'.tr,
            style: heading(22, weight: FontWeight.w700, color: Colors.white)),
        point(Icons.sms_outlined, 'Finds subscriptions, SIPs, EMIs and premiums from your bank SMS.'.tr),
        point(Icons.lock_outline, 'Messages are read on this phone and never uploaded.'.tr),
        point(Icons.notifications_none, 'Flags price rises, duplicates and yearly renewals.'.tr),
        SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.gold, foregroundColor: Brand.onGold),
            onPressed: () => goTo(3),
            child: Text('Find my payments'.tr),
          ),
        ),
      ]),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.title, required this.text, required this.onTap});
  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
      child: Material(
        color: Brand.goldTint,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              Icon(icon, color: Brand.goldInk),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: Brand.ink)),
                  SizedBox(height: 2),
                  Text(text, style: TextStyle(fontSize: 12, color: Brand.goldInk)),
                ]),
              ),
              Icon(Icons.chevron_right, color: Brand.ink),
            ]),
          ),
        ),
      ));
}

class _Summary extends StatelessWidget {
  const _Summary({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final total = store.monthTotal;
    final left = store.monthLeft.clamp(0, total).toDouble();
    final gone = total - left;
    final rails = [
      (Rail.upi, Brand.gold),
      (Rail.card, Brand.mint),
      (Rail.nach, Colors.white),
      (Rail.other, Brand.onDeep),
    ].where((r) => store.railTotal(r.$1) > 0).toList();
    final soft = TextStyle(fontSize: 13, color: Brand.onDeep);
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Going out in {month}'.trp({'month': monthName(store.today)}), style: soft),
          SizedBox(height: 4),
          CountUp(
            value: total,
            style: heading(42, weight: FontWeight.w700, color: Colors.white).copyWith(
              letterSpacing: -1,
              height: 1.15,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          SizedBox(height: 4),
          Text('{n} recurring payments · {amount} a year'.trp({'n': store.active.length, 'amount': rupees(store.yearTotal.round())}), style: soft),
          if (total > 0) ...[
            SizedBox(height: 16),
            Semantics(
              label: '{gone} already out, {left} still to go this month'.trp({'gone': rupees(gone), 'left': rupees(left)}),
              child: AnimatedBar(
                value: gone / total,
                height: 8,
                background: Colors.white.withValues(alpha: 0.16),
                color: Brand.gold,
              ),
            ),
            SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text('{amount} already out'.trp({'amount': rupees(gone)}), style: soft.copyWith(fontSize: 12))),
              Text('{amount} still to go'.trp({'amount': rupees(left)}),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
            ]),
          ],
          if (rails.isNotEmpty) ...[
            SizedBox(height: 16),
            Container(height: 1, color: Colors.white.withValues(alpha: 0.14)),
            SizedBox(height: 14),
            Row(children: [
              for (final (rail, colour) in rails)
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(color: colour, shape: BoxShape.circle)),
                      SizedBox(width: 6),
                      Flexible(child: Text(rail.label.tr, overflow: TextOverflow.ellipsis, style: soft.copyWith(fontSize: 12))),
                    ]),
                    SizedBox(height: 2),
                    Text(rupees(store.railTotal(rail)),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
                  ]),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Subscriptions this month against the budget set in Settings.
class _Budget extends StatelessWidget {
  const _Budget({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final budget = store.settings.budget!;
    final spent = store.monthSubscriptions;
    final over = store.overBudget;
    final colour = over > 0 ? Brand.redInk : Brand.green;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('Subscription budget'.tr,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Brand.ink)),
          ),
          Text('${rupees(spent)} / ${rupees(budget)}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Brand.ink)),
        ]),
        SizedBox(height: 8),
        AnimatedBar(
          value: budget <= 0 ? 1 : spent / budget,
          background: Brand.tile,
          color: colour,
        ),
        SizedBox(height: 6),
        Text(
            over > 0
                ? '{amount} over this month'.trp({'amount': rupees(over)})
                : '{amount} left this month'.trp({'amount': rupees(budget - spent)}),
            style: TextStyle(fontSize: 12, color: over > 0 ? Brand.redInk : Brand.muted)),
      ]),
    );
  }
}

/// This month's total split by type, largest first.
class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final total = store.monthTotal;
    final rows = [
      for (final k in Kind.values)
        if (k != Kind.bundled && store.kindTotal(k) > 0) (k, store.kindTotal(k))
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return AppCard(
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) SizedBox(height: 14),
          Row(children: [
            Icon(kindIcon(rows[i].$1), size: 18, color: Brand.green),
            SizedBox(width: 8),
            Expanded(
              child: Text(switch (rows[i].$1) { Kind.investment => 'Investments', Kind.insurance => 'Insurance', Kind.loan => 'Loans', _ => 'Subscriptions' }.tr,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Brand.ink)),
            ),
            Text('${(rows[i].$2 / total * 100).round()}%', style: TextStyle(fontSize: 12, color: Brand.muted)),
            SizedBox(width: 10),
            SizedBox(
              width: 76,
              child: Text(rupees(rows[i].$2),
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Brand.ink)),
            ),
          ]),
          SizedBox(height: 6),
          AnimatedBar(value: rows[i].$2 / total, background: Brand.tile, color: Brand.green),
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------- Payments

enum _Sort {
  rail('Paid by'),
  due('Next due'),
  cost('Cost');

  const _Sort(this.label);
  final String label;
}

class PaymentsTab extends StatefulWidget {
  const PaymentsTab({super.key, required this.store, required this.goTo});
  final Store store;
  final void Function(int tab) goTo;

  @override
  State<PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<PaymentsTab> {
  final _search = TextEditingController();
  _Sort _sort = _Sort.rail;
  String? _tag;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final today = store.today;
    final query = _search.text.trim().toLowerCase();
    final cancelled = store.payments.where((p) => !p.active).toList();
    final tags = store.allTags;
    if (_tag != null && !tags.contains(_tag)) _tag = null;
    bool matches(Payment p) =>
        p.name.toLowerCase().contains(query) ||
        (p.note ?? '').toLowerCase().contains(query) ||
        p.tags.any((t) => t.toLowerCase().contains(query));
    Widget tile(Payment p, String detail, {Widget? tag, String? note}) => PaymentTile(
          payment: p,
          detail: detail,
          tag: tag,
          amountNote: note,
          onTap: () => _open(context, DetailPage(store: store, id: p.id)),
        );
    String sub(Payment p) {
      final kind = p.isSubscription ? '' : ' · ${p.kind.label.tr}';
      return '${dueLabel(p.nextDate, today)}$kind';
    }

    final grouped = query.isEmpty && _tag == null && _sort == _Sort.rail;
    final flat = store.payments
        .where((p) => _tag == null || p.tags.contains(_tag))
        .where((p) => query.isNotEmpty ? matches(p) : (_tag != null || (p.live && p.kind != Kind.bundled)))
        .toList()
      ..sort((a, b) => _sort == _Sort.cost
          ? b.yearlyCost.compareTo(a.yearlyCost)
          : a.nextDate.compareTo(b.nextDate));

    return SafeArea(
      child: StaggerList(
        padding: _pagePadding,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Row(children: [
            Expanded(child: Text('All payments'.tr, style: heading(22, weight: FontWeight.w700))),
            IconButton.filledTonal(
              tooltip: 'Add a payment'.tr,
              style: IconButton.styleFrom(backgroundColor: Brand.greenTint, foregroundColor: Brand.greenDark),
              icon: Icon(Icons.add),
              onPressed: () => _open(context, PaymentFormPage(store: store)),
            ),
          ]),
          Text('{n} active · {amount} in {month}'.trp({'n': store.active.length, 'amount': rupees(store.monthTotal), 'month': monthName(today)}),
              style: TextStyle(color: Brand.muted)),
          if (store.payments.isEmpty) ...[
            SizedBox(height: 24),
            EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No payments yet'.tr,
              text: 'Scan your SMS or add one by hand, and every recurring debit shows up here.'.tr,
              action: FilledButton(onPressed: () => widget.goTo(3), child: Text('Add payments'.tr)),
            ),
          ] else ...[
            SizedBox(height: 14),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search name, tag or note'.tr,
                isDense: true,
                prefixIcon: Icon(Icons.search, size: 20),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search'.tr,
                        icon: Icon(Icons.close, size: 18),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
            SizedBox(height: 10),
            Row(children: [
              Text('Sort'.tr, style: TextStyle(fontSize: 12, color: Brand.muted)),
              SizedBox(width: 8),
              for (final s in _Sort.values)
                Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Pill(s.label.tr, selected: _sort == s, onTap: () => setState(() => _sort = s)),
                ),
            ]),
          ],
          if (tags.isNotEmpty) ...[
            SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                Icon(Icons.sell_outlined, size: 16, color: Brand.muted),
                SizedBox(width: 8),
                for (final t in tags)
                  Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Pill(t, selected: _tag == t, onTap: () => setState(() => _tag = _tag == t ? null : t)),
                  ),
              ]),
            ),
          ],
          if (!grouped) ...[
            SizedBox(height: 12),
            if (flat.isEmpty)
              AppCard(child: Text(query.isEmpty ? 'No payments here.'.tr : 'No payment matches “{query}”.'.trp({'query': _search.text.trim()})))
            else
              TileGroup(children: [
                for (final p in flat)
                  tile(
                    p,
                    !p.active ? 'Cancelled'.tr : p.paused ? 'Paused'.tr : '${sub(p)} · ${p.rail.label.tr}',
                    note: _sort == _Sort.cost ? '{amount} a year'.trp({'amount': rupees(p.yearlyCost.round())}) : null,
                  ),
              ]),
          ],
          if (grouped) ...[
            for (final rail in Rail.values)
              if (store.byRail(rail).isNotEmpty) ...[
                SizedBox(height: 20),
                SectionHeader(
                  rail.label.tr,
                  trailing: Text('{n} · {amount} this month'.trp({'n': store.byRail(rail).length, 'amount': rupees(store.railTotal(rail))}),
                      style: TextStyle(fontSize: 12, color: Brand.muted)),
                ),
                TileGroup(children: [for (final p in store.byRail(rail)) tile(p, sub(p))]),
              ],
            if (store.bundled.isNotEmpty) ...[
              SizedBox(height: 20),
              SectionHeader('Included in your plans'.tr,
                  trailing: Text('No extra charge'.tr, style: TextStyle(fontSize: 12, color: Brand.muted))),
              TileGroup(children: [
                for (final p in store.bundled)
                  tile(
                    p,
                    'Comes with another plan'.tr,
                    note: 'included'.tr,
                    tag: store.active.any((o) => o.id != p.id && o.key == p.key)
                        ? Tag('Also paid separately'.tr, tone: TagTone.warn)
                        : null,
                  ),
              ]),
            ],
            if (store.paused.isNotEmpty) ...[
              SizedBox(height: 20),
              SectionHeader('Paused'.tr,
                  trailing: Text('Not counted in totals'.tr, style: TextStyle(fontSize: 12, color: Brand.muted))),
              TileGroup(children: [for (final p in store.paused) tile(p, 'Paused'.tr)]),
            ],
            if (cancelled.isNotEmpty) ...[
              SizedBox(height: 20),
              SectionHeader('Cancelled'.tr),
              TileGroup(children: [for (final p in cancelled) tile(p, 'Marked as cancelled'.tr)]),
            ],
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Alerts

class AlertsTab extends StatelessWidget {
  const AlertsTab({super.key, required this.store, required this.auth});
  final Store store;
  final Auth auth;

  @override
  Widget build(BuildContext context) {
    final alerts = store.alerts;
    final saving = store.possibleSaving;
    return SafeArea(
      child: StaggerList(
        padding: _pagePadding,
        children: [
          Text('Alerts'.tr, style: heading(22, weight: FontWeight.w700)),
          SizedBox(height: 2),
          Text(alerts.isEmpty ? 'Nothing needs your attention'.tr : '{n} to look at'.trp({'n': alerts.length}),
              style: TextStyle(color: Brand.muted)),
          if (alerts.isEmpty) ...[
            SizedBox(height: 24),
            EmptyState(
              icon: Icons.check_circle_outline,
              title: 'All clear'.tr,
              text: 'Price rises, payments you make twice, trials about to end and yearly renewals will show up here.'.tr,
            ),
          ],
          if (saving > 0) ...[
            SizedBox(height: 12),
            AppCard(
              color: Brand.greenTint,
              child: Row(children: [
                Icon(Icons.savings_outlined, color: Brand.greenDark),
                SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('{amount} a year at stake'.trp({'amount': rupees(saving.round())}), style: heading(17, color: Brand.greenDark)),
                    Text('From duplicates and price rises below.'.tr,
                        style: TextStyle(fontSize: 12, color: Brand.greenDark)),
                  ]),
                ),
              ]),
            ),
          ],
          for (final a in alerts) ...[
            SizedBox(height: 12),
            _AlertCard(
              alert: a,
              onOpen: a.type == AlertType.budget
                  ? () => _open(context, SettingsPage(store: store, auth: auth))
                  : a.paymentId == null || a.type == AlertType.balance
                      ? null
                      : () => _open(context, DetailPage(store: store, id: a.paymentId!)),
            ),
          ],
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, this.onOpen});
  final AlertItem alert;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final a = alert;
    final (IconData icon, Color bg, Color fg) = switch (a.type) {
      AlertType.duplicate => (Icons.copy_all_outlined, Brand.redTint, Brand.redInk),
      AlertType.priceRise => (Icons.trending_up, Brand.goldTint, Brand.goldInk),
      AlertType.renewal => (Icons.event_repeat_outlined, Brand.greenTint, Brand.greenDark),
      AlertType.balance => (Icons.account_balance_wallet_outlined, Brand.neutralTint, Brand.body),
      AlertType.trial => (Icons.hourglass_bottom, Brand.goldTint, Brand.goldInk),
      AlertType.budget => (Icons.savings_outlined, Brand.redTint, Brand.redInk),
    };
    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 20, color: fg),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.label.tr.toUpperCase(),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg, letterSpacing: 0.4)),
                SizedBox(height: 2),
                Text(a.title, style: heading(15)),
                SizedBox(height: 4),
                Text(a.text, style: TextStyle(fontSize: 13, height: 1.4)),
                if (onOpen != null) ...[
                  SizedBox(height: 8),
                  Row(children: [
                    Text(
                        switch (a.type) {
                          AlertType.duplicate || AlertType.trial => 'See how to cancel'.tr,
                          AlertType.budget => 'Change the budget'.tr,
                          _ => 'Review this payment'.tr,
                        },
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Brand.green)),
                    Icon(Icons.chevron_right, size: 18, color: Brand.green),
                  ]),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Add

class AddTab extends StatefulWidget {
  const AddTab({super.key, required this.store});
  final Store store;

  @override
  State<AddTab> createState() => _AddTabState();
}

class _AddTabState extends State<AddTab> {
  bool _scanning = false;
  String _stage = '';

  /// Prominent disclosure required before requesting READ_SMS on Play Store.
  Future<bool> _confirmSmsDisclosure() async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Allow SMS access?'.tr),
        content: Text(
          'DebitWatch reads SMS messages from the last 13 months on this phone to detect recurring debits, mandates and subscriptions. Offers and OTPs are ignored, messages are never uploaded, and only payments you confirm are saved. You can add payments by hand instead.'.tr,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Not now'.tr)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text('Continue'.tr)),
        ],
      ),
    );
    return agreed == true;
  }

  Future<void> _scan() async {
    if (!await SmsChannel.hasPermission()) {
      if (!mounted || !await _confirmSmsDisclosure()) return;
    }
    if (!mounted) return;
    setState(() {
      _scanning = true;
      _stage = 'Asking for SMS access…'.tr;
    });
    try {
      if (!await SmsChannel.requestPermission()) {
        if (mounted) _permissionHelp();
        return;
      }
      if (mounted) setState(() => _stage = 'Reading messages on this phone…'.tr);
      final messages = await SmsChannel.readInbox();
      if (mounted) setState(() => _stage = 'Looking for payments that repeat…'.tr);
      final added = await widget.store.ingest(messages, replace: true);
      if (!mounted) return;
      if (added > 0) {
        _open(context, ReviewPage(store: widget.store));
      } else {
        _toast(context, 'Scan finished. No new recurring payments found.'.tr);
      }
    } catch (e) {
      if (mounted) _toast(context, '${'Could not read SMS.'.tr} $e');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  /// Shown when Android refuses SMS access.
  void _permissionHelp() {
    Widget step(int n, String text) => Padding(
          padding: EdgeInsets.only(top: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Brand.greenTint, shape: BoxShape.circle),
              child: Text('$n',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Brand.greenDark)),
            ),
            SizedBox(width: 12),
            Expanded(child: Text(text, style: TextStyle(height: 1.4))),
          ]),
        );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('SMS access is off'.tr, style: heading(20, weight: FontWeight.w700)),
            SizedBox(height: 6),
            Text(
                'Turn on SMS permission in app settings to scan for recurring payments. You can also paste a message or add payments by hand.'.tr),
            step(1, 'Open app settings with the button below.'.tr),
            step(2, 'Open Permissions, then SMS, and choose Allow.'.tr),
            step(3, 'If you installed this app from a file and SMS is blocked, use the three-dot menu first and choose “Allow restricted settings”.'.tr),
            step(4, 'Come back here and tap Scan now.'.tr),
            SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(c);
                  SmsChannel.openAppSettings();
                },
                child: Text('Open app settings'.tr),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: TextButton(onPressed: () => Navigator.pop(c), child: Text('Not now'.tr)),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _paste() async {
    final controller = TextEditingController();
    final String? text;
    try {
      text = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Paste a bank message'.tr),
          content: TextField(
            controller: controller,
            maxLines: 5,
            autofocus: true,
            decoration: InputDecoration(hintText: 'UPI AutoPay of Rs 199.00 to ...'.tr),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel'.tr)),
            FilledButton(onPressed: () => Navigator.pop(c, controller.text), child: Text('Check'.tr)),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
    if (text == null || text.trim().isEmpty) return;
    if (parseSms(text) == null) {
      if (mounted) _toast(context, 'That does not look like a debit message.'.tr);
      return;
    }
    final added = await widget.store.ingest([RawSms('pasted', text.trim(), DateTime.now())], lenient: true);
    if (!mounted) return;
    if (added == 0) {
      _toast(context, 'You already track this payment.'.tr);
    } else {
      _open(context, ReviewPage(store: widget.store));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final last = store.lastScan;
    final report = store.lastReport;
    return SafeArea(
      child: StaggerList(
        padding: _pagePadding,
        children: [
          Text('Add payments'.tr, style: heading(22, weight: FontWeight.w700)),
          SizedBox(height: 2),
          Text('No bank login needed'.tr, style: TextStyle(color: Brand.muted)),
          SizedBox(height: 12),
          HeroCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _scanning
                    ? Pulse(icon: Icons.sms_outlined, color: Brand.mint)
                    : Icon(Icons.sms_outlined, color: Brand.mint),
                SizedBox(width: 10),
                Expanded(child: Text('Scan SMS on this phone'.tr, style: heading(18, color: Colors.white))),
              ]),
              SizedBox(height: 8),
              Text(
                'Reads 13 months of bank messages and finds the debits that repeat. Offers and OTPs are ignored, and nothing leaves the phone.'.tr,
                style: TextStyle(fontSize: 13, color: Brand.onDeep, height: 1.4),
              ),
              if (!_scanning && last != null) ...[
                SizedBox(height: 6),
                Text('Last scanned {date}'.trp({'date': longDate(last)}), style: TextStyle(fontSize: 12, color: Brand.mint)),
              ],
              SizedBox(height: 16),
              if (!SmsChannel.supported)
                Tag('Available in the Android app'.tr)
              else if (_scanning) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    color: Brand.gold,
                  ),
                ),
                SizedBox(height: 10),
                Text(_stage, style: TextStyle(fontSize: 13, color: Colors.white)),
              ] else
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Brand.gold, foregroundColor: Brand.onGold),
                    onPressed: _scan,
                    child: Text(last == null ? 'Scan now'.tr : 'Scan again'.tr),
                  ),
                ),
              if (!_scanning && report != null) ...[
                SizedBox(height: 16),
                Container(height: 1, color: Colors.white.withValues(alpha: 0.14)),
                SizedBox(height: 14),
                Text(
                    report.found == 0
                        ? 'The last scan found no recurring payments.'.tr
                        : report.found == 1
                            ? 'The last scan found 1 recurring payment.'.tr
                            : 'The last scan found {n} recurring payments.'.trp({'n': report.found}),
                    style: TextStyle(fontSize: 13, color: Colors.white)),
                SizedBox(height: 2),
                Row(children: [
                  if (store.finds.isNotEmpty)
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Brand.gold, padding: EdgeInsets.zero),
                      onPressed: () => _open(context, ReviewPage(store: store)),
                      child: Text('Review {n} waiting'.trp({'n': store.finds.length})),
                    ),
                  Spacer(),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Brand.mint, padding: EdgeInsets.zero),
                    onPressed: () => _open(context, ScanReportPage(store: store)),
                    child: Text('What the scan saw'.tr),
                  ),
                ]),
              ],
            ]),
          ),
          SizedBox(height: 20),
          SectionHeader('Other ways'.tr),
          TileGroup(children: [
            _Way(
              icon: Icons.content_paste_outlined,
              title: 'Paste a message'.tr,
              text: 'Check one bank or card SMS'.tr,
              onTap: _paste,
            ),
            _Way(
              icon: Icons.edit_outlined,
              title: 'Add by hand'.tr,
              text: 'Name, amount and next debit date'.tr,
              onTap: () => _open(context, PaymentFormPage(store: store)),
            ),
            _Way(
              icon: Icons.verified_outlined,
              title: 'Check NPCI UPI Help'.tr,
              text: 'The official list of your UPI AutoPay mandates'.tr,
              external: true,
              onTap: () => openLink(context, upiHelpUrl),
            ),
          ]),
        ],
      ),
    );
  }
}

class _Way extends StatelessWidget {
  const _Way({required this.icon, required this.title, required this.text, required this.onTap, this.external = false});
  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;
  final bool external;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: Brand.greenTint, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 20, color: Brand.greenDark),
        ),
        title: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.ink)),
        subtitle: Text(text, style: TextStyle(fontSize: 12, color: Brand.muted)),
        trailing: Icon(external ? Icons.open_in_new : Icons.chevron_right, size: 20, color: Brand.muted),
      );
}

// ---------------------------------------------------------------- Scan report

/// What the last scan read, so misses can be seen and fixed.
class ScanReportPage extends StatelessWidget {
  const ScanReportPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final report = store.lastReport;
          if (report == null) {
            return Scaffold(appBar: AppBar(), body: Center(child: Text('No scan yet.'.tr)));
          }
          return Scaffold(
            appBar: AppBar(title: Text('What the scan saw'.tr)),
            body: StaggerList(
              padding: _pagePadding,
              children: [
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('{n} recurring payments worked out'.trp({'n': report.found}),
                        style: TextStyle(fontWeight: FontWeight.w600, color: Brand.ink)),
                    SizedBox(height: 4),
                    Text('{n} debits had no merchant name the app could read'.trp({'n': report.unnamedCount})),
                  ]),
                ),
                if (store.finds.isNotEmpty) ...[
                  SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => _open(context, ReviewPage(store: store)),
                    child: Text('Review {n} waiting'.trp({'n': store.finds.length})),
                  ),
                ],
                if (report.others.isNotEmpty) ...[
                  SizedBox(height: 20),
                  SectionHeader('Paid, but not judged recurring'.tr),
                  Text(
                    'If one of these is a recurring payment, add it for review.'.tr,
                    style: TextStyle(fontSize: 12, color: Brand.muted),
                  ),
                  SizedBox(height: 8),
                  TileGroup(children: [
                    for (final d in report.others)
                      ListTile(
                        title: Text(localName(d.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.ink)),
                        subtitle: Text(
                          '${d.count == 1 ? 'Paid once'.tr : 'Paid {n} times'.trp({'n': d.count})} · '
                          '${d.currency == 'INR' ? rupees(d.amount) : '${d.currency} ${d.amount}'} · ${d.rail.label.tr}',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: TextButton(onPressed: () => store.addCandidate(d), child: Text('Add'.tr)),
                      ),
                  ]),
                ],
                if (report.unnamed.isNotEmpty) ...[
                  SizedBox(height: 20),
                  SectionHeader('Debits with no name found'.tr),
                  Text(
                    'Numbers of three digits or more are masked. Long-press to copy one if you want to report a miss.'.tr,
                    style: TextStyle(fontSize: 12, color: Brand.muted),
                  ),
                  for (final body in report.unnamed) ...[
                    SizedBox(height: 8),
                    AppCard(
                      padding: EdgeInsets.all(12),
                      child: SelectableText(body, style: TextStyle(fontSize: 12, height: 1.35)),
                    ),
                  ],
                ],
              ],
            ),
          );
        },
      );
}
