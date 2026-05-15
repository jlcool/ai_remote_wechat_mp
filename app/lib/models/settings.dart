class AppSettings {
  final String backendUrl;
  final String apiKey;
  final String aiProvider;
  final String aiModel;
  // null = 关闭自动刷新，仅右滑时刷新一次；否则为刷新间隔（秒）
  final double? screenshotRefreshInterval;

  const AppSettings({
    required this.backendUrl,
    required this.apiKey,
    required this.aiProvider,
    required this.aiModel,
    this.screenshotRefreshInterval = 2.0,
  });

  static const defaultSettings = AppSettings(
    backendUrl: 'http://192.168.10.123:3000',
    apiKey: 'abc',
    aiProvider: 'claude',
    aiModel: 'claude-opus-4-7',
    screenshotRefreshInterval: 2.0,
  );

  AppSettings copyWith({
    String? backendUrl,
    String? apiKey,
    String? aiProvider,
    String? aiModel,
    Object? screenshotRefreshInterval = _sentinel,
  }) {
    return AppSettings(
      backendUrl: backendUrl ?? this.backendUrl,
      apiKey: apiKey ?? this.apiKey,
      aiProvider: aiProvider ?? this.aiProvider,
      aiModel: aiModel ?? this.aiModel,
      screenshotRefreshInterval: screenshotRefreshInterval == _sentinel
          ? this.screenshotRefreshInterval
          : screenshotRefreshInterval as double?,
    );
  }
}

// copyWith 用于区分"未传值"与"传了 null"
const _sentinel = Object();
