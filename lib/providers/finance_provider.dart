import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/expense_model.dart';
import '../models/balance_record.dart';
import '../models/year_settings.dart';
import '../services/calculation_engine.dart';

class MonthlySummaryData {
  final int month;
  final double cashExpenses;
  final double cardExpenses;
  final double totalExpenses;
  final double totalBudget;
  final double totalSavings;
  final double totalBudgetExceeded;
  final int daysTracked;
  final double avgDailyExpenses;
  final double avgDailySavings;
  final int daysWithinBudget;
  final int daysLimitReached;
  final int daysExceeded;
  final DailySummary? highestSpendingDay;
  final DailySummary? lowestSpendingDay;
  final DailySummary? highestSavingsDay;
  final List<DailySummary> dailySummaries;

  MonthlySummaryData({
    required this.month,
    required this.cashExpenses,
    required this.cardExpenses,
    required this.totalExpenses,
    required this.totalBudget,
    required this.totalSavings,
    required this.totalBudgetExceeded,
    required this.daysTracked,
    required this.avgDailyExpenses,
    required this.avgDailySavings,
    required this.daysWithinBudget,
    required this.daysLimitReached,
    required this.daysExceeded,
    this.highestSpendingDay,
    this.lowestSpendingDay,
    this.highestSavingsDay,
    required this.dailySummaries,
  });
}

class YearlySummaryData {
  final int year;
  final double cashExpenses;
  final double cardExpenses;
  final double totalExpenses;
  final double totalBudget;
  final double totalSavings;
  final double totalBudgetExceeded;
  final int daysTracked;
  final int daysExceeded;
  final double avgMonthlyExpenses;
  final double avgMonthlySavings;
  final double avgDailySavings;
  final DailySummary? highestSavingsDay;
  final List<MonthlySummaryData> months;

  YearlySummaryData({
    required this.year,
    required this.cashExpenses,
    required this.cardExpenses,
    required this.totalExpenses,
    required this.totalBudget,
    required this.totalSavings,
    required this.totalBudgetExceeded,
    required this.daysTracked,
    required this.daysExceeded,
    required this.avgMonthlyExpenses,
    required this.avgMonthlySavings,
    required this.avgDailySavings,
    this.highestSavingsDay,
    required this.months,
  });
}

class FinanceProvider extends ChangeNotifier {
  static const String _boxName = 'finance_app_data';
  late Box _box;
  final _uuid = const Uuid();

  int _selectedYear = DateTime.now().year;
  List<Expense> _expenses = [];
  List<BalanceRecord> _balanceRecords = [];
  Map<int, YearSettings> _yearSettings = {};
  List<String> _categories = [
    'Food', 'Transport', 'Education', 'Phone / Data',
    'Personal', 'Shopping', 'Entertainment', 'Other',
  ];
  String _cashLabel = 'Cash';
  String _cardLabel = 'Card';
  ThemeMode _themeMode = ThemeMode.system;

