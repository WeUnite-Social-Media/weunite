import '../../features/auth/domain/repositories/auth_repository.dart';
import '../error/app_exception.dart';

abstract class CurrentUserProvider {
  int? get currentUserId;

  /// Whether the signed-in user is an athlete. Applying to and saving
  /// opportunities (and their listings) are athlete-only on the API.
  bool get isAthlete;

  int requireUserId();
}

class AuthCurrentUserProvider implements CurrentUserProvider {
  const AuthCurrentUserProvider(this._authRepository);

  final AuthRepository _authRepository;

  @override
  int? get currentUserId => _authRepository.currentUser?.id;

  @override
  bool get isAthlete => _authRepository.currentUser?.isAthlete == true;

  @override
  int requireUserId() {
    final id = currentUserId;
    if (id == null) {
      throw const AppException('Sessão inválida.');
    }
    return id;
  }
}
