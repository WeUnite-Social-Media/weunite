import 'package:equatable/equatable.dart';

/// One athlete who applied to an opportunity — what a company sees on the
/// "Inscritos" list of its own opportunity.
class OpportunitySubscriber extends Equatable {
  const OpportunitySubscriber({
    required this.id,
    required this.athleteId,
    required this.name,
    required this.username,
    this.avatar,
    this.position,
  });

  /// Id of the application (`SubscriberDTO.id`).
  final int id;

  /// User id of the athlete, used to open their profile.
  final int athleteId;
  final String name;
  final String username;
  final String? avatar;
  final String? position;

  @override
  List<Object?> get props => [id, athleteId, name, username, avatar, position];
}
