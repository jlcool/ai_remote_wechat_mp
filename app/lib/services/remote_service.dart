import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// 统一 WebSocket 服务：
///   推送  → screenshot / region
///   请求  → chat / conversations / rollback（带 reqId，返回 Future）
///   控制  → click / swipe / select_region（fire-and-forget）
class RemoteService extends GetxController {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _reconnectTimer;
  String? _url;

  // 请求-响应
  int _reqCounter = 0;
  final _pending = <String, Completer<Map<String, dynamic>>>{};
  // chat 流式增量回调:reqId → onChunk
  final _chunkHandlers = <String, void Function(String delta)>{};

  // 可观察状态
  final isConnected  = false.obs;
  final latestFrame  = RxnString();
  final region       = Rxn<List<double>>();

  bool _streamingActive = false;

  // ── 配置 ────────────────────────────────────────────────────────────────────

  void configure(String url) {
    final u = url.trim();
    _url = u.isEmpty ? null : u;
    _url == null ? _disconnect() : _reconnect();
  }

  // ── 连接管理 ─────────────────────────────────────────────────────────────────

  void _reconnect() {
    _reconnectTimer?.cancel();
    _sub?.cancel();
    try { _channel?.sink.close(); } catch (_) {}
    _channel = null;
    if (_url == null) return;

    try {
      _channel = WebSocketChannel.connect(Uri.parse(_url!));
      _sub = _channel!.stream.listen(
        _onMessage,
        onDone: _onDone,
        onError: (_) => _onDone(),
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _onDone() {
    isConnected.value = false;
    // 断线时让所有等待中的请求立即失败
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError('WebSocket disconnected');
    }
    _pending.clear();
    _chunkHandlers.clear();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), _reconnect);
  }

  void _disconnect() {
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    try { _channel?.sink.close(); } catch (_) {}
    _channel = null;
    isConnected.value = false;
    latestFrame.value = null;
    region.value = null;
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError('Disconnected');
    }
    _pending.clear();
    _chunkHandlers.clear();
  }

  // ── 消息接收 ─────────────────────────────────────────────────────────────────

  void _onMessage(dynamic raw) {
    if (!isConnected.value) {
      isConnected.value = true;
      // 重连后恢复推流状态
      if (_streamingActive) _send({'type': 'set_streaming', 'active': true});
    }
    try {
      final msg = jsonDecode(raw as String) as Map<String, dynamic>;
      final type  = msg['type']  as String?;
      final reqId = msg['reqId'] as String?;

      // 服务端推送帧
      if (type == 'screenshot') {
        latestFrame.value = msg['data'] as String?;
        return;
      }
      if (type == 'region') {
        final r = msg['region'];
        region.value = r == null
            ? null
            : (r as List<dynamic>).map((e) => (e as num).toDouble()).toList();
        return;
      }

      // chat 流式增量
      if (type == 'chat_chunk' && reqId != null) {
        final handler = _chunkHandlers[reqId];
        final delta = msg['delta'] as String?;
        if (handler != null && delta != null) handler(delta);
        return;
      }

      // 响应匹配
      if (reqId != null) {
        _chunkHandlers.remove(reqId);
        final completer = _pending.remove(reqId);
        if (completer != null && !completer.isCompleted) {
          if (type == 'error') {
            completer.completeError(msg['message'] ?? 'error');
          } else {
            completer.complete(msg);
          }
        }
      }
    } catch (_) {}
  }

  // ── 发送辅助 ─────────────────────────────────────────────────────────────────

  void _send(Map<String, dynamic> msg) {
    try { _channel?.sink.add(jsonEncode(msg)); } catch (_) {}
  }

  /// 发送请求并等待带相同 reqId 的响应。
  /// [timeout] 为 null 表示不设客户端超时,只靠 WS 断线兜底。
  Future<Map<String, dynamic>> _request(
    Map<String, dynamic> msg, {
    Duration? timeout = const Duration(seconds: 120),
    void Function(String delta)? onChunk,
  }) {
    if (!isConnected.value) {
      return Future.error('Not connected');
    }
    final id = (++_reqCounter).toString();
    msg['reqId'] = id;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    if (onChunk != null) _chunkHandlers[id] = onChunk;
    _send(msg);
    if (timeout == null) return completer.future;
    return completer.future.timeout(timeout, onTimeout: () {
      _pending.remove(id);
      _chunkHandlers.remove(id);
      throw TimeoutException('Request $id timed out', timeout);
    });
  }

  // ── 控制指令（fire-and-forget）──────────────────────────────────────────────

  void setStreaming(bool active) {
    _streamingActive = active;
    if (isConnected.value) _send({'type': 'set_streaming', 'active': active});
  }

  void click(double x, double y) =>
      _send({'type': 'click', 'x': x, 'y': y});

  void swipe(double x1, double y1, double x2, double y2) =>
      _send({'type': 'swipe', 'x1': x1, 'y1': y1, 'x2': x2, 'y2': y2});

  void selectRegion() => _send({'type': 'select_region'});

  // ── AI / 会话 API（返回 Future）──────────────────────────────────────────────

  Future<Map<String, dynamic>> sendMessage(
    String message, {
    String? conversationId,
    bool newSession = false,
    void Function(String delta)? onChunk,
  }) =>
      _request(
        {
          'type':           'chat',
          'message':        message,
          'conversationId': conversationId,
          'newSession':     newSession,
        },
        timeout: null, // chat 不设客户端超时,靠 WS 断线兜底
        onChunk: onChunk,
      );

  /// 获取会话列表;返回 {items, total, hasMore, offset}。
  Future<Map<String, dynamic>> getConversations({
    int offset = 0,
    int? limit,
  }) async {
    final req = <String, dynamic>{
      'type':   'get_conversations',
      'offset': offset,
    };
    if (limit != null) req['limit'] = limit;
    final res = await _request(req);
    return {
      'items':   (res['data'] as List<dynamic>).cast<Map<String, dynamic>>(),
      'total':   res['total'] ?? 0,
      'hasMore': res['hasMore'] ?? false,
      'offset':  res['offset'] ?? offset,
    };
  }

  Future<Map<String, dynamic>> getConversation(String id) async {
    final res = await _request({'type': 'get_conversation', 'conversationId': id});
    return res['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getTurns(String conversationId) async {
    final res = await _request({'type': 'get_turns', 'conversationId': conversationId});
    return (res['data'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  Future<void> rollback(String conversationId, String targetTurnId) =>
      _request({
        'type':           'rollback',
        'conversationId': conversationId,
        'targetTurnId':   targetTurnId,
      });

  @override
  void onClose() {
    _disconnect();
    super.onClose();
  }
}
