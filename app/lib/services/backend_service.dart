import 'package:dio/dio.dart';
import '../models/settings.dart';

class BackendService {
  late Dio _dio;

  void configure(AppSettings settings) {
    _dio = Dio(BaseOptions(
      baseUrl: settings.backendUrl,
      headers: {'Authorization': 'Bearer ${settings.apiKey}'},
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(minutes: 5),
    ));
  }

  Future<Map<String, dynamic>> sendMessage(
    String message, {
    String? conversationId,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>('/chat', data: {
      'message': message,
      'conversationId': conversationId,
    });
    return res.data!;
  }

  Future<List<Map<String, dynamic>>> getConversations() async {
    final res = await _dio.get<List<dynamic>>('/conversations');
    return res.data!.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> getConversation(String id) async {
    final res = await _dio.get<Map<String, dynamic>>('/conversations/$id');
    return res.data!;
  }

  Future<List<Map<String, dynamic>>> getTurns(String conversationId) async {
    final res =
        await _dio.get<List<dynamic>>('/conversations/$conversationId/turns');
    return res.data!.cast<Map<String, dynamic>>();
  }

  Future<void> rollback(String conversationId, String targetTurnId) async {
    await _dio.post<void>('/history/rollback', data: {
      'conversationId': conversationId,
      'targetTurnId': targetTurnId,
    });
  }

  Future<String?> getScreenshot() async {
    final res = await _dio.get<Map<String, dynamic>>('/screenshot');
    return res.data?['screenshot'] as String?;
  }

  Future<void> click(double x, double y) async {
    await _dio.post<void>('/click', data: {'x': x, 'y': y});
  }

  Future<void> swipe(double x1, double y1, double x2, double y2) async {
    await _dio.post<void>('/swipe', data: {'x1': x1, 'y1': y1, 'x2': x2, 'y2': y2});
  }
}
