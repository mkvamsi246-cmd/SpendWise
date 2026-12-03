import 'package:flutter/material.dart';

/// Fixed set of expense categories selectable without typing.
enum ExpenseCategory {
  food(
    label: 'Food',
    icon: Icons.restaurant_rounded,
    color: Color(0xFFF97316),
  ),
  groceries(
    label: 'Groceries',
    icon: Icons.local_grocery_store_rounded,
    color: Color(0xFF10B981),
  ),
  travel(
    label: 'Travel',
    icon: Icons.directions_car_rounded,
    color: Color(0xFF0EA5E9),
  ),
  shopping(
    label: 'Shopping',
    icon: Icons.shopping_bag_rounded,
    color: Color(0xFFEC4899),
  ),
  bills(
    label: 'Bills',
    icon: Icons.receipt_long_rounded,
    color: Color(0xFFF59E0B),
  ),
  recharge(
    label: 'Recharge',
    icon: Icons.bolt_rounded,
    color: Color(0xFF8B5CF6),
  ),
  rent(
    label: 'Rent',
    icon: Icons.home_rounded,
    color: Color(0xFF4F46E5),
  ),
  health(
    label: 'Health',
    icon: Icons.favorite_rounded,
    color: Color(0xFFF43F5E),
  ),
  entertainment(
    label: 'Entertainment',
    icon: Icons.movie_rounded,
    color: Color(0xFF6366F1),
  ),
  education(
    label: 'Education',
    icon: Icons.school_rounded,
    color: Color(0xFF14B8A6),
  ),
  other(
    label: 'Other',
    icon: Icons.category_rounded,
    color: Color(0xFF64748B),
  );

  const ExpenseCategory({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  /// Alias supporting British spelling.
  Color get colour => color;

  /// Subtle tinted surface matching the category color.
  Color get softColor => color.withAlpha(30);

  /// Safely resolves a serialized enum name, falling back to [other].
  static ExpenseCategory fromName(String? value) {
    if (value == null || value.isEmpty) {
      return ExpenseCategory.other;
    }
    return ExpenseCategory.values.firstWhere(
      (ExpenseCategory category) => category.name == value,
      orElse: () => ExpenseCategory.other,
    );
  }
}
