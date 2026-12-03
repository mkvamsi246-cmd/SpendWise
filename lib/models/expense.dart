import '../core/categories.dart';
import 'payment_mode.dart';

/// A single day-to-day expense entry.
class Expense {
  const Expense({
    required this.id,
    required this.category,
    required this.amount,
    required this.mode,
    required this.time,
    this.templateId,
  });

  final String id;
  final ExpenseCategory category;
  final double amount;
  final PaymentMode mode;
  final DateTime time;

  /// Optional ID linking an expense created from a [RecurringTemplate].
  final String? templateId;

  Expense copyWith({
    String? id,
    ExpenseCategory? category,
    double? amount,
    PaymentMode? mode,
    DateTime? time,
    String? templateId,
    bool clearTemplateId = false,
  }) {
    return Expense(
      id: id ?? this.id,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      mode: mode ?? this.mode,
      time: time ?? this.time,
      templateId: clearTemplateId ? null : (templateId ?? this.templateId),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'category': category.name,
        'amount': amount,
        'mode': mode.toJson(),
        'time': time.toIso8601String(),
        if (templateId != null) 'templateId': templateId,
      };

  factory Expense.fromJson(Map<String, dynamic> json) {
    final num rawAmount = (json['amount'] as num?) ?? 0;
    final String? rawTime = json['time'] as String?;
    final String? rawTemplateId = json['templateId'] as String?;
    return Expense(
      id: json['id'] as String? ?? '',
      category: ExpenseCategory.fromName(json['category'] as String?),
      amount: rawAmount.toDouble(),
      mode: PaymentMode.fromJson(json['mode'] as String?),
      time:
          rawTime != null
              ? (DateTime.tryParse(rawTime) ?? DateTime.now())
              : DateTime.now(),
      templateId:
          rawTemplateId != null && rawTemplateId.isNotEmpty
              ? rawTemplateId
              : null,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Expense &&
        other.id == id &&
        other.category == category &&
        other.amount == amount &&
        other.mode == mode &&
        other.time == time &&
        other.templateId == templateId;
  }

  @override
  int get hashCode => Object.hash(id, category, amount, mode, time, templateId);
}
