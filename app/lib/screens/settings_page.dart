import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../auth.dart';
import '../device.dart';
import '../format.dart';
import '../l10n.dart';
import '../motion.dart';
import '../reminders.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';

void _toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Account, preferences and the user's data.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store, required this.auth});
  final Store store;
  final Auth auth;

  String _remindLabel(int days) => switch (days) {
        0 => 'Off'.tr,
        1 => '1 day before'.tr,
        _ => '{n} days before'.trp({'n': days}),
      };

  Future<void> _pickReminder(BuildContext context) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Remind me'.tr, style: heading(18)),
            ),
          ),
          for (final d in [0, 1, 2, 3])
            ListTile(
              title: Text(_remindLabel(d)),
              trailing: store.settings.remindDays == d ? Icon(Icons.check, color: Brand.green) : null,
              onTap: () => Navigator.pop(c, d),
            ),
          SizedBox(height: 8),
        ]),
      ),
    );
    if (picked == null) return;
    if (picked > 0 && Reminders.supported) {
      final granted = await Reminders.askPermission();
      await store.updateSettings((s) => s.remindDays = picked);
      if (granted) {
        await Reminders.sync(store);
      } else if (context.mounted) {
        _toast(context, 'Notifications are off for DebitWatch. Allow them in Android settings to get reminders.'.tr);
      }
      return;
    }
    await store.updateSettings((s) => s.remindDays = picked);
  }

  Future<void> _rename(BuildContext context) async {
    final controller = TextEditingController(text: auth.name);
    final String? name;
    try {
      name = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Your name'.tr),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 30,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: 'Your name'.tr, counterText: ''),
            onSubmitted: (v) => Navigator.pop(c, v),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel'.tr)),
            FilledButton(onPressed: () => Navigator.pop(c, controller.text), child: Text('Save'.tr)),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
    if (name != null && name.trim().isNotEmpty) await auth.start(name);
  }

  Future<void> _setBudget(BuildContext context) async {
    final controller = TextEditingController(
        text: store.settings.budget == null ? '' : store.settings.budget!.round().toString());
    final form = GlobalKey<FormState>();
    final String? result;
    try {
      result = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Monthly subscription budget'.tr),
          content: Form(
            key: form,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                prefixText: '₹ ',
                labelText: 'Budget'.tr,
                helperText: 'Leave empty for no budget.'.tr,
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return null;
                final n = double.tryParse(t);
                return (n == null || !n.isFinite || n <= 0) ? 'Enter an amount'.tr : null;
              },
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel'.tr)),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(c, controller.text.trim());
              },
              child: Text('Save'.tr),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
    final value = result;
    if (value == null) return;
    await store.updateSettings((s) => s.budget = value.isEmpty ? null : double.parse(value));
  }

  Future<void> _toggleLock(BuildContext context, bool on) async {
    if (on && !await Device.canLock()) {
      if (context.mounted) _toast(context, 'Set a screen lock on your phone first.'.tr);
      return;
    }
    // Turning the lock on or off both need the person holding the phone.
    if (!await Device.unlock((on ? 'Turn on app lock' : 'Turn off app lock').tr)) return;
    await store.updateSettings((s) => s.lock = on);
  }

  Future<void> _backup(BuildContext context) async {
    final day = store.today.toIso8601String().substring(0, 10);
    try {
      final ok = await Device.saveFile('debitwatch-backup-$day.json', 'application/json', store.backupJson());
      if (ok && context.mounted) _toast(context, 'Backup saved.'.tr);
    } catch (e) {
      if (context.mounted) _toast(context, '${'Could not save the file.'.tr} $e');
    }
  }

  Future<void> _export(BuildContext context) async {
    final day = store.today.toIso8601String().substring(0, 10);
    try {
      // Leading UTF-8 BOM helps Excel display ₹, Hindi and Tamil correctly.
      final ok = await Device.saveFile('debitwatch-payments-$day.csv', 'text/csv', '\uFEFF${store.csv()}');
      if (ok && context.mounted) _toast(context, 'Spreadsheet saved.'.tr);
    } catch (e) {
      if (context.mounted) _toast(context, '${'Could not save the file.'.tr} $e');
    }
  }

  Future<void> _restore(BuildContext context) async {
    final String? text;
    try {
      text = await Device.openFile();
    } catch (e) {
      if (context.mounted) _toast(context, '${'Could not open the file.'.tr} $e');
      return;
    }
    if (text == null || !context.mounted) return;
    if (store.payments.isNotEmpty) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Replace your payments?'.tr),
          content: Text('The {n} payments on this phone are replaced by the ones in the backup file.'
              .trp({'n': store.payments.length})),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Keep'.tr)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text('Replace'.tr)),
          ],
        ),
      );
      if (yes != true) return;
    }
    try {
      final n = await store.restoreBackup(text);
      if (context.mounted) _toast(context, '{n} payments restored.'.trp({'n': n}));
    } on FormatException catch (e) {
      if (context.mounted) _toast(context, e.message.tr);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([store, auth]),
        builder: (context, _) {
          final s = store.settings;
          Widget tile(IconData icon, String title, String subtitle, {Widget? trailing, VoidCallback? onTap}) =>
              ListTile(
                onTap: onTap,
                leading: Icon(icon, color: Brand.green),
                title: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.ink)),
                subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: Brand.muted)),
                trailing: trailing ?? (onTap == null ? null : Icon(Icons.chevron_right, color: Brand.muted)),
              );
          Widget choice(IconData icon, String title, Map<String, String> options, String current,
                  void Function(String) pick) =>
              Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  Icon(icon, color: Brand.green),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.ink)),
                      SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final e in options.entries)
                          Pill(e.value, selected: current == e.key, onTap: () => pick(e.key)),
                      ]),
                    ]),
                  ),
                ]),
              );
          return Scaffold(
            appBar: AppBar(title: Text('Settings'.tr)),
            body: StaggerList(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                AppCard(
                  child: Row(children: [
                    Avatar(name: auth.name.isEmpty ? '?' : auth.name, size: 48),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(auth.name.isEmpty ? 'Add your name'.tr : auth.name, style: heading(18)),
                        SizedBox(height: 2),
                        Text('No account. Everything stays on this phone.'.tr,
                            style: TextStyle(fontSize: 12, color: Brand.muted)),
                      ]),
                    ),
                    IconButton(
                      tooltip: 'Change name'.tr,
                      icon: Icon(Icons.edit_outlined),
                      onPressed: () => _rename(context),
                    ),
                  ]),
                ),
                SizedBox(height: 20),
                SectionHeader('Reminders and limits'.tr),
                TileGroup(children: [
                  tile(
                    Icons.notifications_active_outlined,
                    'Debit reminders'.tr,
                    Reminders.supported
                        ? (s.remindDays == 0 ? 'Off'.tr : '{when}, 9 am'.trp({'when': _remindLabel(s.remindDays)}))
                        : 'Available in the Android app'.tr,
                    onTap: Reminders.supported ? () => _pickReminder(context) : null,
                  ),
                  tile(
                    Icons.savings_outlined,
                    'Monthly subscription budget'.tr,
                    s.budget == null ? 'Not set'.tr : '${rupees(s.budget!)} ${'a month'.tr}',
                    onTap: () => _setBudget(context),
                  ),
                  tile(
                    Icons.sms_outlined,
                    'Check new SMS when the app opens'.tr,
                    'Only after you have allowed SMS access'.tr,
                    trailing: Switch(
                      value: s.autoScan,
                      onChanged: (v) => store.updateSettings((x) => x.autoScan = v),
                    ),
                  ),
                ]),
                SizedBox(height: 20),
                SectionHeader('App'.tr),
                TileGroup(children: [
                  tile(
                    Icons.lock_outline,
                    'App lock'.tr,
                    Device.supported
                        ? 'Fingerprint, face or screen lock to open'.tr
                        : 'Available in the Android app'.tr,
                    trailing: Switch(
                      value: s.lock,
                      onChanged: Device.supported ? (v) => _toggleLock(context, v) : null,
                    ),
                  ),
                  choice(
                    Icons.dark_mode_outlined,
                    'Appearance'.tr,
                    {'system': 'Same as phone'.tr, 'light': 'Light'.tr, 'dark': 'Dark'.tr},
                    s.theme,
                    (v) => store.updateSettings((x) => x.theme = v),
                  ),
                  choice(
                    Icons.translate,
                    'Language'.tr,
                    L.languages,
                    s.lang,
                    (v) => store.updateSettings((x) => x.lang = v),
                  ),
                  tile(
                    Icons.widgets_outlined,
                    'Home-screen widget'.tr,
                    'Long-press your home screen, choose Widgets, then DebitWatch.'.tr,
                  ),
                ]),
                SizedBox(height: 20),
                SectionHeader('Your data'.tr),
                if (!Device.supported)
                  Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('Backup, restore and export work in the Android app.'.tr,
                        style: TextStyle(fontSize: 12, color: Brand.muted)),
                  ),
                TileGroup(children: [
                  tile(
                    Icons.save_alt,
                    'Back up to a file'.tr,
                    'Save every payment so you can restore it later'.tr,
                    onTap: Device.supported ? () => _backup(context) : null,
                  ),
                  tile(
                    Icons.restore,
                    'Restore from a file'.tr,
                    'Load a backup made on this or another phone'.tr,
                    onTap: Device.supported ? () => _restore(context) : null,
                  ),
                  tile(
                    Icons.table_chart_outlined,
                    'Export as a spreadsheet'.tr,
                    'A CSV file that opens in Sheets or Excel'.tr,
                    onTap: Device.supported ? () => _export(context) : null,
                  ),
                  ListTile(
                    leading: Icon(Icons.delete_outline, color: Brand.redInk),
                    title: Text('Delete everything'.tr,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.redInk)),
                    subtitle: Text('Removes all payments from this phone'.tr,
                        style: TextStyle(fontSize: 12, color: Brand.muted)),
                    onTap: () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: Text('Delete everything?'.tr),
                          content: Text(
                              'All payments and scan results on this phone are removed. This cannot be undone.'.tr),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Keep'.tr)),
                            TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Delete'.tr)),
                          ],
                        ),
                      );
                      if (yes == true) await store.clearAll();
                    },
                  ),
                ]),
                if (kDebugMode) ...[
                  SizedBox(height: 20),
                  SectionHeader('Testing'.tr),
                  TileGroup(children: [
                    ListTile(
                      title: Text('Load sample payments'.tr),
                      subtitle: Text('Replaces what is here with 11 made-up payments'.tr, style: TextStyle(fontSize: 12)),
                      onTap: () async {
                        await store.replaceAll(samplePayments(store.today));
                        if (context.mounted) _toast(context, 'Sample payments loaded.'.tr);
                      },
                    ),
                    ListTile(
                      title: Text('Run a sample SMS scan'.tr),
                      subtitle: Text('Feeds 10 made-up bank messages through detection'.tr,
                          style: TextStyle(fontSize: 12)),
                      onTap: () async {
                        final added = await store.ingest(sampleMessages(DateTime.now()), replace: true);
                        if (context.mounted) _toast(context, '{n} found. Open Home to review.'.trp({'n': added}));
                      },
                    ),
                  ]),
                ],
                SizedBox(height: 20),
                Center(
                  child: Text('DebitWatch $appVersion', style: TextStyle(fontSize: 12, color: Brand.muted)),
                ),
              ],
            ),
          );
        },
      );
}
