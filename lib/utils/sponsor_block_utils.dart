import 'dart:convert';

import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/models/common/sponsor_block/server_node.dart';

abstract final class SponsorBlockUtils {
  static const String speedtestPageUrl =
      'https://nkbe.top/bilisponsorblock/speedtest.html';

  static const List<String> serverCatalogUrls = [
    'https://www.nkbe.top/bilisponsorblock/servers.v4.json',
    'https://raw.githubusercontent.com/BilibiliSponsorBlock/server_list/main/data/servers.json',
  ];

  static const String backupServersStorageKey = 'blockBackupServers';
  static const String autoFallbackStorageKey = 'blockAutoFallback';
  static const String catalogCacheStorageKey = 'blockServerCatalogCache';
  static const String builtinCatalogUpdatedAt = '2026-12-14';

  static const Set<String> legacyDefaultServers = {
    'https://www.bsbsb.top',
    'https://bsbsb.top',
    'https://www.bsbsb.xyz',
    'https://bsbsb.xyz',
    'https://www.bsbsb.cc',
    'https://bsbsb.cc',
  };

  static const List<SponsorBlockServerNode> builtinServers = [
    SponsorBlockServerNode(
      url: 'https://bsb.prts.cc',
      role: 'primary',
      region: 'SG',
      mode: 'read-write',
      ipStack: 'All',
      owner: 'BilibiliSponsorBlock',
      providerName: 'Re:BilibiliSponsorBlock',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.mugendaimewtype.com',
      role: 'primary',
      region: 'Cloudflare',
      mode: 'read-write',
      ipStack: 'All',
      owner: 'BilibiliSponsorBlock',
      providerName: 'Re:BilibiliSponsorBlock',
    ),
    SponsorBlockServerNode(
      url: 'https://120-25-171-215.sslip.io',
      role: 'mirror',
      region: 'CN-GZ',
      mode: 'upstream-first',
      ipStack: 'IPv4',
      owner: 'RAINighty',
      providerName: 'RAINighty',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.nkbe.top',
      role: 'mirror',
      region: 'TW',
      mode: 'upstream-first',
      ipStack: 'IPv6',
      owner: 'HSSkyBoy',
      providerName: 'NkBe',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.958008.xyz',
      role: 'mirror',
      region: 'Cloudflare',
      mode: 'read-write',
      ipStack: 'All',
      owner: 'nord-mirror-node',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.nekoha149.dpdns.org',
      role: 'mirror',
      region: 'HK',
      mode: 'read-write',
      ipStack: 'IPv4',
      owner: 'Nekoha149',
      providerName: 'Nekoha149',
    ),
    SponsorBlockServerNode(
      url: 'https://bsbvc.nekoha149.dpdns.org',
      role: 'mirror',
      region: 'Vercel',
      mode: 'read-write',
      ipStack: 'IPv4',
      owner: 'Nekoha149',
      providerName: 'Nekoha149',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.yqu.moe',
      role: 'mirror',
      region: 'TW',
      mode: 'read-write',
      ipStack: 'IPv4',
      owner: 'Pzufhegfe',
      providerName: 'Pzufhegfe',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.9612306.xyz',
      role: 'mirror',
      region: 'Cloudflare',
      mode: 'upstream-first',
      ipStack: 'All',
      owner: 'lanyi233',
      providerName: 'lanyi233',
    ),
    SponsorBlockServerNode(
      url: 'https://eo.bsb.9612306.xyz',
      role: 'mirror',
      region: 'EdgeOne',
      mode: 'upstream-first',
      ipStack: 'All',
      owner: 'lanyi233',
      providerName: 'lanyi233',
    ),
    SponsorBlockServerNode(
      url: 'https://bili.vps-hz2-ali.wzjer.com',
      role: 'mirror',
      region: 'CN',
      mode: 'upstream-first',
      ipStack: 'IPv4',
      owner: 'JCdomt',
      providerName: 'JCdomt',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.0doo.dev',
      role: 'mirror',
      region: 'HK',
      mode: 'upstream-first',
      ipStack: 'IPv4',
      owner: 'ekishion',
      providerName: 'ekishion',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.konfan.cn',
      role: 'mirror',
      region: 'CN',
      mode: 'upstream-first',
      ipStack: 'All',
      owner: 'Summer-Tail',
      providerName: 'Summer-Tail',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.zengjt.com',
      role: 'mirror',
      region: 'CN',
      mode: 'upstream-first',
      ipStack: 'All',
      owner: '1molCu',
      providerName: 'zengjt',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.rhinelab.top',
      role: 'mirror',
      region: 'Aliyun-ESA-Global',
      ipStack: 'All',
      owner: 'cartethyia4396',
      providerName: 'hsin',
    ),
    SponsorBlockServerNode(
      url: 'https://bsb.wufeng.site',
      role: 'mirror',
      region: 'Cloudflare',
      mode: 'upstream-first',
      ipStack: 'All',
      owner: 'wufeng5702',
      providerName: 'wufeng5702',
    ),
  ];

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

