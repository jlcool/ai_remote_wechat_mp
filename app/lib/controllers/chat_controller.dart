import 'package:get/get.dart';
import '../models/message.dart';
import '../services/backend_service.dart';

class ChatController extends GetxController {
  final backendService = Get.find<BackendService>();

  final messages = <Message>[].obs;
  final isLoading = false.obs;
  final currentConversationId = RxnString();
  final latestScreenshot = RxnString();

  // Conversation list
  final conversations = <Map<String, dynamic>>[].obs;

  // Undo history selection state
  final showUndoCard = false.obs;
  final undoTurns = <Map<String, dynamic>>[].obs;

  @override
  void onInit() {
    super.onInit();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    try {
      final list = await backendService.getConversations();
      conversations.value = list;
      // Auto-load the most recent if none loaded yet
      if (currentConversationId.value == null && list.isNotEmpty) {
        await loadConversation(list.first['id'] as String);
      }
    } catch (_) {
      // Not connected yet — user will configure settings
    }
  }

  Future<void> refreshConversations() async {
    try {
      conversations.value = await backendService.getConversations();
    } catch (_) {}
  }

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    final userMsg = Message(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      role: 'user',
      content: text,
      createdAt: DateTime.now(),
    );
    messages.add(userMsg);
    isLoading.value = true;

    try {
      final result = await backendService.sendMessage(
        text,
        conversationId: currentConversationId.value,
      );
      currentConversationId.value = result['conversationId'] as String?;

      final aiMsg = Message(
        id: result['turnId'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
        role: 'assistant',
        content: result['reply'] as String? ?? '',
        screenshotBase64: result['screenshotBase64'] as String?,
        turnId: result['turnId'] as String?,
        createdAt: DateTime.now(),
      );
      messages.add(aiMsg);

      if (aiMsg.screenshotBase64 != null) {
        latestScreenshot.value = aiMsg.screenshotBase64;
      }
    } catch (e) {
      messages.add(Message(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        role: 'assistant',
        content: '错误: $e',
        createdAt: DateTime.now(),
      ));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> showUndoSelector() async {
    final id = currentConversationId.value;
    if (id == null) return;
    try {
      final turns = await backendService.getTurns(id);
      undoTurns.value = turns;
      showUndoCard.value = true;
    } catch (e) {
      Get.snackbar('错误', '加载历史失败: $e');
    }
  }

  Future<void> rollbackToTurn(String targetTurnId) async {
    final id = currentConversationId.value;
    if (id == null) return;
    try {
      await backendService.rollback(id, targetTurnId);
      // Remove messages after the target turn
      final idx = messages.indexWhere((m) => m.turnId == targetTurnId);
      if (idx != -1) {
        messages.removeRange(idx + 1, messages.length);
      }
      showUndoCard.value = false;
    } catch (e) {
      Get.snackbar('错误', '回退失败: $e');
    }
  }

  void dismissUndoCard() {
    showUndoCard.value = false;
  }

  void startNewConversation() {
    currentConversationId.value = null;
    messages.clear();
    latestScreenshot.value = null;
    showUndoCard.value = false;
  }

  Future<void> fetchScreenshot() async {
    try {
      final shot = await backendService.getScreenshot();
      if (shot != null) latestScreenshot.value = shot;
    } catch (_) {}
  }

  Future<void> loadConversation(String id) async {
    isLoading.value = true;
    try {
      final conv = await backendService.getConversation(id);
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

      final withScreenshots = messages.where((m) => m.screenshotBase64 != null);
      latestScreenshot.value = withScreenshots.isNotEmpty
          ? withScreenshots.last.screenshotBase64
          : null;
    } catch (e) {
      Get.snackbar('错误', '加载会话失败: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
