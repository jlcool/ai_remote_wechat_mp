class Message {
  final String id;
  final String role; // 'user' | 'assistant'
  final String content;
  final String? screenshotBase64;
  final String? turnId;
  final DateTime createdAt;

  const Message({
    required this.id,
    required this.role,
    required this.content,
    this.screenshotBase64,
    this.turnId,
    required this.createdAt,
  });

  factory Message.fromTurn(Map<String, dynamic> turn) {
    return Message(
      id: turn['turnId'] as String,
      role: 'user',
      content: turn['userMessage'] as String,
      createdAt: DateTime.parse(turn['createdAt'] as String),
      turnId: turn['turnId'] as String,
    );
  }

  bool get isUser => role == 'user';

  Message copyWith({
    String? id,
    String? role,
    String? content,
    String? screenshotBase64,
    String? turnId,
    DateTime? createdAt,
  }) {
    return Message(
      id: id ?? this.id,
      role: role ?? this.role,
      content: content ?? this.content,
      screenshotBase64: screenshotBase64 ?? this.screenshotBase64,
      turnId: turnId ?? this.turnId,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
