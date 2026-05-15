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
  int _currentPage = 1;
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
    if (!mounted) return;
    setState(() => _currentPage = page);
    if (page == 0) {
      _startRefresh();
    } else {
      _stopRefresh();
    }
  }

  void _startRefresh() {
    final chatCtrl = Get.find<ChatController>();
    chatCtrl.fetchScreenshot(); // 切到预览页时立即刷一次
    _refreshTimer?.cancel();
    _refreshTimer = null;

    final interval = Get.find<SettingsController>().settings.value.screenshotRefreshInterval;
    if (interval != null) {
      final ms = (interval * 1000).round().clamp(100, 0x7FFFFFFF);
      _refreshTimer = Timer.periodic(Duration(milliseconds: ms), (_) {
        chatCtrl.fetchScreenshot();
      });
    }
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
        // 预览页禁止手势翻页，防止操作截图时误触返回
        physics: _currentPage == 0
            ? const NeverScrollableScrollPhysics()
            : null,
        children: [
          PreviewPage(pageController: _pageCtrl), // Page 0 — 截图预览
          const ChatPage(),                        // Page 1 — 对话（默认）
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
