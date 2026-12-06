import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'theme.dart';
import 'widgets/common.dart';

/// 튜토리얼을 봤는지 이 폰에 기억해요. (앱을 지웠다 깔면 다시 보여요)
class TutorialPrefs {
  static const _intro = 'tutorial.introSeen';
  static String _guide(String gid) => 'tutorial.guideHidden.$gid';

  static Future<bool> introSeen() async => (await SharedPreferences.getInstance()).getBool(_intro) ?? false;

  static Future<void> setIntroSeen(bool v) async => (await SharedPreferences.getInstance()).setBool(_intro, v);

  static Future<bool> guideHidden(String gid) async =>
      (await SharedPreferences.getInstance()).getBool(_guide(gid)) ?? false;

  static Future<void> setGuideHidden(String gid, bool v) async =>
      (await SharedPreferences.getInstance()).setBool(_guide(gid), v);

  static String _tapped(String gid) => 'tutorial.guideTapped.$gid';

  /// 눌러 본 따라하기 단계 (데이터로 알 수 없는 단계는 눌러 보면 체크).
  static Future<Set<String>> tapped(String gid) async =>
      ((await SharedPreferences.getInstance()).getStringList(_tapped(gid)) ?? const []).toSet();

  static Future<void> addTapped(String gid, String id) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_tapped(gid), {...p.getStringList(_tapped(gid)) ?? const <String>[], id}.toList());
  }
}

// ───────────────────────── 1. 처음 켰을 때 소개 ─────────────────────────

/// 앱을 처음 깔고 켜면 한 번 보여주는 소개. 다 보면 [child]로 넘어가요.
class FirstRunGate extends StatefulWidget {
  const FirstRunGate({super.key, required this.child, this.enabled = true});

  final Widget child;

  /// 테스트에선 꺼요.
  final bool enabled;

  @override
  State<FirstRunGate> createState() => _FirstRunGateState();
}

