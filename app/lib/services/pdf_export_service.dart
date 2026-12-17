import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../domain/models.dart';
import 'nutrition_coordinator.dart';

class PdfExportService {
  static const _greenDark = PdfColor.fromInt(0xFF1F4D2C);
  static const _greenLight = PdfColor.fromInt(0xFFEAF3EC);
  static const _greenMid = PdfColor.fromInt(0xFF3E7C4E);
  static const _amber = PdfColor.fromInt(0xFFD97706);
  static const _blue = PdfColor.fromInt(0xFF2563EB);
  static const _border = PdfColor.fromInt(0xFFD1D9D3);
  static const _rowAlt = PdfColor.fromInt(0xFFF6F8F6);
  static const _muted = PdfColor.fromInt(0xFF5A655D);

  /// Remplace les caractères Unicode absents de Helvetica Type 1 (évite les cases ☑).
  static String _pdfSafe(String s) {
    return s
        .replaceAll('œ', 'oe')
        .replaceAll('Œ', 'OE')
        .replaceAll('æ', 'ae')
        .replaceAll('Æ', 'AE')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('•', '-')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('…', '...')
        .replaceAll('€', 'EUR')
        .replaceAll('\u00A0', ' ')
        .replaceAll('\u202F', ' ')
        .replaceAll(RegExp(r'[^\x20-\x7E\xA0-\xFF]'), '');
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static Future<void> exportDietitianReport({
    required NutritionCoordinator coordinator,
    required DateTime start,
    required DateTime end,
  }) async {
    await initializeDateFormatting('fr_FR', null);

    final logs = await coordinator.db.listLogsInRange(start, end);
    final dfShort = DateFormat('dd/MM/yyyy', 'fr_FR');
    final dfDayTitle = DateFormat('EEEE d MMMM yyyy', 'fr_FR');
    final tf = DateFormat('HH:mm', 'fr_FR');
    final generatedAt = DateFormat('dd/MM/yyyy à HH:mm', 'fr_FR').format(DateTime.now());

    // Regroupement chronologique par jour
    final Map<String, List<ConsumptionLog>> byDay = {};
    final Map<String, String> dayTitles = {};
    for (final l in logs) {
      final key = dfShort.format(l.consumedAt);
      byDay.putIfAbsent(key, () => []).add(l);
      dayTitles.putIfAbsent(key, () => _capitalize(dfDayTitle.format(l.consumedAt)));
    }

    // Préchargement des recettes liées pour afficher leur composition
    final Map<String, Recipe> recipeCache = {};
    for (final l in logs) {
      if (l.recipeId != null && !recipeCache.containsKey(l.recipeId)) {
        final r = await coordinator.db.getRecipeById(l.recipeId!);
        if (r != null) recipeCache[l.recipeId!] = r;
      }
    }

    // Totaux période et moyennes quotidiennes
    Macros periodTotal = const Macros();
    for (final l in logs) {
      periodTotal = periodTotal.add(l.macros);
    }
    final activeDays = byDay.isEmpty ? 1 : byDay.length;
    final dailyAvg = periodTotal.scale(1.0 / activeDays);

    final pKcal = dailyAvg.proteins * 4;
    final cKcal = dailyAvg.carbs * 4;
    final fKcal = dailyAvg.fats * 9;
    final sumMacroKcal = pKcal + cKcal + fKcal;
    final pPct = sumMacroKcal > 0 ? (pKcal / sumMacroKcal * 100) : 0.0;
    final cPct = sumMacroKcal > 0 ? (cKcal / sumMacroKcal * 100) : 0.0;
    final fPct = sumMacroKcal > 0 ? (fKcal / sumMacroKcal * 100) : 0.0;

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
        italic: pw.Font.helveticaOblique(),
      ),
    );

