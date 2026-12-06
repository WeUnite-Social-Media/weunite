import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/user_presence.dart';
import '../../domain/repositories/chat_repository.dart';

/// Online status of one user (the peer of an open conversation). `null`
/// until the first status arrives.
class UserPresenceCubit extends Cubit<UserPresence?> {
  UserPresenceCubit({required this.userId, required ChatRepository repository})
      : _repository = repository,
        super(null);

  final int userId;
  final ChatRepository _repository;
  StreamSubscription<UserPresence>? _subscription;

  void start() {
    _subscription ??= _repository.watchUserPresence(userId).listen(
      (presence) {
        if (!isClosed) {
          emit(presence);
        }
      },
      onError: (Object _) {},
    );
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
