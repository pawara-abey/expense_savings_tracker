import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/expense_model.dart';
import '../providers/finance_provider.dart';
import '../services/calculation_engine.dart';
import '../utils/formatters.dart';

class AddExpenseSheet extends StatefulWidget {
  final Expense? existingExpense;
  final DateTime? initialDate;

  const AddExpenseSheet({super.key, this.existingExpense, this.initialDate});

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _selectedDate;
  late String _selectedCategory;
  late PaymentMethod _paymentMethod;
  final _descController = TextEditingController();
  final _amountController = TextEditingController();
  double _typedAmount = 0.0;

  @override
  void initState() {
    super.initState();
    final provider = context.read<FinanceProvider>();
    if (widget.existingExpense != null) {
      final e = widget.existingExpense!;
      _selectedDate = e.date;
      _selectedCategory = provider.categories.contains(e.category)
          ? e.category
          : provider.categories.first;
      _paymentMethod = e.paymentMethod;
      _descController.text = e.description;
      _amountController.text = e.amount.toStringAsFixed(2);
      _typedAmount = e.amount;
    } else {
      _selectedDate = CalculationEngine.normalizeDate(widget.initialDate ?? DateTime.now());
      _selectedCategory = provider.categories.first;
      _paymentMethod = PaymentMethod.cash;
    }
  }

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2060, 12, 31),
    );
    if (picked != null) {
      setState(() => _selectedDate = CalculationEngine.normalizeDate(picked));
    }
  }

  Future<void> _save({bool addAnother = false}) async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<FinanceProvider>();
    final amount = double.parse(_amountController.text.trim());

    HapticFeedback.mediumImpact();

    if (widget.existingExpense != null) {
      await provider.updateExpense(Expense(
        id: widget.existingExpense!.id,
        date: _selectedDate,
        category: _selectedCategory,
        description: _descController.text.trim(),
        paymentMethod: _paymentMethod,
        amount: amount,
      ));
      if (mounted) Navigator.pop(context);
    } else {
      await provider.addExpense(
        date: _selectedDate,
        category: _selectedCategory,
        description: _descController.text.trim(),
        paymentMethod: _paymentMethod,
        amount: amount,
      );
      if (addAnother) {
        _descController.clear();
        _amountController.clear();
        setState(() => _typedAmount = 0.0);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Expense saved! Ready for next.'), duration: Duration(seconds: 1)),
          );
        }
      } else {
        if (mounted) Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final dayStats = provider.getDailySummaryForDate(_selectedDate);
    final existingWithoutSelf = widget.existingExpense != null
        ? CalculationEngine.round2(dayStats.dailyTotal - widget.existingExpense!.amount)
        : dayStats.dailyTotal;
    final projectedTotal = CalculationEngine.round2(existingWithoutSelf + _typedAmount);
    final budget = dayStats.dailyBudget;
    final remaining = CalculationEngine.round2(budget - projectedTotal);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.existingExpense != null ? 'Edit Expense' : 'Add Daily Expense',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                ],
              ),
              const SizedBox(height: 8),

              // Live Budget Preview Banner (Rule 4.3)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: remaining < 0
                      ? AppTheme.statusRed.withOpacity(0.12)
                      : AppTheme.primaryTeal.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: remaining < 0 ? AppTheme.statusRed : AppTheme.primaryTeal,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      remaining < 0 ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                      color: remaining < 0 ? AppTheme.statusRed : AppTheme.statusGreen,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        remaining >= 0
                            ? 'Day Total: ${CurrencyFormatter.format(projectedTotal)} of ${CurrencyFormatter.format(budget)} — ${CurrencyFormatter.format(remaining)} left'
                            : 'Day Total: ${CurrencyFormatter.format(projectedTotal)} of ${CurrencyFormatter.format(budget)} — Exceeded by ${CurrencyFormatter.format(remaining.abs())}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: remaining < 0 ? AppTheme.statusRed : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Date Picker
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.calendar_today),
                  ),
                  child: Text(DateFormat('EEEE, dd MMM yyyy').format(_selectedDate)),
                ),
              ),
              const SizedBox(height: 14),

              // Payment Method Segmented Control (Cash / Card)
              SegmentedButton<PaymentMethod>(
                segments: [
                  ButtonSegment(
                    value: PaymentMethod.cash,
                    label: Text(provider.cashLabel),
                    icon: const Icon(Icons.payments_outlined),
                  ),
                  ButtonSegment(
                    value: PaymentMethod.card,
                    label: Text(provider.cardLabel),
                    icon: const Icon(Icons.credit_card),
                  ),
                ],
                selected: {_paymentMethod},
                onSelectionChanged: (set) => setState(() => _paymentMethod = set.first),
              ),
              const SizedBox(height: 14),

              // Amount Field
              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                autofocus: widget.existingExpense == null,
                decoration: const InputDecoration(
                  labelText: 'Amount (LKR)',
                  prefixText: 'LKR ',
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) {
                  setState(() => _typedAmount = double.tryParse(val.trim()) ?? 0.0);
                },
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Enter an amount';
                  final parsed = double.tryParse(val.trim());
                  if (parsed == null || parsed <= 0) return 'Amount must be greater than 0';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Category Dropdown
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: provider.categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCategory = val);
                },
              ),
              const SizedBox(height: 14),

              // Description Field
              TextFormField(
                controller: _descController,
                decoration: const InputDecoration(
                  labelText: 'Description (Optional)',
                  hintText: 'e.g. Lunch, Bus ticket, Dialog reload',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.notes),
                ),
              ),
              const SizedBox(height: 20),

              // Action Buttons
              Row(
                children: [
                  if (widget.existingExpense == null) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _save(addAnother: true),
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                        child: const Text('Save & Add Another'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _save(addAnother: false),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primaryNavy,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(widget.existingExpense != null ? 'Update' : 'Save Expense'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
