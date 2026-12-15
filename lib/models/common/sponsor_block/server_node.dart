import 'dart:convert';

import 'package:PiliPlus/utils/sponsor_block_utils.dart';

class SponsorBlockServerNode {
  final String url;
  final String role;
  final String region;
  final String mode;
  final String ipStack;
  final String owner;
  final String providerName;

  const SponsorBlockServerNode({
    required this.url,
    this.role = 'mirror',
    this.region = '',
    this.mode = '',
    this.ipStack = '',
    this.owner = '',
    this.providerName = '',
  });

  bool get isPrimary => role == 'primary';
  bool get isReadOnly => mode == 'read-only';
  bool get isIpv6Only => ipStack == 'IPv6';

  String get roleLabel => isPrimary ? '主站' : '镜像';

  String get modeLabel => switch (mode) {
    'read-write' => '可读写',
    'upstream-first' => '上游优先',
    'read-only' => '仅读',
    _ => '',
  };

  String get ipStackLabel => switch (ipStack) {
    'IPv4' => '仅 IPv4',
    'IPv6' => '仅 IPv6',
    'All' => '双栈',
    _ => '',
  };

  static String normalizeIpStack(dynamic raw) {
    if (raw is! String) return '';
    return switch (raw.trim().toLowerCase()) {
      'ipv4' => 'IPv4',
      'ipv6' => 'IPv6',
      'all' => 'All',
      _ => '',
    };
  }

  static SponsorBlockServerNode? tryFromJson(Map<String, dynamic> json) {
    final rawUrl = json['url'];
    if (rawUrl is! String) return null;
    final normalizedUrl = SponsorBlockUtils.normalizeServer(rawUrl);
    if (!SponsorBlockUtils.isValidServer(normalizedUrl)) {
      return null;
    }

    final provider = json['provider'];
    final providerName = provider is Map
        ? (provider['name'] as String?)?.trim() ?? ''
        : '';

    return SponsorBlockServerNode(
      url: normalizedUrl,
      role: (json['role'] as String?)?.trim() ?? 'mirror',
      region: (json['region'] as String?)?.trim() ?? '',
      mode: (json['mode'] as String?)?.trim() ?? '',
      ipStack: normalizeIpStack(json['ipStack']),
      owner: (json['owner'] as String?)?.trim() ?? '',
      providerName: providerName,
    );
  }

  Map<String, dynamic> toJson() => {
    'owner': owner,
    'url': url,
    'role': role,
    'region': region,
    'mode': mode,
    if (ipStack.isNotEmpty) 'ipStack': ipStack,
    'provider': {'name': providerName},
  };
}

class SponsorBlockServerCatalog {
  final List<SponsorBlockServerNode> servers;
  final String updatedAt;
  final String source;

  const SponsorBlockServerCatalog({
    required this.servers,
    this.updatedAt = '',
    this.source = 'builtin',
  });

  static SponsorBlockServerCatalog? tryParseJson(
    dynamic raw, {
    String source = 'online',
  }) {
    dynamic decoded = raw;
    if (decoded is String) {
      try {
        decoded = jsonDecode(decoded);
      } catch (_) {
        return null;
      }
    }

    List<dynamic>? rawList;
    String updatedAt = '';
    if (decoded is Map) {
      final list = decoded['servers'];
      if (list is List) {
        rawList = list;
      }
      final rawUpdatedAt = decoded['updatedAt'];
      if (rawUpdatedAt is String) {
        updatedAt = rawUpdatedAt.trim();
      }
    } else if (decoded is List) {
      rawList = decoded;
    }

    if (rawList == null) return null;

    final seen = <String>{};
    final nodes = <SponsorBlockServerNode>[];
    for (final item in rawList) {
      if (item is! Map) continue;
      final node = SponsorBlockServerNode.tryFromJson(
        item.cast<String, dynamic>(),
      );
      if (node != null && seen.add(node.url)) {
        nodes.add(node);
      }
    }

    if (nodes.isEmpty) return null;

    return SponsorBlockServerCatalog(
      servers: nodes,
      updatedAt: updatedAt,
      source: source,
    );
  }

  String toJsonString() => jsonEncode({
    'schemaVersion': 4,
    'updatedAt': updatedAt,
    'servers': servers.map((e) => e.toJson()).toList(),
  });
}

class SponsorBlockProbeResult {
  final String url;
  final bool isAvailable;
  final bool isReady;
  final int? readyLatencyMs;
  final int? segmentsLatencyMs;
  final String? errorReason;

  const SponsorBlockProbeResult({
    required this.url,
    required this.isAvailable,
    required this.isReady,
    this.readyLatencyMs,
    this.segmentsLatencyMs,
    this.errorReason,
  });

  int get scoreMs =>
      isAvailable && segmentsLatencyMs != null ? segmentsLatencyMs! : 1 << 30;
}
