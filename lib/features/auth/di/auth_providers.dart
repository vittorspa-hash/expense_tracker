import 'package:expense_tracker/core/di/infrastructure_providers.dart';
import 'package:expense_tracker/features/auth/notifiers/auth_notifier.dart';
import 'package:expense_tracker/features/auth/services/auth_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

final authServiceProvider = Provider<AuthService>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  return AuthService(firebaseAuth: auth);
});

final authNotifierProvider = StreamNotifierProvider<AuthNotifier, AuthState>(
  () => AuthNotifier(),
);

/// Flag "di flusso UI" per l'autenticazione: true dal tap del bottone
/// fino al termine dell'intera interazione (incluso l'eventuale dialog finale).
/// Distinto da AuthState.isLoading, che copre solo la chiamata di rete.
final authFlowBusyProvider = StateProvider<bool>((ref) => false);