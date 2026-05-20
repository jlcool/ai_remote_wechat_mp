class AppSettings {
  // 唯一配置项：WebSocket 地址，包含截图推流 + AI 对话 + 鼠标控制
  final String remoteUrl;

  const AppSettings({this.remoteUrl = ''});

  static const defaultSettings = AppSettings(remoteUrl: '');

  AppSettings copyWith({String? remoteUrl}) =>
      AppSettings(remoteUrl: remoteUrl ?? this.remoteUrl);
}
