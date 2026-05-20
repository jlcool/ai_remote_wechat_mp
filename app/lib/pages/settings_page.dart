import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/settings_controller.dart';
import '../services/remote_service.dart';
import '../models/settings.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _ctrl   = Get.find<SettingsController>();
  final _remote = Get.find<RemoteService>();
  late final TextEditingController _urlCtrl;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(
      text: _ctrl.settings.value.remoteUrl,
    );
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await _ctrl.save(AppSettings(remoteUrl: _urlCtrl.text.trim()));
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(title: const Text('设置')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ── 连接状态 ─────────────────────────────────
            Obx(() {
              final connected = _remote.isConnected.value;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 6,
                  backgroundColor:
                      connected ? Colors.green : Colors.grey,
                ),
                title: Text(connected ? '已连接' : '未连接'),
                subtitle: Text(_ctrl.settings.value.remoteUrl.isEmpty
                    ? '未配置服务地址'
                    : _ctrl.settings.value.remoteUrl),
              );
            }),

            const Divider(),
            const SizedBox(height: 8),

            // ── Remote URL ───────────────────────────────
            TextField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                labelText: 'Remote URL',
                hintText: 'ws://192.168.x.x:8765',
                helperText: '服务端启动后控制台会打印局域网地址',
              ),
              keyboardType: TextInputType.url,
              autocorrect: false,
            ),

            const SizedBox(height: 8),
            Text(
              '此地址同时用于：实时截图推流 · AI 对话 · 鼠标控制\n'
              'AI 模型 / 项目路径在服务端 config.json 中配置',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.grey),
            ),

            const SizedBox(height: 32),
            FilledButton(onPressed: _save, child: const Text('保存')),
          ],
        ),
      ),
    );
  }
}
