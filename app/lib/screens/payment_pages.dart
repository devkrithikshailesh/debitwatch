import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../format.dart';
import '../l10n.dart';
import '../models.dart';
import '../motion.dart';
import '../sms_parser.dart' show catalogue;
import '../store.dart';
import '../theme.dart';

const upiHelpUrl = 'https://upihelp.npci.org.in';

Future<void> openLink(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('${'Could not open the link.'.tr} $url')));
  }
}

/// Add or edit a payment by hand.
class PaymentFormPage extends StatefulWidget {
  const PaymentFormPage({super.key, required this.store, this.existing});
  final Store store;
  final Payment? existing;

  @override
  State<PaymentFormPage> createState() => _PaymentFormPageState();
}

class _PaymentFormPageState extends State<PaymentFormPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _amount = TextEditingController(
      text: widget.existing == null ? '' : _plain(widget.existing!.amount));
  late Cycle _cycle = widget.existing?.cycle ?? Cycle.monthly;
  late Rail _rail = widget.existing?.rail ?? Rail.upi;
  late Kind _kind = widget.existing?.kind ?? Kind.subscription;
  late DateTime _next = widget.existing?.nextDate ?? widget.store.today;
  late bool _trial = widget.existing?.trial ?? false;
  late int _people = widget.existing?.people ?? 1;
  late final List<String> _tags = [...?widget.existing?.tags];
  final _tagInput = TextEditingController();
  late final _note = TextEditingController(text: widget.existing?.note ?? '');

  /// Known services to offer as one-tap names while adding.
  List<String> get _suggestions {
    if (widget.existing != null) return [];
    final q = _name.text.trim().toLowerCase();
    final names = catalogue.map((s) => s.name).where((n) => n != 'Google Play' && n != 'Apple services');
    if (q.isEmpty) return names.take(6).toList();
    final hits = names.where((n) => n.toLowerCase().contains(q)).toList();
    return hits.length == 1 && hits.single.toLowerCase() == q ? [] : hits.take(6).toList();
  }

  /// Tags used on other payments that this one does not have yet.
  List<String> get _tagIdeas => widget.store.allTags
      .where((t) => !_tags.any((e) => e.toLowerCase() == t.toLowerCase()))
      .take(5)
      .toList();

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _tagInput.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = widget.store.today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _next.isBefore(today) ? today : _next,
      firstDate: today,
      lastDate: DateTime(today.year + 3),
    );
    if (picked != null) setState(() => _next = picked);
  }

  /// Adds whatever is typed in the tag box; commas separate several tags.
  void _addTags() {
    for (final raw in _tagInput.text.split(',')) {
      final t = raw.trim();
      if (t.isEmpty || t.length > 24) continue;
      if (!_tags.any((e) => e.toLowerCase() == t.toLowerCase())) _tags.add(t);
    }
    _tagInput.clear();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    _addTags();
    final old = widget.existing;
    final amount = double.parse(_amount.text.trim());
    await widget.store.save(Payment(
      id: old?.id ?? widget.store.newId(),
      name: _name.text.trim(),
      amount: amount,
      cycle: _cycle,
      rail: _rail,
      kind: _kind,
      nextDate: _next,
      source: old?.source ?? 'manual',
      active: old?.active ?? true,
      previousAmount: old != null && old.amount != amount ? old.amount : old?.previousAmount,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      paused: old?.paused ?? false,
      trial: _trial,
      people: _people,
      tags: _tags,
    ));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'Add a payment'.tr : 'Edit payment'.tr)),
      body: Form(
        key: _form,
        child: ListView(
          padding: EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: 'Name'.tr, hintText: 'Netflix'.tr),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required'.tr : null,
            ),
            if (_suggestions.isNotEmpty) ...[
              SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final s in _suggestions)
                  Pill(s, onTap: () => setState(() => _name.text = s)),
              ]),
            ],
            gap,
            TextFormField(
              controller: _amount,
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: 'Amount'.tr, prefixText: '₹ '),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                if (n == null || !n.isFinite) return 'Enter an amount'.tr;
                if (n < 0) return 'Amount cannot be negative'.tr;
                return null;
              },
            ),
            gap,
            Text('How often'.tr, style: TextStyle(fontSize: 12, color: Brand.muted)),
            SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in Cycle.values)
                Pill(c.label.tr, selected: _cycle == c, onTap: () => setState(() => _cycle = c)),
            ]),
            if (double.tryParse(_amount.text.trim()) case final a? when a > 0 && _cycle != Cycle.yearly) ...[
              SizedBox(height: 8),
              Text('That is {amount} a year.'.trp({'amount': rupees((_cycle.months == 0 ? a * 52 : a * 12 / _cycle.months).round())}),
                  style: TextStyle(fontSize: 12, color: Brand.muted)),
            ],
            gap,
            DropdownButtonFormField<Rail>(
              initialValue: _rail,
              decoration: InputDecoration(labelText: 'Paid by'.tr),
              items: [for (final r in Rail.values) DropdownMenuItem(value: r, child: Text(r.label.tr))],
              onChanged: (v) => setState(() => _rail = v ?? _rail),
            ),
            gap,
            DropdownButtonFormField<Kind>(
              initialValue: _kind,
              decoration: InputDecoration(labelText: 'Type'.tr),
              items: [for (final k in Kind.values) DropdownMenuItem(value: k, child: Text(k.label.tr))],
              onChanged: (v) => setState(() => _kind = v ?? _kind),
            ),
            gap,
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(10),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: _trial ? 'Trial ends, first charge on'.tr : 'Next debit'.tr,
                  suffixIcon: Icon(Icons.calendar_today_outlined, size: 20),
                ),
                child: Text(longDate(_next)),
              ),
            ),
            SizedBox(height: 8),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                SwitchListTile(
                  value: _trial,
                  onChanged: (v) => setState(() => _trial = v),
                  title: Text('Free trial'.tr,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.ink)),
                  subtitle: Text('Nothing is charged until the date above'.tr,
                      style: TextStyle(fontSize: 12, color: Brand.muted)),
                ),
                Divider(height: 1, thickness: 1, color: Brand.line),
                ListTile(
                  title: Text('Split between'.tr,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.ink)),
                  subtitle: Text(
                      _people == 1
                          ? 'Only you pay for this'.tr
                          : 'Totals count your share, 1 of {n}'.trp({'n': _people}),
                      style: TextStyle(fontSize: 12, color: Brand.muted)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Fewer people'.tr,
                      icon: Icon(Icons.remove_circle_outline),
                      onPressed: _people > 1 ? () => setState(() => _people--) : null,
                    ),
                    Text('$_people', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Brand.ink)),
                    IconButton(
                      tooltip: 'More people'.tr,
                      icon: Icon(Icons.add_circle_outline),
                      onPressed: _people < 20 ? () => setState(() => _people++) : null,
                    ),
                  ]),
                ),
              ]),
            ),
            gap,
            TextField(
              controller: _tagInput,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => setState(_addTags),
              decoration: InputDecoration(
                labelText: 'Tags'.tr,
                hintText: 'Family, Work'.tr,
                suffixIcon: IconButton(
                  tooltip: 'Add tag'.tr,
                  icon: Icon(Icons.add),
                  onPressed: () => setState(_addTags),
                ),
              ),
            ),
            if (_tags.isNotEmpty || _tagIdeas.isNotEmpty) ...[
              SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in _tags)
                  Pill('$t  ×', selected: true, onTap: () => setState(() => _tags.remove(t))),
                for (final t in _tagIdeas) Pill('+ $t', onTap: () => setState(() => _tags.add(t))),
              ]),
            ],
            gap,
            TextField(
              controller: _note,
              maxLines: 3,
              minLines: 1,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Note'.tr, hintText: 'Shared with family; renews on the old card'.tr),
            ),
            SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: Size.fromHeight(48)),
              onPressed: _save,
              child: Text('Save payment'.tr),
            ),
          ],
        ),
      ),
    );
  }
}

