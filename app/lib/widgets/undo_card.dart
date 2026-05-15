import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/chat_controller.dart';

class UndoCard extends StatelessWidget {
  const UndoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<ChatController>();
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: [
                const Text('选择要回退到的位置：',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                TextButton(
                  onPressed: ctrl.dismissUndoCard,
                  child: const Text('取消'),
                ),
              ],
            ),
          ),
          Obx(() {
            final turns = ctrl.undoTurns;
            if (turns.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Text('暂无历史记录'),
              );
            }
            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: turns.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: colorScheme.outlineVariant),
              itemBuilder: (context, i) {
                final turn = turns[i];
                final userMsg = turn['userMessage'] as String? ?? '';
                final createdAt = turn['createdAt'] as String? ?? '';
                final time = createdAt.isNotEmpty
                    ? TimeOfDay.fromDateTime(DateTime.parse(createdAt))
                        .format(context)
                    : '';
                return InkWell(
                  onTap: () => ctrl.rollbackToTurn(turn['turnId'] as String),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            userMsg.length > 40
                                ? '${userMsg.substring(0, 40)}…'
                                : userMsg,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(time,
                            style: TextStyle(
                                color: colorScheme.outline, fontSize: 12)),
                      ],
                    ),
                  ),
                );
              },
            );
          }),
        ],
      ),
    );
  }
}
