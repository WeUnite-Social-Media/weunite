part of 'opportunity_subscribers_cubit.dart';

class OpportunitySubscribersState extends Equatable {
  const OpportunitySubscribersState({
    this.subscribers = const [],
    this.isLoading = false,
    this.hasLoaded = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.nextPage = 1,
    this.loadErrorMessage,
    this.actionErrorMessage,
  });

  final List<OpportunitySubscriber> subscribers;
  final bool isLoading;
  final bool hasLoaded;
  final bool isLoadingMore;
  final bool hasMore;
  final int nextPage;

  /// First page failed: the list can't be shown.
  final String? loadErrorMessage;

  /// A later page failed: the list stays, the message goes to a snackbar.
  final String? actionErrorMessage;

  OpportunitySubscribersState copyWith({
    List<OpportunitySubscriber>? subscribers,
    bool? isLoading,
    bool? hasLoaded,
    bool? isLoadingMore,
    bool? hasMore,
    int? nextPage,
    ValueGetter<String?>? loadErrorMessage,
    ValueGetter<String?>? actionErrorMessage,
  }) {
    return OpportunitySubscribersState(
      subscribers: subscribers ?? this.subscribers,
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      nextPage: nextPage ?? this.nextPage,
      loadErrorMessage:
          loadErrorMessage != null ? loadErrorMessage() : this.loadErrorMessage,
      actionErrorMessage: actionErrorMessage != null
          ? actionErrorMessage()
          : this.actionErrorMessage,
    );
  }

  @override
  List<Object?> get props => [
        subscribers,
        isLoading,
        hasLoaded,
        isLoadingMore,
        hasMore,
        nextPage,
        loadErrorMessage,
        actionErrorMessage,
      ];
}
