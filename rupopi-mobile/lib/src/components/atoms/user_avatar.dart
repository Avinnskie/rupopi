import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Tokenized circular user avatar supporting a persisted local profile photo,
/// a remote account photo URL (e.g. Google Sign-In), or a clean initial badge,
/// with an optional camera edit badge for profile editing.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.displayName,
    this.localPhotoPath,
    this.remotePhotoUrl,
    this.size = 52,
    this.subtle = false,
    this.showCameraBadge = false,
  });

  final String displayName;
  final String? localPhotoPath;
  final String? remotePhotoUrl;
  final double size;
  final bool subtle;
  final bool showCameraBadge;

  String get _initial {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return 'R';
    return trimmed[0].toUpperCase();
  }

  File? get _validLocalFile {
    if (kIsWeb) return null;
    final path = localPhotoPath?.trim();
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    return file.existsSync() ? file : null;
  }

  String? get _validRemoteUrl {
    final url = remotePhotoUrl?.trim();
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('https://') || url.startsWith('http://')) {
      return url;
    }
    return null;
  }

  Widget _buildInitialFallback() {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: subtle ? SakuColors.limeSoft : SakuColors.ink,
      child: Text(
        _initial,
        style: TextStyle(
          color: subtle ? SakuColors.ink : SakuColors.lime,
          fontSize: size * 0.40,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localFile = _validLocalFile;
    final remoteUrl = _validRemoteUrl;
    final hasPhoto = localFile != null || remoteUrl != null;

    Widget content;
    if (localFile != null) {
      content = Image.file(
        localFile,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildInitialFallback(),
      );
    } else if (remoteUrl != null) {
      content = Image.network(
        remoteUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildInitialFallback(),
      );
    } else {
      content = _buildInitialFallback();
    }

    final borderColor = hasPhoto
        ? SakuColors.border
        : (subtle
            ? SakuColors.limeDeep.withValues(alpha: 0.35)
            : SakuColors.lime);

    final avatarCircle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: borderColor,
          width: subtle ? 1.2 : 2.0,
        ),
      ),
      child: ClipOval(child: content),
    );

    if (!showCameraBadge) return avatarCircle;

    final badgeSize = (size * 0.38).clamp(20.0, 26.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          avatarCircle,
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                color: SakuColors.ink,
                shape: BoxShape.circle,
                border: Border.all(color: SakuColors.surface, width: 2),
              ),
              child: Icon(
                Icons.camera_alt_rounded,
                size: badgeSize * 0.52,
                color: SakuColors.lime,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
