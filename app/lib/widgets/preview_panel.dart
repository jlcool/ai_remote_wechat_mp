import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/chat_controller.dart';
import '../controllers/settings_controller.dart';
import '../services/remote_service.dart';

class PreviewPanel extends StatefulWidget {
  const PreviewPanel({super.key});

  @override
  State<PreviewPanel> createState() => _PreviewPanelState();
}

class _PreviewPanelState extends State<PreviewPanel> {
  Offset? _dragStart;
  Offset? _dragCurrent;
  double _containerW = 375;
  double _containerH = 667;

  @override
  Widget build(BuildContext context) {
    final chat   = Get.find<ChatController>();
    final remote = Get.find<RemoteService>();

    return Scaffold(
      backgroundColor: Colors.black,
      body: Obx(() {
        final connected    = remote.isConnected.value;
        final remoteFrame  = remote.latestFrame.value;
        final backendFrame = chat.latestScreenshot.value;
        final displayFrame = connected ? remoteFrame : backendFrame;

        return Stack(
          children: [
            // ── 画面 ───────────────────────────────────────
            if (displayFrame == null)
              Center(
                child: Text(
                  connected ? '等待第一帧…' : '暂无截图',
                  style: const TextStyle(color: Colors.white54),
                ),
              )
            else
              LayoutBuilder(builder: (ctx, constraints) {
                _containerW = constraints.maxWidth;
                _containerH = constraints.maxHeight;
                final decoded = base64Decode(displayFrame);
                return GestureDetector(
                  onTapUp: (d) {
                    final x = d.localPosition.dx / _containerW;
                    final y = d.localPosition.dy / _containerH;
                    remote.click(x, y);
                  },
                  onPanStart: (d) {
                    _dragStart   = d.localPosition;
                    _dragCurrent = d.localPosition;
                  },
                  onPanUpdate: (d) => _dragCurrent = d.localPosition,
                  onPanEnd: (_) {
                    final s = _dragStart;
                    final e = _dragCurrent;
                    if (s != null && e != null) {
                      remote.swipe(
                        s.dx / _containerW, s.dy / _containerH,
                        e.dx / _containerW, e.dy / _containerH,
                      );
                    }
                    _dragStart = _dragCurrent = null;
                  },
                  child: SizedBox.expand(
                    child: Image.memory(decoded, fit: BoxFit.contain),
                  ),
                );
              }),

            // ── 状态条 ─────────────────────────────────────
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 12,
              right: 12,
              child: _StatusBar(remote: remote),
            ),
          ],
        );
      }),
    );
  }
}

class _StatusBar extends StatelessWidget {
  final RemoteService remote;
  const _StatusBar({required this.remote});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final connected = remote.isConnected.value;
      final url = Get.find<SettingsController>().settings.value.remoteUrl;
      if (url.isEmpty) return const SizedBox.shrink();

      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _pill(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 8, height: 8,
                decoration: BoxDecoration(
                  color: connected ? Colors.greenAccent : Colors.redAccent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                connected ? 'LIVE' : '重连中…',
                style: const TextStyle(
                  color: Colors.white, fontSize: 12,
                  fontWeight: FontWeight.w600, letterSpacing: 0.5,
                ),
              ),
            ]),
          ),
          if (connected)
            GestureDetector(
              onTap: remote.selectRegion,
              child: _pill(
                child: const Text(
                  '选区',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _pill({required Widget child}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );
}
