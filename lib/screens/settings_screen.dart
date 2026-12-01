import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import 'dart:io' show File;
import '../models/expense_model.dart';
import '../models/year_settings.dart';
import '../providers/finance_provider.dart';
import '../services/calculation_engine.dart';
import '../utils/formatters.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _exportCsv(BuildContext context, FinanceProvider provider) async {
    final rows = <List<dynamic>>[
      ['Type', 'Date', 'Category', 'Description', 'PaymentMethod', 'Amount'],
      ...provider.allExpenses.map((e) => [
            'Expense',
            DateFormat('yyyy-MM-dd').format(e.date),
            e.category,
            e.description,
            e.paymentMethod.name,
            e.amount.toStringAsFixed(2),
          ]),
      ...provider.allBalanceRecords.map((b) => [
            b.type.name,
            DateFormat('yyyy-MM-dd').format(b.date),
            '',
            b.note,
            b.account.name,
            b.amount.toStringAsFixed(2),
          ]),
    ];

    final csvData = csv.encode(rows);
    final fileName = 'expense_tracker_export_${DateTime.now().millisecondsSinceEpoch}.csv';

    if (kIsWeb) {
      final bytes = Uint8List.fromList(utf8.encode(csvData));
      await Share.shareXFiles([XFile.fromData(bytes, name: fileName, mimeType: 'text/csv')]);
    } else {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsString(csvData);
      await Share.shareXFiles([XFile(file.path)], text: 'Personal Expense & Savings Tracker CSV Export');
    }
  }

  Future<void> _importCsv(BuildContext context, FinanceProvider provider) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    if (files == null || files.isEmpty) return;

    final pickedFile = files.first;
    final content = await pickedFile.xFile.readAsString();

    final rows = csv.decode(content);
    if (rows.length <= 1) return;

    final uuid = const Uuid();
    final List<Expense> imported = [];
    int skipped = 0;

    for (int i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.length < 5) {
        skipped++;
        continue;
      }
      try {
        int offset = r.length >= 6 && r[0].toString().toLowerCase() == 'expense' ? 1 : 0;
        if (r.length >= 6 && r[0].toString().toLowerCase() != 'expense' && offset == 0 && r[0].toString().contains('Balance')) {
          continue;
        }
        final date = DateTime.parse(r[offset].toString().trim());
        final category = r[offset + 1].toString().trim();
        final desc = r[offset + 2].toString().trim();
        final pmStr = r[offset + 3].toString().trim().toLowerCase();
        final amount = double.parse(r[offset + 4].toString().trim());

        if (amount <= 0) {
          skipped++;
          continue;
        }
        final pm = pmStr.contains('card') ? PaymentMethod.card : PaymentMethod.cash;

        final isDup = provider.allExpenses.any((e) =>
            e.date == CalculationEngine.normalizeDate(date) &&
            e.category == category &&
            e.amount == CalculationEngine.round2(amount) &&
            e.paymentMethod == pm);
        if (isDup) {
          skipped++;
          continue;
        }

        imported.add(Expense(
          id: uuid.v4(),
          date: date,
          category: category.isEmpty ? 'Other' : category,
          description: desc,
          paymentMethod: pm,
          amount: CalculationEngine.round2(amount),
        ));
      } catch (_) {
        skipped++;
      }
    }

    await provider.importExpensesBatch(imported);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported ${imported.length} expenses. Skipped $skipped invalid/duplicate rows.')),
      );
    }
  }

  void _editDailyBudgetDialog(BuildContext context, FinanceProvider provider, YearSettings settings) {
    final ctrl = TextEditingController(text: settings.dailyBudget.toStringAsFixed(2));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Daily Budget (${settings.year})'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Daily Budget (LKR)', prefixText: 'LKR '),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final val = double.tryParse(ctrl.text.trim());
              if (val != null && val > 0) {
                await provider.updateYearSettings(YearSettings(
                  year: settings.year,
                  dailyBudget: CalculationEngine.round2(val),
                  trackingStartOverride: settings.trackingStartOverride,
                  trackingEndOverride: settings.trackingEndOverride,
                ));
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _manageCategoriesDialog(BuildContext context, FinanceProvider provider) {
    final addCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Manage Categories'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: addCtrl,
                        decoration: const InputDecoration(hintText: 'New category name'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle, color: AppTheme.primaryTeal),
                      onPressed: () async {
                        await provider.addCategory(addCtrl.text);
                        addCtrl.clear();
                        setStateDialog(() {});
                      },
                    ),
                  ],
                ),
                const Divider(),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: provider.categories.length,
                    itemBuilder: (_, i) {
                      final cat = provider.categories[i];
                      return ListTile(
                        dense: true,
                        title: Text(cat),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 18),
                              onPressed: () {
                                final renameCtrl = TextEditingController(text: cat);
                                showDialog(
                                  context: ctx,
                                  builder: (rCtx) => AlertDialog(
                                    title: const Text('Rename Category'),
                                    content: TextField(controller: renameCtrl),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(rCtx), child: const Text('Cancel')),
                                      FilledButton(
                                        onPressed: () async {
                                          await provider.renameCategory(cat, renameCtrl.text);
                                          if (rCtx.mounted) Navigator.pop(rCtx);
                                          setStateDialog(() {});
                                        },
                                        child: const Text('Rename'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            if (provider.categories.length > 1)
                              IconButton(
                                icon: const Icon(Icons.delete, size: 18, color: AppTheme.statusRed),
                                onPressed: () async {
                                  final inUse = provider.countExpensesInCategory(cat);
                                  if (inUse == 0) {
                                    await provider.deleteCategory(cat);
                                    setStateDialog(() {});
                                  } else {
                                    String replacement = provider.categories.firstWhere((c) => c != cat);
                                    showDialog(
                                      context: ctx,
                                      builder: (dCtx) => StatefulBuilder(
                                        builder: (dCtx, setDropState) => AlertDialog(
                                          title: const Text('Category In Use'),
                                          content: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text('$inUse expense(s) use "$cat". Select replacement category:'),
                                              const SizedBox(height: 12),
                                              DropdownButton<String>(
                                                value: replacement,
                                                isExpanded: true,
                                                items: provider.categories
                                                    .where((c) => c != cat)
                                                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                                                    .toList(),
                                                onChanged: (v) {
                                                  if (v != null) setDropState(() => replacement = v);
                                                },
                                              ),
                                            ],
                                          ),
                                          actions: [
                                            TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Cancel')),
                                            FilledButton(
                                              onPressed: () async {
                                                await provider.deleteCategory(cat, replacementCategory: replacement);
                                                if (dCtx.mounted) Navigator.pop(dCtx);
                                                setStateDialog(() {});
                                              },
                                              child: const Text('Move & Delete'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final year = provider.selectedYear;
    final settings = provider.getSettingsForYear(year);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.savings_outlined, color: AppTheme.primaryTeal),
                  title: Text('Daily Budget ($year)'),
                  subtitle: Text(CurrencyFormatter.format(settings.dailyBudget)),
                  trailing: const Icon(Icons.edit),
                  onTap: () => _editDailyBudgetDialog(context, provider, settings),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.date_range, color: AppTheme.primaryNavy),
                  title: Text('Tracking Start Override ($year)'),
                  subtitle: Text(settings.trackingStartOverride != null
                      ? DateFormat('dd MMM yyyy').format(settings.trackingStartOverride!)
                      : 'Auto (Earliest expense date)'),
                  trailing: settings.trackingStartOverride != null
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => provider.updateYearSettings(YearSettings(
                            year: year,
                            dailyBudget: settings.dailyBudget,
                            trackingStartOverride: null,
                            trackingEndOverride: settings.trackingEndOverride,
                          )),
                        )
                      : null,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: settings.trackingStartOverride ?? DateTime(year, 1, 1),
                      firstDate: DateTime(year, 1, 1),
                      lastDate: DateTime(year, 12, 31),
                    );
                    if (picked != null) {
                      await provider.updateYearSettings(YearSettings(
                        year: year,
                        dailyBudget: settings.dailyBudget,
                        trackingStartOverride: picked,
                        trackingEndOverride: settings.trackingEndOverride,
                      ));
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.event_available, color: AppTheme.primaryNavy),
                  title: Text('Tracking End Override ($year)'),
                  subtitle: Text(settings.trackingEndOverride != null
                      ? DateFormat('dd MMM yyyy').format(settings.trackingEndOverride!)
                      : 'Auto (Today)'),
                  trailing: settings.trackingEndOverride != null
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => provider.updateYearSettings(YearSettings(
                            year: year,
                            dailyBudget: settings.dailyBudget,
                            trackingStartOverride: settings.trackingStartOverride,
                            trackingEndOverride: null,
                          )),
                        )
                      : null,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: settings.trackingEndOverride ?? DateTime.now(),
                      firstDate: DateTime(year, 1, 1),
                      lastDate: DateTime(year, 12, 31),
                    );
                    if (picked != null) {
                      await provider.updateYearSettings(YearSettings(
                        year: year,
                        dailyBudget: settings.dailyBudget,
                        trackingStartOverride: settings.trackingStartOverride,
                        trackingEndOverride: picked,
                      ));
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.category, color: AppTheme.primaryTeal),
                  title: const Text('Categories'),
                  subtitle: Text('${provider.categories.length} categories configured'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _manageCategoriesDialog(context, provider),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.brightness_6),
                  title: const Text('Appearance'),
                  trailing: DropdownButton<ThemeMode>(
                    value: provider.themeMode,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
                      DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                      DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
                    ],
                    onChanged: (m) {
                      if (m != null) provider.setThemeMode(m);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.upload_file, color: AppTheme.primaryNavy),
                  title: const Text('Export All Data to CSV'),
                  subtitle: const Text('Share or save Excel-compatible CSV'),
                  onTap: () => _exportCsv(context, provider),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.download, color: AppTheme.primaryTeal),
                  title: const Text('Import Expenses from CSV'),
                  subtitle: const Text('Columns: Date, Category, Description, PaymentMethod, Amount'),
                  onTap: () => _importCsv(context, provider),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


