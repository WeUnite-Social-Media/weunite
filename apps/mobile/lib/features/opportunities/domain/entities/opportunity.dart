import 'package:equatable/equatable.dart';

/// `OpportunityType` on the API: a try-out (`TRYOUT`, aimed at athletes) or a
/// job opening (`JOB`, aimed at professionals). The API treats a missing type
/// as [tryout], so does [fromApi].
enum OpportunityType {
  tryout('TRYOUT', 'Peneiras'),
  job('JOB', 'Vagas');

  const OpportunityType(this.apiValue, this.label);

  /// Value sent to and received from the API.
  final String apiValue;

  /// Plural label used by the tabs of the Opportunities screen.
  final String label;

  static OpportunityType fromApi(String? value) {
    return OpportunityType.values.firstWhere(
      (type) => type.apiValue == value?.trim().toUpperCase(),
      orElse: () => OpportunityType.tryout,
    );
  }
}

class Opportunity extends Equatable {
  const Opportunity({
    required this.id,
    required this.title,
    required this.description,
    required this.companyName,
    required this.dateEnd,
    this.companyId,
    this.companyUsername,
    this.companyAvatar,
    this.location,
    this.skills = const [],
    this.subscribersCount = 0,
    this.createdAt,
    this.updatedAt,
    this.isSaved = false,
    this.isSubscribed = false,
    this.type = OpportunityType.tryout,
  });

  final int id;
  final String title;
  final String? description;
  final String companyName;

  /// User id of the company that published it, used to open its profile.
  final int? companyId;

  /// `company.username` — the web's header prefers this over [companyName],
  /// falling back to it when the API doesn't return one.
  final String? companyUsername;
  final String? companyAvatar;
  final String? location;

  /// Try-out or job opening; a missing value from the API means a try-out.
  final OpportunityType type;
  final DateTime dateEnd;
  final List<String> skills;
  final int subscribersCount;

  /// When the company published it.
  final DateTime? createdAt;

  /// When the company last edited it; `null` when it was never edited.
  final DateTime? updatedAt;

  /// Saved by the signed-in athlete (bookmark).
  final bool isSaved;

  /// The signed-in athlete already applied to it.
  final bool isSubscribed;

  Opportunity copyWith({
    bool? isSaved,
    bool? isSubscribed,
    int? subscribersCount,
  }) {
    return Opportunity(
      id: id,
      title: title,
      description: description,
      companyId: companyId,
      companyUsername: companyUsername,
      companyName: companyName,
      companyAvatar: companyAvatar,
      location: location,
      type: type,
      dateEnd: dateEnd,
      skills: skills,
      createdAt: createdAt,
      updatedAt: updatedAt,
      subscribersCount: subscribersCount ?? this.subscribersCount,
      isSaved: isSaved ?? this.isSaved,
      isSubscribed: isSubscribed ?? this.isSubscribed,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        companyName,
        companyId,
        companyUsername,
        companyAvatar,
        location,
        type,
        dateEnd,
        skills,
        subscribersCount,
        createdAt,
        updatedAt,
        isSaved,
        isSubscribed,
      ];
}