    final colWidths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(36),  // Heure
      1: const pw.FlexColumnWidth(1),    // Aliment / Plat
      2: const pw.FixedColumnWidth(40),  // Poids
      3: const pw.FixedColumnWidth(38),  // Kcal
      4: const pw.FixedColumnWidth(38),  // Prot
      5: const pw.FixedColumnWidth(54),  // Gluc (suc.)
      6: const pw.FixedColumnWidth(54),  // Lip (sat.)
      7: const pw.FixedColumnWidth(34),  // Fib
      8: const pw.FixedColumnWidth(36),  // Sel
    };

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 30),
        header: (ctx) {
          if (ctx.pageNumber == 1) return pw.SizedBox();
          return pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 10),
            padding: const pw.EdgeInsets.only(bottom: 4),
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: _border, width: 0.7)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  _pdfSafe('Nutri Precision - Suivi Diététique'),
                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _greenDark),
                ),
                pw.Text(
                  _pdfSafe('Période : ${dfShort.format(start)} au ${dfShort.format(end)}'),
                  style: const pw.TextStyle(fontSize: 8, color: _muted),
                ),
              ],
            ),
          );
        },
        footer: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 8),
          padding: const pw.EdgeInsets.only(top: 4),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _border, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                _pdfSafe('Généré par Nutri Precision le $generatedAt'),
                style: const pw.TextStyle(fontSize: 7.5, color: _muted),
              ),
              pw.Text(
                'Page ${ctx.pageNumber} / ${ctx.pagesCount}',
                style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: _muted),
              ),
            ],
          ),
        ),
        build: (ctx) {
          final widgets = <pw.Widget>[
            // Bandeau titre
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: const pw.BoxDecoration(
                color: _greenDark,
                borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        _pdfSafe('Journal Nutritionnel'),
                        style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        _pdfSafe('Rapport détaillé pour suivi diététique'),
                        style: const pw.TextStyle(fontSize: 9.5, color: PdfColor.fromInt(0xFFD5E6D9)),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        _pdfSafe('Du ${dfShort.format(start)} au ${dfShort.format(end)}'),
                        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        _pdfSafe('${byDay.length} jour(s) saisi(s)  |  ${logs.length} prise(s)'),
                        style: const pw.TextStyle(fontSize: 8.5, color: PdfColor.fromInt(0xFFD5E6D9)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
          ];

          if (logs.isEmpty) {
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.all(20),
                decoration: pw.BoxDecoration(
                  color: _rowAlt,
                  border: pw.Border.all(color: _border),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Text(
                  _pdfSafe('Aucune prise enregistrée sur la période sélectionnée.'),
                  style: const pw.TextStyle(fontSize: 10, color: _muted),
                ),
              ),
            );
            return widgets;
          }

          // Cartes KPI (moyenne journalière)
          widgets.add(
            pw.Row(
              children: [
                _kpiCard('Moy. Énergie / jour', '${dailyAvg.kcal.toStringAsFixed(0)} kcal', 'Total : ${periodTotal.kcal.toStringAsFixed(0)} kcal', _greenDark),
                pw.SizedBox(width: 8),
                _kpiCard('Protéines / jour', '${dailyAvg.proteins.toStringAsFixed(1)} g', '${pPct.toStringAsFixed(0)} % de l\'énergie', _greenMid),
                pw.SizedBox(width: 8),
                _kpiCard('Glucides / jour', '${dailyAvg.carbs.toStringAsFixed(1)} g', 'dont ${dailyAvg.sugars.toStringAsFixed(1)} g sucres (${cPct.toStringAsFixed(0)} %)', _amber),
                pw.SizedBox(width: 8),
                _kpiCard('Lipides / jour', '${dailyAvg.fats.toStringAsFixed(1)} g', 'dont ${dailyAvg.saturatedFats.toStringAsFixed(1)} g sat. (${fPct.toStringAsFixed(0)} %)', _blue),
              ],
            ),
          );
          widgets.add(pw.SizedBox(height: 6));
          widgets.add(
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: pw.BoxDecoration(
                color: _greenLight,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
                border: pw.Border.all(color: _border, width: 0.6),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        _pdfSafe('Répartition énergétique moyenne (P / G / L)'),
                        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _greenDark),
                      ),
                      pw.Text(
                        _pdfSafe('Fibres moy. : ${dailyAvg.fibers.toStringAsFixed(1)} g/j   |   Sel moy. : ${dailyAvg.salt.toStringAsFixed(2)} g/j'),
                        style: const pw.TextStyle(fontSize: 8, color: _muted),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  if (sumMacroKcal > 0)
                    pw.ClipRRect(
                      horizontalRadius: 3,
                      verticalRadius: 3,
                      child: pw.SizedBox(
                        height: 8,
                        child: pw.Row(
                          children: [
                            if (pPct > 0) pw.Expanded(flex: (pPct * 10).round().clamp(1, 1000), child: pw.Container(color: _greenMid)),
                            if (cPct > 0) pw.Expanded(flex: (cPct * 10).round().clamp(1, 1000), child: pw.Container(color: _amber)),
                            if (fPct > 0) pw.Expanded(flex: (fPct * 10).round().clamp(1, 1000), child: pw.Container(color: _blue)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );

          // Tableau récapitulatif multi-jours (si > 1 jour)
          if (byDay.length > 1) {
            widgets.add(pw.SizedBox(height: 14));
            widgets.add(
              pw.Text(
                _pdfSafe('Synthèse journalière comparée'),
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _greenDark),
              ),
            );
            widgets.add(pw.SizedBox(height: 4));

            final summaryRows = <pw.TableRow>[
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _greenDark),
                children: [
                  _hCell('Date', align: pw.TextAlign.left),
                  _hCell('Prises'),
                  _hCell('Kcal'),
                  _hCell('Prot. (g)'),
                  _hCell('Gluc. (g)'),
                  _hCell('Sucres (g)'),
                  _hCell('Lip. (g)'),
                  _hCell('Sat. (g)'),
                  _hCell('Fib. (g)'),
                  _hCell('Sel (g)'),
                ],
              ),
            ];
            int idx = 0;
            for (final entry in byDay.entries) {
              Macros dt = const Macros();
              for (final l in entry.value) {
                dt = dt.add(l.macros);
              }
              summaryRows.add(
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: idx.isOdd ? _rowAlt : PdfColors.white),
                  children: [
                    _dCell(entry.key, align: pw.TextAlign.left, bold: true),
                    _dCell('${entry.value.length}'),
                    _dCell(dt.kcal.toStringAsFixed(0), bold: true),
                    _dCell(dt.proteins.toStringAsFixed(1)),
                    _dCell(dt.carbs.toStringAsFixed(1)),
                    _dCell(dt.sugars.toStringAsFixed(1)),
                    _dCell(dt.fats.toStringAsFixed(1)),
                    _dCell(dt.saturatedFats.toStringAsFixed(1)),
                    _dCell(dt.fibers.toStringAsFixed(1)),
                    _dCell(dt.salt.toStringAsFixed(2)),
                  ],
                ),
              );
              idx++;
            }
            summaryRows.add(
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _greenLight),
                children: [
                  _dCell('Moy. / jour', align: pw.TextAlign.left, bold: true),
                  _dCell((logs.length / activeDays).toStringAsFixed(1), bold: true),
                  _dCell(dailyAvg.kcal.toStringAsFixed(0), bold: true),
                  _dCell(dailyAvg.proteins.toStringAsFixed(1), bold: true),
                  _dCell(dailyAvg.carbs.toStringAsFixed(1), bold: true),
                  _dCell(dailyAvg.sugars.toStringAsFixed(1), bold: true),
                  _dCell(dailyAvg.fats.toStringAsFixed(1), bold: true),
                  _dCell(dailyAvg.saturatedFats.toStringAsFixed(1), bold: true),
                  _dCell(dailyAvg.fibers.toStringAsFixed(1), bold: true),
                  _dCell(dailyAvg.salt.toStringAsFixed(2), bold: true),
                ],
              ),
            );
            widgets.add(
              pw.Table(
                border: pw.TableBorder.all(color: _border, width: 0.5),
                children: summaryRows,
              ),
            );
          }

          // Détail chronologique par journée
          widgets.add(pw.SizedBox(height: 16));
          widgets.add(
            pw.Text(
              _pdfSafe('Détail chronologique des prises'),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _greenDark),
            ),
          );

          for (final entry in byDay.entries) {
            Macros dayTotal = const Macros();
            for (final l in entry.value) {
              dayTotal = dayTotal.add(l.macros);
            }

            widgets.add(pw.SizedBox(height: 10));
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: const pw.BoxDecoration(
                  color: _greenDark,
                  borderRadius: pw.BorderRadius.only(
                    topLeft: pw.Radius.circular(5),
                    topRight: pw.Radius.circular(5),
                  ),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      _pdfSafe(dayTitles[entry.key] ?? entry.key),
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                    ),
                    pw.Text(
                      _pdfSafe('${entry.value.length} prise(s)  |  ${dayTotal.kcal.toStringAsFixed(0)} kcal'),
                      style: const pw.TextStyle(fontSize: 8.5, color: PdfColor.fromInt(0xFFD5E6D9)),
                    ),
                  ],
                ),
              ),
            );

            final rows = <pw.TableRow>[
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _greenLight),
                children: [
                  _hCell('Heure', darkText: true),
                  _hCell('Aliment / Plat', align: pw.TextAlign.left, darkText: true),
                  _hCell('Poids', darkText: true),
                  _hCell('Kcal', darkText: true),
                  _hCell('Prot.', darkText: true),
                  _hCell('Gluc. (suc.)', darkText: true),
                  _hCell('Lip. (sat.)', darkText: true),
                  _hCell('Fib.', darkText: true),
                  _hCell('Sel', darkText: true),
                ],
              ),
            ];

            for (int i = 0; i < entry.value.length; i++) {
              final l = entry.value[i];
              final m = l.macros;
              final recipe = l.recipeId != null ? recipeCache[l.recipeId] : null;
              final bg = i.isOdd ? _rowAlt : PdfColors.white;

              String? composition;
              if (recipe != null && recipe.ingredients.isNotEmpty) {
                composition = recipe.ingredients.map((ing) {
                  final name = ing.product?.name ?? ing.rawLabel.replaceFirst(RegExp(r'^\s*\d+(?:[.,]\d+)?\s*\S*\s*'), '');
                  return '${name.trim()} (${ing.rawWeightGrams.round()} g)';
                }).join(', ');
              }

              rows.add(
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: bg),
                  children: [
                    _dCell(tf.format(l.consumedAt), bold: true),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            _pdfSafe(l.label),
                            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                          ),
                          if (composition != null && composition.isNotEmpty) ...[
                            pw.SizedBox(height: 1.5),
                            pw.Text(
                              _pdfSafe('Base recette : $composition'),
                              style: pw.TextStyle(fontSize: 6.8, fontStyle: pw.FontStyle.italic, color: _muted),
                            ),
                          ],
                        ],
                      ),
                    ),
                    _dCell('${l.consumedWeightGrams.toStringAsFixed(0)} g'),
                    _dCell(m.kcal.toStringAsFixed(0), bold: true),
                    _dCell('${m.proteins.toStringAsFixed(1)} g'),
                    _dCell('${m.carbs.toStringAsFixed(1)} (${m.sugars.toStringAsFixed(1)})'),
                    _dCell('${m.fats.toStringAsFixed(1)} (${m.saturatedFats.toStringAsFixed(1)})'),
                    _dCell('${m.fibers.toStringAsFixed(1)} g'),
                    _dCell('${m.salt.toStringAsFixed(2)} g'),
                  ],
                ),
              );
            }

            // Ligne total du jour
            rows.add(
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _greenLight),
                children: [
                  _dCell('', bold: true),
                  _dCell('TOTAL JOURNÉE', align: pw.TextAlign.left, bold: true),
                  _dCell('—', bold: true),
                  _dCell(dayTotal.kcal.toStringAsFixed(0), bold: true),
                  _dCell('${dayTotal.proteins.toStringAsFixed(1)} g', bold: true),
                  _dCell('${dayTotal.carbs.toStringAsFixed(1)} (${dayTotal.sugars.toStringAsFixed(1)})', bold: true),
                  _dCell('${dayTotal.fats.toStringAsFixed(1)} (${dayTotal.saturatedFats.toStringAsFixed(1)})', bold: true),
                  _dCell('${dayTotal.fibers.toStringAsFixed(1)} g', bold: true),
                  _dCell('${dayTotal.salt.toStringAsFixed(2)} g', bold: true),
                ],
              ),
            );

            widgets.add(
              pw.Table(
                columnWidths: colWidths,
                border: pw.TableBorder.all(color: _border, width: 0.5),
                defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
                children: rows,
              ),
            );
          }

          return widgets;
        },
      ),
    );

    final filename =
        'journal_nutrition_${DateFormat('yyyyMMdd').format(start)}_${DateFormat('yyyyMMdd').format(end)}.pdf';
    await Printing.sharePdf(bytes: await doc.save(), filename: filename);
  }

  static pw.Widget _kpiCard(String title, String value, String subtitle, PdfColor accent) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
          border: pw.Border(
            top: pw.BorderSide(color: accent, width: 2.5),
            left: const pw.BorderSide(color: _border, width: 0.5),
            right: const pw.BorderSide(color: _border, width: 0.5),
            bottom: const pw.BorderSide(color: _border, width: 0.5),
          ),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(_pdfSafe(title), style: const pw.TextStyle(fontSize: 7, color: _muted)),
            pw.SizedBox(height: 3),
            pw.Text(_pdfSafe(value), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: accent)),
            pw.SizedBox(height: 1.5),
            pw.Text(_pdfSafe(subtitle), style: const pw.TextStyle(fontSize: 6.5, color: _muted)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _hCell(String text, {pw.TextAlign align = pw.TextAlign.center, bool darkText = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: pw.Text(
        _pdfSafe(text),
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 7.2,
          fontWeight: pw.FontWeight.bold,
          color: darkText ? _greenDark : PdfColors.white,
        ),
      ),
    );
  }

  static pw.Widget _dCell(String text, {pw.TextAlign align = pw.TextAlign.center, bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: pw.Text(
        _pdfSafe(text),
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 7.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: PdfColors.black,
        ),
      ),
    );
  }
}
