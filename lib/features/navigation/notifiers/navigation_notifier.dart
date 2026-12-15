import 'package:expense_tracker/features/auth/di/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// FILE: navigation_notifier.dart
/// DESCRIZIONE: Notifier che gestisce l'indice della tab attualmente
/// selezionata nella `FloatingNavBar`. Stato sincrono. L'indice torna a Home
/// a ogni cambio di utente (login, logout, cambio account).

class NavigationNotifier extends Notifier<int> {
  @override
  int build() {
    // Osserva solo l'uid, non l'intero utente: così la tab si azzera quando
    // cambia l'utente autenticato, ma non quando se ne aggiornano i dati
    // (nome, email, ...), che altrimenti ti riporterebbe a Home dal profilo.
    ref.watch(authNotifierProvider.select((s) => s.value?.user?.uid));
    return 0; // Home come tab di default
  }

  void setIndex(int index) => state = index;
}