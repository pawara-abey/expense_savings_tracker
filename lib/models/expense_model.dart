enum PaymentMethod { cash, card }

class Expense {
  final String id;
  final DateTime date;
  String category;
  String description;
  PaymentMethod paymentMethod;
  double amount;

  Expense({
    required this.id,
    required DateTime date,
    required this.category,
    required this.description,
    required this.paymentMethod,
    required this.amount,
  }) : date = DateTime(date.year, date.month, date.day);

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'category': category,
    'description': description,
    'paymentMethod': paymentMethod.name,
    'amount': amount,
  };

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
    id: json['id'],
    date: DateTime.parse(json['date']),
    category: json['category'],
    description: json['description'] ?? '',
    paymentMethod: PaymentMethod.values.firstWhere(
      (e) => e.name.toLowerCase() == (json['paymentMethod'] as String).toLowerCase(),
      orElse: () => PaymentMethod.cash,
    ),
    amount: (json['amount'] as num).toDouble(),
  );
}
