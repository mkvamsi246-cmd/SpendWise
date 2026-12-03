<div align="center">

# 💸 SpendWise

**Fast, offline-first personal expense tracker with monthly salary reconciliation, smart insights, custom calendar heatmap, story wrap-ups, and PDF statements.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x%20%7C%20Material%203-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3%20Null%20Safe-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20Web-10B981?style=for-the-badge)](https://github.com/mkvamsi246-cmd/SpendWise)
[![Download APK](https://img.shields.io/badge/Download-Android%20APK-4F46E5?style=for-the-badge&logo=android&logoColor=white)](https://github.com/mkvamsi246-cmd/SpendWise/releases/latest/download/app-release.apk)

[Download APK](#-download-android-apk) · [Features](#-key-features) · [Architecture](#-project-architecture) · [Run Locally](#-getting-started)

</div>

---

## 📱 Download Android APK

> **Direct APK Download (via GitHub Releases):**
> **[Download SpendWise `app-release.apk`](https://github.com/mkvamsi246-cmd/SpendWise/releases/latest/download/app-release.apk)** · *(Browse all builds on the [Releases page](https://github.com/mkvamsi246-cmd/SpendWise/releases))*

1. Download `app-release.apk` on your Android phone.
2. Open the file and allow **Install unknown apps** if prompted.
3. Enter your name — no password or account sign-up required.

---

## ✨ Why SpendWise?

- **Zero friction:** Log daily expenses in seconds — **amount is the only typed field**; category, date, and payment mode are all tap-selected.
- **No salary lock-in:** Start tracking day-to-day spends immediately and add your monthly salary whenever it arrives; SpendWise automatically reconciles all earlier expenses of that month.
- **100% local & private:** No backend and no database. Each profile's data is isolated in local JSON via `shared_preferences` (`expense_<normalizedName>`).
- **Undo everywhere:** A custom `Overlay` toast with a 4-second progress bar lets you undo adds, deletes, day locks/reopens, recurring templates, and salary edits — restoring exact IDs, list positions, and totals.

---

## 🚀 Key Features

### ⚡ Fast Daily Expense Flow
- **15-day horizontal date strip** (last 14 days + today, preselected) with expense dots and closed-day lock indicators.
- **Live Indian Rupee (`₹`) formatting** (`en_IN` grouping, e.g., `₹1,24,500`) with validation (`> ₹0` up to `₹99,99,999`).
- **11 tactile categories** (`Food`, `Groceries`, `Travel`, `Shopping`, `Bills`, `Recharge`, `Rent`, `Health`, `Entertainment`, `Education`, `Other`) and **3 payment modes** (`Cash`, `UPI`, `Card`).
- **Recurring Quick Add:** Save templates (with presets for `Rent`, `Wi-Fi`, `Mobile recharge`, `Netflix`, `Gym`, `Spotify`), tap once to log with a flying-coin animation, and get a confirmation prompt if already added this month.

### 🔒 Close Day & Budget Guardrails
- **Close Day flow:** Extra confirmation for ₹0 days, summary bottom sheet showing day total, record count, and top category.
- **Read-only closed days:** Locked days disable edits and swipe-to-delete until explicitly reopened.
- **Dynamic SalaryCard:** Shows `Salary received? Add it` until salary is added, then tracks Salary, Spent, Balance, and a color-coded progress bar (**Indigo** → **Amber >75%** → **Rose >90%**) with celebratory confetti on first add.

### 📊 Home Analytics, Heatmap & Smart Insights
- **Interactive Category Donut (`fl_chart`):** Tap any slice to highlight it and inspect exact `₹` amount and `%` share in the center.
- **Daily Bar Chart (`fl_chart`):** Animated **7D / 30D** toggle with touch tooltips.
- **Custom Calendar Heatmap:** Built from scratch (Mon–Sun) with 5 indigo intensity levels relative to the month's peak day, animated month switching, closed-day lock dots, tap-to-inspect records, and long-press tooltips.
- **7-Rule Insights Carousel:** Automatically computes category month-over-month deltas, top category share, peak day, weekend vs. weekday averages, daily pace & salary run-out projection, close-day streaks, and positive savings trends.

### 🗂️ 3-Level Drill-Down History & PDF Export
- **Level 1 → 2 → 3:** Newest-first `Month Year` cards with year filter chips → `Hero` transition into month totals & day list → inline `AnimatedSize` expansion into itemised records with delete + undo.
- **PDF Statement Export:** Pick a constrained `From month` – `To month` range (only months with data), preview totals, and generate multi-page A4 PDFs with **Noto Sans** (full `₹` glyph support), summary tables, category bars, day-wise breakdowns, itemised records, and page numbers via `printing`.

### 🎉 Month-End Wrap-Up Story & Resilience
- **6-Page Story Wrap-Up:** Auto-triggers once when a month's salary is exhausted (`isMonthExhausted`) or manually from Home, featuring distinct gradients, tap left/right navigation, count-up rings, top 3 categories, peak day/weekday, daily pace, insights, and confetti if you saved money.
- **Storage Recovery Screen:** Detects corrupted local JSON on startup and offers safe recovery (`Clear damaged entries & continue` or full reset).

---

## 🎨 Design System

| Token | Value | Usage |
| :--- | :--- | :--- |
| **Background** | `#FFFFFF` | Clean white Material 3 scaffold |
| **Primary** | `#4F46E5` | Indigo brand, gradients, active nav & heatmap peaks |
| **Accent** | `#10B981` | Mint positive balances, undo confirmation & closed badges |
| **Warning** | `#F59E0B` | Amber >75% budget alert & lock banners |
| **Danger** | `#F43F5E` | Rose >90% budget alert, exhausted state & delete actions |
| **Typography** | `Poppins` | Loaded via `google_fonts` with `en_IN` `₹` grouping |
| **Layout** | `20 px` cards · `480 px` max width | Centered responsive layout across Mobile, Tablet & Web |

---

## 🧱 Project Architecture

```text
lib/
├── main.dart                     # App initialization, MultiProvider & named routes (/welcome, /shell, /recovery)
├── core/
│   ├── app_theme.dart            # Material 3 theme, color tokens & layout constants
│   ├── categories.dart           # ExpenseCategory enum (11 categories with icons & colors)
│   ├── formatters.dart           # en_IN ₹ formatting, live input formatter & date keys
│   └── haptics.dart              # Platform-safe haptic feedback helper
├── models/                       # Immutable JSON models (toJson, fromJson, copyWith)
│   ├── user_profile.dart         # Passwordless profile & name normalization
│   ├── expense.dart              # Expense entry + optional recurring templateId
│   ├── day_record.dart           # Daily expenses + closed lock flag
│   ├── month_income.dart         # Monthly salary + received date
│   ├── month_summary.dart        # Aggregated monthly metrics for History & PDF
│   ├── recurring_template.dart   # Quick-add template definition
│   ├── payment_mode.dart         # PaymentMode enum (cash, upi, card)
│   ├── insight.dart              # InsightType, InsightSeverity & Insight model
│   └── user_expense_data.dart    # Full per-user serialized snapshot
├── services/
│   ├── storage_service.dart      # SharedPreferences JSON persistence, debounced save & corruption tracking
│   ├── analytics_service.dart    # Pure Dart totals, breakdowns, heatmap levels, wrap-up & summaries
│   ├── insights_service.dart     # Pure Dart 7-rule insight engine (sorted by severity, max 5)
│   ├── pdf_export_service.dart   # Multi-page A4 PDF builder with Noto Sans ₹ support
│   └── toast_service.dart        # Overlay-based toast manager replacing active toasts
├── providers/
│   └── expense_provider.dart     # ChangeNotifier state, business rules & undo/restore operations
├── screens/
│   ├── welcome_screen.dart       # Animated gradient login & saved profile chips
│   ├── shell_screen.dart         # Responsive shell, IndexedStack, bottom nav & switch-user sheet
│   ├── home_tab.dart             # Analytics dashboard, charts, insights & heatmap
│   ├── add_expense_tab.dart      # Fast daily expense entry, date strip, quick add & day list
│   ├── history_tab.dart          # Level 1 monthly summaries + PDF export launcher
│   ├── month_detail_screen.dart  # Level 2 & 3 month drill-down & inline record expansion
│   ├── wrap_up_screen.dart       # 6-page full-screen story wrap-up
│   └── storage_recovery_screen.dart # Corrupted local storage recovery flow
└── widgets/                      # Reusable animated UI components (AppCard, SalaryCard, HeatmapCalendar, etc.)
```

---

## 🛠️ Tech Stack

| Package | Purpose |
| :--- | :--- |
| `provider` | `ChangeNotifier` state management |
| `shared_preferences` | Local per-profile JSON persistence |
| `intl` | `en_IN` currency digit grouping (`₹`) & date formatting |
| `google_fonts` | `Poppins` typography |
| `flutter_animate` | Staggered entrances & micro-animations |
| `fl_chart` | Interactive Category Donut & 7D/30D Daily Bar Charts |
| `pdf` & `printing` | Multi-page A4 PDF generation (Noto Sans `₹`) & sharing |
| `confetti` | Celebratory confetti on first salary & wrap-up savings |
| `uuid` | Unique IDs for expenses & recurring templates |

---

## 🧪 Getting Started

### Prerequisites
- Flutter SDK (`3.x` / Dart `>=3.3.0 <4.0.0`)
- Chrome (for Web) or Android Studio / Android SDK (for Android)

### Run & Test
```bash
git clone https://github.com/mkvamsi246-cmd/SpendWise.git
cd SpendWise
flutter pub get
flutter analyze
flutter test
```

### Run Live
```bash
# Web
flutter run -d chrome

# Android
flutter run
```

### Build Releases
```bash
# Android APK -> build/app/outputs/flutter-apk/app-release.apk
flutter build apk --release

# Android App Bundle -> build/app/outputs/bundle/release/app-release.aab
flutter build appbundle --release

# Web -> build/web/
flutter build web --release
```

---

<div align="center">

Built with ❤️ using Flutter & Material 3

</div>
