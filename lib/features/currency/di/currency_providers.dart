import 'package:expense_tracker/core/di/infrastructure_providers.dart';
import 'package:expense_tracker/features/currency/notifiers/currency_notifier.dart';
import 'package:expense_tracker/features/currency/services/currency_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final currencyServiceProvider = Provider<CurrencyService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final client = ref.watch(httpClientProvider);
  return CurrencyService(sharedPreferences: prefs, httpClient: client);
});

final currencyNotifierProvider =
    NotifierProvider<CurrencyNotifier, CurrencyState>(() => CurrencyNotifier());