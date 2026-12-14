import 'package:json_annotation/json_annotation.dart';

import '../../../core/contracts/skill_dto.dart';
import '../../../core/contracts/user_dto.dart';
import '../domain/entities/opportunity.dart';
import '../domain/entities/opportunity_subscriber.dart';

part 'opportunity_models.g.dart';

/// Subset of `OpportunityDTO` (openapi:
/// components.schemas.OpportunityDTO), returned by `GET /opportunities/get`.
@JsonSerializable()
class OpportunityDto {
  const OpportunityDto({
    required this.id,
    required this.title,
    this.description,
    this.location,
    required this.dateEnd,
    required this.createdAt,
    this.updatedAt,
    this.skills,
    required this.company,
    required this.subscribersCount,
    this.type,
  });

  factory OpportunityDto.fromJson(Map<String, dynamic> json) =>
      _$OpportunityDtoFromJson(json);

  final int id;
  final String title;
  final String? description;
  final String? location;
  final DateTime dateEnd;
  final DateTime createdAt;

  /// Absent until the company edits the opportunity for the first time.
  final DateTime? updatedAt;

  /// `non_null` omits the (server-initialized, never empty) `skills`
  /// collection when it would be empty; treated as `const []` in
  /// [toEntity], not an invented value.
  final List<SkillDto>? skills;
  final UserDto company;
  final int subscribersCount;

  /// `TRYOUT` or `JOB`; absent on older API responses, read as a try-out.
  final String? type;

  Opportunity toEntity() {
    return Opportunity(
      id: id,
      title: title,
      description: description,
      companyId: company.id,
      companyUsername: company.username,
      companyName: company.name,
      companyAvatar: company.profileImg,
      location: location,
      type: OpportunityType.fromApi(type),
      dateEnd: dateEnd,
      skills: skills?.map((skill) => skill.name).toList() ?? const [],
      subscribersCount: subscribersCount,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

/// Subset of `SavedOpportunityDTO`, returned by
/// `GET /saved-opportunities/athlete/{athleteId}`.
@JsonSerializable()
class SavedOpportunityDto {
  const SavedOpportunityDto({required this.opportunity});

  factory SavedOpportunityDto.fromJson(Map<String, dynamic> json) =>
      _$SavedOpportunityDtoFromJson(json);

  final OpportunityDto opportunity;
}

/// Subset of `SubscriberDTO` (an application to an opportunity), returned by
/// `GET /subscriber/athlete/{athleteId}`.
@JsonSerializable()
class SubscriberDto {
  const SubscriberDto({required this.opportunity});

  factory SubscriberDto.fromJson(Map<String, dynamic> json) =>
      _$SubscriberDtoFromJson(json);

  final OpportunityDto opportunity;
}

/// Subset of `SubscriberDTO` returned by
/// `GET /subscriber/subscribers/{opportunityId}`: the athlete who applied.
@JsonSerializable()
class OpportunitySubscriberDto {
  const OpportunitySubscriberDto({required this.id, required this.athlete});

  factory OpportunitySubscriberDto.fromJson(Map<String, dynamic> json) =>
      _$OpportunitySubscriberDtoFromJson(json);

  final int id;
  final UserDto athlete;

  OpportunitySubscriber toEntity() {
    return OpportunitySubscriber(
      id: id,
      athleteId: athlete.id,
      name: athlete.name,
      username: athlete.username,
      avatar: athlete.profileImg,
      position: athlete.position,
    );
  }
}
