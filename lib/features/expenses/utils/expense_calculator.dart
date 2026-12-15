import 'package:expense_tracker/features/expenses/models/expense_category.dart';
import 'package:expense_tracker/features/currency/models/expense_currency.dart';
import 'package:expense_tracker/features/expenses/models/expense_model.dart';

/// FILE: expense_calculator.dart
/// DESCRIZIONE: Classe di utilità (Helper) contenente metodi statici puri per l'elaborazione dei dati.
/// Gestisce il calcolo dei totali, l'aggregazione temporale (giornaliera/mensile) e l'ordinamento,
/// supportando la normalizzazione multi-valuta tramite una valuta target.

class ExpenseCalculator {
  // --- CALCOLO TOTALI TEMPORALI ---
  // Metodi per sommare le spese in intervalli specifici (Oggi, Settimana, Mese, Anno).
  // Richiedono [targetCurrency] per normalizzare le spese (che potrebbero essere in valute diverse)
  // in un unico valore comparabile prima della somma.

  static double totalExpenseToday(
    List<ExpenseModel> expenses,
    ExpenseCurrency targetCurrency,
  ) {
    final currentDate = DateTime.now();
    final startOfDay = DateTime(
      currentDate.year,
      currentDate.month,
      currentDate.day,
    );

    return expenses
        .where((expense) => !expense.createdOn.isBefore(startOfDay))
        .fold(0.0, (acc, expense) => acc + expense.getValueIn(targetCurrency));
  }

  static double totalExpenseWeek(
    List<ExpenseModel> expenses,
    ExpenseCurrency targetCurrency,
  ) {
    final currentDate = DateTime.now();
    final startOfWeek = currentDate.subtract(
      Duration(days: currentDate.weekday - 1),
    );
    final startOfWeekMidnight = DateTime(
      startOfWeek.year,
      startOfWeek.month,
      startOfWeek.day,
    );

    return expenses
        .where((expense) => !expense.createdOn.isBefore(startOfWeekMidnight))
        .fold(0.0, (acc, expense) => acc + expense.getValueIn(targetCurrency));
  }

  static double totalExpenseMonth(
    List<ExpenseModel> expenses,
    ExpenseCurrency targetCurrency,
  ) {
    final currentDate = DateTime.now();
    final startOfMonth = DateTime(currentDate.year, currentDate.month, 1);

    return expenses
        .where((expense) => !expense.createdOn.isBefore(startOfMonth))
        .fold(0.0, (acc, expense) => acc + expense.getValueIn(targetCurrency));
  }

  static double totalExpenseYear(
    List<ExpenseModel> expenses,
    ExpenseCurrency targetCurrency,
  ) {
    final currentDate = DateTime.now();
    final startOfYear = DateTime(currentDate.year, 1, 1);

    return expenses
        .where((expense) => !expense.createdOn.isBefore(startOfYear))
        .fold(0.0, (acc, expense) => acc + expense.getValueIn(targetCurrency));
  }

  // --- AGGREGAZIONE DATI ---
  // Metodi per raggruppare le spese e calcolarne i totali parziali.
  // Utili per grafici o liste riepilogative. Anche qui i valori sono convertiti
  // nella valuta target per garantire coerenza nei totali raggruppati.

  // Raggruppa per mese (formato chiave "YYYY-MM").
  static Map<String, double> expensesByMonth(
    List<ExpenseModel> expenses,
    ExpenseCurrency targetCurrency,
  ) {
    final Map<String, double> grouped = {};

    for (var expense in expenses) {
      final date = expense.createdOn;
      final key = "${date.year}-${date.month.toString().padLeft(2, '0')}";

      double convertedValue = expense.getValueIn(targetCurrency);
      grouped[key] = (grouped[key] ?? 0) + convertedValue;
    }

    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return {for (var k in sortedKeys) k: grouped[k]!};
  }

