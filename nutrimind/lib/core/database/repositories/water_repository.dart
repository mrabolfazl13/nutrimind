import 'package:drift/drift.dart';

import '../../utils/dates.dart';
import '../app_database.dart';

class WaterRepository {
  WaterRepository(this._db);

  final AppDatabase _db;

  Stream<int> watchDay(DateTime day) {
    final key = dateKey(day);
    final query = _db.customSelect(
      'SELECT COALESCE(SUM(milliliters), 0) AS total FROM water_logs WHERE log_date = ?',
      variables: <Variable<Object>>[Variable<String>(key)],
      readsFrom: <ResultSetImplementation<dynamic, dynamic>>{_db.waterLogs},
    ).watchSingle();
    return query.map((QueryRow row) => row.data['total'] as int? ?? 0);
  }

  Future<int> totalFor(DateTime day) async {
    final row = await _db.customSelect(
      'SELECT COALESCE(SUM(milliliters), 0) AS total FROM water_logs WHERE log_date = ?',
      variables: <Variable<Object>>[Variable<String>(dateKey(day))],
    ).getSingle();
    return row.data['total'] as int? ?? 0;
  }

  Future<void> add(DateTime day, int milliliters) async {
    if (milliliters <= 0) return;
    await _db.into(_db.waterLogs).insert(
      WaterLogsCompanion.insert(
        logDate: dateKey(day),
        milliliters: milliliters,
      ),
    );
  }

  Future<List<({String date, int total})>> recent({int days = 14}) async {
    final rows = await _db.customSelect(
      'SELECT log_date, SUM(milliliters) AS total FROM water_logs '
      'GROUP BY log_date ORDER BY log_date DESC LIMIT ?',
      variables: <Variable<Object>>[Variable<int>(days)],
    ).get();
    return rows
        .map((QueryRow row) => (
              date: row.data['log_date'] as String,
              total: row.data['total'] as int? ?? 0,
            ))
        .toList();
  }

  Future<void> resetDay(DateTime day) async {
    await (_db.delete(_db.waterLogs)
          ..where((t) => t.logDate.equals(dateKey(day))))
        .go();
  }

  Future<void> clear() async {
    await _db.delete(_db.waterLogs).go();
  }
}
