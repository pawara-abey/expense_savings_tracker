import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/expense_model.dart';
import '../providers/finance_provider.dart';
import '../services/calculation_engine.dart';
import '../utils/formatters.dart';
import 'add_expense_sheet.dart';

class MonthScreen extends StatefulWidget {
  const MonthScreen({super.key});

  @override
  State<MonthScreen> createState() => _MonthScreenState();
}

class _MonthScreenState extends State<MonthScreen> {
  int _selectedMonth = DateTime.now().month;

  void _openAddForDate(DateTime date) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AddExpenseSheet(initialDate: date),
    );
  }

  void _openEditExpense(Expense exp) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AddExpenseSheet(existingExpense: exp),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final year = provider.selectedYear;
    final monthData = provider.getMonthlySummary(year, _selectedMonth);
    final monthName = DateFormat('MMMM').format(DateTime(year, _selectedMonth)).toUpperCase();

    // Calculate Month-End Balances (Opening vs Closing Carry Forward - Rule 3.6)
    final prevMonthEnd = DateTime(year, _selectedMonth, 0); // පෙර මාසයේ අවසන් දිනය
    final currentMonthEnd = DateTime(year, _selectedMonth + 1, 0);

    final cashOpening = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.cash,
      upToDateInclusive: prevMonthEnd,
      allRecords: provider.allBalanceRecords,
      allExpenses: provider.allExpenses,
    );
    final cashClosing = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.cash,
      upToDateInclusive: currentMonthEnd,
      allRecords: provider.allBalanceRecords,
      allExpenses: provider.allExpenses,
    );

    final cardOpening = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.card,
      upToDateInclusive: prevMonthEnd,
      allRecords: provider.allBalanceRecords,
      allExpenses: provider.allExpenses,
    );
    final cardClosing = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.card,
      upToDateInclusive: currentMonthEnd,
      allRecords: provider.allBalanceRecords,
      allExpenses: provider.allExpenses,
    );

    final cashReceivedInMonth = CalculationEngine.round2(cashClosing.additionalReceived - cashOpening.additionalReceived);
    final cashSpentInMonth = CalculationEngine.round2(cashClosing.expensesDeducted - cashOpening.expensesDeducted);
    final cardReceivedInMonth = CalculationEngine.round2(cardClosing.additionalReceived - cardOpening.additionalReceived);
    final cardSpentInMonth = CalculationEngine.round2(cardClosing.expensesDeducted - cardOpening.expensesDeducted);

    return Scaffold(
      appBar: AppBar(
        title: Text('$monthName $year'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => _selectedMonth = _selectedMonth == 1 ? 12 : _selectedMonth - 1),
          ),
          DropdownButton<int>(
            value: _selectedMonth,
            dropdownColor: AppTheme.primaryNavy,
            underline: const SizedBox(),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            items: List.generate(12, (i) {
              return DropdownMenuItem(
                value: i + 1,
                child: Text(DateFormat('MMM').format(DateTime(year, i + 1))),
              );
            }),
            onChanged: (m) {
              if (m != null) setState(() => _selectedMonth = m);
            },
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() => _selectedMonth = _selectedMonth == 12 ? 1 : _selectedMonth + 1),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.primaryTeal,
        foregroundColor: Colors.white,
        onPressed: () => _openAddForDate(DateTime.now().year == year && DateTime.now().month == _selectedMonth
            ? DateTime.now()
            : DateTime(year, _selectedMonth, 1)),
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Warning / Status Banner
          _buildStatusBanner(monthData),
          const SizedBox(height: 12),

          // 2. Monthly Balance Panel (Rule 3.6)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Monthly Account Balances', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const Divider(),
                  _balanceRow('Account', 'Start', 'Added', 'Spent', 'Remaining', isHeader: true),
                  const SizedBox(height: 6),
                  _balanceRow(
                    provider.cashLabel,
                    cashOpening.remaining.toStringAsFixed(0),
                    cashReceivedInMonth.toStringAsFixed(0),
                    cashSpentInMonth.toStringAsFixed(0),
                    cashClosing.remaining.toStringAsFixed(2),
                    remainingVal: cashClosing.remaining,
                  ),
                  const SizedBox(height: 6),
                  _balanceRow(
                    provider.cardLabel,
                    cardOpening.remaining.toStringAsFixed(0),
                    cardReceivedInMonth.toStringAsFixed(0),
                    cardSpentInMonth.toStringAsFixed(0),
                    cardClosing.remaining.toStringAsFixed(2),
                    remainingVal: cardClosing.remaining,
                  ),
                  const Divider(),
                  _balanceRow(
                    'Overall',
                    (cashOpening.remaining + cardOpening.remaining).toStringAsFixed(0),
                    (cashReceivedInMonth + cardReceivedInMonth).toStringAsFixed(0),
                    (cashSpentInMonth + cardSpentInMonth).toStringAsFixed(0),
                    (cashClosing.remaining + cardClosing.remaining).toStringAsFixed(2),
                    remainingVal: cashClosing.remaining + cardClosing.remaining,
                    isBold: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Collapsible Monthly Summary (Rule 3.4)
          Card(
            child: ExpansionTile(
              title: const Text('Monthly Summary Statistics', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Tracked: ${monthData.daysTracked} days | Saved: ${CurrencyFormatter.format(monthData.totalSavings)}'),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    children: [
                      _statLine('Total Expenses', CurrencyFormatter.format(monthData.totalExpenses)),
                      _statLine('${provider.cashLabel} / ${provider.cardLabel}',
                          '${CurrencyFormatter.format(monthData.cashExpenses)} / ${CurrencyFormatter.format(monthData.cardExpenses)}'),
                      _statLine('Total Budget', CurrencyFormatter.format(monthData.totalBudget)),
                      _statLine('Total Savings', CurrencyFormatter.format(monthData.totalSavings), color: AppTheme.statusGreen),
                      _statLine('Total Exceeded', CurrencyFormatter.format(monthData.totalBudgetExceeded), color: AppTheme.statusRed),
                      _statLine('Avg Daily Spend / Save',
                          '${CurrencyFormatter.format(monthData.avgDailyExpenses)} / ${CurrencyFormatter.format(monthData.avgDailySavings)}'),
                      _statLine('Days (Within / Limit / Exceeded)',
                          '${monthData.daysWithinBudget} / ${monthData.daysLimitReached} / ${monthData.daysExceeded}'),
                      if (monthData.highestSpendingDay != null)
                        _statLine('Highest Spend Day',
                            '${CurrencyFormatter.format(monthData.highestSpendingDay!.dailyTotal)} (${DateFormat('dd MMM').format(monthData.highestSpendingDay!.date)})'),
                      if (monthData.lowestSpendingDay != null)
                        _statLine('Lowest Spend Day',
                            '${CurrencyFormatter.format(monthData.lowestSpendingDay!.dailyTotal)} (${DateFormat('dd MMM').format(monthData.lowestSpendingDay!.date)})'),
                      if (monthData.highestSavingsDay != null)
                        _statLine('Highest Savings Day',
                            '${CurrencyFormatter.format(monthData.highestSavingsDay!.dailySavings)} (${DateFormat('dd MMM').format(monthData.highestSavingsDay!.date)})'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 4. Daily Breakdown List (Including Zero-Spend Tracked Days)
          const Text('Tracked Days Breakdown', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (monthData.dailySummaries.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('No tracked days in this month yet. Tap + to add an expense.')),
              ),
            )
          else
            ...monthData.dailySummaries.reversed.map((day) => _buildDayCard(day, provider)),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildStatusBanner(MonthlySummaryData data) {
    if (data.daysTracked == 0) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.grey.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
        child: const Text('No tracked days in this month.', style: TextStyle(fontWeight: FontWeight.w600)),
      );
    }
    if (data.daysExceeded > 0) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.statusRed.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.statusRed),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_rounded, color: AppTheme.statusRed),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Budget exceeded on ${data.daysExceeded} day(s). Total overspend: ${CurrencyFormatter.format(data.totalBudgetExceeded)}',
                style: const TextStyle(color: AppTheme.statusRed, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.statusGreen.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.statusGreen),
      ),
      child: const Row(
        children: [
          Icon(Icons.check_circle, color: AppTheme.statusGreen),
          SizedBox(width: 8),
          Text('All tracked days are within budget!', style: TextStyle(color: AppTheme.statusGreen, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _balanceRow(String label, String start, String add, String spent, String rem,
      {bool isHeader = false, bool isBold = false, double? remainingVal}) {
    final style = TextStyle(
      fontSize: 12,
      fontWeight: (isHeader || isBold) ? FontWeight.bold : FontWeight.normal,
    );
    Color? remColor;
    if (remainingVal != null) {
      remColor = remainingVal >= 0 ? AppTheme.statusGreen : AppTheme.statusRed;
    }
    return Row(
      children: [
        Expanded(flex: 2, child: Text(label, style: style)),
        Expanded(flex: 2, child: Text(start, textAlign: TextAlign.right, style: style)),
        Expanded(flex: 2, child: Text(add, textAlign: TextAlign.right, style: style)),
        Expanded(flex: 2, child: Text(spent, textAlign: TextAlign.right, style: style)),
        Expanded(
          flex: 3,
          child: Text(rem, textAlign: TextAlign.right, style: style.copyWith(color: remColor, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _statLine(String title, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(color: Colors.grey)),
          Text(value, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }

  Widget _buildDayCard(DailySummary day, FinanceProvider provider) {
    Color badgeColor;
    String badgeText;
    switch (day.status) {
      case BudgetStatus.withinBudget:
        badgeColor = AppTheme.statusGreen;
        badgeText = 'Within Budget';
        break;
      case BudgetStatus.limitReached:
        badgeColor = AppTheme.statusOrange;
        badgeText = 'Limit Reached';
        break;
      case BudgetStatus.exceeded:
        badgeColor = AppTheme.statusRed;
        badgeText = 'Exceeded by ${CurrencyFormatter.format(day.budgetExceeded)}';
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: badgeColor.withOpacity(0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('EEE, dd MMM yyyy').format(day.date),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    Text(
                      'Spent: ${CurrencyFormatter.format(day.dailyTotal)} | Saved: ${CurrencyFormatter.format(day.dailySavings)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(8)),
                  child: Text(badgeText, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          if (day.expenses.isEmpty)
            ListTile(
              dense: true,
              title: const Text('Zero-spend day (Full budget saved)', style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey)),
              trailing: IconButton(
                icon: const Icon(Icons.add_circle_outline, size: 20),
                onPressed: () => _openAddForDate(day.date),
              ),
            )
          else
            ...day.expenses.map((exp) => Dismissible(
                  key: ValueKey(exp.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: AppTheme.statusRed,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) => provider.deleteExpense(exp.id),
                  child: ListTile(
                    dense: true,
                    onTap: () => _openEditExpense(exp),
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: AppTheme.primaryNavy.withOpacity(0.1),
                      child: Icon(
                        exp.paymentMethod == PaymentMethod.cash ? Icons.payments : Icons.credit_card,
                        size: 16,
                        color: AppTheme.primaryNavy,
                      ),
                    ),
                    title: Text(exp.category, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: exp.description.isNotEmpty ? Text(exp.description) : null,
                    trailing: Text(
                      CurrencyFormatter.format(exp.amount),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}
