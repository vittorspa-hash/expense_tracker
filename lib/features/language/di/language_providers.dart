import 'package:expense_tracker/core/di/infrastructure_providers.dart';
import 'package:expense_tracker/features/language/notifiers/language_notifier.dart';
import 'package:expense_tracker/features/language/services/language_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final languageServiceProvider = Provider<LanguageService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return LanguageService(sharedPreferences: prefs);
});

final languageNotifierProvider =
    NotifierProvider<LanguageNotifier, LanguageState>(() => LanguageNotifier());