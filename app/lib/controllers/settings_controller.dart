import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/settings.dart';
import '../services/remote_service.dart';

class SettingsController extends GetxController {
  final _remote = Get.find<RemoteService>();

  final settings = AppSettings.defaultSettings.obs;

  static const _keyRemoteUrl = 'remoteUrl';

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final s = AppSettings(remoteUrl: prefs.getString(_keyRemoteUrl) ?? '');
    settings.value = s;
    _remote.configure(s.remoteUrl);
  }

  Future<void> save(AppSettings updated) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyRemoteUrl, updated.remoteUrl);
    settings.value = updated;
    _remote.configure(updated.remoteUrl);
  }
}
