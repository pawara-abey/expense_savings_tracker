import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/balance_record.dart';
import '../models/expense_model.dart';
import '../providers/finance_provider.dart';
import '../services/calculation_engine.dart';
import '../utils/formatters.dart';

class BalancesScreen extends StatefulWidget {
  const BalancesScreen({super.key});

  @override
  State<BalancesScreen> createState() => _BalancesScreenState();
}

class _BalancesScreenState extends State<BalancesScreen> {
  PaymentMethod? _filterAccount;
  bool _filterSelectedYearOnly = false;

  void _showAddBalanceDialog(BuildContext context) {
    final provider = context.read<FinanceProvider>();
    DateTime selectedDate = DateTime.now();
    PaymentMethod account = PaymentMethod.cash;
    BalanceType type = BalanceType.moneyReceived;
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Add Balance Record', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  SegmentedButton<PaymentMethod>(
                    segments: [
                      ButtonSegment(value: PaymentMethod.cash, label: Text(provider.cashLabel)),
                      ButtonSegment(value: PaymentMethod.card, label: Text(provider.cardLabel)),
                    ],
                    selected: {account},
                    onSelectionChanged: (s) => setModalState(() => account = s.first),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<BalanceType>(
                    segments: const [
                      ButtonSegment(value: BalanceType.startingBalance, label: Text('Starting Balance')),
                      ButtonSegment(value: BalanceType.moneyReceived, label: Text('Money Received')),
                    ],
                    selected: {type},
                    onSelectionChanged: (s) => setModalState(() => type = s.first),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2060),
                      );
                      if (picked != null) setModalState(() => selectedDate = picked);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Date', border: OutlineInputBorder()),
                      child: Text(DateFormat('dd MMM yyyy').format(selectedDate)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Amount (LKR)', prefixText: 'LKR ', border: OutlineInputBorder()),
                    validator: (v) {
                      final val = double.tryParse(v?.trim() ?? '');
                      if (val == null || val < 0) return 'Enter a valid amount (>= 0)';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: noteController,
                    decoration: const InputDecoration(labelText: 'Note (Optional)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppTheme.primaryNavy, padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      await provider.addBalanceRecord(
                        date: selectedDate,
                        account: account,
                        type: type,
                        amount: double.parse(amountController.text.trim()),
                        note: noteController.text.trim(),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Save Record'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final farFuture = DateTime(2099, 12, 31);

    final cashSummary = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.cash,
      upToDateInclusive: farFuture,
      allRecords: provider.allBalanceRecords,
      allExpenses: provider.allExpenses,
    );
    final cardSummary = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.card,
      upToDateInclusive: farFuture,
      allRecords: provider.allBalanceRecords,
      allExpenses: provider.allExpenses,
    );

    final filteredRecords = provider.allBalanceRecords.where((r) {
      if (_filterAccount != null && r.account != _filterAccount) return false;
      if (_filterSelectedYearOnly && r.date.year != provider.selectedYear) return false;
      return true;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return Scaffold(
      appBar: AppBar(title: const Text('Cash & Card Balances')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primaryTeal,
        foregroundColor: Colors.white,
        onPressed: () => _showAddBalanceDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Balance'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Account Summary Cards + Warnings (Rule 3.6)
          _accountCard(provider.cashLabel, cashSummary),
          const SizedBox(height: 10),
          _accountCard(provider.cardLabel, cardSummary),
          const SizedBox(height: 16),

          // Filters
          Row(
            children: [
              FilterChip(
                label: const Text('All'),
                selected: _filterAccount == null,
                onSelected: (_) => setState(() => _filterAccount = null),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text(provider.cashLabel),
                selected: _filterAccount == PaymentMethod.cash,
                onSelected: (_) => setState(() => _filterAccount = PaymentMethod.cash),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text(provider.cardLabel),
                selected: _filterAccount == PaymentMethod.card,
                onSelected: (_) => setState(() => _filterAccount = PaymentMethod.card),
              ),
              const Spacer(),
              FilterChip(
                label: Text('${provider.selectedYear} Only'),
                selected: _filterSelectedYearOnly,
                onSelected: (v) => setState(() => _filterSelectedYearOnly = v),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Records List
          if (filteredRecords.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('No balance records found. Tap "Add Balance" to set starting balances.')),
              ),
            )
          else
            ...filteredRecords.map((rec) => Dismissible(
                  key: ValueKey(rec.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: AppTheme.statusRed,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) => provider.deleteBalanceRecord(rec.id),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: rec.type == BalanceType.startingBalance
                            ? AppTheme.primaryNavy
                            : AppTheme.primaryTeal,
                        child: Icon(
                          rec.type == BalanceType.startingBalance ? Icons.flag : Icons.add_card,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                      title: Text(
                        '${rec.account == PaymentMethod.cash ? provider.cashLabel : provider.cardLabel} • ${rec.type == BalanceType.startingBalance ? "Starting Balance" : "Money Received"}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      subtitle: Text(
                        '${DateFormat('dd MMM yyyy').format(rec.date)}${rec.note.isNotEmpty ? " — ${rec.note}" : ""}',
                      ),
                      trailing: Text(
                        CurrencyFormatter.format(rec.amount),
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.statusGreen),
                      ),
                    ),
                  ),
                )),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _accountCard(String name, AccountBalanceSummary s) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('$name Account', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text(
                  CurrencyFormatter.format(s.remaining),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: s.remaining >= 0 ? AppTheme.statusGreen : AppTheme.statusRed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Start: ${CurrencyFormatter.format(s.starting)}  |  Added: ${CurrencyFormatter.format(s.additionalReceived)}  |  Deducted: ${CurrencyFormatter.format(s.expensesDeducted)}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            if (s.hasMissingStartingBalance)
              _warningText('Warning: No Starting Balance set for $name. Deducting all expenses.', AppTheme.statusOrange),
            if (s.hasMultipleStartingBalances)
              _warningText('Warning: Multiple Starting Balances exist for $name.', AppTheme.statusOrange),
            if (s.skippedExpensesCount > 0)
              _warningText('Info: ${s.skippedExpensesCount} expense(s) dated before Starting Balance were not deducted.', Colors.blueGrey),
          ],
        ),
      ),
    );
  }

  Widget _warningText(String msg, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(msg, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
    );
  }
}
