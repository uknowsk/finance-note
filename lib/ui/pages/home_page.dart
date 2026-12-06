import 'package:flutter/material.dart';

import '../../models/ledger_math.dart';
import '../../models/meeting_math.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../../sms/sms_source.dart';
import '../tutorial.dart';
import 'card_import_page.dart';
import 'settings_page.dart' show openInviteSheet;
import 'ledger_page.dart';
import 'txn_editor.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    this.onOpenDues,
    this.onOpenMeetings,
    this.onOpenNews,
    this.onOpenLedger,
    this.onOpenSettings,
    this.onSwitchGroup,
  });

  final VoidCallback? onOpenLedger;
  final VoidCallback? onOpenSettings;

  final VoidCallback? onOpenDues;
  final VoidCallback? onOpenMeetings;
  final VoidCallback? onOpenNews;

  /// 다른 모임 보기 (제목을 눌러요).
  final VoidCallback? onSwitchGroup;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final settings = s.settings!;
    final tt = Theme.of(context).textTheme;
    final now = DateTime.now();
    final balance = LedgerMath.balance(settings, s.txns);
    final monthIn = LedgerMath.sum(s.txns, type: TxnType.income, year: now.year, month: now.month);
    final monthOut = LedgerMath.sum(s.txns, type: TxnType.expense, year: now.year, month: now.month);
    final interest = LedgerMath.sum(s.txns, category: Categories.interest, year: now.year);
    final me = s.me;
    final myDues = me == null || !settings.usesDues
        ? null
        : LedgerMath.dues(members: [me], txns: s.txns, settings: settings, asOf: now).first;

    var i = 0;
    Widget item(Widget w) => FadeSlideIn(index: i++, child: w);

    return LargeTitlePage(
      title: s.group?.name ?? '총무노트',
      onTitleTap: onSwitchGroup,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.list(children: [
            GettingStartedCard(
              actions: GuideActions(
                openSettings: onOpenSettings ?? () {},
                openLedger: onOpenLedger ?? () {},
                openDues: onOpenDues ?? () {},
                openNews: onOpenNews ?? () {},
                shareInvite: () => openInviteSheet(context),
                addTxn: (income) => showTxnEditor(context,
                    preset: Txn(
                      id: '',
                      date: DateTime(now.year, now.month, now.day),
                      type: income ? TxnType.income : TxnType.expense,
                      category: income
                          ? Categories.dues
                          : (settings.expenseCategories.isEmpty
                              ? Categories.expense.first
                              : settings.expenseCategories.first),
                      item: '',
                      amount: 0,
                    )),
              ),
            ),
            item(AppCard(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('지금 잔고', style: tt.labelMedium),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: CountUp(balance, style: tt.displaySmall!.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  )),
                ),
                const SizedBox(height: 6),
                Text('시작 잔고 ${won(settings.openingBalance)} · ${yearMonth(settings.openingDate)}부터',
                    style: tt.bodySmall),
              ]),
            )),
            const SizedBox(height: 12),
            item(Row(children: [
              Expanded(child: _Stat(label: '${now.month}월 수입', value: monthIn, color: AppColors.green)),
              const SizedBox(width: 12),
              Expanded(child: _Stat(label: '${now.month}월 지출', value: monthOut)),
              const SizedBox(width: 12),
              Expanded(child: _Stat(label: '올해 이자', value: interest, color: AppColors.green)),
            ])),
            if (myDues != null) ...[
              const SizedBox(height: 12),
              item(_MyDuesCard(status: myDues, onTap: onOpenDues)),
            ],
            ...() {
              final polls = s.notices.where((n) => n.isOpen(now)).toList();
              if (polls.isEmpty) return const <Widget>[];
              final notVoted = s.me != null && polls.any((n) => n.choicesOf(s.me!.id).isEmpty);
              return [
                const SizedBox(height: 12),
                item(_InfoCard(
                  key: const Key('homePolls'),
                  icon: Icons.how_to_vote_rounded,
                  color: AppColors.blue,
                  title: '진행 중인 투표 ${polls.length}개',
                  body: notVoted ? '아직 투표 안 했어요 · ${polls.first.title}' : polls.first.title,
                  onTap: onOpenNews,
                )),
              ];
            }(),
            if (settings.usesRotation) ...[
            const SizedBox(height: 12),
            item(_InfoCard(
              key: const Key('homeNextRegion'),
              icon: Icons.place_rounded,
              color: const Color(0xFF5856D6),
              title: '다음 정기모임은 ${MeetingMath.nextRegion(settings.rotation, s.meetings)} 차례',
              body: switch (MeetingMath.lastRegular(s.meetings)) {
                final m? => '지난번: ${m.region} · ${m.date.year}년 ${m.date.month}월',
                null => '모임 탭에서 장소 순서와 참석률을 볼 수 있어요',
              },
              onTap: onOpenMeetings,
            )),
            ],
            if (s.members.any((m) => m.birthMonth == now.month)) ...[
              const SizedBox(height: 12),
              item(_BirthdayCard(month: now.month, members: s.members)),
            ],
            if (s.isTreasurer && settings.smsEnabled) item(const _SmsPendingCard()),
            if (s.isTreasurer) ...[
              const SizedBox(height: 12),
              item(Row(children: [
                Expanded(
                  child: _QuickButton(
                    icon: Icons.add_circle_rounded,
                    label: '기록 추가',
                    onTap: () => showTxnEditor(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickButton(
                    icon: Icons.savings_rounded,
                    label: '이자 입력',
                    onTap: () => showTxnEditor(context,
                        preset: Txn(
                          id: '',
                          date: DateTime(now.year, now.month, now.day),
                          type: TxnType.income,
                          category: Categories.interest,
                          item: '통장 이자',
                          amount: 0,
                        )),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickButton(
                    icon: Icons.sms_rounded,
                    label: '카드 문자',
                    onTap: () => openCardImport(context),
                  ),
                ),
              ])),
            ],
          ]),
        ),
        const SliverToBoxAdapter(child: SectionHeader('한눈에 보기')),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(child: _Charts(year: now.year, lastMonth: now.month, startIndex: i)),
        ),
        const SliverToBoxAdapter(child: SectionHeader('최근 기록')),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: AppCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                for (final (j, t) in s.txns.take(5).indexed)
                  FadeSlideIn(
                    index: i + j,
                    child: TxnTile(
                      txn: t,
                      memberName: s.memberById(t.memberId)?.name,
                      onTap: () => showTxnDetail(context, t),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}

class _Charts extends StatelessWidget {
  const _Charts({required this.year, required this.lastMonth, required this.startIndex});

  final int year;
  final int lastMonth;
  final int startIndex;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final settings = s.settings!;
    final trend = BalanceTrendCard(
      balances: LedgerMath.monthEndBalances(settings, s.txns, year, lastMonth),
      opening: settings.openingBalance,
    );
    final flows = MonthlyFlowCard(flows: LedgerMath.monthlyFlows(s.txns, year, lastMonth));
    final donut = ExpenseDonutCard(year: year, parts: LedgerMath.expenseByCategory(s.txns, year));
    var k = startIndex;
    Widget item(Widget w) => FadeSlideIn(index: k++, child: w);
    // 가로로 넓은 화면에선 두 개씩 나란히.
    if (MediaQuery.sizeOf(context).width >= 760) {
      return Column(children: [
        item(IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: trend),
            const SizedBox(width: 12),
            Expanded(child: flows),
          ]),
        )),
        const SizedBox(height: 12),
        item(donut),
      ]);
    }
    return Column(children: [
      item(trend),
      const SizedBox(height: 12),
      item(flows),
      const SizedBox(height: 12),
      item(donut),
    ]);
  }
}

