import 'dart:convert';

/// A GitHub release that can be installed on this device.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.tag,
    required this.notes,
    required this.downloadUrl,
    required this.sizeBytes,
    this.sha256,
  });

  /// Version without the leading `v`, e.g. `0.2.0`.
  final String version;
  final String tag;
  final String notes;
  final String downloadUrl;
  final int sizeBytes;
  final String? sha256;

  double get sizeMb => sizeBytes / (1024 * 1024);
}

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Compares dotted numeric versions. `v` prefixes and `+build` suffixes are
/// ignored, and missing segments count as zero (`1.2` == `1.2.0`).
int compareVersions(String left, String right) {
  final a = _versionParts(left);
  final b = _versionParts(right);
  final length = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < length; i++) {
    final l = i < a.length ? a[i] : 0;
    final r = i < b.length ? b[i] : 0;
    if (l != r) return l.compareTo(r);
  }
  return 0;
}

List<int> _versionParts(String version) {
  final core = version.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
  if (core.isEmpty) return const <int>[0];
  return core
      .split(RegExp(r'[.\-]'))
      .map((String part) => int.tryParse(part) ?? 0)
      .toList(growable: false);
}

/// Parses the GitHub `releases/latest` payload and picks the arm64 APK.
AppRelease parseLatestRelease(Map<String, dynamic> json) {
  final tag = (json['tag_name'] as String? ?? '').trim();
  final version = tag.replaceFirst(RegExp(r'^[vV]'), '');
  if (version.isEmpty) {
    throw const UpdateException('نسخهٔ منتشرشده قابل تشخیص نیست.');
  }

  final assets = (json['assets'] as List<dynamic>? ?? <dynamic>[])
      .whereType<Map<String, dynamic>>()
      .where((Map<String, dynamic> asset) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        return name.endsWith('.apk');
      })
      .toList(growable: false);
  if (assets.isEmpty) {
    throw const UpdateException('فایل APK برای این نسخه پیدا نشد.');
  }

  Map<String, dynamic>? picked;
  for (final asset in assets) {
    final name = (asset['name'] as String? ?? '').toLowerCase();
    if (name.contains('arm64') || name.contains('aarch64')) {
      picked = asset;
      break;
    }
  }
  final selected = picked ?? assets.first;

  final url = selected['browser_download_url'] as String? ?? '';
  if (url.isEmpty) {
    throw const UpdateException('لینک دانلود نسخهٔ جدید معتبر نیست.');
  }

  final digest = selected['digest'] as String?;
  final notes = (json['body'] as String? ?? '').trim();
  return AppRelease(
    version: version,
    tag: tag,
    notes: notes.isEmpty
        ? 'بهبود پایداری و رفع اشکال‌های نسخهٔ قبل.'
        : notes,
    downloadUrl: url,
    sizeBytes: (selected['size'] as num?)?.toInt() ?? 0,
    sha256: digest != null && digest.toLowerCase().startsWith('sha256:')
        ? digest.substring('sha256:'.length).toLowerCase()
        : null,
  );
}

/// Human-readable release notes: strips the light Markdown GitHub emits.
String cleanReleaseNotes(String notes) {
  return notes
      .replaceAll('\r\n', '\n')
      .replaceAll(RegExp(r'^#+\s*', multiLine: true), '')
      .replaceAll('**', '')
      .replaceAll('`', '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Encodes a release for tests and debugging.
String encodeRelease(AppRelease release) => jsonEncode(<String, Object?>{
      'version': release.version,
      'tag': release.tag,
      'notes': release.notes,
      'downloadUrl': release.downloadUrl,
      'sizeBytes': release.sizeBytes,
      'sha256': release.sha256,
    });
