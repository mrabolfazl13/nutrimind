import 'package:drift/drift.dart';

import '../../utils/dates.dart';
import '../app_database.dart';

class WeightRepository {
  WeightRepository(this._db);

  final AppDatabase _db;

  Stream<List<WeightLog>> watchAll({int limit = 365}) {
    return (_db.select(_db.weightLogs)
          ..orderBy(<OrderClauseGenerator<$WeightLogsTable>>[
            (t) => OrderingTerm.desc(t.logDate),
          ])
          ..limit(limit))
        .watch();
  }

  Future<List<WeightLog>> all({int limit = 365}) {
    return (_db.select(_db.weightLogs)
          ..orderBy(<OrderClauseGenerator<$WeightLogsTable>>[
            (t) => OrderingTerm.desc(t.logDate),
          ])
          ..limit(limit))
        .get();
  }

  Future<WeightLog?> latest() {
    return (_db.select(_db.weightLogs)
          ..orderBy(<OrderClauseGenerator<$WeightLogsTable>>[
            (t) => OrderingTerm.desc(t.logDate),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> upsert({
    required DateTime day,
    required double weightKg,
    double? bodyFatPercent,
    double? waistCm,
    String note = '',
  }) async {
    final key = dateKey(day);
    final existing = await (_db.select(_db.weightLogs)
          ..where((t) => t.logDate.equals(key)))
        .getSingleOrNull();
    if (existing == null) {
      await _db.into(_db.weightLogs).insert(
        WeightLogsCompanion.insert(
          logDate: key,
          weightKg: weightKg,
          bodyFatPercent: Value(bodyFatPercent),
          waistCm: Value(waistCm),
          note: Value(note),
        ),
      );
    } else {
      await (_db.update(_db.weightLogs)
            ..where((t) => t.id.equals(existing.id)))
          .write(WeightLogsCompanion(
        weightKg: Value(weightKg),
        bodyFatPercent: Value(bodyFatPercent),
        waistCm: Value(waistCm),
        note: Value(note),
      ));
    }
  }

  Future<void> delete(int id) async {
    await (_db.delete(_db.weightLogs)..where((t) => t.id.equals(id)))
        .go();
  }

  Future<void> clear() async {
    await _db.delete(_db.weightLogs).go();
  }
}