class _FirstRunGateState extends State<FirstRunGate> {
  bool? _show;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) {
      _show = false;
    } else {
      TutorialPrefs.introSeen().then(
        (seen) {
          if (mounted) setState(() => _show = !seen);
        },
        onError: (_) {
          if (mounted) setState(() => _show = false);
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final show = _show;
    if (show == null) return const Scaffold(body: SizedBox.shrink());
    if (!show) return widget.child;
    return IntroTutorialPage(
      onDone: () {
        TutorialPrefs.setIntroSeen(true);
        setState(() => _show = false);
      },
    );
  }
}

/// 설정 > "사용법 다시 보기"에서 열어요.
Future<void> openIntroTutorial(BuildContext context) => Navigator.push(
  context,
  MaterialPageRoute<void>(fullscreenDialog: true, builder: (c) => IntroTutorialPage(onDone: () => Navigator.pop(c))),
);

class _Slide {
  const _Slide(this.icon, this.color, this.title, this.body, [this.steps = const []]);

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  /// 따라 할 순서 (번호 붙여서 보여줘요).
  final List<String> steps;
}

const _slides = [
  _Slide(
    Icons.menu_book_rounded,
    AppColors.blue,
    '반가워요! 총무노트예요',
    '모임 회비를 총무 혼자 엑셀로 관리하던 걸,\n회원 모두가 폰으로 함께 보는 장부예요.\n\n딱 1분만 따라와 주세요 🙂',
  ),
  _Slide(Icons.workspace_premium_rounded, AppColors.orange, '총무라면, 이렇게 시작해요', '모임을 만든 사람이 총무가 돼요.', [
    '구글 계정으로 로그인',
    '"새 모임 만들기" → 모임 이름·한 달 회비 넣기',
    '회원 이름을 명단에 넣기',
    '초대코드를 카톡으로 회원들에게 보내기',
    '가입 신청이 오면 "승인" 누르기',
  ]),
  _Slide(Icons.vpn_key_rounded, AppColors.green, '회원이라면, 더 쉬워요', '총무에게 받은 6자리 초대코드만 있으면 돼요.', [
    '구글 계정으로 로그인',
    '"초대코드로 들어가기" → 코드 넣기',
    '명단에서 내 이름 고르기',
    '총무가 승인하면 끝!',
  ]),
  _Slide(Icons.receipt_long_rounded, Color(0xFF5856D6), '아래 탭으로 다 볼 수 있어요', '총무가 적은 내용은 모든 회원 폰에 바로 보여요.', [
    '홈 · 지금 잔고와 이번 달 수입·지출',
    '장부 · 입금·지출 기록 (총무가 적어요)',
    '회비 · 누가 냈고 누가 남았는지',
    '모임 · 정기모임·번개 참석 기록',
    '소식 · 공지, 투표, 메시지',
  ]),
  _Slide(
    Icons.checklist_rounded,
    AppColors.blue,
    '모임에 들어가면 "따라하기"가 있어요',
    '홈 화면 맨 위 "따라하기" 카드를 하나씩 누르면\n해야 할 곳으로 바로 데려다 줘요.\n다 하면 저절로 체크돼요 ✅\n\n테스트로 만든 모임은 "내 모임" 목록의 ⋯ 버튼이나\n설정 맨 아래에서 지울 수 있어요.',
  ),
];

class IntroTutorialPage extends StatefulWidget {
  const IntroTutorialPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<IntroTutorialPage> createState() => _IntroTutorialPageState();
}

class _IntroTutorialPageState extends State<IntroTutorialPage> {
  final _pc = PageController();
  var _page = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  bool get _last => _page == _slides.length - 1;

  void _next() {
    if (_last) {
      widget.onDone();
    } else {
      _pc.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: AnimatedOpacity(
                    opacity: _last ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: TextButton(
                      key: const Key('introSkip'),
                      onPressed: _last ? null : widget.onDone,
                      child: const Text('건너뛰기'),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pc,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => _SlideView(slide: _slides[i], active: i == _page),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 20 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: i == _page ? AppColors.blue : AppColors.gray.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('introNext'),
                      onPressed: _next,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(_last ? '시작하기' : '다음', style: tt.titleMedium!.copyWith(color: Colors.white)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide, required this.active});

  final _Slide slide;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, c) {
        // 가로로 눕혔을 땐 그림을 작게.
        final short = c.maxHeight < 420;
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight - 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: active ? 1 : 0.7,
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: short ? 64 : 104,
                    height: short ? 64 : 104,
                    decoration: BoxDecoration(
                      color: slide.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(short ? 18 : 28),
                    ),
                    child: Icon(slide.icon, size: short ? 34 : 56, color: slide.color),
                  ),
                ),
                SizedBox(height: short ? 14 : 28),
                Text(
                  slide.title,
                  textAlign: TextAlign.center,
                  style: tt.headlineSmall!.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Text(
                  slide.body,
                  textAlign: TextAlign.center,
                  style: tt.bodyLarge!.copyWith(color: AppColors.gray, height: 1.45),
                ),
                if (slide.steps.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (i, step) in slide.steps.indexed)
                          Padding(
                            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 11,
                                  backgroundColor: slide.color,
                                  child: Text(
                                    '${i + 1}',
                                    style: tt.labelSmall!.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Text(step, style: tt.bodyMedium)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

// ───────────────────────── 2. 모임 안에서 따라하기 ─────────────────────────

/// 따라하기 한 단계.
class GuideStep {
  const GuideStep({required this.id, required this.title, required this.hint, required this.done, required this.go});

  final String id;
  final String title;
  final String hint;
  final bool done;
  final VoidCallback go;
}

/// 홈 화면에서 어디로 데려갈지.
class GuideActions {
  const GuideActions({
    required this.openSettings,
    required this.openLedger,
    required this.openDues,
    required this.openNews,
    required this.addTxn,
    required this.shareInvite,
  });

  final VoidCallback openSettings;
  final VoidCallback openLedger;
  final VoidCallback openDues;
  final VoidCallback openNews;

  /// 기록 추가 창 (수입이면 true).
  final void Function(bool income) addTxn;
  final VoidCallback shareInvite;
}

/// 내 역할에 맞는 따라하기 단계. 해낸 건 데이터를 보고 저절로 체크돼요.
List<GuideStep> guideSteps(AppState s, GuideActions a, {Set<String> tapped = const {}}) {
  final me = s.me;
  final settings = s.settings;
  if (s.isTreasurer) {
    final joinedOthers = s.members.any((m) => m.uid != null && m.id != me?.id);
    return [
      GuideStep(
        id: 'dues',
        title: '한 달 회비 정하기',
        hint: '설정 › 모임 설정 › 한 달 회비 · 시작 잔고',
        done: (settings?.monthlyDues ?? 0) > 0 || (settings?.openingBalance ?? 0) > 0 || tapped.contains('dues'),
        go: a.openSettings,
      ),
      GuideStep(
        id: 'members',
        title: '회원 명단 넣기',
        hint: '설정 › 회원 명단 › 회원 추가',
        done: s.members.length >= 2,
        go: a.openSettings,
      ),
      GuideStep(
        id: 'invite',
        title: '초대코드 카톡으로 보내기',
        hint: '회원이 코드로 신청하면 설정에서 "승인"을 눌러요',
        done: joinedOthers || tapped.contains('invite'),
        go: a.shareInvite,
      ),
      GuideStep(
        id: 'income',
        title: '첫 입금(회비) 적기',
        hint: '누가 얼마 냈는지 적으면 회비 탭에 바로 반영돼요',
        done: s.txns.any((t) => t.type == TxnType.income),
        go: () => a.addTxn(true),
      ),
      GuideStep(
        id: 'expense',
        title: '첫 지출 적기',
        hint: '식사·회의비처럼 쓴 돈을 적어요 (카드 문자로도 가능)',
        done: s.txns.any((t) => t.type == TxnType.expense),
        go: () => a.addTxn(false),
      ),
      GuideStep(
        id: 'notice',
        title: '첫 공지 올리기',
        hint: '소식 탭에서 공지나 투표를 올려요',
        done: s.notices.isNotEmpty,
        go: a.openNews,
      ),
    ];
  }
  return [
    GuideStep(
      id: 'myDues',
      title: '내 회비 확인하기',
      hint: '회비 탭에서 이번 해 낸 돈과 남은 돈을 봐요',
      done: tapped.contains('myDues'),
      go: a.openDues,
    ),
    GuideStep(
      id: 'ledger',
      title: '장부 둘러보기',
      hint: '총무가 적은 입금·지출을 누구나 볼 수 있어요',
      done: tapped.contains('ledger'),
      go: a.openLedger,
    ),
    GuideStep(id: 'news', title: '공지·투표 보기', hint: '투표가 있으면 바로 참여해요', done: tapped.contains('news'), go: a.openNews),
    GuideStep(
      id: 'message',
      title: '인사 메시지 남기기',
      hint: '소식 › 메시지에서 한마디 남겨요 👋',
      done: s.messages.any((m) => m.authorId == me?.id),
      go: a.openNews,
    ),
  ];
}

/// 홈 맨 위 "따라하기" 카드.
class GettingStartedCard extends StatefulWidget {
  const GettingStartedCard({super.key, required this.actions});

  final GuideActions actions;

  @override
  State<GettingStartedCard> createState() => _GettingStartedCardState();
}

class _GettingStartedCardState extends State<GettingStartedCard> {
  /// 눌러 본 단계.
  final _tapped = <String>{};
  bool? _hidden;
  String? _gid;

  /// 접혀 있으면 다음 할 일 하나만 보여요 (작은 화면에서 잔고가 밀려나지 않게).
  bool _expanded = false;

  void _load(String gid) {
    if (_gid == gid) return;
    _gid = gid;
    _hidden = null;
    Future.wait([TutorialPrefs.guideHidden(gid), TutorialPrefs.tapped(gid)]).then((v) {
      if (!mounted || _gid != gid) return;
      setState(() {
        _hidden = v[0] as bool;
        _tapped.addAll(v[1] as Set<String>);
      });
    }, onError: (_) {
      if (mounted) setState(() => _hidden = false);
    });
  }

  void _hide() {
    final gid = _gid;
    if (gid != null) TutorialPrefs.setGuideHidden(gid, true);
    setState(() => _hidden = true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final tt = Theme.of(context).textTheme;
    _load(s.group?.id ?? '');
    if (_hidden != false) return const SizedBox.shrink();

    final steps = guideSteps(s, widget.actions, tapped: _tapped);
    final done = steps.where((x) => x.done).length;
    final all = done == steps.length;
    final next = steps.where((x) => !x.done).firstOrNull;
    final shown = _expanded ? steps : [?next];

    Widget row(GuideStep step) => Pressable(
          key: Key('guide_${step.id}'),
          onTap: () {
            setState(() => _tapped.add(step.id));
            final gid = _gid;
            if (gid != null) TutorialPrefs.addTapped(gid, step.id);
            step.go();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(
                  step.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  key: ValueKey(step.done),
                  color: step.done ? AppColors.green : AppColors.gray,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    step.title,
                    style: tt.bodyLarge!.copyWith(
                      decoration: step.done ? TextDecoration.lineThrough : null,
                      color: step.done ? AppColors.gray : null,
                    ),
                  ),
                  Text(step.hint, style: tt.bodySmall),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.gray),
            ]),
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        key: const Key('guideCard'),
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.checklist_rounded, color: AppColors.blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(all ? '다 했어요! 🎉' : '따라하기 $done/${steps.length}', style: tt.titleMedium),
              ),
              if (!all)
                TextButton(
                  key: const Key('guideExpand'),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(_expanded ? '접기' : '전체 보기'),
                ),
              TextButton(key: const Key('guideHide'), onPressed: _hide, child: Text(all ? '닫기' : '숨기기')),
            ]),
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: steps.isEmpty ? 0 : done / steps.length),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 6,
                    color: AppColors.green,
                    backgroundColor: AppColors.gray.withValues(alpha: 0.18),
                  ),
                ),
              ),
            ),
            if (all)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 6, 8, 8),
                child: Text(
                  s.isTreasurer ? '이제 총무노트를 다 쓸 줄 알아요. 회원들도 금방 따라올 거예요!' : '이제 모임 소식을 폰으로 바로 받아볼 수 있어요.',
                  style: tt.bodyMedium,
                ),
              )
            else ...[
              if (!_expanded) Text('다음 할 일', style: tt.labelSmall!.copyWith(color: AppColors.gray)),
              for (final step in shown) row(step),
            ],
          ]),
        ),
      ),
    );
  }
}
