part of 'opportunity_candidates_cubit.dart';

class OpportunityCandidatesState extends Equatable {
  const OpportunityCandidatesState({
    this.candidates = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasLoaded = false,
    this.page = 0,
    this.hasMore = false,
    this.loadErrorMessage,
    this.actionErrorMessage,
  });

  final List<OpportunityCandidate> candidates;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasLoaded;
  final int page;
  final bool hasMore;
  final String? loadErrorMessage;
  final String? actionErrorMessage;

  OpportunityCandidatesState copyWith({
    List<OpportunityCandidate>? candidates,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasLoaded,
    int? page,
    bool? hasMore,
    ValueGetter<String?>? loadErrorMessage,
    ValueGetter<String?>? actionErrorMessage,
  }) {
    return OpportunityCandidatesState(
      candidates: candidates ?? this.candidates,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      loadErrorMessage:
          loadErrorMessage != null ? loadErrorMessage() : this.loadErrorMessage,
      actionErrorMessage: actionErrorMessage != null
          ? actionErrorMessage()
          : this.actionErrorMessage,
    );
  }

  @override
  List<Object?> get props => [
        candidates,
        isLoading,
        isLoadingMore,
        hasLoaded,
        page,
        hasMore,
        loadErrorMessage,
        actionErrorMessage,
      ];
}