/// One payment, with the route to cancel it.
class DetailPage extends StatelessWidget {
  const DetailPage({super.key, required this.store, required this.id});
  final Store store;
  final String id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final p = store.byId(id);
          if (p == null) {
            return Scaffold(appBar: AppBar(), body: Center(child: Text('This payment was removed.'.tr)));
          }
          return Scaffold(
            appBar: AppBar(
              title: Text(p.name),
              actions: [
                IconButton(
                  tooltip: 'Edit'.tr,
                  icon: Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => PaymentFormPage(store: store, existing: p))),
                ),
              ],
            ),
            body: StaggerList(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                AppCard(
                  child: Row(children: [
                    Avatar(name: p.name, kind: p.kind, size: 52),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(rupees(p.share),
                            style: heading(30, weight: FontWeight.w700).copyWith(letterSpacing: -0.5, height: 1.1)),
                        SizedBox(height: 2),
                        Text('${cycleShort(p.cycle)} · ${'{amount} a year'.trp({'amount': rupees(p.yearlyCost.round())})}',
                            style: TextStyle(fontSize: 13, color: Brand.muted)),
                      ]),
                    ),
                    if (!p.active)
                      Tag('Cancelled'.tr)
                    else if (p.paused)
                      Tag('Paused'.tr, tone: TagTone.warn)
                    else if (p.kind != Kind.bundled)
                      Tag(dueLabel(p.nextDate, store.today),
                          tone: p.nextDate.difference(store.today).inDays <= 3 ? TagTone.warn : TagTone.positive),
                  ]),
                ),
                SizedBox(height: 12),
                AppCard(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Column(children: [
                    _Fact(p.trial ? 'Free trial ends'.tr : 'Next debit'.tr, longDate(p.nextDate)),
                    if (p.people > 1)
                      _Fact('Split'.tr, '{amount} between {n} people'.trp({'amount': rupees(p.amount), 'n': p.people})),
                    _Fact('Paid by'.tr, p.rail.label.tr),
                    _Fact('Type'.tr, p.kind.label.tr),
                    if (p.previousAmount != null) _Fact('Previous amount'.tr, rupees(p.previousAmount!)),
                    _Fact('Added from'.tr, switch (p.source) { 'sms' => 'SMS', 'sample' => 'Sample data'.tr, _ => 'Entered by hand'.tr },
                        last: true),
                  ]),
                ),
                if (p.tags.isNotEmpty || (p.note ?? '').isNotEmpty) ...[
                  SizedBox(height: 12),
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (p.tags.isNotEmpty)
                        Wrap(spacing: 6, runSpacing: 6, children: [for (final t in p.tags) Tag(t, tone: TagTone.positive)]),
                      if (p.tags.isNotEmpty && (p.note ?? '').isNotEmpty) SizedBox(height: 10),
                      if ((p.note ?? '').isNotEmpty) Text(p.note!, style: TextStyle(height: 1.4)),
                    ]),
                  ),
                ],
                SizedBox(height: 16),
                if (p.kind != Kind.bundled) _CancelGuide(p),
                SizedBox(height: 16),
                Row(
                  children: [
                    if (p.active) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            final was = p.paused;
                            store.setPaused(p.id, !was);
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(
                                content: Text(was
                                    ? 'Resumed. It counts in your totals again.'.tr
                                    : 'Paused. It is left out of totals and reminders.'.tr),
                                action: SnackBarAction(label: 'Undo'.tr, onPressed: () => store.setPaused(p.id, was)),
                              ));
                          },
                          child: Text(p.paused ? 'Resume'.tr : 'Pause'.tr),
                        ),
                      ),
                      SizedBox(width: 8),
                    ],
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          final was = p.active;
                          store.setActive(p.id, !was);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(
                              content: Text(was
                                  ? 'Marked as cancelled. It no longer counts in your totals.'.tr
                                  : 'Marked as active.'.tr),
                              action: SnackBarAction(label: 'Undo'.tr, onPressed: () => store.setActive(p.id, was)),
                            ));
                        },
                        child: Text(p.active ? 'Mark cancelled'.tr : 'Mark as active'.tr),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () async {
                        final nav = Navigator.of(context);
                        final yes = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: Text('Delete this payment?'.tr),
                            content: Text('It is removed from DebitWatch only. Nothing is cancelled with the company or your bank.'.tr),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Keep'.tr)),
                              TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Delete'.tr)),
                            ],
                          ),
                        );
                        if (yes == true) {
                          await store.remove(p.id);
                          nav.pop();
                        }
                      },
                      child: Text('Delete'.tr, style: TextStyle(color: Brand.redInk)),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.last = false});
  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: Brand.line)),
        ),
        child: Row(
          children: [
            Text(label),
            SizedBox(width: 12),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontWeight: FontWeight.w600, color: Brand.ink)),
            ),
          ],
        ),
      );
}

