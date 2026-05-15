import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/chat_controller.dart';
import '../widgets/message_bubble.dart';
import '../widgets/undo_card.dart';
import 'settings_page.dart';

class ChatPage extends StatelessWidget {
  const ChatPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ChatController>();
    final inputCtrl = TextEditingController();
    final scrollCtrl = ScrollController();

    void handleSend(String text) {
      if (text.trim().isEmpty) return;
      if (text.trim() == '/undo') {
        ctrl.showUndoSelector();
        inputCtrl.clear();
        return;
      }
      ctrl.sendMessage(text.trim());
      inputCtrl.clear();
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
      appBar: AppBar(
        title: Obx(() {
          final title = ctrl.conversations.isNotEmpty
              ? ctrl.conversations.first['title'] ?? 'AI 小程序开发'
              : 'AI 小程序开发';
          return Text(title as String, overflow: TextOverflow.ellipsis);
        }),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: '新对话',
            onPressed: () => ctrl.startNewConversation(),
          ),
          Obx(() {
            final conversations = ctrl.conversations.toList();
            return PopupMenuButton<String>(
              icon: const Icon(Icons.history),
              tooltip: '切换会话',
              onSelected: (id) => ctrl.loadConversation(id),
              itemBuilder: (context) {
                return conversations.map((c) {
                  return PopupMenuItem<String>(
                    value: c['id'] as String,
                    child: Text(
                      c['title'] as String? ?? '对话',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList();
              },
            );
          }),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Get.to(() => const SettingsPage()),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Obx(() {
              final msgs = ctrl.messages;
              return ListView.builder(
                controller: scrollCtrl,
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                itemCount: msgs.length + (ctrl.showUndoCard.value ? 1 : 0),
                itemBuilder: (context, i) {
                  if (ctrl.showUndoCard.value && i == msgs.length) {
                    return const UndoCard();
                  }
                  return MessageBubble(message: msgs[i]);
                },
              );
            }),
          ),
          Obx(() {
            if (ctrl.isLoading.value) {
              return const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: LinearProgressIndicator(),
              );
            }
            return const SizedBox.shrink();
          }),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            padding: EdgeInsets.only(
              left: 12,
              right: 12,
              top: 8,
              bottom: MediaQuery.of(context).padding.bottom + 8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: inputCtrl,
                    decoration: InputDecoration(
                      hintText: '输入消息...  /undo 回退',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                    textInputAction: TextInputAction.send,
                    onSubmitted: handleSend,
                  ),
                ),
                const SizedBox(width: 8),
                Obx(() => IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: ctrl.isLoading.value
                      ? null
                      : () => handleSend(inputCtrl.text),
                )),
              ],
            ),
          ),
        ],
      ),
    ));
  }
}
