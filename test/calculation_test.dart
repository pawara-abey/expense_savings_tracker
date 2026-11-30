import 'package:flutter_test/flutter_test.dart';
import 'package:expense_savings_tracker/models/expense_model.dart';
import 'package:expense_savings_tracker/models/balance_record.dart';
import 'package:expense_savings_tracker/models/year_settings.dart';
import 'package:expense_savings_tracker/services/calculation_engine.dart';

void main() {
  test('1 & 2. Daily status, savings, and multiple expenses per day', () {
    final date = DateTime(2026, 6, 15);

    // Spent 500 -> savings 250 Within
    final s500 = CalculationEngine.calculateDailyStats(
      date: date,
      dayExpenses: [
        Expense(id: '1', date: date, category: 'Food', description: 'A', paymentMethod: PaymentMethod.cash, amount: 300),
        Expense(id: '2', date: date, category: 'Transport', description: 'B', paymentMethod: PaymentMethod.card, amount: 200),
      ],
      dailyBudget: 750,
    );
    expect(s500.dailyTotal, 500.0);
    expect(s500.dailySavings, 250.0);
    expect(s500.status, BudgetStatus.withinBudget);

    // Spent 750 -> savings 0 Limit Reached
    final s750 = CalculationEngine.calculateDailyStats(
      date: date,
      dayExpenses: [
        Expense(id: '1', date: date, category: 'Food', description: 'A', paymentMethod: PaymentMethod.cash, amount: 750),
      ],
      dailyBudget: 750,
    );
    expect(s750.dailySavings, 0.0);
    expect(s750.status, BudgetStatus.limitReached);

    // Spent 900 -> savings 0, exceeded 150, Exceeded
    final s900 = CalculationEngine.calculateDailyStats(
      date: date,
      dayExpenses: [
        Expense(id: '1', date: date, category: 'Food', description: 'A', paymentMethod: PaymentMethod.cash, amount: 900),
      ],
      dailyBudget: 750,
    );
    expect(s900.dailySavings, 0.0);
    expect(s900.budgetExceeded, 150.0);
    expect(s900.status, BudgetStatus.exceeded);
  });

  test('4 & 5. Tracked-day window and Leap years (2028 vs 2027)', () {
    // Leap year 2028 Feb has 29 days
    final leapDays = CalculationEngine.getTrackedDays(
      year: 2028,
      allExpenses: [],
      settings: YearSettings(
        year: 2028,
        trackingStartOverride: DateTime(2028, 2, 1),
        trackingEndOverride: DateTime(2028, 2, 29),
      ),
      referenceToday: DateTime(2028, 3, 5),
    );
    expect(leapDays.length, 29);
    expect(leapDays.last, DateTime(2028, 2, 29));

    // Non-leap year 2027 Feb has 28 days
    final nonLeapDays = CalculationEngine.getTrackedDays(
      year: 2027,
      allExpenses: [],
      settings: YearSettings(
        year: 2027,
        trackingStartOverride: DateTime(2027, 2, 1),
        trackingEndOverride: DateTime(2027, 2, 28),
      ),
      referenceToday: DateTime(2027, 3, 5),
    );
    expect(nonLeapDays.length, 28);
  });

  test('7. Cash & Card balances, pre-starting skip, and carry-forward across years', () {
    final records = [
      BalanceRecord(id: 'b1', date: DateTime(2026, 12, 10), account: PaymentMethod.cash, type: BalanceType.startingBalance, amount: 5000),
      BalanceRecord(id: 'b2', date: DateTime(2026, 12, 15), account: PaymentMethod.cash, type: BalanceType.moneyReceived, amount: 2000),
    ];
    final expenses = [
      Expense(id: 'e0', date: DateTime(2026, 12, 5), category: 'Food', description: 'Before start', paymentMethod: PaymentMethod.cash, amount: 500),
      Expense(id: 'e1', date: DateTime(2026, 12, 20), category: 'Food', description: 'Dec spend', paymentMethod: PaymentMethod.cash, amount: 1150.50),
      Expense(id: 'e2', date: DateTime(2027, 1, 5), category: 'Food', description: 'Jan 2027 spend', paymentMethod: PaymentMethod.cash, amount: 849.50),
    ];

    final dec2026End = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.cash,
      upToDateInclusive: DateTime(2026, 12, 31),
      allRecords: records,
      allExpenses: expenses,
    );
    expect(dec2026End.remaining, 5849.50);
    expect(dec2026End.skippedExpensesCount, 1);

    // Carry forward into Jan 2027
    final jan2027End = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.cash,
      upToDateInclusive: DateTime(2027, 1, 31),
      allRecords: records,
      allExpenses: expenses,
    );
    expect(jan2027End.remaining, 5000.00);
  });
}
