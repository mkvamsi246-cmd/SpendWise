import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/categories.dart';
import '../core/formatters.dart';
import '../models/day_record.dart';
import '../models/expense.dart';
import '../models/month_income.dart';
import '../models/payment_mode.dart';
import '../models/recurring_template.dart';
import '../models/user_expense_data.dart';
import '../models/user_profile.dart';
import '../services/storage_service.dart';

/// Central application state managing profiles, expenses, locked days, salary, and templates.
class ExpenseProvider extends ChangeNotifier {
  ExpenseProvider(this._storageService, {Uuid? uuid})
      : _uuid = uuid ?? const Uuid();

  final StorageService _storageService;
  final Uuid _uuid;

  List<UserProfile> _profiles = <UserProfile>[];
  UserProfile? _currentUser;
  UserExpenseData _data = UserExpenseData.empty();
  bool _initialized = false;

  bool get initialized => _initialized;
  bool get isLoggedIn => _currentUser != null;
  UserProfile? get currentUser => _currentUser;
  String get currentUserName => _currentUser?.name ?? '';

  bool get hasCorruptedStorage => _storageService.hasCorruptedData;
  List<String> get corruptedStorageKeys => _storageService.corruptedKeys;

  List<UserProfile> get profiles => List<UserProfile>.unmodifiable(_profiles);
  Map<String, DayRecord> get daysMap =>
      Map<String, DayRecord>.unmodifiable(_data.days);
  Map<String, MonthIncome> get monthsMap =>
      Map<String, MonthIncome>.unmodifiable(_data.months);
  List<RecurringTemplate> get recurringTemplates =>
      List<RecurringTemplate>.unmodifiable(_data.recurring);

  /// Loads saved profiles and restores the last-used session if available.
  Future<void> init() async {
    _profiles = await _storageService.loadProfiles();
    final String? lastUser = _storageService.loadLastUser();
    if (!_storageService.hasCorruptedData &&
        lastUser != null &&
        lastUser.isNotEmpty) {
      await loginAs(lastUser);
    }
    _initialized = true;
    notifyListeners();
  }

  /// Clears only corrupted storage keys and reloads clean state.
  Future<void> recoverCorruptedStorage() async {
    await _storageService.clearCorruptedKeys();
    _profiles = await _storageService.loadProfiles();
    if (_currentUser != null) {
      _data = await _storageService.loadUserData(_currentUser!.name);
    } else {
      _data = UserExpenseData.empty();
    }
    notifyListeners();
  }

  /// Wipes all local SpendWise storage and resets in-memory session state.
  Future<void> resetAllStorage() async {
    await _storageService.resetAllData();
    _profiles = <UserProfile>[];
    _currentUser = null;
    _data = UserExpenseData.empty();
    notifyListeners();
  }

  /// Signs in (or creates) a passwordless profile and loads its isolated data.
  Future<void> loginAs(String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Profile name cannot be empty.');
    }

    await _storageService.flushPendingSaves();

    final String normalized = normalizeProfileName(trimmed);
    final int existingIndex = _profiles.indexWhere(
      (UserProfile p) => p.normalizedName == normalized,
    );

    late final UserProfile activeProfile;
    if (existingIndex >= 0) {
      activeProfile = _profiles[existingIndex].copyWith(name: trimmed);
      _profiles = List<UserProfile>.from(_profiles)
        ..[existingIndex] = activeProfile;
    } else {
      activeProfile = UserProfile(name: trimmed, createdAt: DateTime.now());
      _profiles = List<UserProfile>.from(_profiles)..add(activeProfile);
    }

