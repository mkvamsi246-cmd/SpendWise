import 'package:flutter/material.dart';

/// Supported payment modes selectable without typing.
enum PaymentMode {
  cash(label: 'Cash', icon: Icons.payments_rounded),
  upi(label: 'UPI', icon: Icons.qr_code_scanner_rounded),
  card(label: 'Card', icon: Icons.credit_card_rounded);

  const PaymentMode({required this.label, required this.icon});

  final String label;
  final IconData icon;

  String toJson() => name;

  static PaymentMode fromJson(String? value) {
    if (value == null || value.isEmpty) {
      return PaymentMode.upi;
    }
    return PaymentMode.values.firstWhere(
      (PaymentMode mode) => mode.name == value,
      orElse: () => PaymentMode.upi,
    );
  }
}
