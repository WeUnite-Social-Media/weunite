part of 'message_search_cubit.dart';

class MessageSearchState extends Equatable {
  const MessageSearchState({
    this.query = '',
    this.results = const [],
    this.isLoading = false,
    this.hasSearched = false,
    this.errorMessage,
  });

  /// What is typed in the field (untrimmed).
  final String query;
  final List<ChatMessage> results;
  final bool isLoading;

  /// Whether a request for the current query already answered.
  final bool hasSearched;
  final String? errorMessage;

  /// The list screen shows search results instead of conversations.
  bool get isActive => query.trim().isNotEmpty;

  MessageSearchState copyWith({
    String? query,
    List<ChatMessage>? results,
    bool? isLoading,
    bool? hasSearched,
    ValueGetter<String?>? errorMessage,
  }) {
    return MessageSearchState(
      query: query ?? this.query,
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      hasSearched: hasSearched ?? this.hasSearched,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }

  @override
  List<Object?> get props =>
      [query, results, isLoading, hasSearched, errorMessage];
}