    await _storageService.saveProfiles(_profiles);
    _data = await _storageService.loadUserData(trimmed);
    _currentUser = activeProfile;
    await _storageService.saveLastUser(trimmed);
    notifyListeners();
  }

  /// Signs out the current user while keeping saved profiles intact.
  Future<void> logout() async {
    await _storageService.flushPendingSaves();
    _currentUser = null;
    _data = UserExpenseData.empty();
    await _storageService.saveLastUser(null);
    notifyListeners();
  }

  /// Returns true if [dateKey] (`yyyy-MM-dd`) is currently closed and locked.
  bool isDayClosed(String dateKey) => _data.days[dateKey]?.closed ?? false;

  /// Returns the [DayRecord] for [dateKey], or an empty open record if none exists.
  DayRecord dayRecord(String dateKey) =>
      _data.days[dateKey] ?? DayRecord(dateKey: dateKey);

  /// Returns the [MonthIncome] for [monthKey] (`yyyy-MM`), if set.
  MonthIncome? monthIncome(String monthKey) => _data.months[monthKey];

  /// Returns the configured salary for [monthKey], or `null` if no salary was added.
  double? monthSalary(String monthKey) => _data.months[monthKey]?.salary;

  /// Total amount spent on [dateKey] (`yyyy-MM-dd`).
  double daySpent(String dateKey) => _data.days[dateKey]?.totalSpent ?? 0.0;

  /// Total amount spent across all days in [monthKey] (`yyyy-MM`).
  double monthSpent(String monthKey) {
    double total = 0.0;
    _data.days.forEach((String key, DayRecord record) {
      if (key.startsWith(monthKey)) {
        total += record.totalSpent;
      }
    });
    return total;
  }

  /// Cumulative amount spent across all recorded days.
  double get totalSpent => _data.days.values.fold<double>(
        0.0,
        (double sum, DayRecord record) => sum + record.totalSpent,
      );

  /// Remaining balance for [monthKey] (`salary - monthSpent`), negative if overspent or salary unset.
  double monthBalance(String monthKey) {
    final double salary = _data.months[monthKey]?.salary ?? 0.0;
    return salary - monthSpent(monthKey);
  }

  /// Fraction of [monthKey]'s salary spent (`spent / salary`), or `0.0` if no salary exists.
  double spentPercent(String monthKey) {
    final double? salary = monthSalary(monthKey);
    if (salary == null) return 0.0;
    final double spent = monthSpent(monthKey);
    if (salary <= 0) {
      return spent > 0 ? 1.0 : 0.0;
    }
    return spent / salary;
  }

  /// True when a salary exists for [monthKey] and the remaining balance is 0 or less.
  bool isMonthExhausted(String monthKey) {
    final double? salary = monthSalary(monthKey);
    if (salary == null) return false;
    return monthBalance(monthKey) <= 0;
  }

  /// True if the wrap-up story has already been auto-shown for [monthKey].
  bool hasAutoWrappedMonth(String monthKey) =>
      _data.wrappedUpMonths.contains(monthKey);

  /// Marks [monthKey] as having already triggered its automatic month-end wrap-up.
  void markMonthWrappedUp(String monthKey) {
    if (_currentUser == null || _data.wrappedUpMonths.contains(monthKey)) {
      return;
    }
    final Set<String> updated = Set<String>.from(_data.wrappedUpMonths)
      ..add(monthKey);
    _commitData(_data.copyWith(wrappedUpMonths: updated));
  }

  /// Returns true if a recurring template has already been logged in [monthKey].
  bool isTemplateAddedInMonth(String templateId, String monthKey) {
    for (final MapEntry<String, DayRecord> entry in _data.days.entries) {
      if (!entry.key.startsWith(monthKey)) continue;
      if (entry.value.expenses.any((Expense e) => e.templateId == templateId)) {
        return true;
      }
    }
    return false;
  }

  /// Returns the zero-based index of [expenseId] within [dateKey], or `-1` if absent.
  int indexOfExpense(String dateKey, String expenseId) {
    final DayRecord? record = _data.days[dateKey];
    if (record == null) return -1;
    return record.expenses.indexWhere((Expense e) => e.id == expenseId);
  }

  /// Adds an expense to [dateKey] (defaults to [time]'s day).
  ///
  /// Returns `null` if no user is logged in, [amount] is not positive, or the day is closed.
  Expense? addExpense({
    required ExpenseCategory category,
    required double amount,
    required PaymentMode mode,
    DateTime? time,
    String? dateKey,
    String? templateId,
  }) {
    if (_currentUser == null || amount <= 0) {
      return null;
    }

    final DateTime entryTime = time ?? DateTime.now();
    final String key = dateKey ?? Formatters.dayKey(entryTime);
    if (isDayClosed(key)) {
      return null;
    }

    final Expense expense = Expense(
      id: _uuid.v4(),
      category: category,
      amount: amount,
      mode: mode,
      time: entryTime,
      templateId: templateId,
    );

    final DayRecord existing = dayRecord(key);
    final List<Expense> updatedExpenses = List<Expense>.from(existing.expenses)
      ..add(expense);

    final Map<String, DayRecord> updatedDays =
        Map<String, DayRecord>.from(_data.days)
          ..[key] = existing.copyWith(expenses: updatedExpenses);

    _commitData(_data.copyWith(days: updatedDays));
    return expense;
  }

  /// Deletes an expense from [dateKey]. Returns `false` if the day is closed or not found.
  bool deleteExpense(String dateKey, String expenseId) {
    if (_currentUser == null || isDayClosed(dateKey)) {
      return false;
    }

    final DayRecord? existing = _data.days[dateKey];
    if (existing == null) {
      return false;
    }

    final List<Expense> updatedExpenses =
        existing.expenses
            .where((Expense e) => e.id != expenseId)
            .toList();
    if (updatedExpenses.length == existing.expenses.length) {
      return false;
    }

    final Map<String, DayRecord> updatedDays =
        Map<String, DayRecord>.from(_data.days)
          ..[dateKey] = existing.copyWith(expenses: updatedExpenses);

    _commitData(_data.copyWith(days: updatedDays));
    return true;
  }

  /// Restores a previously deleted [expense] into [dateKey], preserving [index] when given.
  ///
  /// Returns `false` if no user is logged in or the day is closed.
  bool restoreExpense(String dateKey, Expense expense, {int? index}) {
    if (_currentUser == null || isDayClosed(dateKey)) {
      return false;
    }

    final DayRecord existing = dayRecord(dateKey);
    if (existing.expenses.any((Expense e) => e.id == expense.id)) {
      return false;
    }

    final List<Expense> updatedExpenses = List<Expense>.from(existing.expenses);
    if (index != null) {
      final int clamped = index.clamp(0, updatedExpenses.length);
      updatedExpenses.insert(clamped, expense);
    } else {
      updatedExpenses
        ..add(expense)
        ..sort((Expense a, Expense b) => a.time.compareTo(b.time));
    }

    final Map<String, DayRecord> updatedDays =
        Map<String, DayRecord>.from(_data.days)
          ..[dateKey] = existing.copyWith(expenses: updatedExpenses);

    _commitData(_data.copyWith(days: updatedDays));
    return true;
  }

  /// Locks [dateKey] so expenses cannot be added, deleted, or restored until reopened.
  void closeDay(String dateKey) {
    if (_currentUser == null) return;
    final DayRecord existing = dayRecord(dateKey);
    if (existing.closed) return;

    final Map<String, DayRecord> updatedDays =
        Map<String, DayRecord>.from(_data.days)
          ..[dateKey] = existing.copyWith(closed: true);

    _commitData(_data.copyWith(days: updatedDays));
  }

  /// Unlocks a previously closed [dateKey].
  void reopenDay(String dateKey) {
    if (_currentUser == null) return;
    final DayRecord? existing = _data.days[dateKey];
    if (existing == null || !existing.closed) return;

    final Map<String, DayRecord> updatedDays =
        Map<String, DayRecord>.from(_data.days)
          ..[dateKey] = existing.copyWith(closed: false);

    _commitData(_data.copyWith(days: updatedDays));
  }

  /// Sets or updates the salary for [monthKey] (`yyyy-MM`).
  void setSalary({
    required String monthKey,
    required double salary,
    DateTime? salaryDate,
  }) {
    if (_currentUser == null || salary < 0) return;

    final Map<String, MonthIncome> updatedMonths =
        Map<String, MonthIncome>.from(_data.months)
          ..[monthKey] = MonthIncome(
            monthKey: monthKey,
            salary: salary,
            salaryDate: salaryDate ?? DateTime.now(),
          );

    _commitData(_data.copyWith(months: updatedMonths));
  }

  /// Removes the configured salary for [monthKey]. Returns `true` if one existed.
  bool removeSalary(String monthKey) {
    if (_currentUser == null || !_data.months.containsKey(monthKey)) {
      return false;
    }

    final Map<String, MonthIncome> updatedMonths =
        Map<String, MonthIncome>.from(_data.months)..remove(monthKey);
    _commitData(_data.copyWith(months: updatedMonths));
    return true;
  }

  /// Restores a previous [MonthIncome] snapshot for [monthKey], or removes it if null.
  void restoreSalary(MonthIncome? previous, String monthKey) {
    if (_currentUser == null) return;
    if (previous == null) {
      removeSalary(monthKey);
      return;
    }
    final Map<String, MonthIncome> updatedMonths =
        Map<String, MonthIncome>.from(_data.months)..[monthKey] = previous;
    _commitData(_data.copyWith(months: updatedMonths));
  }

  /// Adds a reusable recurring expense template.
  RecurringTemplate? addRecurring({
    required String title,
    required ExpenseCategory category,
    required double amount,
    required PaymentMode mode,
  }) {
    final String trimmedTitle = title.trim();
    if (_currentUser == null || trimmedTitle.isEmpty || amount <= 0) {
      return null;
    }

    final RecurringTemplate template = RecurringTemplate(
      id: _uuid.v4(),
      title: trimmedTitle,
      category: category,
      amount: amount,
      mode: mode,
    );

    final List<RecurringTemplate> updated = List<RecurringTemplate>.from(
      _data.recurring,
    )..add(template);

    _commitData(_data.copyWith(recurring: updated));
    return template;
  }

  /// Returns the zero-based index of template [id], or `-1` if absent.
  int indexOfRecurring(String id) =>
      _data.recurring.indexWhere((RecurringTemplate item) => item.id == id);

  /// Deletes a recurring template by [id].
  bool deleteRecurring(String id) {
    if (_currentUser == null) return false;

    final List<RecurringTemplate> updated =
        _data.recurring
            .where((RecurringTemplate item) => item.id != id)
            .toList();
    if (updated.length == _data.recurring.length) {
      return false;
    }

    _commitData(_data.copyWith(recurring: updated));
    return true;
  }

  /// Restores a deleted [RecurringTemplate] at its exact [index] when provided.
  bool restoreRecurring(RecurringTemplate template, {int? index}) {
    if (_currentUser == null) return false;
    if (_data.recurring.any((RecurringTemplate t) => t.id == template.id)) {
      return false;
    }

    final List<RecurringTemplate> updated = List<RecurringTemplate>.from(
      _data.recurring,
    );
    if (index != null) {
      updated.insert(index.clamp(0, updated.length), template);
    } else {
      updated.add(template);
    }

    _commitData(_data.copyWith(recurring: updated));
    return true;
  }

  /// Forces any queued debounced save to flush immediately.
  Future<void> flush() => _storageService.flushPendingSaves();

  void _commitData(UserExpenseData nextData) {
    _data = nextData;
    final UserProfile? user = _currentUser;
    if (user != null) {
      _storageService.saveUserDataDebounced(user.name, _data);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _storageService.dispose();
    super.dispose();
  }
}