/// 이번 달 생일인 회원들. 생일 순서로.
class _BirthdayCard extends StatelessWidget {
  const _BirthdayCard({required this.month, required this.members});

  final int month;
  final List<Member> members;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final list = members.where((m) => m.birthMonth == month).toList()
      ..sort((a, b) => a.birthDay!.compareTo(b.birthDay!));
    return AppCard(
      child: Row(children: [
        const Text('🎂', style: TextStyle(fontSize: 28)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$month월 생일', style: tt.labelMedium),
            const SizedBox(height: 2),
            Text(
              list.map((m) => '${m.name} ${m.birthDay}일').join(' · '),
              style: tt.titleSmall,
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});

  final String label;
  final int value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: tt.labelMedium, maxLines: 1),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: CountUp(value, style: tt.titleMedium!.copyWith(color: color)),
        ),
      ]),
    );
  }
}

class _QuickButton extends StatelessWidget {
  const _QuickButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: c, size: 20),
        const SizedBox(width: 6),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: Theme.of(context).textTheme.labelLarge!.copyWith(color: c)),
          ),
        ),
      ]),
    );
  }
}

class _MyDuesCard extends StatelessWidget {
  const _MyDuesCard({required this.status, this.onTap});

  final DuesStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final (text, color) = status.exempt
        ? ('${status.year}년 회비 면제', AppColors.gray)
        : status.isUnpaid
            ? ('${won(status.unpaid)} 남았어요', AppColors.red)
            : ('${status.monthsCovered}월분까지 냈어요', AppColors.green);
    return AppCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('내 회비', style: tt.labelMedium),
          const Spacer(),
          const Icon(Icons.chevron_right_rounded, color: AppColors.gray, size: 20),
        ]),
        const SizedBox(height: 4),
        Text(text, style: tt.titleMedium!.copyWith(color: color)),
        const SizedBox(height: 10),
        DuesBar(progress: status.yearProgress, color: color),
      ]),
    );
  }
}

