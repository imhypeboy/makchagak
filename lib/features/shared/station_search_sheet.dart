import 'package:flutter/material.dart';
import 'package:makcha_engine/makcha_engine.dart';

import '../../core/motion.dart';
import '../../core/tokens.dart';
import '../../state/app_controller.dart';

/// 수도권 지하철역 검색 모달. 고른 역을 돌려주고, 닫으면 null.
Future<Station?> showStationSearch(
  BuildContext context, {
  required String title,
}) {
  return showModalBottomSheet<Station>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.slate,
    sheetAnimationStyle: sheetMotion(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (_) => _StationSearchSheet(title: title),
  );
}

class _StationSearchSheet extends StatefulWidget {
  const _StationSearchSheet({required this.title});

  final String title;

  @override
  State<_StationSearchSheet> createState() => _StationSearchSheetState();
}

class _StationSearchSheetState extends State<_StationSearchSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final results = AppScope.of(context).engine.search(_query);
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.screen, 12, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.title, style: AppText.screenTitle),
                  ),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton(
                      tooltip: '닫기',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: AppColors.cream),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
              child: SizedBox(
                height: AppSize.input,
                child: TextField(
                  autofocus: true,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  cursorColor: AppColors.cream,
                  style: AppText.bodyStrong,
                  decoration: InputDecoration(
                    hintText: '역 이름 또는 호선 (예: 수원, 신분당선)',
                    hintStyle: AppText.body.copyWith(
                      color: AppColors.textMuted,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: AppColors.textSecondary,
                    ),
                    filled: true,
                    fillColor: AppColors.pill,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: results.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(AppSpace.screen),
                        child: Text(
                          '찾는 역이 없어요\n역 이름을 다시 확인해주세요',
                          textAlign: TextAlign.center,
                          style: AppText.label,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.screen,
                      ),
                      itemCount: results.length,
                      separatorBuilder: (_, _) => const SizedBox(
                        height: 1,
                        child: ColoredBox(color: AppColors.hairline),
                      ),
                      itemBuilder: (context, index) {
                        final station = results[index];
                        return InkWell(
                          onTap: () => Navigator.of(context).pop(station),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 56),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      station.name,
                                      style: AppText.bodyStrong,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Flexible(
                                    child: Text(
                                      station.linesLabel,
                                      style: AppText.caption,
                                      textAlign: TextAlign.end,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