class _CancelGuide extends StatelessWidget {
  const _CancelGuide(this.p);
  final Payment p;

  @override
  Widget build(BuildContext context) {
    final serious = p.kind == Kind.investment || p.kind == Kind.insurance || p.kind == Kind.loan;
    final (String title, String text, String? url, String? cta) = switch (p.rail) {
      Rail.upi => (
          'Then revoke the AutoPay mandate'.tr,
          "In your UPI app under AutoPay, or on NPCI's UPI Help site.".tr,
          upiHelpUrl,
          'Open UPI Help'.tr
        ),
      Rail.card => (
          'Then cancel the standing instruction'.tr,
          "On your card issuer's mandate page, usually SiHub or MandateHQ, reached from your bank's site or app.".tr,
          null,
          null
        ),
      Rail.nach => (
          'Then stop the NACH mandate'.tr,
          "Through your bank's net banking or app, or by asking the company to cancel it.".tr,
          null,
          null
        ),
      Rail.other => ('Then check your next statement'.tr, 'Make sure no further debit arrives.'.tr, null, null),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How to cancel'.tr, style: heading(17)),
          SizedBox(height: 16),
          _Step(1, 'Cancel with {name}'.trp({'name': p.name}), 'In its app or website, under account, plan or membership settings.'.tr),
          SizedBox(height: 16),
          _Step(2, title, text,
              action: url == null
                  ? null
                  : OutlinedButton(onPressed: () => openLink(context, url), child: Text(cta!))),
          SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(color: Brand.goldTint, borderRadius: BorderRadius.circular(10)),
            child: Text(
              serious
                  ? 'Stopping this payment is a bigger decision than cancelling a subscription. Check what you lose first.'.tr
                  : 'Do step 1 first. Stopping the debit alone does not end the plan, and {name} may still treat it as active.'.trp({'name': p.name}),
              style: TextStyle(fontSize: 12, color: Brand.ink, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.n, this.title, this.text, {this.action});
  final int n;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Brand.green, shape: BoxShape.circle),
            child: Text('$n', style: TextStyle(color: Brand.onGreen, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: Brand.ink)),
                SizedBox(height: 4),
                Text(text),
                if (action != null) Padding(padding: EdgeInsets.only(top: 8), child: action),
              ],
            ),
          ),
        ],
      );
}

