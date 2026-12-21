import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/urls.dart';

/// The copy of `app_data.json` and its images that ships inside the app.
class BundledDataSource {
  Future<AppDataEntity> getAppData() async {
    final json = await rootBundle.loadString(Urls.appDataPath);
    return AppDataEntity.fromJson(jsonDecode(json) as Map<String, dynamic>);
  }
}
