import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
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
}