/// Finds from SMS, each to be added or dismissed.
class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key, required this.store});
  final Store store;

  static String money(SmsFind f) => f.currency == 'INR'
      ? rupees(f.amount)
      : '${f.currency} ${f.amount == f.amount.roundToDouble() ? f.amount.toInt() : f.amount}';

  Future<void> _accept(BuildContext context, SmsFind f) async {
    Motion.thump();
    final foreign = f.currency != 'INR';
    final unknown = f.name == 'Unknown merchant';
    final askName = f.matchId == null && (unknown || f.draftName != null);
    if (!askName && !foreign) {
      await store.accept(f);
      return;
    }
    final name = TextEditingController(text: unknown ? '' : (f.draftName ?? f.name));
    final amount = TextEditingController();
    final form = GlobalKey<FormState>();
    bool? ok;
    String enteredName = '';
    String enteredAmount = '';
    try {
      ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(askName ? 'Name this payment'.tr : 'Amount in rupees'.tr),
          content: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (askName)
                TextFormField(
                  controller: name,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Name'.tr,
                    hintText: unknown ? 'For example, Life insurance'.tr : 'Which app or plan is this?'.tr,
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Name is required'.tr : null,
                ),
              if (askName && foreign) SizedBox(height: 12),
              if (foreign)
                TextFormField(
                  controller: amount,
                  autofocus: !askName,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Rupees charged for {amount}'.trp({'amount': money(f)}),
                    prefixText: '₹ ',
                    helperText: 'Your card statement shows it.'.tr,
                  ),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').trim());
                    return (n != null && n.isFinite && n > 0) ? null : 'Enter the rupee amount'.tr;
                  },
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel'.tr)),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(c, true);
              },
              child: Text('Add'.tr),
            ),
          ],
        ),
      );
      enteredName = name.text;
      enteredAmount = amount.text.trim();
    } finally {
      name.dispose();
      amount.dispose();
    }
    if (ok != true) return;
    await store.accept(
      f,
      name: askName ? enteredName : null,
      amount: foreign ? double.parse(enteredAmount) : null,
    );
  }

  /// Finds that can be added without asking the user anything.
  static bool _plain(SmsFind f) =>
      f.currency == 'INR' && (f.matchId != null || (f.name != 'Unknown merchant' && f.draftName == null));

  void _dismiss(BuildContext context, SmsFind f) {
    final index = store.finds.indexOf(f);
    store.dismiss(f);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('{name} skipped.'.trp({'name': localName(f.name)})),
        action: SnackBarAction(label: 'Undo'.tr, onPressed: () => store.restoreFind(f, index)),
      ));
  }

  Future<void> _addAll(BuildContext context) async {
    final ready = store.finds.where(_plain).toList();
    for (final f in ready) {
      await store.accept(f);
    }
    if (!context.mounted) return;
    final left = store.finds.length;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(left == 0
            ? '{n} added.'.trp({'n': ready.length})
            : '{n} added. Still need a name or rupee amount: {left}.'.trp({'n': ready.length, 'left': left})),
      ));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final ready = store.finds.where(_plain).length;
          return Scaffold(
            appBar: AppBar(title: Text(store.finds.isEmpty ? 'Review'.tr : 'Review {n} found'.trp({'n': store.finds.length}))),
            bottomNavigationBar: ready < 2
                ? null
                : SafeArea(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: Size.fromHeight(48)),
                        onPressed: () => _addAll(context),
                        child: Text('Add all {n}'.trp({'n': ready})),
                      ),
                    ),
                  ),
            body: StaggerList(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (store.finds.isEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: EmptyState(
                      icon: Icons.task_alt,
                      title: 'All reviewed'.tr,
                      text: 'Nothing is waiting. New finds appear here after the next scan.'.tr,
                      action: FilledButton(
                        onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                        child: Text('Back to Home'.tr),
                      ),
                    ),
                  )
                else
                  Row(children: [
                    Icon(Icons.lock_outline, size: 16, color: Brand.muted),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text('Read on this phone. Only what you add is saved.'.tr,
                          style: TextStyle(fontSize: 12, color: Brand.muted)),
                    ),
                  ]),
                for (final f in store.finds) ...[
                  SizedBox(height: 12),
                  _FindCard(
                    key: ValueKey(f.id),
                    find: f,
                    onAccept: () => _accept(context, f),
                    onDismiss: () => _dismiss(context, f),
                  ),
                ],
              ],
            ),
          );
        },
      );
}

