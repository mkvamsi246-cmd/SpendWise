import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/formatters.dart';
import '../models/day_record.dart';
import '../models/expense.dart';
import '../models/month_income.dart';
import '../models/month_summary.dart';
import 'analytics_service.dart';

/// Generates multi-page SpendWise PDF reports with Noto Sans for ₹ glyph support.
abstract final class PdfExportService {
  static const PdfColor _indigo = PdfColor.fromInt(0xFF4F46E5);
  static const PdfColor _mint = PdfColor.fromInt(0xFF10B981);
  static const PdfColor _rose = PdfColor.fromInt(0xFFF43F5E);
  static const PdfColor _slate900 = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _slate600 = PdfColor.fromInt(0xFF475569);
  static const PdfColor _slate200 = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _slate50 = PdfColor.fromInt(0xFFF8FAFC);

  /// Loads Noto Sans (supporting ₹ / U+20B9), falling back only if offline.
  static Future<({pw.Font base, pw.Font bold})> loadFonts() async {
    try {
      final pw.Font base = await PdfGoogleFonts.notoSansRegular();
      final pw.Font bold = await PdfGoogleFonts.notoSansBold();
      return (base: base, bold: bold);
    } catch (_) {
      return (base: pw.Font.helvetica(), bold: pw.Font.helveticaBold());
    }
  }

