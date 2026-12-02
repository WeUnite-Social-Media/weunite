import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/profile.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({required this.profile, this.actions, super.key});

  final Profile profile;

  /// Buttons shown under the name — "Editar perfil" on my own profile,
  /// "Seguir" + "Conversar" on someone else's, the same set the web header has.
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 160,
          width: double.infinity,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 120,
                width: double.infinity,
                color: AppColors.primary,
                child: profile.bannerImg == null
                    ? null
                    : Image.network(profile.bannerImg!, fit: BoxFit.cover),
              ),
              Positioned(
                left: 20,
                bottom: 0,
                child: CircleAvatar(
                  radius: 48,
                  backgroundColor: AppColors.background,
                  child: CircleAvatar(
                    radius: 44,
                    backgroundImage: profile.profileImg == null
                        ? null
                        : NetworkImage(profile.profileImg!),
                    child: profile.profileImg == null
                        ? Text(
                            _initial(profile.name),
                            style: const TextStyle(fontSize: 28),
                          )
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                profile.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(
                '@${profile.username}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _CountLink(
                    label: '${profile.followersCount} seguidores',
                    onTap: () =>
                        context.push('/profile/${profile.id}/followers'),
                  ),
                  const SizedBox(width: 16),
                  _CountLink(
                    label: '${profile.followingCount} seguindo',
                    onTap: () =>
                        context.push('/profile/${profile.id}/following'),
                  ),
                ],
              ),
              if (profile.bio != null) ...[
                const SizedBox(height: 12),
                Text(profile.bio!),
              ],
              if (actions != null) ...[
                const SizedBox(height: 16),
                actions!,
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _initial(String value) {
    return value.trim().isEmpty ? '?' : value.trim()[0].toUpperCase();
  }
}

/// Tappable counter ("12 seguidores") that opens the matching follow list.
class _CountLink extends StatelessWidget {
  const _CountLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
