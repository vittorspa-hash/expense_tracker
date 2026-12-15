import 'package:expense_tracker/features/navigation/notifiers/navigation_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final navigationNotifierProvider = NotifierProvider<NavigationNotifier, int>(
  () => NavigationNotifier(),
);