import 'package:expense_tracker/features/currency/di/currency_providers.dart';
import 'package:expense_tracker/features/currency/models/expense_currency.dart';
import 'package:expense_tracker/features/expenses/models/expense_category.dart';
import 'package:expense_tracker/features/expenses/models/expense_model.dart';
import 'package:expense_tracker/features/expenses/notifiers/expense_notifier.dart';
import 'package:expense_tracker/features/expenses/notifiers/multi_select_notifier.dart';
import 'package:expense_tracker/features/expenses/repositories/firebase_repository.dart';
import 'package:expense_tracker/features/expenses/services/expense_service.dart';
import 'package:expense_tracker/features/expenses/utils/expense_calculator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// --- REPOSITORY E SERVICE ---

/// Fornisce l'istanza del repository Firebase per le operazioni CRUD sulle spese.
final firebaseRepositoryProvider = Provider<FirebaseRepository>((ref) {
  return FirebaseRepository();
});

/// Servizio per la manipolazione, calcolo dei totali e sincronizzazione delle spese con Firestore.
final expenseServiceProvider = Provider<ExpenseService>((ref) {
  final currencyService = ref.watch(currencyServiceProvider);
  final repository = ref.watch(firebaseRepositoryProvider);
  return ExpenseService(
    currencyService: currencyService,
    firebaseRepository: repository,
  );
});

// --- NOTIFIER ---

final expenseNotifierProvider =
    AsyncNotifierProvider<ExpenseNotifier, ExpenseState>(
      () => ExpenseNotifier(),
    );

final multiSelectNotifierProvider =
    NotifierProvider<MultiSelectNotifier, MultiSelectState>(
      () => MultiSelectNotifier(),
    );

// --- PROVIDER DERIVATI ---
// Provider in sola lettura che derivano dati filtrati o aggregati da expenseNotifierProvider
// per alimentare grafici e statistiche, senza duplicare la logica nei widget.
// Tutti usano select su (expenses, appCurrency) invece di watchare l'intero ExpenseState.

/// Calcola il totale delle spese raggruppate per mese nella valuta corrente dell'app.
final expensesByMonthProvider = Provider<Map<String, double>>((ref) {
  final (expenses, appCurrency) = ref.watch(
    expenseNotifierProvider.select(
      (s) => (
        s.value?.expenses ?? const <ExpenseModel>[],
        s.value?.appCurrency ?? ExpenseCurrency.euro,
      ),
    ),
  );
  return ExpenseCalculator.expensesByMonth(expenses, appCurrency);
});

/// Restituisce una funzione parametrica per aggregare le spese per giorno
/// dato un anno e un mese specifici.
final expensesByDayProvider = Provider<Map<String, double> Function(int, int)>((
  ref,
) {
  final (expenses, appCurrency) = ref.watch(
    expenseNotifierProvider.select(
      (s) => (
        s.value?.expenses ?? const <ExpenseModel>[],
        s.value?.appCurrency ?? ExpenseCurrency.euro,
      ),
    ),
  );
  return (year, month) =>
      ExpenseCalculator.expensesByDay(expenses, year, month, appCurrency);
});

/// Restituisce una funzione parametrica per filtrare le spese effettuate
/// in un giorno specifico (anno, mese, giorno).
final expensesOfDayProvider =
    Provider<List<ExpenseModel> Function(int, int, int)>((ref) {
      final expenses = ref.watch(
        expenseNotifierProvider.select(
          (s) => s.value?.expenses ?? const <ExpenseModel>[],
        ),
      );
      return (year, month, day) =>
          ExpenseCalculator.expensesOfDay(expenses, year, month, day);
    });

/// Restituisce una funzione parametrica per aggregare i totali per categoria
/// in un anno specifico, nella valuta corrente dell'app.
final expensesByCategoryForYearProvider =
    Provider<Map<ExpenseCategory, double> Function(String)>((ref) {
      final (expenses, appCurrency) = ref.watch(
        expenseNotifierProvider.select(
          (s) => (
            s.value?.expenses ?? const <ExpenseModel>[],
            s.value?.appCurrency ?? ExpenseCurrency.euro,
          ),
        ),
      );
      return (year) => ExpenseCalculator.expensesByCategoryForYear(
        expenses,
        year,
        appCurrency,
      );
    });