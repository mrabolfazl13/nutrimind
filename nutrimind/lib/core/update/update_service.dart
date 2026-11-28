import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'update_models.dart';

const String updateChannelName = 'ai.nutrimind.nutrimind/updater';
const String updateRepository = 'mrabolfazl13/nutrimind';
const Duration _networkTimeout = Duration(seconds: 25);
const Duration _downloadTimeout = Duration(seconds: 45);

enum InstallStatus { started, permissionRequired }

/// Talks to the public GitHub release feed and installs the downloaded APK.
///
/// The app is offline-first; this service only runs when the user asks for an
/// update or when the daily automatic check is enabled.
class UpdateService {
  UpdateService({
    MethodChannel? channel,
    HttpClient Function()? httpClientFactory,
  })  : _channel = channel ?? const MethodChannel(updateChannelName),
        _httpClientFactory = httpClientFactory ?? HttpClient.new;

  final MethodChannel _channel;
  final HttpClient Function() _httpClientFactory;

  String? _cachedVersion;

  Future<String> currentVersion() async {
    final cached = _cachedVersion;
    if (cached != null) return cached;
    String version;
    try {
      version = await _channel.invokeMethod<String>('getVersion') ?? '';
    } on MissingPluginException {
      version = '';
    } on PlatformException {
      version = '';
    }
    _cachedVersion = version.trim().isEmpty ? '0.0.0' : version.trim();
    return _cachedVersion!;
  }

  /// Returns the latest published release, or `null` when the project has no
  /// release yet. Throws [UpdateException] with a Persian message on failure.
  Future<AppRelease?> fetchLatestRelease() async {
    final client = _httpClientFactory()..connectionTimeout = _networkTimeout;
    try {
      final request = await client
          .getUrl(Uri.parse(
            'https://api.github.com/repos/' + updateRepository + '/releases/latest',
          ))
          .timeout(_networkTimeout);
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'NutriMind-Android');
      final response = await request.close().timeout(_networkTimeout);
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_networkTimeout);
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) {
        throw UpdateException(
          'دریافت اطلاعات به‌روزرسانی ناموفق بود (کد ' +
              response.statusCode.toString() +
              ').',
        );
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const UpdateException('پاسخ سرویس به‌روزرسانی قابل خواندن نیست.');
      }
      return parseLatestRelease(decoded);
    } on TimeoutException {
      throw const UpdateException('سرویس به‌روزرسانی پاسخ نداد؛ اتصال را بررسی کن.');
    } on SocketException {
      throw const UpdateException('اتصال به اینترنت برقرار نشد.');
    } on HandshakeException {
      throw const UpdateException('اتصال امن به سرویس به‌روزرسانی برقرار نشد.');
    } on FormatException {
      throw const UpdateException('پاسخ سرویس به‌روزرسانی معتبر نیست.');
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads the APK and verifies its size and SHA-256 digest.
  Future<File> download(
    AppRelease release, {
    void Function(double progress)? onProgress,
  }) async {
    final cache = await getTemporaryDirectory();
    final directory = Directory(cache.path + Platform.pathSeparator + 'updates');
    await directory.create(recursive: true);
    await _removeOldApks(directory);

    final safeVersion =
        release.version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '-');
    final file = File(
      directory.path + Platform.pathSeparator + 'NutriMind-' + safeVersion + '.apk',
    );
    if (await file.exists()) await file.delete();

    final client = _httpClientFactory()..connectionTimeout = _networkTimeout;
    RandomAccessFile? output;
    try {
      final request = await client
          .getUrl(Uri.parse(release.downloadUrl))
          .timeout(_networkTimeout);
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/octet-stream')
        ..set(HttpHeaders.acceptEncodingHeader, 'identity')
        ..set(HttpHeaders.userAgentHeader, 'NutriMind-Android');
      final response = await request.close().timeout(_networkTimeout);
      if (response.statusCode != 200) {
        throw UpdateException(
          'دانلود نسخهٔ جدید ناموفق بود (کد ' +
              response.statusCode.toString() +
              ').',
        );
      }

      final declared = response.contentLength;
      final total = declared > 0 ? declared : release.sizeBytes;
      if (total > 250 * 1024 * 1024) {
        throw const UpdateException('حجم فایل به‌روزرسانی غیرعادی است.');
      }

      final handle = await file.open(mode: FileMode.write);
      output = handle;
      final digestSink = _DigestSink();
      final hasher = sha256.startChunkedConversion(digestSink);
      var received = 0;
      try {
        await for (final chunk in response.timeout(_downloadTimeout)) {
          await handle.writeFrom(chunk);
          hasher.add(chunk);
          received += chunk.length;
          if (total > 0) {
            onProgress?.call((received / total).clamp(0.0, 1.0));
          }
        }
      } finally {
        hasher.close();
        await handle.flush();
        await handle.close();
        output = null;
      }

      if (received == 0) {
        throw const UpdateException('فایل دانلودشده خالی است.');
      }
      if (total > 0 && received != total) {
        throw const UpdateException('دانلود کامل نشد؛ دوباره تلاش کن.');
      }
      final expected = release.sha256;
      final actual = digestSink.value?.toString();
      if (expected != null && actual != null && expected != actual) {
        throw const UpdateException(
          'فایل دانلودشده با نسخهٔ رسمی مطابقت ندارد و نصب نشد.',
        );
      }
      if (!await _looksLikeApk(file)) {
        throw const UpdateException('فایل دانلودشده یک APK معتبر نیست.');
      }
      onProgress?.call(1);
      return file;
    } on TimeoutException {
      throw const UpdateException('دانلود به‌روزرسانی طول کشید؛ دوباره تلاش کن.');
    } on SocketException {
      throw const UpdateException('اتصال در هنگام دانلود قطع شد.');
    } finally {
      if (output != null) {
        await output.close();
        output = null;
      }
      client.close(force: true);
    }
  }

  Future<void> _removeOldApks(Directory directory) async {
    try {
      await for (final entity in directory.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.apk')) {
          await entity.delete();
        }
      }
    } on FileSystemException {
      // A previous download may still be locked by the installer; ignore.
    }
  }

  Future<bool> _looksLikeApk(File file) async {
    try {
      final handle = await file.open();
      try {
        final header = await handle.read(4);
        return header.length == 4 &&
            header[0] == 0x50 &&
            header[1] == 0x4B &&
            header[2] == 0x03 &&
            header[3] == 0x04;
      } finally {
        await handle.close();
      }
    } on FileSystemException {
      return false;
    }
  }

  /// Opens the Android package installer. Returns [InstallStatus.permissionRequired]
  /// when the user must first allow installs from this source.
  Future<InstallStatus> install(File file) async {
    try {
      final result = await _channel.invokeMethod<String>(
        'installApk',
        <String, Object?>{'path': file.path},
      );
      if (result == 'permission_required') return InstallStatus.permissionRequired;
      return InstallStatus.started;
    } on MissingPluginException {
      throw const UpdateException('نصب خودکار فقط روی اندروید پشتیبانی می‌شود.');
    } on PlatformException catch (error) {
      throw UpdateException(
        error.message?.trim().isNotEmpty ?? false
            ? error.message!.trim()
            : 'باز کردن نصب‌کننده ناموفق بود.',
      );
    }
  }

  Future<void> openInstallPermissionSettings() async {
    try {
      await _channel.invokeMethod<void>('openInstallSettings');
    } on MissingPluginException {
      // Nothing to open outside Android.
    } on PlatformException {
      // The settings screen is best effort; the user can open it manually.
    }
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