  static List<String> sanitizeServerList(
    Iterable<dynamic> raw, {
    String? exclude,
  }) {
    final excluded = exclude != null ? normalizeServer(exclude) : '';
    final seen = <String>{};
    final result = <String>[];
    for (final item in raw) {
      if (item is! String) continue;
      final normalized = normalizeServer(item);
      if (normalized.isEmpty ||
          !isValidServer(normalized) ||
          legacyDefaultServers.contains(normalized) ||
          normalized == excluded) {
        continue;
      }
      if (seen.add(normalized)) {
        result.add(normalized);
      }
    }
    return result;
  }

  static List<String> buildCandidateServers({
    required String primaryServer,
    Iterable<String> customBackups = const [],
    Iterable<SponsorBlockServerNode> catalogNodes = const [],
    bool includeCatalogFallback = true,
    bool writableOnly = false,
  }) {
    final primary = resolveServer(primaryServer);
    final seen = <String>{primary};
    final candidates = <String>[primary];

    for (final backup in sanitizeServerList(customBackups, exclude: primary)) {
      if (seen.add(backup)) {
        candidates.add(backup);
      }
    }

    if (!includeCatalogFallback) {
      return candidates;
    }

    final nodes = catalogNodes.isNotEmpty ? catalogNodes : builtinServers;
    final tier1 = <String>[];
    final tier2 = <String>[];
    final tier3 = <String>[];

    for (final node in nodes) {
      if (writableOnly && node.isReadOnly) continue;
      final url = normalizeServer(node.url);
      if (url.isEmpty || !isValidServer(url) || !seen.add(url)) {
        continue;
      }
      if (node.isIpv6Only) {
        tier3.add(url);
      } else if (node.isPrimary) {
        tier1.add(url);
      } else {
        tier2.add(url);
      }
    }

    candidates
      ..addAll(tier1)
      ..addAll(tier2)
      ..addAll(tier3);
    return candidates;
  }

  static SponsorBlockServerNode? pickRecommendedNode(
    List<SponsorBlockServerNode> nodes,
    Map<String, SponsorBlockProbeResult> results,
  ) {
    final available = nodes.where((node) {
      final result = results[node.url];
      return result != null && result.isAvailable;
    }).toList();

    if (available.isEmpty) return null;

    available.sort((a, b) {
      final scoreA = results[a.url]!.scoreMs;
      final scoreB = results[b.url]!.scoreMs;
      if (scoreA != scoreB) return scoreA.compareTo(scoreB);
      if (a.isPrimary != b.isPrimary) return a.isPrimary ? -1 : 1;
      return 0;
    });

    for (final node in available) {
      if (!node.isReadOnly) return node;
    }
    return available.first;
  }

  static bool isValidSkipSegmentsProbePayload(dynamic data) {
    dynamic decoded = data;
    if (decoded is String) {
      try {
        decoded = jsonDecode(decoded);
      } catch (_) {
        return false;
      }
    }
    if (decoded is! List) return false;
    for (final item in decoded) {
      if (item is! Map) return false;
      if (item['videoID'] is! String || item['segments'] is! List) {
        return false;
      }
    }
    return true;
  }
}
