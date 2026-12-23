import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';

class SharedPrefDataSource {
  static const _appDataKey = 'app_data_v3';
  static const _appDataLastWriteKey = 'app_data_v3_last_write';
  static const _triedKey = 'tried_steams';

  Future<void> writeAppData(AppDataEntity appData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_appDataKey, jsonEncode(appData.toJson()));
    await prefs.setInt(
      _appDataLastWriteKey,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<Set<String>> readTried() async {
    final prefs = await SharedPreferences.getInstance();
    return {...?prefs.getStringList(_triedKey)};
  }

  Future<void> writeTried(Set<String> slugs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_triedKey, slugs.toList());
  }

  Future<int> getAppDataLastWriteTime() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_appDataLastWriteKey) ?? 0;
  }

  Future<AppDataEntity?> readAppData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_appDataKey);
      if (jsonStr == null || jsonStr.isEmpty) {
        return null;
      }
      return AppDataEntity.fromJson(
        jsonDecode(jsonStr) as Map<String, dynamic>,
      );
    } catch (e) {
      return null;
    }
  }
}
