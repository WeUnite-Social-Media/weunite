import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/user_presence.dart';

/// Header subtitle for a conversation peer: "Online", "Visto por ultimo ..."
/// or "Offline". Empty while the status hasn't loaded yet.
///
/// The API answers "offline, timestamp = now" for a user that never
/// connected, so a last-seen value less than a minute old (or in the future,
/// when server and device clocks/time zones disagree) shows plain "Offline"
/// instead of a misleading "visto por ultimo agora".
String presenceLabel(UserPresence? presence, {DateTime? now}) {
  if (presence == null) {
    return '';
  }
  if (presence.isOnline) {
    return 'Online';
  }
  final lastSeen = presence.lastSeenAt?.toLocal();
  final current = now ?? DateTime.now();
  if (lastSeen == null ||
      current.difference(lastSeen) < const Duration(minutes: 1)) {
    return 'Offline';
  }
  final time = DateFormat('HH:mm').format(lastSeen);
  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(lastSeen.year, lastSeen.month, lastSeen.day);
  final daysAgo = today.difference(day).inDays;
  if (daysAgo == 0) {
    return 'Visto por ultimo hoje as $time';
  }
  if (daysAgo == 1) {
    return 'Visto por ultimo ontem as $time';
  }
  final date = lastSeen.year == current.year
      ? DateFormat('dd/MM').format(lastSeen)
      : DateFormat('dd/MM/yyyy').format(lastSeen);
  return 'Visto por ultimo em $date as $time';
}

/// Green dot over the bottom-right corner of an avatar, shown while the user
/// is online (same as the web's `ChatHeader`/`ConversationList`).
class OnlineAvatarBadge extends StatelessWidget {
  const OnlineAvatarBadge({
    required this.child,
    required this.isOnline,
    this.size = 12,
    super.key,
  });

  final Widget child;
  final bool isOnline;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Semantics(
              label: 'Online',
              child: Container(
                key: const ValueKey('online-dot'),
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: AppColors.accentGreen,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.card, width: 2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
