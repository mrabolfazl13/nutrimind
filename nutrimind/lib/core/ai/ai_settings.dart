import 'package:drift/drift.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../database/app_database.dart';

class AiConfig {
  const AiConfig({
    this.providerId = 'none',
    this.modelId = '',
    this.baseUrl = 'https://api.openai.com/v1',
    this.onlineEnabled = false,
    this.consentGranted = false,
  });

  final String providerId;
  final String modelId;
  final String baseUrl;
  final bool onlineEnabled;
  final bool consentGranted;

  bool get isConfigured =>
      providerId != 'none' && modelId.isNotEmpty && consentGranted;

  AiConfig copyWith({
    String? providerId,
    String? modelId,
    String? baseUrl,
    bool? onlineEnabled,
    bool? consentGranted,
  }) {
    return AiConfig(
      providerId: providerId ?? this.providerId,
      modelId: modelId ?? this.modelId,
      baseUrl: baseUrl ?? this.baseUrl,
      onlineEnabled: onlineEnabled ?? this.onlineEnabled,
      consentGranted: consentGranted ?? this.consentGranted,
    );
  }
}

class AiSettingsRepository {
  AiSettingsRepository(this._db);

  final AppDatabase _db;
  static const String baseUrlKey = 'ai.base_url';

  Stream<AiConfig> watch() {
    return (_db.select(_db.aiSettings)..where((t) => t.id.equals(1)))
        .watchSingleOrNull()
        .asyncMap((AiSetting? row) async {
      final baseUrl = await _readBaseUrl();
      return _map(row, baseUrl);
    });
  }

  Future<AiConfig> load() async {
    final row = await (_db.select(_db.aiSettings)..where((t) => t.id.equals(1)))
        .getSingleOrNull();
    return _map(row, await _readBaseUrl());
  }

  Future<void> save(AiConfig config) async {
    await _db.into(_db.aiSettings).insertOnConflictUpdate(
      AiSettingsCompanion(
        id: const Value(1),
        providerId: Value(config.providerId),
        modelId: Value(config.modelId),
        onlineEnabled: Value(config.onlineEnabled),
        consentGranted: Value(config.consentGranted),
        updatedAt: Value(DateTime.now()),
      ),
    );
    final settings = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(baseUrlKey)))
        .getSingleOrNull();
    if (settings == null) {
      await _db.into(_db.appSettings).insert(
        AppSettingsCompanion.insert(key: baseUrlKey, value: config.baseUrl),
      );
    } else {
      await (_db.update(_db.appSettings)
            ..where((t) => t.key.equals(baseUrlKey)))
          .write(AppSettingsCompanion(value: Value(config.baseUrl)));
    }
  }

  Future<String> _readBaseUrl() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(baseUrlKey)))
        .getSingleOrNull();
    return row?.value ?? 'https://api.openai.com/v1';
  }

  AiConfig _map(AiSetting? row, String baseUrl) {
    if (row == null) return AiConfig(baseUrl: baseUrl);
    return AiConfig(
      providerId: row.providerId,
      modelId: row.modelId,
      baseUrl: baseUrl,
      onlineEnabled: row.onlineEnabled,
      consentGranted: row.consentGranted,
    );
  }
}

/// The API key lives in the platform keystore, never in SQLite.
class SecureKeyStore {
  SecureKeyStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const String _key = 'nutrimind.ai.api_key';

  Future<String?> read() => _storage.read(key: _key);

  Future<void> write(String value) => _storage.write(key: _key, value: value);

  Future<void> delete() => _storage.delete(key: _key);

  Future<bool> hasKey() async => (await read())?.isNotEmpty ?? false;
}
