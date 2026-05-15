import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/chat_controller.dart';
import '../services/backend_service.dart';

class PreviewPanel extends StatelessWidget {
  const PreviewPanel({super.key});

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
        return LayoutBuilder(
          builder: (context, constraints) {
            return GestureDetector(
              onTapUp: (details) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                final x = details.localPosition.dx / w;
                final y = details.localPosition.dy / h;
                backend.click(x, y);
              },
              child: SizedBox.expand(
                child: Image.memory(
                  base64Decode(b64),
                  fit: BoxFit.contain,
                ),
              ),
            );
          },
        );
      }),
    );
  }
}
