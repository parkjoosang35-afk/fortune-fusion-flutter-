import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/sized_asset_image.dart';
import '../../application/shrine_v3_provider.dart';
import '../../domain/shrine_order.dart';
import '../theme/shrine_v3_theme.dart';
import '../widgets/incense_rite_overlay.dart';
import '../widgets/shrine_v3_bottom_nav_bar.dart';
import '../widgets/shrine_v3_top_bar.dart';
import 'shrine_v3_owned_screen.dart';
import '../../../../theme/app_background.dart';

/// 도완녀의 부적 — S6 내 부적함. 서버가 계산한 daysRemaining/
/// displayStatus/incenseLitToday를 그대로 표시만 한다(클라이언트 재계산
/// 없음 — §8 서버 전담 원칙).
/// [v5 디자인 교체] 화면 제목을 기존 "신당 부적함"에서 README 스펙의
/// "내 부적함"으로 변경한다.
class ShrineV3BoxScreen extends StatefulWidget {
  const ShrineV3BoxScreen({super.key});

  @override
  State<ShrineV3BoxScreen> createState() => _ShrineV3BoxScreenState();
}

class _ShrineV3BoxScreenState extends State<ShrineV3BoxScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ShrineV3Provider>().loadBox();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ShrineV3Provider>();
    final items = provider.boxItems;
    final summary = provider.boxSummary;

    return Scaffold(
      backgroundColor: AppBackground.base,
      appBar: const ShrineV3TopBar(),
      // [v5 디자인 교체] S6도 README §1/§2 전용 4탭 하단바를 쓴다
      // (부적함 탭 인덱스 2가 활성 상태로 보이도록 표시).
      bottomNavigationBar: const ShrineV3BottomNavBar(currentIndex: 2),
      body: SafeArea(
        child: provider.isLoading && items.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: () => context.read<ShrineV3Provider>().loadBox(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    Text(
                      '내 부적함',
                      style: ShrineV3TextStyles.title.copyWith(fontSize: 22),
                    ),
                    const SizedBox(height: 6),
                    // README S6: "하루 한 번 향을 올리면 기운이 3일
                    // 이어져요"
                    Text('하루 한 번 향을 올리면 기운이 3일 이어져요', style: ShrineV3TextStyles.ui.copyWith(fontSize: 12)),
                    const SizedBox(height: 12),
                    if (summary != null)
                      Row(
                        children: [
                          _sumCell('소지 중', summary.active),
                          _sumCell('기간 만료', summary.expired),
                          _sumCell('보관 중', summary.archived),
                        ],
                      ),
                    const SizedBox(height: 16),
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 60),
                        child: Center(
                          child: Text('아직 지어 드린 부적이 없어요.', style: ShrineV3TextStyles.ui.copyWith(fontSize: 13)),
                        ),
                      ),
                    ...items.map((o) => _BoxItemTile(order: o)),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _sumCell(String label, int n) => Expanded(
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: ShrineV3Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ShrineV3Colors.line),
      ),
      child: Column(
        children: [
          Text('$n', style: ShrineV3TextStyles.title.copyWith(fontSize: 18)),
          Text(label, style: ShrineV3TextStyles.ui.copyWith(fontSize: 11)),
        ],
      ),
    ),
  );
}

class _BoxItemTile extends StatelessWidget {
  const _BoxItemTile({required this.order});
  final ShrineOrder order;

  @override
  Widget build(BuildContext context) {
    final t = order.talisman;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ShrineV3OwnedScreen(orderId: order.orderId)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        // v5.css `.bi{padding:12px;border-radius:16px;gap:14px}`
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ShrineV3Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ShrineV3Colors.line),
        ),
        child: Row(
          children: [
            // v5.css `.bi .im{width:52px;height:118px;border-radius:5px}`
            // — 기존 44×70은 spec보다 작고 세로 비율도 달랐다.
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              // [이미지 로딩 버그 수정] cacheWidth/cacheHeight 지정 없이
              // 원본 해상도로 디코딩되던 것을 52×118 표시 크기 기준으로
              // 제한한다.
              child: SizedAssetImage(
                path: 'assets/shrine_v3/${t.thumbPath ?? t.imagePath}',
                width: 52,
                height: 118,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(width: 52, height: 118, color: ShrineV3Colors.paperDark),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name, style: ShrineV3TextStyles.body.copyWith(fontSize: 14)),
                  Text(
                    order.isActive
                        ? '${order.daysRemaining}일 남음 · ${order.issuedDateKey} 제작'
                        : order.isExpired
                        ? '기간 만료 · ${order.issuedDateKey} 제작'
                        : '보관 중 · ${order.issuedDateKey} 제작',
                    style: ShrineV3TextStyles.ui.copyWith(fontSize: 11),
                  ),
                  // README S6: "남은 기간 막대" — 서버가 내려준
                  // daysRemaining/kShrineLifeDays 비율만 그대로 표시한다
                  // (클라이언트는 어떤 값도 재계산하지 않는다 — §8 서버
                  // 전담 원칙).
                  if (order.isActive) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (order.daysRemaining / kShrineLifeDays).clamp(
                          0.0,
                          1.0,
                        ),
                        minHeight: 4,
                        backgroundColor: ShrineV3Colors.line,
                        valueColor: const AlwaysStoppedAnimation(
                          ShrineV3Colors.gold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (order.isActive)
              GestureDetector(
                onTap: order.incenseLitToday
                    ? null
                    : () async {
                        final provider = context.read<ShrineV3Provider>();
                        final result = await showIncenseRiteDialog(
                          context,
                          provider: provider,
                          order: order,
                        );
                        if (!context.mounted) return;
                        if (result != null) {
                          AppToast.show(context, '향을 올렸습니다 · ${result.daysAfter}일 남음');
                          provider.loadBox();
                        }
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: order.incenseLitToday ? ShrineV3Colors.paperDark : const Color(0xFF2A1A10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    order.incenseLitToday ? '오늘 올림' : '香 향 올리기',
                    style: TextStyle(
                      fontSize: 11,
                      color: order.incenseLitToday ? ShrineV3Colors.ink3 : const Color(0xFFFFD98A),
                    ),
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: ShrineV3Colors.paperDark,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  order.isExpired ? '기간 만료' : '보관 중',
                  style: ShrineV3TextStyles.ui.copyWith(fontSize: 11),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
