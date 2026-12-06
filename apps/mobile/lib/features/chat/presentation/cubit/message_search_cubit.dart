import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_exception.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/repositories/chat_repository.dart';

part 'message_search_state.dart';

/// Debounce applied to the message search, same as `apps/web`'s
/// `useSearchMessages` (300 ms).
const kMessageSearchDebounce = Duration(milliseconds: 300);

/// Search over the signed-in user's messages, for the search field on the
/// conversation list. Typing updates [MessageSearchState.query] right away
/// (so the screen can swap the list for the results) and fires the request
/// only once the user stops typing for [debounce].
class MessageSearchCubit extends Cubit<MessageSearchState> {
  MessageSearchCubit(
    this._repository, {
    this.debounce = kMessageSearchDebounce,
  }) : super(const MessageSearchState());

  final ChatRepository _repository;
  final Duration debounce;
  Timer? _debounceTimer;

  /// Incremented per request, so an answer to an older query that arrives
  /// late is dropped instead of replacing newer results.
  int _requestId = 0;

  void queryChanged(String query) {
    _debounceTimer?.cancel();
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _requestId++;
      emit(const MessageSearchState());
      return;
    }
    if (trimmed == state.query.trim() && state.hasSearched) {
      emit(state.copyWith(query: query));
      return;
    }
    emit(
      state.copyWith(
        query: query,
        isLoading: true,
        hasSearched: false,
        errorMessage: () => null,
      ),
    );
    _debounceTimer = Timer(debounce, () => _search(trimmed));
  }

  void clear() => queryChanged('');

  /// Runs the search for the current query again (retry button).
  Future<void> retry() {
    _debounceTimer?.cancel();
    final trimmed = state.query.trim();
    if (trimmed.isEmpty) {
      return Future.value();
    }
    emit(state.copyWith(isLoading: true, errorMessage: () => null));
    return _search(trimmed);
  }

  Future<void> _search(String query) async {
    final requestId = ++_requestId;
    try {
      final results = await _repository.searchMessages(query);
      if (isClosed || requestId != _requestId) {
        return;
      }
      emit(
        state.copyWith(
          results: results,
          isLoading: false,
          hasSearched: true,
        ),
      );
    } on AppException catch (error) {
      if (isClosed || requestId != _requestId) {
        return;
      }
      emit(
        state.copyWith(
          results: const [],
          isLoading: false,
          hasSearched: true,
          errorMessage: () => error.message,
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    return super.close();
  }
}
