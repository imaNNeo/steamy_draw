import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/urls.dart';

class AppDataSource {
  Future<AppDataEntity> getAppData() async {
    final response = await Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    ).get<String>(Urls.appDataUrl);
    return AppDataEntity.fromJson(
      jsonDecode(response.data!) as Map<String, dynamic>,
      imageBaseUrl: Urls.baseUrl,
    );
  }
}
