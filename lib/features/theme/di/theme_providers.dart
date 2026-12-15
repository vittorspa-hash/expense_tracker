import 'package:expense_tracker/core/di/infrastructure_providers.dart';
import 'package:expense_tracker/features/theme/notifiers/theme_notifier.dart';
import 'package:expense_tracker/features/theme/services/theme_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final themeServiceProvider = Provider<ThemeService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ThemeService(sharedPreferences: prefs);
});

final themeNotifierProvider = NotifierProvider<ThemeNotifier, ThemeState>(
  () => ThemeNotifier(),
);