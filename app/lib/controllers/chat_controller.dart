import 'package:get/get.dart';
import '../models/message.dart';
import '../services/remote_service.dart';

class ChatController extends GetxController {
  static const int _pageSize = 20;

  final _remote = Get.find<RemoteService>();

  final messages              = <Message>[].obs;
  final isLoading             = false.obs;
  final currentConversationId = RxnString();
  final latestScreenshot      = RxnString(); // 来自 AI 回复中的截图

  final conversations         = <Map<String, dynamic>>[].obs;
  final hasMoreConversations  = false.obs;
  final isLoadingConversations = false.obs;

  final showUndoCard = false.obs;
  final undoTurns    = <Map<String, dynamic>>[].obs;

  @override
  void onInit() {
    super.onInit();
    // 连接就绪后自动加载会话列表
    ever(_remote.isConnected, (connected) {
      if (connected) _loadConversations();
    });
    if (_remote.isConnected.value) _loadConversations();
  }

  Future<void> _loadConversations() async {
    if (isLoadingConversations.value) return;
    isLoadingConversations.value = true;
    try {
      final page = await _remote.getConversations(offset: 0, limit: _pageSize);
      final list = (page['items'] as List).cast<Map<String, dynamic>>();
      conversations.value = list;
      hasMoreConversations.value = page['hasMore'] as bool? ?? false;
      if (currentConversationId.value == null && list.isNotEmpty) {
        await loadConversation(list.first['id'] as String);
      }
    } catch (_) {
    } finally {
      isLoadingConversations.value = false;
    }
  }

  Future<void> refreshConversations() async => _loadConversations();

  Future<void> loadMoreConversations() async {
    if (isLoadingConversations.value || !hasMoreConversations.value) return;
    isLoadingConversations.value = true;
    try {
      final page = await _remote.getConversations(
        offset: conversations.length,
        limit:  _pageSize,
      );
      final list = (page['items'] as List).cast<Map<String, dynamic>>();
      conversations.addAll(list);
      hasMoreConversations.value = page['hasMore'] as bool? ?? false;
    } catch (_) {
    } finally {
      isLoadingConversations.value = false;
    }
  }

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    final now = DateTime.now();
    final userMsg = Message(
      id: now.millisecondsSinceEpoch.toString(),
      role: 'user',
      content: text,
      createdAt: now,
    );
    messages.add(userMsg);

    // 占位 assistant 消息,流式增量直接追加到它的 content。
    final placeholderId = 'pending_${now.millisecondsSinceEpoch}';
    messages.add(Message(
      id: placeholderId,
      role: 'assistant',
      content: '',
      createdAt: now,
    ));
    isLoading.value = true;

    void appendDelta(String delta) {
      final idx = messages.indexWhere((m) => m.id == placeholderId);
      if (idx == -1) return;
      messages[idx] = messages[idx].copyWith(
        content: messages[idx].content + delta,
      );
    }

    try {
      final result = await _remote.sendMessage(
        text,
        conversationId: currentConversationId.value,
        onChunk: appendDelta,
      );
      currentConversationId.value = result['conversationId'] as String?;

      final screenshot = result['screenshotBase64'] as String?;
      if (screenshot != null) latestScreenshot.value = screenshot;

      // 用服务端权威结果替换占位消息(覆盖中间拼出来的文本,补齐 turnId/截图)。
      final idx = messages.indexWhere((m) => m.id == placeholderId);
      final finalMsg = Message(
        id: result['turnId'] as String? ?? placeholderId,
        role: 'assistant',
        content: result['reply'] as String? ?? '',
        screenshotBase64: screenshot,
        turnId: result['turnId'] as String?,
        createdAt: DateTime.now(),
      );
      if (idx != -1) {
        messages[idx] = finalMsg;
      } else {
        messages.add(finalMsg);
      }
      // 新对话首条消息后刷新列表标题
      if (currentConversationId.value != null) refreshConversations();
    } catch (e) {
      final idx = messages.indexWhere((m) => m.id == placeholderId);
      final errMsg = Message(
        id: placeholderId,
        role: 'assistant',
        content: '错误: $e',
        createdAt: DateTime.now(),
      );
      if (idx != -1) {
        messages[idx] = errMsg;
      } else {
        messages.add(errMsg);
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> showUndoSelector() async {
    final id = currentConversationId.value;
    if (id == null) return;
    try {
      undoTurns.value = await _remote.getTurns(id);
      showUndoCard.value = true;
    } catch (e) {
      Get.snackbar('错误', '加载历史失败: $e');
    }
  }

  Future<void> rollbackToTurn(String targetTurnId) async {
    final id = currentConversationId.value;
    if (id == null) return;
    try {
      await _remote.rollback(id, targetTurnId);
      final idx = messages.indexWhere((m) => m.turnId == targetTurnId);
      if (idx != -1) messages.removeRange(idx + 1, messages.length);
      showUndoCard.value = false;
    } catch (e) {
      Get.snackbar('错误', '回退失败: $e');
    }
  }

  void dismissUndoCard() => showUndoCard.value = false;

  void startNewConversation() {
    currentConversationId.value = null;
    messages.clear();
    latestScreenshot.value = null;
    showUndoCard.value = false;
  }

  Future<void> loadConversation(String id) async {
    isLoading.value = true;
    try {
      final conv = await _remote.getConversation(id);
      currentConversationId.value = id;
      final turns = (conv['turns'] as List<dynamic>).cast<Map<String, dynamic>>();
      messages.value = turns.expand((t) => [
        Message(
          id: '${t['turnId']}_user',
          role: 'user',
          content: t['userMessage'] as String,
          turnId: t['turnId'] as String?,
          createdAt: DateTime.parse(t['createdAt'] as String),
        ),
        Message(
          id: t['turnId'] as String,
          role: 'assistant',
          content: t['aiReply'] as String,
          screenshotBase64: t['screenshotBase64'] as String?,
          turnId: t['turnId'] as String?,
          createdAt: DateTime.parse(t['createdAt'] as String),
        ),
      ]).toList();

      final withShots = messages.where((m) => m.screenshotBase64 != null);
      latestScreenshot.value =
          withShots.isNotEmpty ? withShots.last.screenshotBase64 : null;
    } catch (e) {
      Get.snackbar('错误', '加载会话失败: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