  // Raggruppa per giorno specifico all'interno di un mese/anno dato (formato chiave "DD/MM/YYYY").
  static Map<String, double> expensesByDay(
    List<ExpenseModel> expenses,
    int year,
    int month,
    ExpenseCurrency targetCurrency,
  ) {
    final Map<String, double> grouped = {};

    for (var expense in expenses) {
      final date = expense.createdOn;
      if (date.year == year && date.month == month) {
        final key =
            "${date.day.toString().padLeft(2, '0')}/"
            "${date.month.toString().padLeft(2, '0')}/"
            "${date.year}";

        double convertedValue = expense.getValueIn(targetCurrency);
        grouped[key] = (grouped[key] ?? 0) + convertedValue;
      }
    }

    final sortedKeys = grouped.keys.toList()
      ..sort((a, b) {
        final da = DateTime.parse(a.split('/').reversed.join('-'));
        final db = DateTime.parse(b.split('/').reversed.join('-'));
        return db.compareTo(da);
      });

    return {for (var k in sortedKeys) k: grouped[k]!};
  }

  // Raggruppa per categoria filtrando per anno specifico.
  // Restituisce una mappa ExpenseCategory -> totale convertito nella valuta target.
  static Map<ExpenseCategory, double> expensesByCategoryForYear(
    List<ExpenseModel> expenses,
    String year,
    ExpenseCurrency targetCurrency,
  ) {
    final Map<ExpenseCategory, double> grouped = {};

    for (var expense in expenses) {
      if (expense.createdOn.year.toString() != year) continue;

      final converted = expense.getValueIn(targetCurrency);
      grouped[expense.category] = (grouped[expense.category] ?? 0) + converted;
    }

    return grouped;
  }

  // --- FILTRAGGIO SPECIFICO ---
  // Restituisce la lista completa di oggetti ExpenseModel per un giorno specifico.
  // Non effettua conversione valuta: restituisce i dati grezzi poiché la View necessita
  // degli oggetti completi per il rendering.
  // La conversione valuta per il calcolo del totale giornaliero è delegata alla View
  // tramite expense.getValueIn(expenseProvider.appCurrency).
  static List<ExpenseModel> expensesOfDay(
    List<ExpenseModel> expenses,
    int year,
    int month,
    int day,
  ) {
    final list = expenses.where((expense) {
      final date = expense.createdOn;
      return date.year == year && date.month == month && date.day == day;
    }).toList();

    list.sort((a, b) => b.createdOn.compareTo(a.createdOn));
    return list;
  }

  // --- ORDINAMENTO ---
  // Ordina la lista in-place. Se il criterio riguarda l'importo ("amount"),
  // è possibile passare [targetCurrency] per ordinare in base al valore reale convertito
  // (potere d'acquisto) invece che al semplice valore numerico.
  static void sortInPlace(
    List<ExpenseModel> expenses,
    String criteria, {
    ExpenseCurrency? targetCurrency,
  }) {
    switch (criteria) {
      case "date_desc":
        expenses.sort((a, b) => b.createdOn.compareTo(a.createdOn));
        break;
      case "date_asc":
        expenses.sort((a, b) => a.createdOn.compareTo(b.createdOn));
        break;
      case "amount_desc":
        if (targetCurrency != null) {
          expenses.sort(
            (a, b) => b
                .getValueIn(targetCurrency)
                .compareTo(a.getValueIn(targetCurrency)),
          );
        } else {
          expenses.sort((a, b) => b.value.compareTo(a.value));
        }
        break;
      case "amount_asc":
        if (targetCurrency != null) {
          expenses.sort(
            (a, b) => a
                .getValueIn(targetCurrency)
                .compareTo(b.getValueIn(targetCurrency)),
          );
        } else {
          expenses.sort((a, b) => a.value.compareTo(b.value));
        }
        break;
    }
  }

  /// Filtra le spese la cui descrizione contiene la query di ricerca
  /// (case-insensitive). Centralizza la logica usata sia da HomePage
  /// (per select-all/count) sia da HomeContentList (per il rendering).
  static List<ExpenseModel> filterByQuery(
    List<ExpenseModel> expenses,
    String query,
  ) {
    final q = query.toLowerCase();
    return expenses
        .where((e) => (e.description ?? "").toLowerCase().contains(q))
        .toList();
  }
}
