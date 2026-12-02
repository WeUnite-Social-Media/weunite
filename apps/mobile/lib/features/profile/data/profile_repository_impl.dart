import '../../../core/contracts/user_dto.dart';
import '../../../core/session/current_user_provider.dart';
import '../domain/entities/follow_list_kind.dart';
import '../domain/entities/mutual_followers.dart';
import '../domain/entities/profile.dart';
import '../domain/repositories/profile_repository.dart';
import 'profile_models.dart';
import 'profile_remote_data_source.dart';
import 'update_profile_models.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl({
    required ProfileRemoteDataSource remoteDataSource,
    required CurrentUserProvider currentUserProvider,
  })  : _remoteDataSource = remoteDataSource,
        _currentUserProvider = currentUserProvider;

  final ProfileRemoteDataSource _remoteDataSource;
  final CurrentUserProvider _currentUserProvider;

  @override
  Future<Profile> getProfileByUsername(String username) async {
    final user = await _remoteDataSource.getProfileByUsername(username);
    return _withFollowCounts(user);
  }

  @override
  Future<Profile> getProfile(int userId) async {
    final results = await Future.wait<Object>([
      _remoteDataSource.getProfileById(userId),
      _remoteDataSource.countFollowers(userId),
      _remoteDataSource.countFollowing(userId),
    ]);
    return (results[0] as UserDto).toProfile(
      followersCount: results[1] as int,
      followingCount: results[2] as int,
      isFollowing: await _isFollowing(userId),
    );
  }

  /// Whether the signed-in user follows [userId]. Never throws: on my own
  /// profile, or when the call fails, the button simply shows "Seguir".
  Future<bool> _isFollowing(int userId) async {
    final myId = _currentUserProvider.currentUserId;
    if (myId == null || myId == userId) {
      return false;
    }
    try {
      return await _remoteDataSource.isFollowing(
        followerId: myId,
        followedId: userId,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Profile> getMyProfile() async {
    return getProfile(_currentUserProvider.requireUserId());
  }

  @override
  Future<List<Profile>> searchUsers(String query) async {
    final users = await _remoteDataSource.searchUsers(query);
    return users
        .map((user) => user.toProfile(followersCount: 0, followingCount: 0))
        .toList();
  }

  @override
  Future<MutualFollowers> getMutualFollowers(int userId) {
    return _remoteDataSource.getMutualFollowers(userId);
  }

  @override
  Future<List<Profile>> getFollowList(
    int userId, {
    required FollowListKind kind,
    required int page,
  }) async {
    final users = await _remoteDataSource.getFollowList(
      userId,
      kind: kind,
      page: page,
    );
    return [
      for (final user in users)
        user.toProfile(followersCount: 0, followingCount: 0),
    ];
  }

  @override
  Future<bool> toggleFollow({required int followedId}) async {
    final followerId = _currentUserProvider.requireUserId();
    await _remoteDataSource.toggleFollow(
      followerId: followerId,
      followedId: followedId,
    );
    // Read the truth back instead of assuming the opposite: the web client
    // infers it from the response message, which is brittle.
    return _remoteDataSource.isFollowing(
      followerId: followerId,
      followedId: followedId,
    );
  }

  Future<Profile> _withFollowCounts(UserDto user) async {
    final counts = await Future.wait<int>([
      _remoteDataSource.countFollowers(user.id),
      _remoteDataSource.countFollowing(user.id),
    ]);
    return user.toProfile(followersCount: counts[0], followingCount: counts[1]);
  }

  @override
  Future<Profile> updateMyProfile({
    String? name,
    String? username,
    String? bio,
    bool? isPrivate,
    double? height,
    double? weight,
    String? footDomain,
    String? position,
    DateTime? birthDate,
    List<String>? skills,
    String? profileImagePath,
    String? bannerImagePath,
  }) async {
    final current = await getMyProfile();
    final updated = await _remoteDataSource.updateUser(
      username: current.username,
      request: UpdateUserRequestDto(
        name: name,
        username: username,
        bio: bio,
        isPrivate: isPrivate,
        height: height,
        weight: weight,
        footDomain: footDomain,
        position: position,
        birthDate: birthDate,
        skills: skills,
      ),
      profileImagePath: profileImagePath,
      bannerImagePath: bannerImagePath,
    );
    return updated.toProfile(
      followersCount: current.followersCount,
      followingCount: current.followingCount,
    );
  }

  @override
  Future<Profile> deleteMyBanner() async {
    final current = await getMyProfile();
    await _remoteDataSource.deleteBanner(current.username);
    return getMyProfile();
  }

  @override
  Future<List<String>> getAvailableSkills() async {
    final skills = await _remoteDataSource.getSkills();
    return skills.map((skill) => skill.name).toList();
  }
}
