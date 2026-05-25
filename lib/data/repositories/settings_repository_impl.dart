import '../database/app_database.dart';
import '../../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final AppDatabase _db;

  SettingsRepositoryImpl(this._db);

  @override
  Future<String?> get(String key) async {
    final record = await _db.settingsDao.getSetting(key);
    return record?.value;
  }

  @override
  Future<String> getOrDefault(String key, String defaultValue) async {
    final value = await get(key);
    return value ?? defaultValue;
  }

  @override
  Future<void> set(String key, String value) async {
    await _db.settingsDao.setSetting(AppSettingTableData(
      key: key,
      value: value,
      updatedAt: DateTime.now(),
    ));
  }

  @override
  Future<void> delete(String key) async {
    await (_db.delete(_db.appSettings)..where((t) => t.key.equals(key))).go();
  }

  @override
  Stream<String?> watch(String key) {
    return (_db.select(_db.appSettings)..where((t) => t.key.equals(key)))
        .watchSingleOrNull()
        .map((record) => record?.value);
  }

  @override
  Future<Map<String, String>> getAll() async {
    final records = await _db.select(_db.appSettings).get();
    return {for (var r in records) r.key: r.value};
  }

  @override
  Future<void> resetToDefaults() async {
    await _db.delete(_db.appSettings).go();
  }
}
