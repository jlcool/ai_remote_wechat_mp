import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'controllers/chat_controller.dart';
import 'controllers/settings_controller.dart';
import 'services/remote_service.dart';
import 'pages/chat_page.dart';
import 'pages/preview_page.dart';

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AI 小程序开发',
      theme: ThemeData(colorSchemeSeed: Colors.blue, useMaterial3: true),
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

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController(initialPage: 1);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _onPageChanged(int page) {
    if (mounted) setState(() => _currentPage = page);
    // page 0 = 预览，page 1 = 聊天；仅在预览页时推流
    Get.find<RemoteService>().setStreaming(page == 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageCtrl,
        onPageChanged: _onPageChanged,
        // 预览页禁手势翻页，避免操作截图时误触
        physics: _currentPage == 0 ? const NeverScrollableScrollPhysics() : null,
        children: [
          PreviewPage(pageController: _pageCtrl),
          const ChatPage(),
        ],
      ),
    );
  }
}

void main() {
  Get.put(RemoteService());
  Get.put(SettingsController());
  Get.put(ChatController());
  runApp(const MainApp());
}
