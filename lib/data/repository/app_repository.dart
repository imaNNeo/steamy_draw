import 'package:steamy_draw/data/datasource/local/bundled_data_source.dart';
import 'package:steamy_draw/data/datasource/local/shared_pref_data_source.dart';
import 'package:steamy_draw/data/datasource/remote/app_data_source.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';

class AppRepository {
  static final AppRepository _singleton = AppRepository._internal();

  factory AppRepository() => _singleton;

  AppRepository._internal();

  final _bundledDataSource = BundledDataSource();
  final _remoteDataSource = AppDataSource();
  final _sharedPrefDataSource = SharedPrefDataSource();

  /// Bundled content plus the server content cached so far. Never waits for the
  /// network, so it works on a first run without a connection.
  Future<AppDataEntity> getAppData() async {
    final bundled = await _bundledDataSource.getAppData();
    final cached = await _sharedPrefDataSource.readAppData();
    return cached == null ? bundled : bundled.mergedWith(cached);
  }

  /// Which steams and snows, by slug, the user has had on the glass.
  Future<Set<String>> getTried() => _sharedPrefDataSource.readTried();

  Future<void> saveTried(Set<String> slugs) =>
      _sharedPrefDataSource.writeTried(slugs);

  /// Fetches new server content for next time, if the cached copy is old.
  /// Failing is fine: the app keeps what it has.
  Future<void> refreshInBackground() async {
    try {
      final cached = await _sharedPrefDataSource.readAppData();
      if (cached != null && !await _isExpired(cached)) {
        return;
      }
      final remote = await _remoteDataSource.getAppData();
      await _sharedPrefDataSource.writeAppData(remote);
    } catch (_) {}
  }

  Future<bool> _isExpired(AppDataEntity appData) async {
    final age =
        DateTime.now().millisecondsSinceEpoch -
        await _sharedPrefDataSource.getAppDataLastWriteTime();
    return age > appData.expiresAfter;
  }
}
