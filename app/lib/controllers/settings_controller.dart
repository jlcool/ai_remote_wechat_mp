import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/settings.dart';
import '../services/backend_service.dart';

class SettingsController extends GetxController {
  final backendService = Get.find<BackendService>();

  final settings = AppSettings.defaultSettings.obs;

  static const _keyUrl      = 'backendUrl';
  static const _keyApiKey   = 'apiKey';
  static const _keyProvider = 'aiProvider';
  static const _keyModel    = 'aiModel';
  // 存 -1 表示已禁用，其他正数为秒数
  static const _keyRefresh  = 'screenshotRefreshInterval';

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final rawInterval = prefs.getDouble(_keyRefresh);
    settings.value = AppSettings(
      backendUrl: prefs.getString(_keyUrl)  ?? AppSettings.defaultSettings.backendUrl,
      apiKey:     prefs.getString(_keyApiKey) ?? '',
      aiProvider: prefs.getString(_keyProvider) ?? AppSettings.defaultSettings.aiProvider,
      aiModel:    prefs.getString(_keyModel) ?? AppSettings.defaultSettings.aiModel,
      screenshotRefreshInterval: rawInterval == null
          ? AppSettings.defaultSettings.screenshotRefreshInterval
          : (rawInterval < 0 ? null : rawInterval),
    );
    backendService.configure(settings.value);
  }

  Future<void> save(AppSettings updated) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUrl,      updated.backendUrl);
    await prefs.setString(_keyApiKey,   updated.apiKey);
    await prefs.setString(_keyProvider, updated.aiProvider);
    await prefs.setString(_keyModel,    updated.aiModel);
    // null 存为 -1
    await prefs.setDouble(_keyRefresh,
        updated.screenshotRefreshInterval ?? -1.0);
    settings.value = updated;
    backendService.configure(updated);
  }
}
