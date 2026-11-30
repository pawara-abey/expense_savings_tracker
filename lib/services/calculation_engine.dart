import 'dart:math';
import '../models/expense_model.dart';
import '../models/balance_record.dart';
import '../models/year_settings.dart';

enum BudgetStatus { withinBudget, limitReached, exceeded }

class DailySummary {
  final DateTime date;
  final double cashTotal;
  final double cardTotal;
  final double dailyTotal;
  final double dailyBudget;
  final double remainingBudget;
  final double dailySavings;
  final double budgetExceeded;
  final BudgetStatus status;
  final List<Expense> expenses;

  DailySummary({
    required this.date,
    required this.cashTotal,
    required this.cardTotal,
    required this.dailyTotal,
    required this.dailyBudget,
    required this.remainingBudget,
    required this.dailySavings,
    required this.budgetExceeded,
    required this.status,
    required this.expenses,
  });
}

class AccountBalanceSummary {
  final double starting;
  final double additionalReceived;
  final double expensesDeducted;
  final double remaining;
  final bool hasMissingStartingBalance;
  final bool hasMultipleStartingBalances;
  final int skippedExpensesCount;

  AccountBalanceSummary({
    required this.starting,
    required this.additionalReceived,
    required this.expensesDeducted,
    required this.remaining,
    required this.hasMissingStartingBalance,
    required this.hasMultipleStartingBalances,
    required this.skippedExpensesCount,
  });
}

class CalculationEngine {
  static double round2(double value) => (value * 100).roundToDouble() / 100;
  static DateTime normalizeDate(DateTime d) => DateTime(d.year, d.month, d.day);

  static List<DateTime> getTrackedDays({
    required int year,
    required List<Expense> allExpenses,
    required YearSettings settings,
    DateTime? referenceToday,
  }) {
    final today = normalizeDate(referenceToday ?? DateTime.now());
    final yearExpenses = allExpenses.where((e) => e.date.year == year).toList();

    DateTime? earliestExpense = yearExpenses.isEmpty
        ? null
        : yearExpenses.map((e) => e.date).reduce((a, b) => a.isBefore(b) ? a : b);

    DateTime? windowStart;
    if (earliestExpense != null && settings.trackingStartOverride != null) {
      final overrideStart = normalizeDate(settings.trackingStartOverride!);
      windowStart = earliestExpense.isBefore(overrideStart) ? earliestExpense : overrideStart;
    } else if (earliestExpense != null) {
      windowStart = earliestExpense;
    } else if (settings.trackingStartOverride != null) {
      windowStart = normalizeDate(settings.trackingStartOverride!);
    } else {
      return [];
    }

    if (windowStart.year < year) windowStart = DateTime(year, 1, 1);
    if (windowStart.year > year) return [];

    DateTime baseEnd = settings.trackingEndOverride != null
        ? normalizeDate(settings.trackingEndOverride!)
        : today;

    DateTime? latestExpense = yearExpenses.isEmpty
        ? null
        : yearExpenses.map((e) => e.date).reduce((a, b) => a.isAfter(b) ? a : b);

    DateTime windowEnd = (latestExpense != null && latestExpense.isAfter(baseEnd))
        ? latestExpense
        : baseEnd;

    if (windowEnd.year > year) windowEnd = DateTime(year, 12, 31);
    if (windowEnd.isBefore(windowStart)) return [];

    List<DateTime> days = [];
    DateTime current = windowStart;
    while (!current.isAfter(windowEnd)) {
      days.add(current);
      current = DateTime(current.year, current.month, current.day + 1);
    }
    return days;
  }

  static DailySummary calculateDailyStats({
    required DateTime date,
    required List<Expense> dayExpenses,
    required double dailyBudget,
  }) {
    double cash = 0;
    double card = 0;

    for (var e in dayExpenses) {
      if (e.paymentMethod == PaymentMethod.cash) {
        cash += e.amount;
      } else {
        card += e.amount;
      }
    }

    cash = round2(cash);
    card = round2(card);
    double total = round2(cash + card);
    double budget = round2(dailyBudget);
    double remaining = round2(budget - total);
    double savings = round2(max(0.0, budget - total));
    double exceeded = round2(max(0.0, total - budget));

    BudgetStatus status;
    if (total < budget) {
      status = BudgetStatus.withinBudget;
    } else if (total == budget) {
      status = BudgetStatus.limitReached;
    } else {
      status = BudgetStatus.exceeded;
    }

    return DailySummary(
      date: normalizeDate(date),
      cashTotal: cash,
      cardTotal: card,
      dailyTotal: total,
      dailyBudget: budget,
      remainingBudget: remaining,
      dailySavings: savings,
      budgetExceeded: exceeded,
      status: status,
      expenses: dayExpenses,
    );
  }

  static AccountBalanceSummary calculateAccountBalanceUpTo({
    required PaymentMethod account,
    required DateTime upToDateInclusive,
    required List<BalanceRecord> allRecords,
    required List<Expense> allExpenses,
  }) {
    final targetDate = normalizeDate(upToDateInclusive);
    final accountRecords = allRecords
        .where((r) => r.account == account && !r.date.isAfter(targetDate))
        .toList();

    final startingRecords = accountRecords
        .where((r) => r.type == BalanceType.startingBalance)
        .toList();

    bool missingStart = startingRecords.isEmpty;
    bool multipleStarts = startingRecords.length > 1;

    DateTime? startBalanceDate;
    if (!missingStart) {
      startingRecords.sort((a, b) => a.date.compareTo(b.date));
      startBalanceDate = startingRecords.first.date;
    }

    double totalStarting = round2(
      startingRecords.fold(0.0, (sum, r) => sum + r.amount),
    );

    double totalReceived = round2(
      accountRecords
          .where((r) => r.type == BalanceType.moneyReceived)
          .fold(0.0, (sum, r) => sum + r.amount),
    );

    int skippedExpenses = 0;
    double totalDeducted = 0.0;

    for (var exp in allExpenses) {
      if (exp.paymentMethod != account) continue;
      if (exp.date.isAfter(targetDate)) continue;

      if (startBalanceDate != null && exp.date.isBefore(startBalanceDate)) {
        skippedExpenses++;
        continue;
      }
      totalDeducted += exp.amount;
    }

    totalDeducted = round2(totalDeducted);
    double remaining = round2(totalStarting + totalReceived - totalDeducted);

    return AccountBalanceSummary(
      starting: totalStarting,
      additionalReceived: totalReceived,
      expensesDeducted: totalDeducted,
      remaining: remaining,
      hasMissingStartingBalance: missingStart,
      hasMultipleStartingBalances: multipleStarts,
      skippedExpensesCount: skippedExpenses,
    );
  }
}