  /// Builds a PDF report covering `[fromMonthKey, toMonthKey]` inclusive.
  static Future<Uint8List> buildPdf({
    required String userName,
    required String fromMonthKey,
    required String toMonthKey,
    required Map<String, DayRecord> daysMap,
    required Map<String, MonthIncome> monthsMap,
    DateTime? generatedAt,
    pw.Font? regularFont,
    pw.Font? boldFont,
  }) async {
    final ({pw.Font base, pw.Font bold}) fonts =
        (regularFont != null && boldFont != null)
            ? (base: regularFont, bold: boldFont)
            : await loadFonts();

    final List<MonthSummary> allSummaries = AnalyticsService.buildMonthSummaries(
      daysMap,
      monthsMap,
    );

    final List<MonthSummary> selectedMonths = allSummaries
        .where(
          (MonthSummary s) =>
              s.monthKey.compareTo(fromMonthKey) >= 0 &&
              s.monthKey.compareTo(toMonthKey) <= 0,
        )
        .toList()
      ..sort((MonthSummary a, MonthSummary b) => a.monthKey.compareTo(b.monthKey));

    double totalSpent = 0.0;
    double totalReceived = 0.0;
    final Map<String, DayRecord> filteredDays = <String, DayRecord>{};

    for (final MonthSummary m in selectedMonths) {
      totalSpent += m.spent;
      totalReceived += m.salary ?? 0.0;
      for (final DayRecord d in m.days) {
        filteredDays[d.dateKey] = d;
      }
    }

    final double totalBalance = totalReceived - totalSpent;
    final List<CategoryBreakdown> categoryRows =
        AnalyticsService.categoryBreakdown(filteredDays);

    final DateTime timestamp = generatedAt ?? DateTime.now();
    final String rangeLabel =
        fromMonthKey == toMonthKey
            ? Formatters.monthLabelFromKey(fromMonthKey)
            : '${Formatters.monthLabelFromKey(fromMonthKey)} – ${Formatters.monthLabelFromKey(toMonthKey)}';

    final pw.Document doc = pw.Document(
      theme: pw.ThemeData.withFont(base: fonts.base, bold: fonts.bold),
      title: 'SpendWise Statement ($rangeLabel)',
      author: userName,
    );

    // Build month widgets asynchronously with periodic event-loop yields for large data.
    final List<pw.Widget> monthSections = <pw.Widget>[];
    for (int i = 0; i < selectedMonths.length; i++) {
      monthSections.addAll(_buildMonthSection(selectedMonths[i]));
      if (i % 2 == 1) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (pw.Context ctx) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: _slate200)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: <pw.Widget>[
                pw.Text(
                  'SpendWise • $userName',
                  style: const pw.TextStyle(fontSize: 9, color: _slate600),
                ),
                pw.Text(
                  'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                  style: const pw.TextStyle(fontSize: 9, color: _slate600),
                ),
              ],
            ),
          );
        },
        build: (pw.Context ctx) {
          return <pw.Widget>[
            // Cover banner
            pw.Container(
              padding: const pw.EdgeInsets.all(20),
              decoration: pw.BoxDecoration(
                color: _indigo,
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  pw.Text(
                    'SpendWise Expense Report',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'Profile: $userName',
                    style: const pw.TextStyle(
                      fontSize: 12,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.Text(
                    'Period: $rangeLabel',
                    style: const pw.TextStyle(
                      fontSize: 12,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.Text(
                    'Generated: ${Formatters.dayMonthYear(timestamp)}',
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.white,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),

            // Summary table
            pw.Text(
              'Summary',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: _slate900,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Table(
              border: pw.TableBorder.all(color: _slate200),
              children: <pw.TableRow>[
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _slate50),
                  children: <pw.Widget>[
                    _cellHeader('Received'),
                    _cellHeader('Spent'),
                    _cellHeader('Balance'),
                  ],
                ),
                pw.TableRow(
                  children: <pw.Widget>[
                    _cellValue(
                      Formatters.currency(totalReceived),
                      color: _mint,
                      bold: true,
                    ),
                    _cellValue(
                      Formatters.currency(totalSpent),
                      color: _slate900,
                      bold: true,
                    ),
                    _cellValue(
                      Formatters.currency(totalBalance),
                      color: totalBalance >= 0 ? _mint : _rose,
                      bold: true,
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 18),

            // Category table with percentages & simple bars
            pw.Text(
              'Category Breakdown',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: _slate900,
              ),
            ),
            pw.SizedBox(height: 8),
            if (categoryRows.isEmpty)
              pw.Text(
                'No expenses in the selected period.',
                style: const pw.TextStyle(fontSize: 11, color: _slate600),
              )
            else
              pw.Table(
                border: pw.TableBorder.all(color: _slate200),
                columnWidths: <int, pw.TableColumnWidth>{
                  0: const pw.FlexColumnWidth(2.2),
                  1: const pw.FlexColumnWidth(1.5),
                  2: const pw.FlexColumnWidth(0.9),
                  3: const pw.FlexColumnWidth(2.2),
                },
                children: <pw.TableRow>[
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: _slate50),
                    children: <pw.Widget>[
                      _cellHeader('Category'),
                      _cellHeader('Amount'),
                      _cellHeader('Share'),
                      _cellHeader('Visual'),
                    ],
                  ),
                  ...categoryRows.map((CategoryBreakdown row) {
                    final int pct = (row.percent * 100).round();
                    final double barWidth = (row.percent * 110).clamp(4.0, 110.0);
                    return pw.TableRow(
                      children: <pw.Widget>[
                        _cellValue(row.category.label),
                        _cellValue(Formatters.currency(row.amount)),
                        _cellValue('$pct%'),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Container(
                            height: 8,
                            width: 110,
                            color: _slate50,
                            alignment: pw.Alignment.centerLeft,
                            child: pw.Container(
                              height: 8,
                              width: barWidth,
                              color: _indigo,
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            pw.SizedBox(height: 18),

            // Per-month sections
            ...monthSections,
          ];
        },
      ),
    );

    return doc.save();
  }

  static List<pw.Widget> _buildMonthSection(MonthSummary summary) {
    final String monthTitle = Formatters.monthLabelFromKey(summary.monthKey);
    final List<DayRecord> sortedDays = List<DayRecord>.from(summary.days)
      ..sort((DayRecord a, DayRecord b) => a.dateKey.compareTo(b.dateKey));

    final List<pw.Widget> widgets = <pw.Widget>[
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: pw.BoxDecoration(
          color: _slate50,
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: _slate200),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(
              monthTitle,
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: _indigo,
              ),
            ),
            pw.Text(
              'Spent: ${Formatters.currency(summary.spent)}  |  Received: ${summary.salary != null ? Formatters.currency(summary.salary!) : 'Not added'}',
              style: const pw.TextStyle(fontSize: 10, color: _slate600),
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 8),
    ];

    if (sortedDays.isEmpty) {
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 14),
          child: pw.Text(
            'No daily expense records in $monthTitle.',
            style: const pw.TextStyle(fontSize: 10, color: _slate600),
          ),
        ),
      );
      return widgets;
    }

    // Day-wise summary table
    widgets.add(
      pw.Table(
        border: pw.TableBorder.all(color: _slate200),
        columnWidths: <int, pw.TableColumnWidth>{
          0: const pw.FlexColumnWidth(1.5),
          1: const pw.FlexColumnWidth(1.4),
          2: const pw.FlexColumnWidth(1.0),
          3: const pw.FlexColumnWidth(1.4),
        },
        children: <pw.TableRow>[
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _slate50),
            children: <pw.Widget>[
              _cellHeader('Date'),
              _cellHeader('Day'),
              _cellHeader('Records'),
              _cellHeader('Total'),
            ],
          ),
          ...sortedDays.map((DayRecord day) {
            final DateTime? parsed = Formatters.parseDayKey(day.dateKey);
            final String dateStr =
                parsed != null ? Formatters.dayMonthYear(parsed) : day.dateKey;
            final String weekday =
                parsed != null ? Formatters.dayName(parsed) : '-';
            return pw.TableRow(
              children: <pw.Widget>[
                _cellValue(dateStr),
                _cellValue(weekday),
                _cellValue('${day.expenses.length}'),
                _cellValue(Formatters.currency(day.totalSpent), bold: true),
              ],
            );
          }),
        ],
      ),
    );
    widgets.add(pw.SizedBox(height: 10));

    // Itemised records table
    final List<pw.TableRow> itemRows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _slate50),
        children: <pw.Widget>[
          _cellHeader('Date'),
          _cellHeader('Category'),
          _cellHeader('Mode'),
          _cellHeader('Time'),
          _cellHeader('Amount'),
        ],
      ),
    ];

    for (final DayRecord day in sortedDays) {
      final DateTime? parsed = Formatters.parseDayKey(day.dateKey);
      final String dateStr =
          parsed != null ? Formatters.dayMonthYear(parsed) : day.dateKey;
      for (final Expense e in day.expenses) {
        itemRows.add(
          pw.TableRow(
            children: <pw.Widget>[
              _cellValue(dateStr),
              _cellValue(e.category.label),
              _cellValue(e.mode.label),
              _cellValue(Formatters.time(e.time)),
              _cellValue(Formatters.currency(e.amount)),
            ],
          ),
        );
      }
    }

    if (itemRows.length > 1) {
      widgets.add(
        pw.Table(
          border: pw.TableBorder.all(color: _slate200),
          children: itemRows,
        ),
      );
    }

    widgets.add(pw.SizedBox(height: 16));
    return widgets;
  }

  static pw.Widget _cellHeader(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 9.5,
          fontWeight: pw.FontWeight.bold,
          color: _slate900,
        ),
      ),
    );
  }

  static pw.Widget _cellValue(
    String text, {
    PdfColor color = _slate900,
    bool bold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 9.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color,
        ),
      ),
    );
  }
}
