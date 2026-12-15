import 'package:expense_tracker/core/di/infrastructure_providers.dart';
import 'package:expense_tracker/features/notification/notifiers/notification_notifier.dart';
import 'package:expense_tracker/features/notification/services/notification_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return NotificationService(sharedPreferences: prefs);
});

final notificationNotifierProvider =
    NotifierProvider<NotificationNotifier, NotificationState>(
      () => NotificationNotifier(),
    );