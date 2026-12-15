import 'package:expense_tracker/core/di/infrastructure_providers.dart';
import 'package:expense_tracker/features/profile/notifiers/profile_notifier.dart';
import 'package:expense_tracker/features/profile/services/profile_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final profileServiceProvider = Provider<ProfileService>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  return ProfileService(firebaseAuth: auth);
});

final profileNotifierProvider =
    AsyncNotifierProvider<ProfileNotifier, ProfileState>(
      () => ProfileNotifier(),
    );