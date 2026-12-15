import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/server_node.dart';
import 'package:PiliPlus/models/common/sponsor_block/skip_type.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/utils/sponsor_block_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SponsorBlockUtils.normalizeServer', () {
    test('trims whitespace, lowercases scheme/host, and strips trailing slashes', () {
      expect(
        SponsorBlockUtils.normalizeServer('  HTTPS://BSB.PRTS.CC///  '),
        'https://bsb.prts.cc',
      );
      expect(
        SponsorBlockUtils.normalizeServer('https://bsb.nkbe.top:11451/'),
        'https://bsb.nkbe.top:11451',
      );
      expect(
        SponsorBlockUtils.normalizeServer('https://bsb.prts.cc:443/sub/'),
        'https://bsb.prts.cc/sub',
      );
      expect(SponsorBlockUtils.normalizeServer('   '), '');
    });
  });

  group('SponsorBlockUtils.isValidServer', () {
    test('accepts valid http/https server origins and rejects invalid inputs', () {
      expect(SponsorBlockUtils.isValidServer('https://bsb.prts.cc'), isTrue);
      expect(
        SponsorBlockUtils.isValidServer('http://127.0.0.1:9876/'),
        isTrue,
      );
      expect(SponsorBlockUtils.isValidServer(''), isFalse);
      expect(SponsorBlockUtils.isValidServer('bsb.prts.cc'), isFalse);
      expect(SponsorBlockUtils.isValidServer('ftp://bsb.prts.cc'), isFalse);
      expect(
        SponsorBlockUtils.isValidServer('https://user:pass@bsb.prts.cc'),
        isFalse,
      );
      expect(
        SponsorBlockUtils.isValidServer('https://bsb.prts.cc/?a=1'),
        isFalse,
      );
      expect(
        SponsorBlockUtils.isValidServer('https://bsb.prts.cc/#frag'),
        isFalse,
      );
    });
  });

  group('SponsorBlockUtils.resolveServer', () {
    test('falls back to default for empty or legacy official domains', () {
      expect(
        SponsorBlockUtils.resolveServer(null),
        HttpString.sponsorBlockBaseUrl,
      );
      expect(
        SponsorBlockUtils.resolveServer('  '),
        HttpString.sponsorBlockBaseUrl,
      );
      for (final legacy in SponsorBlockUtils.legacyDefaultServers) {
        expect(
          SponsorBlockUtils.resolveServer('$legacy/'),
          HttpString.sponsorBlockBaseUrl,
        );
      }
    });

    test('preserves and normalizes custom user server addresses', () {
      expect(
        SponsorBlockUtils.resolveServer('https://bsb.konfan.cn/'),
        'https://bsb.konfan.cn',
      );
      expect(
        SponsorBlockUtils.resolveServer('http://127.0.0.1:9876/'),
        'http://127.0.0.1:9876',
      );
    });
  });

  group('SegmentModel.tryFromItemModel', () {
    test('parses valid segment and single-point poi segment', () {
      final skipItem = SegmentItemModel(
        category: 'sponsor',
        actionType: 'skip',
        segment: [1000, 5000],
        uuid: 'uuid-1',
      );
      final parsedSkip = SegmentModel.tryFromItemModel(skipItem, null);
      expect(parsedSkip, isNotNull);
      expect(parsedSkip!.segmentType, SegmentType.sponsor);
      expect(parsedSkip.segment, (1000, 5000));
      expect(parsedSkip.skipType, isA<SkipType>());

      final poiItem = SegmentItemModel(
        category: 'poi_highlight',
        actionType: 'poi',
        segment: [12000],
        uuid: 'uuid-poi',
      );
      final parsedPoi = SegmentModel.tryFromItemModel(poiItem, null);
      expect(parsedPoi, isNotNull);
      expect(parsedPoi!.segment, (12000, 12000));
    });

    test('returns null for unknown categories or malformed segments', () {
      expect(
        SegmentModel.tryFromItemModel(
          SegmentItemModel(
            category: 'aigc_overall',
            actionType: 'full',
            segment: [0, 0],
            uuid: 'uuid-aigc',
          ),
          null,
        ),
        isNull,
      );
      expect(
        SegmentModel.tryFromItemModel(
          SegmentItemModel(
            category: 'sponsor',
            actionType: 'skip',
            segment: [],
            uuid: 'uuid-empty',
          ),
          null,
        ),
        isNull,
      );
      expect(
        SegmentModel.tryFromItemModel(
          SegmentItemModel(
            category: 'sponsor',
            actionType: 'skip',
            segment: [1000],
            uuid: 'uuid-single',
          ),
          null,
        ),
        isNull,
      );
      expect(
        SegmentModel.tryFromItemModel(
          SegmentItemModel(
            category: 'sponsor',
            actionType: 'skip',
            segment: [5000, 1000],
            uuid: 'uuid-reversed',
          ),
          null,
        ),
        isNull,
      );
    });
  });

  group('SponsorBlockServerCatalog.tryParseJson', () {
    test('parses v4 JSON, deduplicates URLs, and normalizes ipStack', () {
      const rawJson = '''
{
  "schemaVersion": 4,
  "updatedAt": "2026-12-14",
  "servers": [
    {
      "owner": "BilibiliSponsorBlock",
      "url": "HTTPS://BSB.PRTS.CC/",
      "role": "primary",
      "region": "SG",
      "mode": "read-write",
      "ipStack": "all",
      "provider": {"name": "Re:BilibiliSponsorBlock"}
    },
    {
      "owner": "dup",
      "url": "https://bsb.prts.cc",
      "role": "mirror"
    },
    {
      "owner": "bad",
      "url": "ftp://invalid.example.com"
    },
    {
      "owner": "HSSkyBoy",
      "url": "https://bsb.nkbe.top/",
      "role": "mirror",
      "region": "TW",
      "mode": "upstream-first",
      "ipStack": "ipv6",
      "provider": {"name": "NkBe"}
    }
  ]
}
''';
      final catalog = SponsorBlockServerCatalog.tryParseJson(rawJson);
      expect(catalog, isNotNull);
      expect(catalog!.updatedAt, '2026-12-14');
      expect(catalog.source, 'online');
      expect(catalog.servers.length, 2);

      final first = catalog.servers[0];
      expect(first.url, 'https://bsb.prts.cc');
      expect(first.isPrimary, isTrue);
      expect(first.ipStack, 'All');
      expect(first.providerName, 'Re:BilibiliSponsorBlock');

      final second = catalog.servers[1];
      expect(second.url, 'https://bsb.nkbe.top');
      expect(second.isIpv6Only, isTrue);
      expect(second.ipStack, 'IPv6');
    });

    test('returns null for malformed JSON or empty valid server list', () {
      expect(SponsorBlockServerCatalog.tryParseJson('{not-json'), isNull);
      expect(
        SponsorBlockServerCatalog.tryParseJson({'servers': []}),
        isNull,
      );
      expect(
        SponsorBlockServerCatalog.tryParseJson({
          'servers': [
            {'url': 'not-a-url'},
          ],
        }),
        isNull,
      );
    });
  });

  group('SponsorBlockUtils.builtinServers', () {
    test('contains 16 unique valid server URLs', () {
      expect(SponsorBlockUtils.builtinServers.length, 16);
      final urls = SponsorBlockUtils.builtinServers.map((e) => e.url).toList();
      expect(urls.toSet().length, 16);
      for (final url in urls) {
        expect(SponsorBlockUtils.isValidServer(url), isTrue);
      }
    });
  });

  group('SponsorBlockUtils.sanitizeServerList', () {
    test('normalizes, filters legacy/invalid entries, and excludes primary', () {
      final sanitized = SponsorBlockUtils.sanitizeServerList(
        [
          'https://bsb.prts.cc/',
          'https://www.bsbsb.top',
          'https://bsb.konfan.cn/',
          'HTTPS://BSB.KONFAN.CN',
          'ftp://bad.example.com',
          'https://bsb.zengjt.com',
          123,
        ],
        exclude: 'https://bsb.prts.cc',
      );
      expect(sanitized, [
        'https://bsb.konfan.cn',
        'https://bsb.zengjt.com',
      ]);
    });
  });

  group('SponsorBlockUtils.buildCandidateServers', () {
    test('orders primary, custom backups, non-v6 primaries, non-v6 mirrors, then IPv6-only', () {
      const nodes = [
        SponsorBlockServerNode(
          url: 'https://v6.example.com',
          role: 'mirror',
          ipStack: 'IPv6',
        ),
        SponsorBlockServerNode(
          url: 'https://mirror-ro.example.com',
          role: 'mirror',
          mode: 'read-only',
          ipStack: 'IPv4',
        ),
        SponsorBlockServerNode(
          url: 'https://mirror-rw.example.com',
          role: 'mirror',
          mode: 'read-write',
          ipStack: 'All',
        ),
        SponsorBlockServerNode(
          url: 'https://primary2.example.com',
          role: 'primary',
          mode: 'read-write',
          ipStack: 'All',
        ),
      ];

      final full = SponsorBlockUtils.buildCandidateServers(
        primaryServer: 'https://bsb.prts.cc/',
        customBackups: const ['https://custom.example.com/'],
        catalogNodes: nodes,
      );
      expect(full, [
        'https://bsb.prts.cc',
        'https://custom.example.com',
        'https://primary2.example.com',
        'https://mirror-ro.example.com',
        'https://mirror-rw.example.com',
        'https://v6.example.com',
      ]);

      final writableOnly = SponsorBlockUtils.buildCandidateServers(
        primaryServer: 'https://bsb.prts.cc',
        catalogNodes: nodes,
        writableOnly: true,
      );
      expect(writableOnly.contains('https://mirror-ro.example.com'), isFalse);

      final customOnly = SponsorBlockUtils.buildCandidateServers(
        primaryServer: 'https://bsb.prts.cc',
        customBackups: const ['https://custom.example.com'],
        catalogNodes: nodes,
        includeCatalogFallback: false,
      );
      expect(customOnly, [
        'https://bsb.prts.cc',
        'https://custom.example.com',
      ]);
    });
  });

  group('SponsorBlockUtils.pickRecommendedNode', () {
    test('prefers fastest writable node and falls back to read-only if needed', () {
      const roNode = SponsorBlockServerNode(
        url: 'https://ro.example.com',
        mode: 'read-only',
      );
      const rwNode = SponsorBlockServerNode(
        url: 'https://rw.example.com',
        mode: 'read-write',
      );
      const downNode = SponsorBlockServerNode(
        url: 'https://down.example.com',
        mode: 'read-write',
      );

      final results = {
        roNode.url: const SponsorBlockProbeResult(
          url: 'https://ro.example.com',
          isAvailable: true,
          isReady: true,
          readyLatencyMs: 20,
          segmentsLatencyMs: 20,
        ),
        rwNode.url: const SponsorBlockProbeResult(
          url: 'https://rw.example.com',
          isAvailable: true,
          isReady: true,
          readyLatencyMs: 50,
          segmentsLatencyMs: 60,
        ),
        downNode.url: const SponsorBlockProbeResult(
          url: 'https://down.example.com',
          isAvailable: false,
          isReady: false,
          errorReason: 'HTTP 502',
        ),
      };

      expect(
        SponsorBlockUtils.pickRecommendedNode(
          const [roNode, rwNode, downNode],
          results,
        )?.url,
        rwNode.url,
      );

      expect(
        SponsorBlockUtils.pickRecommendedNode(
          const [roNode, downNode],
          results,
        )?.url,
        roNode.url,
      );

      expect(
        SponsorBlockUtils.pickRecommendedNode(const [downNode], results),
        isNull,
      );
    });
  });

  group('SponsorBlockUtils.isValidSkipSegmentsProbePayload', () {
    test('validates JSON array payloads and rejects HTML or malformed objects', () {
      expect(SponsorBlockUtils.isValidSkipSegmentsProbePayload('[]'), isTrue);
      expect(
        SponsorBlockUtils.isValidSkipSegmentsProbePayload([
          {
            'videoID': 'BV1xx',
            'segments': [
              {'UUID': '1'},
            ],
          },
        ]),
        isTrue,
      );
      expect(
        SponsorBlockUtils.isValidSkipSegmentsProbePayload(
          '<html><body>Maintenance</body></html>',
        ),
        isFalse,
      );
      expect(
        SponsorBlockUtils.isValidSkipSegmentsProbePayload([
          {'videoID': 123, 'segments': []},
        ]),
        isFalse,
      );
      expect(
        SponsorBlockUtils.isValidSkipSegmentsProbePayload({'ok': true}),
        isFalse,
      );
    });
  });
}
