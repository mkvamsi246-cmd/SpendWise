import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/haptics.dart';
import '../models/recurring_template.dart';
import '../models/user_profile.dart';
import '../providers/expense_provider.dart';
import '../services/toast_service.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/fade_slide_page_route.dart';
import '../widgets/recurring_sheet.dart';
import '../widgets/responsive_center.dart';
import 'add_expense_tab.dart';
import 'history_tab.dart';
import 'home_tab.dart';
import 'wrap_up_screen.dart';

/// Main authenticated application shell with bottom navigation and IndexedStack.
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _currentIndex = 0;
  bool _wrapUpModalOpen = false;
  late final ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    Haptics.selection();
    setState(() => _currentIndex = index);
  }

  void _playSalaryConfetti() {
    _confettiController.play();
  }

  Future<void> _openWrapUp(String monthKey, {required bool isAuto}) async {
    if (_wrapUpModalOpen || !mounted) return;
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    if (isAuto) {
      if (provider.hasAutoWrappedMonth(monthKey)) return;
      provider.markMonthWrappedUp(monthKey);
    }

    _wrapUpModalOpen = true;
    try {
      final bool? viewHistory = await Navigator.of(context).push<bool>(
        FadeSlidePageRoute<bool>(
          builder: (_) => WrapUpScreen(monthKey: monthKey),
        ),
      );
      if (viewHistory == true && mounted) {
        _selectTab(2);
      }
    } finally {
      _wrapUpModalOpen = false;
    }
  }

  Future<void> _logout() async {
    ToastService.dismiss();
    await context.read<ExpenseProvider>().logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/welcome', (_) => false);
  }

  Future<void> _showSwitchUserSheet() async {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    final List<UserProfile> profiles = provider.profiles;
    final String activeNormalized = provider.currentUser?.normalizedName ?? '';

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        final TextTheme textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.maxContentWidth,
              ),
              child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Switch user', style: textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Pick a saved profile or sign in with a new name.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  ...profiles.map((UserProfile profile) {
                    final bool isCurrent =
                        profile.normalizedName == activeNormalized;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      leading: CircleAvatar(
                        backgroundColor:
                            isCurrent
                                ? AppColors.primary
                                : AppColors.primarySoft,
                        child: Text(
                          profile.name.isNotEmpty
                              ? profile.name[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            color: isCurrent ? Colors.white : AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      title: Text(
                        profile.name,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        isCurrent ? 'Active profile' : 'Tap to switch',
                        style: textTheme.bodySmall,
                      ),
                      trailing:
                          isCurrent
                              ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.accent,
                              )
                              : const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 16,
                                color: AppColors.textMuted,
                              ),
                      onTap: () async {
                        Navigator.of(sheetContext).pop();
                        if (!isCurrent) {
                          ToastService.dismiss();
                          await provider.loginAs(profile.name);
                          Haptics.success();
                        }
                      },
                    );
                  }),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(sheetContext).pop();
                      await _logout();
                    },
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: const Text('Use another name'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      minimumSize: const Size(double.infinity, 48),
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppLayout.buttonRadius,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ExpenseProvider provider = context.watch<ExpenseProvider>();
    final String userName =
        provider.currentUserName.isNotEmpty ? provider.currentUserName : 'there';

    final String currentMonthKey = Formatters.monthKey(DateTime.now());
    if (provider.isLoggedIn &&
        provider.isMonthExhausted(currentMonthKey) &&
        !provider.hasAutoWrappedMonth(currentMonthKey) &&
        !_wrapUpModalOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openWrapUp(currentMonthKey, isAuto: true);
        }
      });
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: <Widget>[
          SafeArea(
            bottom: false,
            child: ResponsiveCenter(
              child: Column(
                children: <Widget>[
                  _ShellHeader(
                    userName: userName,
                    onAvatarTap: () => _selectTab(3),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _currentIndex,
                      children: <Widget>[
                        HomeTab(
                          onOpenAdd: () => _selectTab(1),
                          onFirstSalaryAdded: _playSalaryConfetti,
                          onWrapUpMonth:
                              (String key) => _openWrapUp(key, isAuto: false),
                        ),
                        AddExpenseTab(
                          onFirstSalaryAdded: _playSalaryConfetti,
                        ),
                        HistoryTab(onOpenAdd: () => _selectTab(1)),
                        _SettingsTab(
                          onSwitchUser: _showSwitchUserSheet,
                          onLogout: _logout,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                numberOfParticles: 24,
                gravity: 0.25,
                colors: const <Color>[
                  AppColors.primary,
                  AppColors.accent,
                  AppColors.warning,
                  AppColors.danger,
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: ResponsiveCenter(
          child: _AnimatedBottomNav(
            currentIndex: _currentIndex,
            onTap: _selectTab,
          ),
        ),
      ),
    );
  }
}

class _ShellHeader extends StatelessWidget {
  const _ShellHeader({
    required this.userName,
    required this.onAvatarTap,
  });

  final String userName;
  final VoidCallback onAvatarTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DateTime now = DateTime.now();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Hi, $userName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.headlineMedium?.copyWith(
                    fontSize: 22,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${Formatters.dayName(now)} • ${Formatters.monthLabel(now)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onAvatarTap,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Center(
                child: Text(
                  userName.isNotEmpty ? userName[0].toUpperCase() : 'S',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedBottomNav extends StatelessWidget {
  const _AnimatedBottomNav({
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const List<({String label, IconData icon, IconData activeIcon})> _items =
      <({String label, IconData icon, IconData activeIcon})>[
        (
          label: 'Home',
          icon: Icons.home_outlined,
          activeIcon: Icons.home_rounded,
        ),
        (
          label: 'Add',
          icon: Icons.add_circle_outline_rounded,
          activeIcon: Icons.add_circle_rounded,
        ),
        (
          label: 'History',
          icon: Icons.history_rounded,
          activeIcon: Icons.history_rounded,
        ),
        (
          label: 'Settings',
          icon: Icons.settings_outlined,
          activeIcon: Icons.settings_rounded,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.textPrimary.withAlpha(14),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double itemWidth = constraints.maxWidth / _items.length;

          return SizedBox(
            height: 58,
            child: Stack(
              children: <Widget>[
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  left: currentIndex * itemWidth,
                  top: 0,
                  bottom: 0,
                  width: itemWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                Row(
                  children: List<Widget>.generate(_items.length, (int index) {
                    final item = _items[index];
                    final bool selected = index == currentIndex;
                    return Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => onTap(index),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            AnimatedScale(
                              scale: selected ? 1.1 : 1.0,
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutBack,
                              child: Icon(
                                selected ? item.activeIcon : item.icon,
                                size: 22,
                                color:
                                    selected
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.label,
                              style: Theme.of(
                                context,
                              ).textTheme.labelSmall?.copyWith(
                                fontSize: 11,
                                fontWeight:
                                    selected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                color:
                                    selected
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SettingsTab extends StatelessWidget {
  const _SettingsTab({
    required this.onSwitchUser,
    required this.onLogout,
  });

  final VoidCallback onSwitchUser;
  final VoidCallback onLogout;

  Future<void> _addTemplate(BuildContext context) async {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    final RecurringTemplate? created = await RecurringFormSheet.show(context);
    if (created == null || !context.mounted) return;

    ToastService.show(
      context,
      message: 'Added template "${created.title}"',
      onUndo: () => provider.deleteRecurring(created.id),
    );
  }

  void _deleteTemplate(
    BuildContext context,
    RecurringTemplate template,
    int originalIndex,
  ) {
    final ExpenseProvider provider = context.read<ExpenseProvider>();
    if (!provider.deleteRecurring(template.id)) return;

    Haptics.medium();
    ToastService.show(
      context,
      message: 'Deleted "${template.title}"',
      onUndo: () {
        provider.restoreRecurring(template, index: originalIndex);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ExpenseProvider provider = context.watch<ExpenseProvider>();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String name = provider.currentUserName;
    final List<RecurringTemplate> templates = provider.recurringTemplates;

    return ListView(
      padding: AppLayout.screenPadding,
      children: <Widget>[
        AppCard(
          child: Row(
            children: <Widget>[
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.primarySoft,
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(name, style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Total tracked: ${Formatters.currency(provider.totalSpent)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Recurring templates section
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Recurring templates', style: textTheme.titleMedium),
            TextButton.icon(
              onPressed: () => _addTemplate(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (templates.isEmpty)
          AppCard(
            color: AppColors.surfaceSubtle,
            child: EmptyState(
              icon: Icons.bolt_rounded,
              title: 'No recurring templates',
              subtitle:
                  'Save Rent, Wi-Fi, Netflix, or Gym for 1-tap Quick Add on the Add tab.',
              actionLabel: 'Create template',
              onAction: () => _addTemplate(context),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: templates.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int index) {
              final RecurringTemplate template = templates[index];
              return Dismissible(
                key: ValueKey<String>(template.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(AppLayout.cardRadius),
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.danger,
                  ),
                ),
                onDismissed:
                    (_) => _deleteTemplate(context, template, index),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: template.category.softColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          template.category.icon,
                          color: template.category.color,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              template.title,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${template.category.label} • ${template.mode.label}',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          Formatters.currency(template.amount),
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 20),

        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: <Widget>[
              ListTile(
                minVerticalPadding: 14,
                leading: const Icon(
                  Icons.swap_horiz_rounded,
                  color: AppColors.primary,
                ),
                title: Text('Switch user', style: textTheme.titleSmall),
                subtitle: Text(
                  '${provider.profiles.length} saved profile(s) on this device',
                  style: textTheme.bodySmall,
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
                onTap: onSwitchUser,
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                minVerticalPadding: 14,
                leading: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.danger,
                ),
                title: Text(
                  'Logout',
                  style: textTheme.titleSmall?.copyWith(color: AppColors.danger),
                ),
                subtitle: Text(
                  'Return to welcome screen (your data stays saved)',
                  style: textTheme.bodySmall,
                ),
                onTap: onLogout,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
