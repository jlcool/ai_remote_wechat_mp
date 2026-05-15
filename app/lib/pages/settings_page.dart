import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/settings_controller.dart';
import '../models/settings.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final ctrl = Get.find<SettingsController>();
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;
  late final TextEditingController _modelCtrl;
  String _provider = 'claude';

  @override
  void initState() {
    super.initState();
    final s = ctrl.settings.value;
    _urlCtrl = TextEditingController(text: s.backendUrl);
    _keyCtrl = TextEditingController(text: s.apiKey);
    _modelCtrl = TextEditingController(text: s.aiModel);
    _provider = s.aiProvider;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ctrl.save(AppSettings(
      backendUrl: _urlCtrl.text.trim(),
      apiKey: _keyCtrl.text.trim(),
      aiProvider: _provider,
      aiModel: _modelCtrl.text.trim(),
    ));
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _urlCtrl,
            decoration: const InputDecoration(labelText: 'Backend URL'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _keyCtrl,
            decoration: const InputDecoration(labelText: 'API Key'),
            obscureText: true,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _provider,
            decoration: const InputDecoration(labelText: 'AI 提供商'),
            items: const [
              DropdownMenuItem(value: 'claude', child: Text('Claude')),
              DropdownMenuItem(value: 'openai', child: Text('OpenAI')),
            ],
            onChanged: (v) => setState(() => _provider = v!),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _modelCtrl,
            decoration: const InputDecoration(labelText: '模型'),
          ),
          const SizedBox(height: 32),
          FilledButton(onPressed: _save, child: const Text('保存')),
        ],
      ),
    );
  }
}
