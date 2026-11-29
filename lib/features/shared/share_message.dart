import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets.dart';
import '../../platform/share_service.dart';
import '../../state/app_controller.dart';

/// A blocked share sheet must still leave the message available to the user.
Future<void> shareMessage(BuildContext context, String text) async {
  final outcome = await AppScope.of(context).share.shareText(text);
  if (!context.mounted) return;
  switch (outcome) {
    case ShareOutcome.shared:
    case ShareOutcome.cancelled:
      return;
    case ShareOutcome.copied:
      showAppSnack(context, '메시지를 복사했어요. 카톡에 붙여넣어 주세요');
      return;
    case ShareOutcome.failed:
      break;
  }
  var notice = '공유창을 열 수 없어요. 메시지를 복사해 카톡에 붙여넣어 주세요.';
  // 안내 창을 기다리지 않는다. 버튼의 '처리 중'은 공유창이 닫히면 끝난다.
  showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        title: const Text('귀가 메시지'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(notice),
              const SizedBox(height: 16),
              SelectableText(text),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('닫기'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                // A new user gesture lets browsers retry clipboard permission.
                await Clipboard.setData(ClipboardData(text: text));
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                if (context.mounted) {
                  showAppSnack(context, '메시지를 복사했어요. 카톡에 붙여넣어 주세요');
                }
              } catch (_) {
                if (!dialogContext.mounted) return;
                setState(
                  () => notice = '자동 복사가 제한되어 있어요. 아래 메시지를 길게 눌러 복사해 주세요.',
                );
              }
            },
            child: const Text('메시지 복사'),
          ),
        ],
      ),
    ),
  );
}