/// 한 해 회비 중 낸 만큼 차오르는 막대.
class DuesBar extends StatelessWidget {
  const DuesBar({super.key, required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 6,
          child: Stack(children: [
            Container(color: Theme.of(context).scaffoldBackgroundColor),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => FractionallySizedBox(widthFactor: v, child: Container(color: color)),
            ),
          ]),
        ),
      );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({super.key, required this.icon, required this.color, required this.title, required this.body, this.onTap});

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: tt.titleSmall),
            const SizedBox(height: 2),
            Text(body, style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        if (onTap != null) const Icon(Icons.chevron_right_rounded, color: AppColors.gray),
      ]),
    );
  }
}

/// 총무: 아직 장부에 안 넣은 카드 결제 문자가 있으면 알려줘요 (최근 30일).
class _SmsPendingCard extends StatefulWidget {
  const _SmsPendingCard();

  @override
  State<_SmsPendingCard> createState() => _SmsPendingCardState();
}

class _SmsPendingCardState extends State<_SmsPendingCard> {
  int _count = 0;
  int _sum = 0;
  int _seenTxns = -1;

  Future<void> _scan(AppState s) async {
    final src = SmsSource.of(demo: s.repo.isDemo);
    if (!src.available || !await src.hasPermission()) return;
    try {
      final list = await src.pending(
        since: DateUtils.dateOnly(DateTime.now()).subtract(const Duration(days: 30)),
        settings: s.settings!,
        txns: s.txns,
      );
      if (mounted) {
        setState(() {
          _count = list.length;
          _sum = list.fold(0, (a, x) => a + x.amount);
        });
      }
    } catch (_) {
      // 못 읽으면 조용히 넘어가요. 가져오기 화면에서 다시 시도할 수 있어요.
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    // 장부가 바뀌면(넣거나 지우면) 다시 세요.
    if (_seenTxns != s.txns.length) {
      _seenTxns = s.txns.length;
      _scan(s);
    }
    if (_count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _InfoCard(
        key: const Key('homeSms'),
        icon: Icons.sms_rounded,
        color: AppColors.orange,
        title: '새 카드 결제 $_count건 · ${won(_sum)}',
        body: '눌러서 분류 확인하고 장부에 넣기',
        onTap: () => openCardImport(context),
      ),
    );
  }
}
