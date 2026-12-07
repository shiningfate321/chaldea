import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chaldea/app/app.dart';
import 'package:chaldea/app/battle/models/user.dart';
import 'package:chaldea/app/modules/battle/formation/svt_option_editor.dart';
import 'package:chaldea/app/modules/battle/formation/svt_selector.dart';
import 'package:chaldea/app/modules/craft_essence/craft_list.dart';
import 'package:chaldea/app/tools/gamedata_loader.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';

void main() {
  setUpAll(() async {
    await S.load(const Locale('en'));
    await db.initiateForTest(testAppPath: const String.fromEnvironment('APP_PATH'));
    db.gameData = (await GameDataLoader.instance.reload(offline: true, silent: true))!;
  });

  test('solver settings belong to the formation option', () {
    final first = User();
    final second = User();
    expect(first.formationBondOption.maxCost, isNull);
    expect(second.formationBondOption.maxCost, isNull);
    expect(first.formationBondOption, isNot(same(second.formationBondOption)));

    first.formationBondOption
      ..maxCost = 120
      ..maxCandidateTeams = 60
      ..excludedSvts.add(100100);
    final restored = User.fromJson(first.toJson());
    expect(restored.formationBondOption.maxCost, 120);
    expect(restored.formationBondOption.maxCandidateTeams, 60);
    expect(restored.formationBondOption.excludedSvts, {100100});
    expect(second.formationBondOption.maxCost, isNull);
  });

  test('empty support slot survives formation serialization', () {
    final team = BattleTeamSetup();
    team.svts[2].supportType = SupportSvtType.friend;
    final saved = team.toFormationData();
    expect(saved.svts[2]?.supportType, SupportSvtType.friend);
    final restored = BattleTeamFormation.fromJson(saved.toJson());
    expect(restored.svts[2]?.supportType, SupportSvtType.friend);
    expect(restored.svts[2]?.svtId, isNull);
  });

  test('a support outside slot 3 does not make conversions add another one', () {
    final team = BattleTeamSetup();
    team.svts[0].supportType = SupportSvtType.friend;
    expect(team.svts[2].supportType, SupportSvtType.none);

    final saved = team.toFormationData();
    expect(saved.svts[2], isNull);
    final restored = BattleTeamFormation.fromJson(saved.toJson());
    expect(restored.svts[2], isNull);
    final supportPositions = [
      for (int index = 0; index < restored.svts.length; index++)
        if (restored.svts[index]?.supportType.isSupport ?? false) index,
    ];
    expect(supportPositions, [0]);
  });

  test('a team without any support stays support-free', () {
    final saved = BattleTeamSetup().toFormationData();
    expect(saved.svts.every((svt) => svt == null), isTrue);
    final restored = BattleTeamFormation.fromJson(saved.toJson());
    expect(restored.svts.any((svt) => svt?.supportType.isSupport ?? false), isFalse);
  });

  test('battle options still reserve slot 3 for support at creation', () {
    final options = BattleOptions();
    expect(options.formation.svts[2].supportType, SupportSvtType.friend);
    expect(options.copy().formation.svts[2].supportType, SupportSvtType.friend);
  });

  test('formation draft copies a fixed CE independently', () {
    final source = FormationBondOption(
      maxCost: 120,
      excludedSvts: {100100},
      teamFormation: BattleTeamFormation(
        svts: [
          SvtSaveData(equip1: SvtEquipSaveData(id: 9401060)),
          null,
          null,
          null,
          null,
          null,
        ],
      ),
    );
    final draft = FormationBondOption.fromJson(source.toJson());
    expect(draft.teamFormation.svts[0]?.equip1.id, 9401060);
    draft.teamFormation.svts[0]?.equip1.id = 9401061;
    draft.excludedSvts.add(100200);
    expect(source.teamFormation.svts[0]?.equip1.id, 9401060);
    expect(source.excludedSvts, {100100});
  });

  test('PlayerSvtData.canSelectCE and onSelectCE enforce Grand bond and reward slot rules', () {
    final svtA = db.gameData.servantsNoDup.values.firstWhere((svt) => svt.bondEquips.isNotEmpty);
    final svtB = db.gameData.servantsNoDup.values.firstWhere((svt) => svt.id != svtA.id && svt.bondEquips.isNotEmpty);
    final bondA = db.gameData.craftEssencesById[svtA.bondEquips.first]!;
    final bondB = db.gameData.craftEssencesById[svtB.bondEquips.first]!;
    final rewardCe = db.gameData.craftEssences.values.firstWhere((ce) => ce.canBeGrandSvtRewardEquip);
    final normalOnlyCe = db.gameData.craftEssences.values.firstWhere(
      (ce) => !ce.canBeGrandSvtRewardEquip && !ce.flags.contains(SvtFlag.svtEquipFriendShip),
    );

    final slot = PlayerSvtData.base()
      ..onSelectServant(svtA)
      ..grandSvt = true;

    expect(slot.canSelectCE(bondA, SvtEquipTarget.bond), isTrue);
    expect(slot.canSelectCE(bondB, SvtEquipTarget.bond), isFalse);
    expect(slot.canSelectCE(normalOnlyCe, SvtEquipTarget.bond), isFalse);
    expect(slot.onSelectCE(bondB, SvtEquipTarget.bond), isFalse);
    expect(slot.equip2.ce, isNull);
    expect(slot.onSelectCE(bondA, SvtEquipTarget.bond), isTrue);
    expect(slot.equip2.ce?.id, bondA.id);

    expect(slot.canSelectCE(rewardCe, SvtEquipTarget.reward), isTrue);
    expect(slot.canSelectCE(normalOnlyCe, SvtEquipTarget.reward), isFalse);
    expect(slot.onSelectCE(normalOnlyCe, SvtEquipTarget.reward), isFalse);
    expect(slot.equip3.ce, isNull);
    expect(slot.onSelectCE(rewardCe, SvtEquipTarget.reward), isTrue);
    expect(slot.equip3.ce?.id, rewardCe.id);

    // Switching servant clears a bond CE that belongs to the previous servant.
    slot.onSelectServant(svtB);
    expect(slot.equip2.ce, isNull);
  });

  testWidgets('ServantSelector makes Grand equip2 and equip3 slots clickable and opens filtered CE pickers', (
    tester,
  ) async {
    final svt = db.gameData.servantsNoDup.values.firstWhere((s) => s.bondEquips.isNotEmpty);
    final bondCe = db.gameData.craftEssencesById[svt.bondEquips.first]!;
    final rewardCe = db.gameData.craftEssences.values.firstWhere((ce) => ce.canBeGrandSvtRewardEquip);
    final normalOnlyCe = db.gameData.craftEssences.values.firstWhere(
      (ce) => !ce.canBeGrandSvtRewardEquip && !ce.flags.contains(SvtFlag.svtEquipFriendShip),
    );
    final quest = db.gameData.getQuestPhase(94137202, 1);

    final slot = PlayerSvtData.base()
      ..onSelectServant(svt)
      ..grandSvt = true;
    final hovered = ValueNotifier<String?>(null);
    addTearDown(hovered.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ServantSelector(
              playerSvtData: slot,
              questPhase: quest,
              onChanged: () {},
              hovered: hovered,
              ceInfoBuilder: (_, _) => null,
              svtInfoBuilder: (_) => null,
            ),
          ),
        ),
      ),
    );

    // 1 servant icon + 3 CE slots (normal, bond, reward) are all interactive InkWells.
    final inkWells = find.byType(InkWell);
    expect(inkWells, findsNWidgets(4));

    final initialPages = router.pages.length;

    // Tap equip2 (bond CE slot).
    await tester.tap(inkWells.at(2));
    await tester.pump();
    expect(router.pages.length, initialPages + 1);
    final bondEditor = router.pages.last.child;
    expect(bondEditor, isA<CraftEssenceOptionEditPage>());
    expect((bondEditor as CraftEssenceOptionEditPage).equipTarget, SvtEquipTarget.bond);

    // Tap equip3 (reward CE slot).
    await tester.tap(inkWells.at(3));
    await tester.pump();
    final rewardEditor = router.pages.last.child;
    expect(rewardEditor, isA<CraftEssenceOptionEditPage>());
    expect((rewardEditor as CraftEssenceOptionEditPage).equipTarget, SvtEquipTarget.reward);

    // Mounting an empty Grand equip2 editor auto-opens CraftListPage filtered to that servant's bond CE.
    final pagesBeforeEditor = router.pages.length;
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: bondEditor));
    await tester.pump();
    expect(router.pages.length, pagesBeforeEditor + 1);
    final bondList = router.pages.last.child;
    expect(bondList, isA<CraftListPage>());
    final bondFilter = (bondList as CraftListPage).itemFilter;
    expect(bondFilter, isNotNull);
    expect(bondFilter!(bondCe), isTrue);
    expect(bondFilter(normalOnlyCe), isFalse);

    // Mounting an empty Grand equip3 editor auto-opens CraftListPage filtered to reward CEs
    // (replacing the previous detail route in Chaldea's split router).
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: rewardEditor));
    await tester.pump();
    final rewardList = router.pages.last.child;
    expect(rewardList, isA<CraftListPage>());
    expect(rewardList, isNot(same(bondList)));
    final rewardFilter = (rewardList as CraftListPage).itemFilter;
    expect(rewardFilter, isNotNull);
    expect(rewardFilter!(rewardCe), isTrue);
    expect(rewardFilter(normalOnlyCe), isFalse);

    // Clean up pushed routes in global router and drain icon loader's short jitter timer.
    while (router.pages.length > initialPages) {
      router.pages.last.completer.complete();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
