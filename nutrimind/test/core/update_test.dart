import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/update/update_models.dart';

void main() {
  group('compareVersions', () {
    test('orders dotted versions numerically', () {
      expect(compareVersions('0.2.0', '0.1.0'), greaterThan(0));
      expect(compareVersions('0.1.0', '0.2.0'), lessThan(0));
      expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
      expect(compareVersions('0.1.0', '0.1.0'), 0);
    });

    test('ignores v prefix, build metadata and missing segments', () {
      expect(compareVersions('v0.1.0', '0.1.0'), 0);
      expect(compareVersions('0.1.0+7', '0.1.0'), 0);
      expect(compareVersions('1.2', '1.2.0'), 0);
      expect(compareVersions('v0.1.1', '0.1'), greaterThan(0));
    });
  });

  group('parseLatestRelease', () {
    Map<String, dynamic> payload(List<Map<String, dynamic>> assets) {
      return <String, dynamic>{
        'tag_name': 'v0.2.0',
        'body': '## What\'s Changed\r\n* Food database update',
        'assets': assets,
      };
    }

    test('prefers the arm64 APK and reads its digest', () {
      final release = parseLatestRelease(payload(<Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'NutriMind-0.2.0-x86_64.apk',
          'browser_download_url': 'https://example.com/x86.apk',
          'size': 100,
          'digest': 'sha256:bbbb',
        },
        <String, dynamic>{
          'name': 'NutriMind-0.2.0-arm64.apk',
          'browser_download_url': 'https://example.com/arm64.apk',
          'size': 200,
          'digest': 'sha256:ABCDEF',
        },
        <String, dynamic>{
          'name': 'NutriMind-0.2.0-arm64.aab',
          'browser_download_url': 'https://example.com/arm64.aab',
          'size': 300,
        },
      ]));

      expect(release.version, '0.2.0');
      expect(release.tag, 'v0.2.0');
      expect(release.downloadUrl, 'https://example.com/arm64.apk');
      expect(release.sizeBytes, 200);
      expect(release.sha256, 'abcdef');
      expect(release.notes, contains('Food database update'));
    });

    test('falls back to any APK when no arm64 asset exists', () {
      final release = parseLatestRelease(payload(<Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'NutriMind-0.2.0.apk',
          'browser_download_url': 'https://example.com/app.apk',
          'size': 200,
        },
      ]));
      expect(release.downloadUrl, 'https://example.com/app.apk');
      expect(release.sha256, isNull);
    });

    test('throws when the release has no APK asset', () {
      expect(
        () => parseLatestRelease(payload(<Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'NutriMind-0.2.0.aab',
            'browser_download_url': 'https://example.com/app.aab',
          },
        ])),
        throwsA(isA<UpdateException>()),
      );
    });

    test('uses a friendly fallback when notes are empty', () {
      final release = parseLatestRelease(<String, dynamic>{
        'tag_name': 'v0.2.0',
        'body': '',
        'assets': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'NutriMind-0.2.0-arm64.apk',
            'browser_download_url': 'https://example.com/app.apk',
            'size': 10,
          },
        ],
      });
      expect(release.notes, isNotEmpty);
    });
  });

  test('cleanReleaseNotes strips light Markdown', () {
    final notes = cleanReleaseNotes('## What\'s Changed\n**Important** `fix`');
    expect(notes, contains('What\'s Changed'));
    expect(notes, isNot(contains('#')));
    expect(notes, isNot(contains('**')));
    expect(notes, isNot(contains('`')));
  });
}
