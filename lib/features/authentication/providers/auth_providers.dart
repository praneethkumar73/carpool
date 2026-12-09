import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../services/app_bootstrap.dart';
import '../../../services/storage_service.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService();
});

final firebaseAuthStateProvider = StreamProvider<User?>((ref) {
  if (!AppBootstrap.isFirebaseReady) {
    return Stream.value(null);
  }
  return ref.watch(authRepositoryProvider).authStateChanges();
});

final currentUserProfileProvider = StreamProvider<UserProfile?>((ref) {
  final authUser = ref.watch(firebaseAuthStateProvider).valueOrNull;
  if (authUser == null || !AppBootstrap.isFirebaseReady) {
    return Stream.value(null);
  }
  return ref.watch(authRepositoryProvider).watchUserProfile(authUser.uid);
});