class _FindCard extends StatefulWidget {
  const _FindCard({super.key, required this.find, required this.onAccept, required this.onDismiss});
  final SmsFind find;
  final VoidCallback onAccept;
  final VoidCallback onDismiss;

  @override
  State<_FindCard> createState() => _FindCardState();
}

class _FindCardState extends State<_FindCard> {
  bool _showMessage = false;

  @override
  Widget build(BuildContext context) {
    final f = widget.find;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Avatar(name: f.name, kind: f.kind),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(localName(f.name), style: heading(16)),
                    SizedBox(height: 2),
                    Text(
                        [
                          if (f.reason.isNotEmpty) localReason(f.reason),
                          if (f.date != null) 'last seen {date}'.trp({'date': shortDate(f.date!)}),
                        ].join(' · '),
                        style: TextStyle(fontSize: 12, color: Brand.muted, height: 1.35)),
                  ],
                ),
              ),
              SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(ReviewPage.money(f),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Brand.ink)),
                Text(cycleShort(f.cycle), style: TextStyle(fontSize: 11, color: Brand.muted)),
              ]),
            ],
          ),
          SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            Tag(f.rail.label.tr, tone: railTone(f.rail)),
            if (f.kind != Kind.subscription) Tag(f.kind.label.tr),
            if (f.matchId != null) Tag('Amount changed'.tr, tone: TagTone.warn),
            if (f.currency != 'INR') Tag('Needs rupee amount'.tr, tone: TagTone.warn),
            if (f.matchId == null && (f.name == 'Unknown merchant' || f.draftName != null))
              Tag('Needs a name'.tr, tone: TagTone.warn),
          ]),
          if (_showMessage) ...[
            SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Brand.ground, borderRadius: BorderRadius.circular(8)),
              child: Text(f.body, style: TextStyle(fontSize: 12, color: Brand.muted, height: 1.35)),
            ),
          ],
          SizedBox(height: 8),
          Row(children: [
            FilledButton(
              onPressed: widget.onAccept,
              child: Text(f.matchId == null ? 'Add'.tr : 'Update amount'.tr),
            ),
            SizedBox(width: 4),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Brand.body),
              onPressed: widget.onDismiss,
              child: Text('Skip'.tr),
            ),
            Spacer(),
            TextButton(
              onPressed: () => setState(() => _showMessage = !_showMessage),
              child: Text(_showMessage ? 'Hide SMS'.tr : 'Show SMS'.tr),
            ),
          ]),
        ],
      ),
    );
  }
}
