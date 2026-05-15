import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/chat_controller.dart';
import '../services/backend_service.dart';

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
    final ctrl = Get.find<ChatController>();
    final backend = Get.find<BackendService>();

    return Scaffold(
      backgroundColor: Colors.black,
      body: Obx(() {
        final b64 = ctrl.latestScreenshot.value;
        if (b64 == null) {
          return const Center(
            child: Text('暂无截图', style: TextStyle(color: Colors.white54)),
          );
        }
        final decoded = base64Decode(b64);
        return LayoutBuilder(
          builder: (context, constraints) {
            _containerW = constraints.maxWidth;
            _containerH = constraints.maxHeight;
            return GestureDetector(
              onTapUp: (details) {
                final x = details.localPosition.dx / _containerW;
                final y = details.localPosition.dy / _containerH;
                backend.click(x, y);
              },
              onPanStart: (details) {
                _dragStart = details.localPosition;
                _dragCurrent = details.localPosition;
              },
              onPanUpdate: (details) {
                _dragCurrent = details.localPosition;
              },
              onPanEnd: (_) {
                final start = _dragStart;
                final end = _dragCurrent;
                if (start != null && end != null) {
                  backend.swipe(
                    start.dx / _containerW, start.dy / _containerH,
                    end.dx / _containerW, end.dy / _containerH,
                  );
                }
                _dragStart = null;
                _dragCurrent = null;
              },
              child: SizedBox.expand(
                child: Image.memory(decoded, fit: BoxFit.contain),
              ),
            );
          },
        );
      }),
    );
  }
}
