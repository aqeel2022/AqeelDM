/// Abstract interface for settings storage
abstract interface class SettingsRepository {
  /// Get a setting value by key
  Future<String?> get(String key);

  /// Get a setting with a default value
  Future<String> getOrDefault(String key, String defaultValue);

  /// Set a setting value
  Future<void> set(String key, String value);

  /// Delete a setting
  Future<void> delete(String key);

  /// Watch a setting for changes
  Stream<String?> watch(String key);

  /// Get all settings as a map
  Future<Map<String, String>> getAll();

  /// Reset all settings to defaults
  Future<void> resetToDefaults();
}
