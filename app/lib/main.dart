import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'controllers/chat_controller.dart';
import 'controllers/settings_controller.dart';
import 'services/backend_service.dart';
import 'pages/chat_page.dart';
import 'pages/preview_page.dart';

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AI 小程序开发',
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final PageController _pageCtrl;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController(initialPage: 1);
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _pageCtrl.dispose();
    super.dispose();
  }

  void _onPageChanged(int page) {
    if (page == 0) {
      _startRefresh();
    } else {
      _stopRefresh();
    }
  }

  void _startRefresh() {
    final ctrl = Get.find<ChatController>();
    ctrl.fetchScreenshot();
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      ctrl.fetchScreenshot();
    });
  }

  void _stopRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageCtrl,
        onPageChanged: _onPageChanged,
        children: const [
          PreviewPage(), // Page 0 — 截图预览
          ChatPage(),    // Page 1 — 对话（默认）
        ],
      ),
    );
  }
}

void main() {
  Get.put(BackendService());
  Get.put(SettingsController());
  Get.put(ChatController());
  runApp(const MainApp());
}
