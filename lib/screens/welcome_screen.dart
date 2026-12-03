import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/haptics.dart';
import '../models/user_profile.dart';
import '../providers/expense_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/gradient_button.dart';
import '../widgets/responsive_center.dart';

/// Passwordless onboarding & profile selection screen.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocus = FocusNode();

  late final AnimationController _bgController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bgController.dispose();
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your name';
    }
    if (trimmed.length < 2) {
      return 'Name must be at least 2 characters';
    }
    if (trimmed.length > 20) {
      return 'Name must be 20 characters or fewer';
    }
    return null;
  }

  Future<void> _submitName() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      Haptics.error();
      return;
    }
    await _loginAndEnter(_nameController.text.trim());
  }

  Future<void> _loginAndEnter(String name) async {
    setState(() => _isSubmitting = true);
    try {
      await context.read<ExpenseProvider>().loginAs(name);
      await Haptics.success();
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/shell');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<UserProfile> profiles = context.watch<ExpenseProvider>().profiles;

    return Scaffold(
      body: AnimatedBuilder(
        animation: _bgController,
        builder: (BuildContext context, Widget? child) {
          final double t = _bgController.value;
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-1.0 + (t * 0.6), -1.0),
                end: Alignment(1.0, 1.0 - (t * 0.5)),
                colors: <Color>[
                  Color.lerp(
                    const Color(0xFFEEF2FF),
                    const Color(0xFFE0E7FF),
                    t,
                  )!,
                  Colors.white,
                  Color.lerp(
                    const Color(0xFFECFDF5),
                    const Color(0xFFF5F3FF),
                    t,
                  )!,
                ],
                stops: const <double>[0.0, 0.52, 1.0],
              ),
            ),
            child: child,
          );
        },
        child: SafeArea(
          child: ResponsiveCenter(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // Brand badge
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: AppColors.primary.withAlpha(65),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    )
                        .animate()
                        .fadeIn(duration: 320.ms)
                        .scale(begin: const Offset(0.9, 0.9), end: const Offset(1, 1)),
                    const SizedBox(height: 22),
                    Text(
                      'SpendWise',
                      style: textTheme.headlineLarge?.copyWith(
                        fontSize: 32,
                        color: AppColors.textPrimary,
                      ),
                    ).animate().fadeIn(delay: 60.ms, duration: 320.ms),
                    const SizedBox(height: 8),
                    Text(
                      'Track every rupee effortlessly. No passwords, no clutter — just enter your name to begin.',
                      style: textTheme.bodyMedium?.copyWith(
                        fontSize: 14.5,
                        height: 1.5,
                        color: AppColors.textSecondary,
                      ),
                    ).animate().fadeIn(delay: 110.ms, duration: 320.ms),
                    const SizedBox(height: 28),
                    AppCard(
                      padding: const EdgeInsets.all(22),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              'What should we call you?',
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _nameController,
                              focusNode: _nameFocus,
                              enabled: !_isSubmitting,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.done,
                              autofillHints: const <String>[
                                AutofillHints.givenName,
                              ],
                              validator: _validateName,
                              onFieldSubmitted: (_) => _submitName(),
                              decoration: const InputDecoration(
                                hintText: 'Enter your name (2–20 chars)',
                                prefixIcon: Icon(
                                  Icons.person_outline_rounded,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            GradientButton(
                              label: 'Get started',
                              icon: Icons.arrow_forward_rounded,
                              isLoading: _isSubmitting,
                              onPressed: _submitName,
                            ),
                          ],
                        ),
                      ),
                    )
                        .animate()
                        .fadeIn(delay: 160.ms, duration: 340.ms)
                        .slideY(begin: 0.05, end: 0, duration: 340.ms),
                    if (profiles.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 24),
                      Text(
                        'Saved profiles',
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: profiles.map((UserProfile profile) {
                          return ActionChip(
                            avatar: CircleAvatar(
                              backgroundColor: AppColors.primarySoft,
                              child: Text(
                                profile.name.isNotEmpty
                                    ? profile.name[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            label: Text('Continue as ${profile.name}'),
                            labelStyle: textTheme.labelLarge?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppLayout.chipRadius,
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            onPressed:
                                _isSubmitting
                                    ? null
                                    : () => _loginAndEnter(profile.name),
                          );
                        }).toList(),
                      ).animate().fadeIn(delay: 220.ms, duration: 320.ms),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
