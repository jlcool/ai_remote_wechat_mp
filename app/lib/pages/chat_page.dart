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
    final scaffoldKey = GlobalKey<ScaffoldState>();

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
      key: scaffoldKey,
      endDrawer: _ConversationsDrawer(
        onPick: (id) {
          Navigator.of(context).pop();
          ctrl.loadConversation(id);
        },
      ),
      appBar: AppBar(
        title: Obx(() {
          final id = ctrl.currentConversationId.value;
          Map<String, dynamic>? current;
          if (id != null) {
            for (final c in ctrl.conversations) {
              if (c['id'] == id) {
                current = c;
                break;
              }
            }
          }
          final title = (current?['title'] as String?) ??
              (ctrl.conversations.isNotEmpty
                  ? ctrl.conversations.first['title'] as String?
                  : null) ??
              'AI 小程序开发';
          return Text(title, overflow: TextOverflow.ellipsis);
        }),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: '新对话',
            onPressed: () => ctrl.startNewConversation(),
          ),
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: '切换会话',
            onPressed: () {
              ctrl.refreshConversations();
              scaffoldKey.currentState?.openEndDrawer();
            },
          ),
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

class _ConversationsDrawer extends StatefulWidget {
  final void Function(String id) onPick;
  const _ConversationsDrawer({required this.onPick});

  @override
  State<_ConversationsDrawer> createState() => _ConversationsDrawerState();
}

class _ConversationsDrawerState extends State<_ConversationsDrawer> {
  final _scrollCtrl = ScrollController();
  final _ctrl = Get.find<ChatController>();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 80) {
      _ctrl.loadMoreConversations();
    }
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  String _fmtTime(String? iso) {
    if (iso == null) return '';
    try {
      final dt = DateTime.parse(iso).toLocal();
      final now = DateTime.now();
      final hm = '${_two(dt.hour)}:${_two(dt.minute)}';
      if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
        return hm;
      }
      if (dt.year == now.year) {
        return '${_two(dt.month)}-${_two(dt.day)} $hm';
      }
      return '${dt.year % 100}-${_two(dt.month)}-${_two(dt.day)}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('历史会话',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                  ),
                  Obx(() => IconButton(
                        icon: _ctrl.isLoadingConversations.value
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh),
                        tooltip: '刷新',
                        onPressed: _ctrl.isLoadingConversations.value
                            ? null
                            : () => _ctrl.refreshConversations(),
                      )),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Obx(() {
                final list = _ctrl.conversations;
                if (list.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _ctrl.isLoadingConversations.value
                            ? '加载中…'
                            : '暂无历史会话',
                        style: TextStyle(
                            color: Theme.of(context).hintColor),
                      ),
                    ),
                  );
                }
                final hasMore = _ctrl.hasMoreConversations.value;
                final currentId = _ctrl.currentConversationId.value;
                return ListView.builder(
                  controller: _scrollCtrl,
                  itemCount: list.length + (hasMore ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i >= list.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child:
                                CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      );
                    }
                    final c = list[i];
                    final id = c['id'] as String;
                    final selected = id == currentId;
                    return ListTile(
                      selected: selected,
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: Text(
                        c['title'] as String? ?? '对话',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(_fmtTime(c['updatedAt'] as String?)),
                      onTap: () => widget.onPick(id),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
