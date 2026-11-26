import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';

/// Local JSON export/import. No network, no third-party service.
class BackupService {
  BackupService(this._db);

  final AppDatabase _db;

  static const int backupVersion = 1;

  Future<File> exportToFile() async {
    final directory = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final file = File(
      directory.path + Platform.pathSeparator + 'nutrimind-backup-' + stamp + '.json',
    );
    await file.writeAsString(jsonEncode(await exportMap()), flush: true);
    return file;
  }

  Future<Map<String, Object?>> exportMap() async {
    final foods = await _db.select(_db.foods).get();
    final portions = await _db.select(_db.foodPortions).get();
    final profiles = await _db.select(_db.profiles).get();
    final entries = await _db.select(_db.mealEntries).get();
    final weights = await _db.select(_db.weightLogs).get();
    final water = await _db.select(_db.waterLogs).get();
    final settings = await _db.select(_db.appSettings).get();
    return <String, Object?>{
      'format': 'nutrimind-backup',
      'version': backupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'foods': foods.map((Food row) => row.toJson()).toList(),
      'portions': portions.map((FoodPortion row) => row.toJson()).toList(),
      'profiles': profiles.map((Profile row) => row.toJson()).toList(),
      'entries': entries.map((MealEntry row) => row.toJson()).toList(),
      'weights': weights.map((WeightLog row) => row.toJson()).toList(),
      'water': water.map((WaterLog row) => row.toJson()).toList(),
      'settings': settings.map((AppSetting row) => row.toJson()).toList(),
    };
  }

  /// Restores a backup created by this app. Foods with the same id are
  /// replaced; unknown ids create new rows through the companion insert.
  Future<void> importMap(Map<String, dynamic> data) async {
    if (data['format'] != 'nutrimind-backup') {
      throw const FormatException('فایل پشتیبان معتبر نیست.');
    }
    final foods = (data['foods'] as List<dynamic>? ?? <dynamic>[])
        .cast<Map<String, dynamic>>();
    await _db.transaction(() async {
      for (final item in foods) {
        final companion = FoodsCompanion.insert(
          id: Value(item['id'] as int),
          nameFa: item['nameFa'] as String,
          category: item['category'] as String,
          caloriesPer100g: (item['caloriesPer100g'] as num).toDouble(),
          nameEn: Value(item['nameEn'] as String?),
          barcode: Value(item['barcode'] as String?),
          proteinPer100g: Value((item['proteinPer100g'] as num).toDouble()),
          carbsPer100g: Value((item['carbsPer100g'] as num).toDouble()),
          fatPer100g: Value((item['fatPer100g'] as num).toDouble()),
          fiberPer100g: Value((item['fiberPer100g'] as num).toDouble()),
          searchKey: Value(item['searchKey'] as String? ?? ''),
        );
        await _db.into(_db.foods).insert(companion, mode: InsertMode.insertOrReplace);
      }
    });
  }

  Future<void> deleteAllUserData() async {
    await _db.transaction(() async {
      await _db.delete(_db.mealEntries).go();
      await _db.delete(_db.waterLogs).go();
      await _db.delete(_db.weightLogs).go();
      await _db.delete(_db.profiles).go();
      await _db.delete(_db.aiSettings).go();
      await (_db.delete(_db.foods)
            ..where((t) => t.isCustom.equals(true)))
          .go();
    });
  }
}