  int get selectedYear => _selectedYear;
  List<Expense> get allExpenses => _expenses;
  List<BalanceRecord> get allBalanceRecords => _balanceRecords;
  List<String> get categories => _categories;
  String get cashLabel => _cashLabel;
  String get cardLabel => _cardLabel;
  ThemeMode get themeMode => _themeMode;

  Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox(_boxName);
    _loadData();
  }

  void _loadData() {
    _selectedYear = _box.get('selectedYear', defaultValue: DateTime.now().year);
    _cashLabel = _box.get('cashLabel', defaultValue: 'Cash');
    _cardLabel = _box.get('cardLabel', defaultValue: 'Card');

    final savedTheme = _box.get('themeMode', defaultValue: 'system');
    _themeMode = ThemeMode.values.firstWhere((e) => e.name == savedTheme, orElse: () => ThemeMode.system);

    final rawCategories = _box.get('categories');
    if (rawCategories != null) {
      _categories = List<String>.from(rawCategories);
    }

    final rawExpenses = _box.get('expenses', defaultValue: '[]');
    _expenses = (jsonDecode(rawExpenses) as List).map((e) => Expense.fromJson(e)).toList();

    final rawBalances = _box.get('balances', defaultValue: '[]');
    _balanceRecords = (jsonDecode(rawBalances) as List).map((e) => BalanceRecord.fromJson(e)).toList();

    final rawSettings = _box.get('yearSettings', defaultValue: '{}');
    final Map<String, dynamic> decodedSettings = jsonDecode(rawSettings);
    _yearSettings = decodedSettings.map(
      (key, value) => MapEntry(int.parse(key), YearSettings.fromJson(value)),
    );
    notifyListeners();
  }

  Future<void> _saveAll() async {
    await _box.put('selectedYear', _selectedYear);
    await _box.put('cashLabel', _cashLabel);
    await _box.put('cardLabel', _cardLabel);
    await _box.put('themeMode', _themeMode.name);
    await _box.put('categories', _categories);
    await _box.put('expenses', jsonEncode(_expenses.map((e) => e.toJson()).toList()));
    await _box.put('balances', jsonEncode(_balanceRecords.map((e) => e.toJson()).toList()));
    await _box.put('yearSettings', jsonEncode(_yearSettings.map((k, v) => MapEntry(k.toString(), v.toJson()))));
    notifyListeners();
  }

  void setSelectedYear(int year) {
    _selectedYear = year;
    _saveAll();
  }

  YearSettings getSettingsForYear(int year) {
    return _yearSettings[year] ?? YearSettings(year: year, dailyBudget: 750.0);
  }

  Future<void> updateYearSettings(YearSettings settings) async {
    _yearSettings[settings.year] = settings;
    await _saveAll();
  }

  Future<void> addExpense({
    required DateTime date,
    required String category,
    required String description,
    required PaymentMethod paymentMethod,
    required double amount,
  }) async {
    _expenses.add(Expense(
      id: _uuid.v4(),
      date: date,
      category: category,
      description: description,
      paymentMethod: paymentMethod,
      amount: CalculationEngine.round2(amount),
    ));
    await _saveAll();
  }

  Future<void> updateExpense(Expense updated) async {
    final idx = _expenses.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      _expenses[idx] = updated;
      await _saveAll();
    }
  }

  Future<void> deleteExpense(String id) async {
    _expenses.removeWhere((e) => e.id == id);
    await _saveAll();
  }

  Future<void> addBalanceRecord({
    required DateTime date,
    required PaymentMethod account,
    required BalanceType type,
    required double amount,
    String note = '',
  }) async {
    _balanceRecords.add(BalanceRecord(
      id: _uuid.v4(),
      date: date,
      account: account,
      type: type,
      amount: CalculationEngine.round2(amount),
      note: note,
    ));
    await _saveAll();
  }

  Future<void> deleteBalanceRecord(String id) async {
    _balanceRecords.removeWhere((b) => b.id == id);
    await _saveAll();
  }

  Future<void> addCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty && !_categories.contains(trimmed)) {
      _categories.add(trimmed);
      await _saveAll();
    }
  }

  Future<void> renameCategory(String oldName, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || _categories.contains(trimmed)) return;
    final idx = _categories.indexOf(oldName);
    if (idx != -1) {
      _categories[idx] = trimmed;
      for (var exp in _expenses) {
        if (exp.category == oldName) exp.category = trimmed;
      }
      await _saveAll();
    }
  }

  int countExpensesInCategory(String category) {
    return _expenses.where((e) => e.category == category).length;
  }

  Future<void> deleteCategory(String name, {String? replacementCategory}) async {
    if (replacementCategory != null) {
      for (var exp in _expenses) {
        if (exp.category == name) exp.category = replacementCategory;
      }
    }
    _categories.remove(name);
    await _saveAll();
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    _saveAll();
  }

  void updatePaymentLabels(String cash, String card) {
    if (cash.trim().isNotEmpty) _cashLabel = cash.trim();
    if (card.trim().isNotEmpty) _cardLabel = card.trim();
    _saveAll();
  }

  DailySummary getDailySummaryForDate(DateTime date) {
    final normalized = CalculationEngine.normalizeDate(date);
    final settings = getSettingsForYear(normalized.year);
    final dayExps = _expenses.where((e) => e.date == normalized).toList();
    return CalculationEngine.calculateDailyStats(
      date: normalized,
      dayExpenses: dayExps,
      dailyBudget: settings.dailyBudget,
    );
  }

  MonthlySummaryData getMonthlySummary(int year, int month) {
    final settings = getSettingsForYear(year);
    final trackedDays = CalculationEngine.getTrackedDays(
      year: year,
      allExpenses: _expenses,
      settings: settings,
    ).where((d) => d.month == month).toList();

    final monthExpenses = _expenses
        .where((e) => e.date.year == year && e.date.month == month)
        .toList();

    final Map<DateTime, List<Expense>> expensesByDay = {};
    for (var exp in monthExpenses) {
      expensesByDay.putIfAbsent(exp.date, () => []).add(exp);
    }

    List<DailySummary> dailySummaries = [];
    for (var day in trackedDays) {
      dailySummaries.add(CalculationEngine.calculateDailyStats(
        date: day,
        dayExpenses: expensesByDay[day] ?? [],
        dailyBudget: settings.dailyBudget,
      ));
    }

    double cashTotal = 0, cardTotal = 0, totalSavings = 0, totalExceeded = 0;
    int withinCount = 0, limitCount = 0, exceededCount = 0;

    for (var ds in dailySummaries) {
      cashTotal += ds.cashTotal;
      cardTotal += ds.cardTotal;
      totalSavings += ds.dailySavings;
      totalExceeded += ds.budgetExceeded;
      if (ds.status == BudgetStatus.withinBudget) withinCount++;
      if (ds.status == BudgetStatus.limitReached) limitCount++;
      if (ds.status == BudgetStatus.exceeded) exceededCount++;
    }

    cashTotal = CalculationEngine.round2(cashTotal);
    cardTotal = CalculationEngine.round2(cardTotal);
    double totalExp = CalculationEngine.round2(cashTotal + cardTotal);
    double totalBudget = CalculationEngine.round2(settings.dailyBudget * trackedDays.length);
    totalSavings = CalculationEngine.round2(totalSavings);
    totalExceeded = CalculationEngine.round2(totalExceeded);

    DailySummary? highestSpend, lowestSpend, highestSave;
    if (dailySummaries.isNotEmpty) {
      highestSpend = dailySummaries.reduce((a, b) => a.dailyTotal >= b.dailyTotal ? a : b);
      lowestSpend = dailySummaries.reduce((a, b) => a.dailyTotal <= b.dailyTotal ? a : b);
      highestSave = dailySummaries.reduce((a, b) => a.dailySavings >= b.dailySavings ? a : b);
    }

    return MonthlySummaryData(
      month: month,
      cashExpenses: cashTotal,
      cardExpenses: cardTotal,
      totalExpenses: totalExp,
      totalBudget: totalBudget,
      totalSavings: totalSavings,
      totalBudgetExceeded: totalExceeded,
      daysTracked: trackedDays.length,
      avgDailyExpenses: trackedDays.isEmpty ? 0 : CalculationEngine.round2(totalExp / trackedDays.length),
      avgDailySavings: trackedDays.isEmpty ? 0 : CalculationEngine.round2(totalSavings / trackedDays.length),
      daysWithinBudget: withinCount,
      daysLimitReached: limitCount,
      daysExceeded: exceededCount,
      highestSpendingDay: highestSpend,
      lowestSpendingDay: lowestSpend,
      highestSavingsDay: highestSave,
      dailySummaries: dailySummaries,
    );
  }

  YearlySummaryData getYearlySummary(int year) {
    List<MonthlySummaryData> months = List.generate(12, (i) => getMonthlySummary(year, i + 1));
    double cash = 0, card = 0, budget = 0, savings = 0, exceeded = 0;
    int daysTracked = 0, daysExceeded = 0, activeMonths = 0;
    DailySummary? highestSavingsDay;

    for (var m in months) {
      cash += m.cashExpenses;
      card += m.cardExpenses;
      budget += m.totalBudget;
      savings += m.totalSavings;
      exceeded += m.totalBudgetExceeded;
      daysTracked += m.daysTracked;
      daysExceeded += m.daysExceeded;
      if (m.daysTracked > 0) activeMonths++;
      if (m.highestSavingsDay != null) {
        if (highestSavingsDay == null || m.highestSavingsDay!.dailySavings > highestSavingsDay.dailySavings) {
          highestSavingsDay = m.highestSavingsDay;
        }
      }
    }

    cash = CalculationEngine.round2(cash);
    card = CalculationEngine.round2(card);
    double totalExp = CalculationEngine.round2(cash + card);
    savings = CalculationEngine.round2(savings);

    return YearlySummaryData(
      year: year,
      cashExpenses: cash,
      cardExpenses: card,
      totalExpenses: totalExp,
      totalBudget: CalculationEngine.round2(budget),
      totalSavings: savings,
      totalBudgetExceeded: CalculationEngine.round2(exceeded),
      daysTracked: daysTracked,
      daysExceeded: daysExceeded,
      avgMonthlyExpenses: activeMonths == 0 ? 0 : CalculationEngine.round2(totalExp / activeMonths),
      avgMonthlySavings: activeMonths == 0 ? 0 : CalculationEngine.round2(savings / activeMonths),
      avgDailySavings: daysTracked == 0 ? 0 : CalculationEngine.round2(savings / daysTracked),
      highestSavingsDay: highestSavingsDay,
      months: months,
    );
  }

  Map<String, double> getCategoryTotals(int year) {
    final Map<String, double> totals = {};
    for (var exp in _expenses.where((e) => e.date.year == year)) {
      final cat = _categories.contains(exp.category) ? exp.category : 'Uncategorised';
      totals[cat] = CalculationEngine.round2((totals[cat] ?? 0) + exp.amount);
    }
    return totals;
  }

  Future<void> importExpensesBatch(List<Expense> imported) async {
    _expenses.addAll(imported);
    await _saveAll();
  }
}
