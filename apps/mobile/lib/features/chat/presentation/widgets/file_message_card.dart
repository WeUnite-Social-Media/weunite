import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/message_media.dart';

/// Opens [uri] outside the app; `false` when nothing could handle it.
typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

Future<bool> _launchExternally(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Chat bubble content for a document attachment (PDF, DOC/DOCX, TXT): an
/// icon, the file name and a hint, like `apps/web`'s `Message.tsx` file link.
/// Tapping it opens the file in an external app (browser or viewer). The API
/// only stores the URL, so the size is shown only when [sizeBytes] is known.
class FileMessageCard extends StatelessWidget {
  const FileMessageCard({
    required this.url,
    this.sizeBytes,
    this.launcher = _launchExternally,
    super.key,
  });

  final String url;
  final int? sizeBytes;
  final ExternalUrlLauncher launcher;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.tryParse(url.trim());
    var opened = false;
    if (uri != null) {
      try {
        opened = await launcher(uri);
      } on Exception {
        opened = false;
      }
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Nao foi possivel abrir o arquivo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = attachmentFileName(url);
    final size = sizeBytes;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: 'Abrir arquivo $name',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _open(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_iconFor(name), size: 32),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        size == null
                            ? 'Toque para abrir'
                            : '${formatFileSize(size)} · Toque para abrir',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.open_in_new, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static IconData _iconFor(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) {
      return Icons.picture_as_pdf_outlined;
    }
    if (lower.endsWith('.txt')) {
      return Icons.article_outlined;
    }
    return Icons.description_outlined;
  }
}

/// `1536` -> `1,5 KB`; same 1024-based units the web preview uses.
String formatFileSize(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  final kb = bytes / 1024;
  if (kb < 1024) {
    return '${kb.toStringAsFixed(1).replaceAll('.', ',')} KB';
  }
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(1).replaceAll('.', ',')} MB';
}
