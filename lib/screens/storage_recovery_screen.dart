import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/haptics.dart';
import '../providers/expense_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/gradient_button.dart';
import '../widgets/responsive_center.dart';

/// Recovery screen displayed if corrupted local JSON is detected on startup.
class StorageRecoveryScreen extends StatelessWidget {
  const StorageRecoveryScreen({super.key});

  Future<void> _continueClean(BuildContext context) async {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    await provider.recoverCorruptedStorage();
    Haptics.success();
    if (!context.mounted) return;
    Navigator.of(context).pushReplacementNamed(
      provider.isLoggedIn ? '/shell' : '/welcome',
    );
  }

  Future<void> _resetAll(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Reset all local data?'),
          content: const Text(
            'This removes all saved profiles and expense records stored on this device.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('Reset all'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) return;

    await context.read<ExpenseProvider>().resetAllStorage();
    Haptics.medium();
    if (!context.mounted) return;
    Navigator.of(context).pushReplacementNamed('/welcome');
  }

  @override
  Widget build(BuildContext context) {
    final ExpenseProvider provider = context.watch<ExpenseProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ResponsiveCenter(
          padding: AppLayout.screenPadding,
          child: Center(
            child: AppCard(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: AppColors.warningSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.healing_rounded,
                        color: AppColors.warning,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Storage recovery needed',
                    textAlign: TextAlign.center,
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Some saved local data could not be read (${provider.corruptedStorageKeys.join(', ')}). You can clear only the damaged entries or reset everything.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 22),
                  GradientButton(
                    label: 'Clear damaged entries & continue',
                    icon: Icons.cleaning_services_rounded,
                    onPressed: () => _continueClean(context),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => _resetAll(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      minimumSize: const Size(double.infinity, 48),
                      side: const BorderSide(color: AppColors.danger),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppLayout.buttonRadius,
                        ),
                      ),
                    ),
                    child: const Text('Reset all local data'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
