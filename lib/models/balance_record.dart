import 'expense_model.dart';

enum BalanceType { startingBalance, moneyReceived }

class BalanceRecord {
  final String id;
  final DateTime date;
  final PaymentMethod account;
  final BalanceType type;
  final double amount;
  final String note;

  BalanceRecord({
    required this.id,
    required DateTime date,
    required this.account,
    required this.type,
    required this.amount,
    this.note = '',
  }) : date = DateTime(date.year, date.month, date.day);

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'account': account.name,
    'type': type.name,
    'amount': amount,
    'note': note,
  };

  factory BalanceRecord.fromJson(Map<String, dynamic> json) => BalanceRecord(
    id: json['id'],
    date: DateTime.parse(json['date']),
    account: PaymentMethod.values.firstWhere((e) => e.name == json['account']),
    type: BalanceType.values.firstWhere((e) => e.name == json['type']),
    amount: (json['amount'] as num).toDouble(),
    note: json['note'] ?? '',
  );
}
