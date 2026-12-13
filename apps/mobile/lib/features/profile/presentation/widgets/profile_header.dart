import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/images/optimized_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/profile.dart';
import 'profile_image_viewer.dart';

const _kAvatarRadius = 44.0;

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
              Semantics(
                // Only a cover photo opens the viewer; the plain brand color
                // behind it is decorative.
                button: profile.bannerImg != null,
                label: profile.bannerImg == null
                    ? null
                    : 'Capa de ${profile.name}',
                hint: profile.bannerImg == null ? null : 'Ampliar',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: profile.bannerImg == null
                      ? null
                      : () => _openImage(
                            context,
                            profile.bannerImg!,
                            title: 'Foto de capa',
                          ),
                  child: Container(
                    height: 120,
                    width: double.infinity,
                    color: AppColors.primary,
                    child: profile.bannerImg == null
                        ? null
                        : Image(
                            image: resizedNetworkImage(
                              context,
                              profile.bannerImg!,
                              logicalWidth: MediaQuery.sizeOf(context).width,
                            ),
                            fit: BoxFit.cover,
                            semanticLabel: 'Foto de capa',
                            // A broken banner falls back to the brand color.
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          ),
                  ),
                ),
              ),
              Positioned(
                left: 20,
                bottom: 0,
                child: Semantics(
                  button: profile.profileImg != null,
                  label: profile.profileImg == null
                      ? null
                      : 'Foto de ${profile.name}',
                  hint: profile.profileImg == null ? null : 'Ampliar',
                  // Without a photo the initial is decorative: the name is
                  // read right below.
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: profile.profileImg == null
                        ? null
                        : () => _openImage(
                              context,
                              profile.profileImg!,
                              title: 'Foto de perfil',
                            ),
                    child: CircleAvatar(
                      radius: 48,
                      backgroundColor: AppColors.background,
                      child: CircleAvatar(
                        radius: _kAvatarRadius,
                        onBackgroundImageError:
                            profile.profileImg == null ? null : (_, __) {},
                        backgroundImage: profile.profileImg == null
                            ? null
                            : resizedNetworkImage(
                                context,
                                profile.profileImg!,
                                logicalWidth: _kAvatarRadius * 2,
                              ),
                        child: profile.profileImg == null
                            ? Text(
                                _initial(profile.name),
                                style: const TextStyle(fontSize: 28),
                              )
                            : null,
                      ),
                    ),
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

  void _openImage(BuildContext context, String url, {required String title}) {
    showProfileImageViewer(
      context,
      imageUrl: url,
      title: title,
      name: profile.name,
      username: profile.username,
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
    // Opens the followers/following list: a link, which may be smaller
    // than a 48dp button target.
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
