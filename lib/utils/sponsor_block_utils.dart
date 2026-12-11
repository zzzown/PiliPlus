import 'package:PiliPlus/http/constants.dart';

abstract final class SponsorBlockUtils {
  static const Set<String> legacyDefaultServers = {
    'https://www.bsbsb.top',
    'https://bsbsb.top',
    'https://www.bsbsb.xyz',
    'https://bsbsb.xyz',
    'https://www.bsbsb.cc',
    'https://bsbsb.cc',
  };

  static String normalizeServer(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';

    final stripped = trimmed.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(stripped);
    if (uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment) {
      final scheme = uri.scheme.toLowerCase();
      final rawHost = uri.host.toLowerCase();
      final host = rawHost.contains(':') ? '[$rawHost]' : rawHost;
      final isDefaultPort =
          (scheme == 'http' && uri.port == 80) ||
          (scheme == 'https' && uri.port == 443);
      final port = uri.hasPort && !isDefaultPort ? ':${uri.port}' : '';
      final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
      return '$scheme://$host$port$path';
    }
    return stripped;
  }

  static bool isValidServer(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment;
  }

  static String resolveServer(
    String? stored, {
    String defaultServer = HttpString.sponsorBlockBaseUrl,
  }) {
    if (stored == null || stored.trim().isEmpty) {
      return defaultServer;
    }
    final normalized = normalizeServer(stored);
    if (normalized.isEmpty || legacyDefaultServers.contains(normalized)) {
      return defaultServer;
    }
    return normalized;
  }
}
