import 'package:flutter/material.dart';
import '../widgets/preview_panel.dart';

class PreviewPage extends StatelessWidget {
  final PageController pageController;

  const PreviewPage({super.key, required this.pageController});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const PreviewPanel(),
        // 右侧边缘条：从此处向左滑才能返回聊天页
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: SizedBox(
            width: 24,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) < -300) {
                  pageController.animateToPage(
                    1,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                  );
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}
