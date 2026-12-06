import 'package:chongmu_note/data/demo_repository.dart';
import 'package:chongmu_note/data/demo_seed.dart';
import 'package:chongmu_note/main.dart';
import 'package:chongmu_note/state/app_state.dart';
import 'package:chongmu_note/ui/tutorial.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ko_KR'));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpAt(WidgetTester tester, Size size, Widget app) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }

  for (final size in const [Size(390, 844), Size(320, 640), Size(844, 390)]) {
    testWidgets('처음 켜면 소개를 끝까지 넘기고 시작하기를 누르면 앱으로 간다 $size', (tester) async {
      await pumpAt(tester, size, const ChongmuNoteApp(useFirebase: false, showIntro: true));
      expect(find.text('반가워요! 총무노트예요'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const Key('introNext')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('시작하기'), findsOneWidget);
      await tester.tap(find.byKey(const Key('introNext')));
      await tester.pumpAndSettle();
      expect(find.text('지금 잔고'), findsOneWidget);
      expect(await TutorialPrefs.introSeen(), isTrue);
    });
  }

  testWidgets('한 번 본 사람은 소개 없이 바로 앱이 열린다', (tester) async {
    SharedPreferences.setMockInitialValues({'tutorial.introSeen': true});
    await pumpAt(tester, const Size(390, 844), const ChongmuNoteApp(useFirebase: false, showIntro: true));
    expect(find.text('반가워요! 총무노트예요'), findsNothing);
    expect(find.text('지금 잔고'), findsOneWidget);
  });

  testWidgets('건너뛰기를 누르면 바로 앱으로 간다', (tester) async {
    await pumpAt(tester, const Size(390, 844), const ChongmuNoteApp(useFirebase: false, showIntro: true));
    await tester.tap(find.byKey(const Key('introSkip')));
    await tester.pumpAndSettle();
    expect(find.text('지금 잔고'), findsOneWidget);
  });

  testWidgets('홈에 따라하기 카드가 있고, 단계를 누르면 그 탭으로 가고, 숨기면 사라진다', (tester) async {
    final state = AppState(DemoRepository(), myMemberId: memberIdOf('김민준'));
    await pumpAt(tester, const Size(390, 844), ChongmuNoteApp(useFirebase: false, demoState: state));
    expect(find.byKey(const Key('guideCard')), findsOneWidget);
    // 접혀 있으면 다음 할 일 하나만, 전체 보기를 누르면 4단계 다.
    expect(find.text('내 회비 확인하기'), findsOneWidget);
    expect(find.text('장부 둘러보기'), findsNothing);
    await tester.tap(find.byKey(const Key('guideExpand')));
    await tester.pumpAndSettle();
    expect(find.text('장부 둘러보기'), findsOneWidget);
    await tester.tap(find.byKey(const Key('guide_myDues')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('guideCard')), findsNothing); // 회비 탭으로 옮겨감
    await tester.tap(find.text('홈').last);
    await tester.pumpAndSettle();
    // 눌러 본 단계는 체크되고, 다음 할 일은 그다음 단계.
    expect(find.text('따라하기 1/4'), findsOneWidget);
    expect(find.text('장부 둘러보기'), findsOneWidget);
    await tester.tap(find.byKey(const Key('guideHide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('guideCard')), findsNothing);
    expect(await TutorialPrefs.guideHidden(state.group!.id), isTrue);
  });

  testWidgets('총무 따라하기: 회비·명단·초대·입금·지출·공지 6단계', (tester) async {
    final state = AppState(DemoRepository(), myMemberId: memberIdOf(seedTreasurer));
    await pumpAt(tester, const Size(390, 844), ChongmuNoteApp(useFirebase: false, demoState: state));
    final steps = guideSteps(
      state,
      GuideActions(
        openSettings: () {},
        openLedger: () {},
        openDues: () {},
        openNews: () {},
        addTxn: (_) {},
        shareInvite: () {},
      ),
    );
    expect(steps.map((x) => x.id), ['dues', 'members', 'invite', 'income', 'expense', 'notice']);
    // 예시 모임엔 입금·지출이 이미 있어요.
    expect(steps.firstWhere((x) => x.id == 'income').done, isTrue);
  });
}
