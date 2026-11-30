import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/expense_model.dart';
import '../providers/finance_provider.dart';
import '../services/calculation_engine.dart';
import '../utils/formatters.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _chartSelectedMonth = DateTime.now().month;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final selectedYear = provider.selectedYear;
    final yearly = provider.getYearlySummary(selectedYear);
    final categoryTotals = provider.getCategoryTotals(selectedYear);

    // All-time current balances (Rule 3.6)
    final farFuture = DateTime(2099, 12, 31);
    final allTimeCash = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.cash,
      upToDateInclusive: farFuture,
      allRecords: provider.allBalanceRecords,
      allExpenses: provider.allExpenses,
    );
    final allTimeCard = CalculationEngine.calculateAccountBalanceUpTo(
      account: PaymentMethod.card,
      upToDateInclusive: farFuture,
      allRecords: provider.allBalanceRecords,
      allExpenses: provider.allExpenses,
    );
    final overallBalance = CalculationEngine.round2(allTimeCash.remaining + allTimeCard.remaining);

    // 30+ Years Selector list
    final currentYear = DateTime.now().year;
    final yearsList = List.generate(35, (i) => currentYear - 2 + i);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial Dashboard'),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppTheme.primaryTeal,
              borderRadius: BorderRadius.circular(20),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: yearsList.contains(selectedYear) ? selectedYear : currentYear,
                dropdownColor: AppTheme.primaryNavy,
                iconEnabledColor: Colors.white,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                items: yearsList.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                onChanged: (y) {
                  if (y != null) provider.setSelectedYear(y);
                },
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // All-Time Balances Card
          Card(
            color: AppTheme.primaryNavy,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('All-Time Remaining Balance', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(
                    CurrencyFormatter.format(overallBalance),
                    style: TextStyle(
                      color: overallBalance >= 0 ? Colors.greenAccent : Colors.redAccent,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Divider(color: Colors.white24, height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _miniBalance(provider.cashLabel, allTimeCash.remaining),
                      _miniBalance(provider.cardLabel, allTimeCard.remaining),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Yearly KPI Grid (Rule 3.5 & 4.1)
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.1,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            children: [
              _kpiCard('Yearly Expenses', CurrencyFormatter.format(yearly.totalExpenses), AppTheme.primaryNavy),
              _kpiCard('Yearly Savings', CurrencyFormatter.format(yearly.totalSavings), AppTheme.statusGreen),
              _kpiCard('${provider.cashLabel} Expenses', CurrencyFormatter.format(yearly.cashExpenses), Colors.blueGrey),
              _kpiCard('${provider.cardLabel} Expenses', CurrencyFormatter.format(yearly.cardExpenses), Colors.indigo),
              _kpiCard('Total Budget', CurrencyFormatter.format(yearly.totalBudget), AppTheme.primaryTeal),
              _kpiCard('Budget Exceeded', CurrencyFormatter.format(yearly.totalBudgetExceeded), AppTheme.statusRed),
              _kpiCard('Avg Monthly Spend', CurrencyFormatter.format(yearly.avgMonthlyExpenses), Colors.black87),
              _kpiCard('Avg Monthly Save', CurrencyFormatter.format(yearly.avgMonthlySavings), AppTheme.statusGreen),
              _kpiCard('Days Tracked / Exceeded', '${yearly.daysTracked} / ${yearly.daysExceeded}', AppTheme.statusOrange),
              _kpiCard('Avg Daily Savings', CurrencyFormatter.format(yearly.avgDailySavings), AppTheme.statusGreen),
            ],
          ),
          const SizedBox(height: 20),

          // Chart 1 & 5: Monthly Budget vs Actual Expenses Bar Chart
          _sectionTitle('Monthly Budget vs Actual Expenses ($selectedYear)'),
          _buildMonthlyBarChart(yearly.months),
          const SizedBox(height: 20),

          // Chart 3: Cash vs Card Donut Chart
          _sectionTitle('${provider.cashLabel} vs ${provider.cardLabel} Expenses'),
          _buildCashVsCardChart(yearly.cashExpenses, yearly.cardExpenses, provider),
          const SizedBox(height: 20),

          // Chart 8: Expense Breakdown by Category
          _sectionTitle('Expense Breakdown by Category'),
          _buildCategoryPieChart(categoryTotals),
          const SizedBox(height: 20),

          // Chart 4: Daily Spending Trend for Selectable Month
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionTitle('Daily Spending Trend'),
              DropdownButton<int>(
                value: _chartSelectedMonth,
                items: List.generate(12, (i) {
                  return DropdownMenuItem(
                    value: i + 1,
                    child: Text(DateFormat('MMMM').format(DateTime(selectedYear, i + 1))),
                  );
                }),
                onChanged: (m) {
                  if (m != null) setState(() => _chartSelectedMonth = m);
                },
              ),
            ],
          ),
          _buildDailyTrendChart(provider.getMonthlySummary(selectedYear, _chartSelectedMonth)),
          const SizedBox(height: 20),

          // Monthly Summary Table (Rule 4.1)
          _sectionTitle('Monthly Summary Table ($selectedYear)'),
          Card(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 18,
                columns: [
                  const DataColumn(label: Text('Month')),
                  DataColumn(label: Text(provider.cashLabel)),
                  DataColumn(label: Text(provider.cardLabel)),
                  const DataColumn(label: Text('Total')),
                  const DataColumn(label: Text('Budget')),
                  const DataColumn(label: Text('Savings')),
                  const DataColumn(label: Text('Exceeded')),
                ],
                rows: [
                  ...yearly.months.map((m) => DataRow(cells: [
                        DataCell(Text(DateFormat('MMM').format(DateTime(selectedYear, m.month)))),
                        DataCell(Text(m.cashExpenses.toStringAsFixed(0))),
                        DataCell(Text(m.cardExpenses.toStringAsFixed(0))),
                        DataCell(Text(m.totalExpenses.toStringAsFixed(0), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(m.totalBudget.toStringAsFixed(0))),
                        DataCell(Text(m.totalSavings.toStringAsFixed(0), style: const TextStyle(color: AppTheme.statusGreen))),
                        DataCell(Text(m.totalBudgetExceeded.toStringAsFixed(0), style: const TextStyle(color: AppTheme.statusRed))),
                      ])),
                  DataRow(
                    color: WidgetStateProperty.all(AppTheme.primaryTeal.withOpacity(0.15)),
                    cells: [
                      const DataCell(Text('TOTAL', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(Text(yearly.cashExpenses.toStringAsFixed(0), style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(Text(yearly.cardExpenses.toStringAsFixed(0), style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(Text(yearly.totalExpenses.toStringAsFixed(0), style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(Text(yearly.totalBudget.toStringAsFixed(0), style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(Text(yearly.totalSavings.toStringAsFixed(0), style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.statusGreen))),
                      DataCell(Text(yearly.totalBudgetExceeded.toStringAsFixed(0), style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.statusRed))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _miniBalance(String title, double amount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        Text(
          CurrencyFormatter.format(amount),
          style: TextStyle(
            color: amount >= 0 ? Colors.white : Colors.redAccent,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
      ],
    );
  }

  Widget _kpiCard(String title, String value, Color accent) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: const TextStyle(fontSize: 11, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: accent), maxLines: 1),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildMonthlyBarChart(List<MonthlySummaryData> months) {
    return Card(
      child: Container(
        height: 220,
        padding: const EdgeInsets.all(16),
        child: BarChart(
          BarChartData(
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (val, _) {
                    final idx = val.toInt();
                    if (idx < 0 || idx > 11) return const SizedBox();
                    return Text(DateFormat('MMM').format(DateTime(2026, idx + 1))[0], style: const TextStyle(fontSize: 11));
                  },
                ),
              ),
            ),
            barGroups: List.generate(12, (i) {
              return BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(toY: months[i].totalExpenses, color: AppTheme.primaryNavy, width: 8),
                  BarChartRodData(toY: months[i].totalSavings, color: AppTheme.primaryTeal, width: 8),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildCashVsCardChart(double cash, double card, FinanceProvider provider) {
    final total = cash + card;
    if (total == 0) {
      return const Card(child: Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No expenses recorded for this year.'))));
    }
    return Card(
      child: Container(
        height: 200,
        padding: const EdgeInsets.all(16),
        child: PieChart(
          PieChartData(
            centerSpaceRadius: 40,
            sections: [
              PieChartSectionData(
                value: cash,
                color: AppTheme.primaryTeal,
                title: '${provider.cashLabel}\n${((cash / total) * 100).toStringAsFixed(1)}%',
                radius: 55,
                titleStyle: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
              PieChartSectionData(
                value: card,
                color: AppTheme.primaryNavy,
                title: '${provider.cardLabel}\n${((card / total) * 100).toStringAsFixed(1)}%',
                radius: 55,
                titleStyle: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryPieChart(Map<String, double> totals) {
    final nonZero = totals.entries.where((e) => e.value > 0).toList();
    if (nonZero.isEmpty) {
      return const Card(child: Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No category data available.'))));
    }
    final total = nonZero.fold(0.0, (s, e) => s + e.value);
    final colors = [
      AppTheme.primaryTeal, AppTheme.primaryNavy, Colors.orange, Colors.purple,
      Colors.indigo, Colors.pink, Colors.brown, Colors.blueGrey,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SizedBox(
              height: 190,
              child: PieChart(
                PieChartData(
                  centerSpaceRadius: 35,
                  sections: List.generate(nonZero.length, (i) {
                    final item = nonZero[i];
                    final pct = (item.value / total) * 100;
                    return PieChartSectionData(
                      value: item.value,
                      color: colors[i % colors.length],
                      title: '${pct.toStringAsFixed(0)}%',
                      radius: 50,
                      titleStyle: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: List.generate(nonZero.length, (i) {
                final item = nonZero[i];
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 10, height: 10, color: colors[i % colors.length]),
                    const SizedBox(width: 4),
                    Text('${item.key} (${CurrencyFormatter.format(item.value)})', style: const TextStyle(fontSize: 11)),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyTrendChart(MonthlySummaryData monthData) {
    if (monthData.dailySummaries.isEmpty) {
      return const Card(child: Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No tracked days in selected month.'))));
    }
    final budget = monthData.dailySummaries.first.dailyBudget;
    return Card(
      child: Container(
        height: 210,
        padding: const EdgeInsets.all(16),
        child: BarChart(
          BarChartData(
            extraLinesData: ExtraLinesData(
              horizontalLines: [
                HorizontalLine(y: budget, color: AppTheme.statusRed, strokeWidth: 2, dashArray: [5, 5]),
              ],
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (val, _) {
                    final idx = val.toInt();
                    if (idx < 0 || idx >= monthData.dailySummaries.length) return const SizedBox();
                    if (idx % 5 != 0) return const SizedBox();
                    return Text('${monthData.dailySummaries[idx].date.day}', style: const TextStyle(fontSize: 10));
                  },
                ),
              ),
            ),
            barGroups: List.generate(monthData.dailySummaries.length, (i) {
              final d = monthData.dailySummaries[i];
              return BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: d.dailyTotal,
                    color: d.dailyTotal > budget ? AppTheme.statusRed : AppTheme.primaryTeal,
                    width: 6,
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}
