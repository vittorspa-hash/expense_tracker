import 'package:expense_tracker/features/expenses/models/expense_model.dart';
import 'package:expense_tracker/features/reports/pages/days_page.dart';
import 'package:expense_tracker/features/expenses/pages/edit_expense_page.dart';
import 'package:expense_tracker/features/reports/pages/months_page.dart';
import 'package:expense_tracker/features/expenses/pages/new_expense_page.dart';
import 'package:material_ui/material_ui.dart';

/// FILE: app_router.dart
/// DESCRIZIONE: Routes di navigazione dell'applicazione.
/// Definisce la gestione delle route principali dell'applicazione.

class AppRouter {
  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case NewExpensePage.route:
        return MaterialPageRoute(builder: (_) => const NewExpensePage());
      case MonthsPage.route:
        final args = settings.arguments as Map<String, int>;
        return MaterialPageRoute(
          builder: (_) => MonthsPage(year: args['year']!, month: args['month']!),
        );
      case DaysPage.route:
        final args = settings.arguments as Map<String, int>;
        return MaterialPageRoute(
          builder: (_) => DaysPage(year: args['year']!, month: args['month']!, day: args['day']!),
        );
      case EditExpensePage.route:
        final expense = settings.arguments as ExpenseModel;
        return MaterialPageRoute(builder: (_) => EditExpensePage(expense));
      default:
        return null;
    }
  }
}