import 'package:drift/drift.dart';

part 'app_database.g.dart';

// --- TABLES ---

@DataClassName('DownloadTableData')
class Downloads extends Table {
  TextColumn get id => text()();
  TextColumn get url => text()();
  TextColumn get filename => text()();
  TextColumn get savePath => text()();
  IntColumn get totalSize => integer().withDefault(const Constant(0))();
  IntColumn get downloadedSize => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  IntColumn get priority => integer().withDefault(const Constant(5))();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  IntColumn get connections => integer().withDefault(const Constant(8))();
  IntColumn get speedLimit => integer().withDefault(const Constant(0))();
  TextColumn get checksumSha256 => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get errorMessage => text().nullable()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get metadata => text().nullable()(); // JSON string for video/torrent info

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('DownloadSegmentTableData')
class DownloadSegments extends Table {
  TextColumn get id => text()();
  TextColumn get downloadId => text().references(Downloads, #id, onDelete: KeyAction.cascade)();
  IntColumn get indexNum => integer()();
  IntColumn get startByte => integer()();
  IntColumn get endByte => integer()();
  IntColumn get downloaded => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get tempFile => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CategoryTableData')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
  TextColumn get savePath => text().nullable()();
  TextColumn get extensions => text().nullable()(); // Comma-separated file extensions

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('AppSettingTableData')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
}

// --- DATABASE CLASS ---

@DriftDatabase(
  tables: [Downloads, DownloadSegments, Categories, AppSettings],
  daos: [DownloadsDao, CategoriesDao, SettingsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(QueryExecutor e) : super(e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          // Seed initial system categories
          await batch((b) {
            b.insertAll(categories, [
              const CategoriesCompanion(
                id: Value('system_all'),
                name: Value('All Downloads'),
                icon: Value('list'),
                color: Value('0xFF2563EB'),
              ),
              const CategoriesCompanion(
                id: Value('system_videos'),
                name: Value('Videos'),
                icon: Value('movie'),
                color: Value('0xFFEF4444'),
                extensions: Value('mp4,mkv,avi,mov,wmv,flv,webm'),
              ),
              const CategoriesCompanion(
                id: Value('system_music'),
                name: Value('Music'),
                icon: Value('music_note'),
                color: Value('0xFF10B981'),
                extensions: Value('mp3,flac,wav,ogg,m4a'),
              ),
              const CategoriesCompanion(
                id: Value('system_docs'),
                name: Value('Documents'),
                icon: Value('description'),
                color: Value('0xFFF59E0B'),
                extensions: Value('pdf,doc,docx,xls,xlsx,ppt,pptx,txt'),
              ),
              const CategoriesCompanion(
                id: Value('system_archives'),
                name: Value('Archives'),
                icon: Value('inventory_2'),
                color: Value('0xFF8B5CF6'),
                extensions: Value('zip,rar,7z,tar,gz'),
              ),
            ]);
          });
        },
      );
}

// --- DAOs ---

@DriftAccessor(tables: [Downloads])
class DownloadsDao extends DatabaseAccessor<AppDatabase> with _$DownloadsDaoMixin {
  DownloadsDao(AppDatabase db) : super(db);

  Stream<List<DownloadTableData>> watchAllDownloads() => select(downloads).watch();
  Future<List<DownloadTableData>> getAllDownloads() => select(downloads).get();
  Future<DownloadTableData?> getDownloadById(String id) =>
      (select(downloads)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> insertDownload(DownloadTableData data) => into(downloads).insert(data, mode: InsertMode.insertOrReplace);
  Future<bool> updateDownload(Insertable<DownloadTableData> data) => update(downloads).replace(data);
  Future<int> deleteDownload(String id) => (delete(downloads)..where((t) => t.id.equals(id))).go();
}

@DriftAccessor(tables: [Categories])
class CategoriesDao extends DatabaseAccessor<AppDatabase> with _$CategoriesDaoMixin {
  CategoriesDao(AppDatabase db) : super(db);

  Stream<List<CategoryTableData>> watchAllCategories() => select(categories).watch();
  Future<List<CategoryTableData>> getAllCategories() => select(categories).get();
  Future<int> insertCategory(CategoryTableData data) => into(categories).insert(data, mode: InsertMode.insertOrReplace);
  Future<int> deleteCategory(String id) => (delete(categories)..where((t) => t.id.equals(id))).go();
}

@DriftAccessor(tables: [AppSettings])
class SettingsDao extends DatabaseAccessor<AppDatabase> with _$SettingsDaoMixin {
  SettingsDao(AppDatabase db) : super(db);

  Future<AppSettingTableData?> getSetting(String key) =>
      (select(appSettings)..where((t) => t.key.equals(key))).getSingleOrNull();
  Future<int> setSetting(AppSettingTableData data) => into(appSettings).insert(data, mode: InsertMode.insertOrReplace);
}
