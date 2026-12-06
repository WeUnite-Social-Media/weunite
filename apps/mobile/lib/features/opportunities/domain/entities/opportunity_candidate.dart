import 'package:equatable/equatable.dart';

/// Athlete who applied to an opportunity
/// (`GET /subscriber/subscribers/{opportunityId}`).
class OpportunityCandidate extends Equatable {
  const OpportunityCandidate({
    required this.subscriptionId,
    required this.athleteId,
    required this.name,
    required this.username,
    this.avatarUrl,
  });

  final int subscriptionId;
  final int athleteId;
  final String name;
  final String username;
  final String? avatarUrl;

  @override
  List<Object?> get props => [
        subscriptionId,
        athleteId,
        name,
        username,
        avatarUrl,
      ];
}
