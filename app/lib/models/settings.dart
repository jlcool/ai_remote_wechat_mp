class AppSettings {
  final String backendUrl;
  final String apiKey;
  final String aiProvider;
  final String aiModel;

  const AppSettings({
    required this.backendUrl,
    required this.apiKey,
    required this.aiProvider,
    required this.aiModel,
  });

  static const defaultSettings = AppSettings(
    backendUrl: 'http://192.168.10.123:3000',
    apiKey: 'abc',
    aiProvider: 'claude',
    aiModel: 'claude-opus-4-7',
  );

  AppSettings copyWith({
    String? backendUrl,
    String? apiKey,
    String? aiProvider,
    String? aiModel,
  }) {
    return AppSettings(
      backendUrl: backendUrl ?? this.backendUrl,
      apiKey: apiKey ?? this.apiKey,
      aiProvider: aiProvider ?? this.aiProvider,
      aiModel: aiModel ?? this.aiModel,
    );
  }
}
