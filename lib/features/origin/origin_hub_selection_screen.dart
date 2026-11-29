import 'package:flutter/material.dart';
import 'package:makcha_engine/makcha_engine.dart';

import '../../core/motion.dart';
import '../../core/tokens.dart';
import '../../core/widgets.dart';
import '../../platform/location_service.dart';
import '../../state/app_controller.dart';
import '../shared/station_search_sheet.dart';

/// [F-02] 출발 상권 선택. 카드를 누르는 즉시 적용하고 돌아간다.
class OriginHubSelectionScreen extends StatefulWidget {
  const OriginHubSelectionScreen({super.key, this.locationMissed = false});

  /// 현위치 조회에 실패해서 넘어온 경우.
  final bool locationMissed;

  @override
  State<OriginHubSelectionScreen> createState() =>
      _OriginHubSelectionScreenState();
}

class _OriginHubSelectionScreenState extends State<OriginHubSelectionScreen> {
  bool _locating = false;

  Future<void> _retryLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    final controller = AppScope.of(context);
    final result = await controller.refreshLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (result != LocationRefreshResult.notFound) {
      Navigator.of(context).pop();
      showAppSnack(context, '현위치 기준 ${controller.origin.name}을 확인했어요');
    }
  }

  void _select(BuildContext context, Station station) {
    tapFeedback();
    AppScope.of(context).selectOrigin(station);
    Navigator.of(context).pop();
  }

  Future<void> _search(BuildContext context) async {
    final station = await showStationSearch(context, title: '출발역 검색');
    if (station != null && context.mounted) _select(context, station);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final hubs = controller.engine.hubs;
    final origin = controller.origin;

    return ScreenScaffold(
      header: ScreenHeader(
        title: '출발 상권 선택',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screen,
          8,
          AppSpace.screen,
          16,
        ),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.slate,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.locationMissed
                        ? locationIssueMessage(controller.lastLocationIssue)
                        : '역을 누르면 바로 적용됩니다',
                    style: AppText.caption,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.gap),
          if (widget.locationMissed) ...[
            TextButton.icon(
              onPressed: _locating ? null : _retryLocation,
              icon: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
              label: Text(_locating ? '위치를 찾는 중' : '현재 위치 다시 찾기'),
            ),
            const SizedBox(height: AppSpace.gap),
          ],
          if (!origin.isHub) ...[
            _HubCard(station: origin, selected: true, onTap: () {}),
            const SizedBox(height: AppSpace.gap),
          ],
          for (var row = 0; row < hubs.length; row += 2) ...[
            Row(
              children: [
                for (var col = row; col < row + 2; col++) ...[
                  if (col > row) const SizedBox(width: AppSpace.gap),
                  Expanded(
                    child: col < hubs.length
                        ? _HubCard(
                            station: hubs[col],
                            selected: hubs[col].id == origin.id,
                            onTap: () => _select(context, hubs[col]),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpace.gap),
          ],
        ],
      ),
      bottom: SecondaryCta(
        icon: Icons.search,
        label: '목록에 없는 역 직접 검색하기',
        onPressed: () => _search(context),
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({
    required this.station,
    required this.selected,
    required this.onTap,
  });

  final Station station;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.obsidian : AppColors.cream;
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        child: Material(
          color: selected ? AppColors.cream : AppColors.slate,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 72),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            station.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.sectionTitle.copyWith(
                              color: foreground,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            station.linesLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.captionMuted.copyWith(
                              fontSize: 11.5,
                              color: selected
                                  ? AppColors.obsidian.withValues(alpha: 0.7)
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selected)
                      const Icon(
                        Icons.check,
                        size: 20,
                        color: AppColors.obsidian,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
