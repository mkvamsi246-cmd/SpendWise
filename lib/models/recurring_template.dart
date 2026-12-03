import '../core/categories.dart';
import 'payment_mode.dart';

/// Reusable quick-add expense template for recurring bills or subscriptions.
class RecurringTemplate {
  const RecurringTemplate({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.mode,
  });

  final String id;
  final String title;
  final ExpenseCategory category;
  final double amount;
  final PaymentMode mode;

  RecurringTemplate copyWith({
    String? id,
    String? title,
    ExpenseCategory? category,
    double? amount,
    PaymentMode? mode,
  }) {
    return RecurringTemplate(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      mode: mode ?? this.mode,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'category': category.name,
        'amount': amount,
        'mode': mode.toJson(),
      };

  factory RecurringTemplate.fromJson(Map<String, dynamic> json) {
    final num rawAmount = (json['amount'] as num?) ?? 0;
    return RecurringTemplate(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      category: ExpenseCategory.fromName(json['category'] as String?),
      amount: rawAmount.toDouble(),
      mode: PaymentMode.fromJson(json['mode'] as String?),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RecurringTemplate &&
        other.id == id &&
        other.title == title &&
        other.category == category &&
        other.amount == amount &&
        other.mode == mode;
  }

  @override
  int get hashCode => Object.hash(id, title, category, amount, mode);
}
