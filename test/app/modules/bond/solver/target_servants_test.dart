import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chaldea/app/battle/models/user.dart';
import 'package:chaldea/app/modules/bond/formation_bond_calc.dart';
import 'package:chaldea/app/modules/bond/solver/results.dart';
import 'package:chaldea/app/modules/bond/solver/solver.dart';
import 'package:chaldea/app/tools/gamedata_loader.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';

List<Servant> _pickServants({int? cost, int count = 1, Set<int> excludeIds = const {}}) {
  final seenCollectionNos = <int>{};
  final picked = <Servant>[];
  for (final svt in db.gameData.servantsById.values) {
    if (svt.collectionNo <= 0 || !svt.isUserSvt) continue;
    if (svt.ascensionAdd.overwriteCost.all.isNotEmpty) continue;
    if (excludeIds.contains(svt.id)) continue;
    if (cost != null && svt.cost != cost) continue;
    if (!seenCollectionNos.add(svt.collectionNo)) continue;
    picked.add(svt);
    if (picked.length == count) break;
  }
  expect(picked, hasLength(count));
  return picked;
}

void _backupServantStatuses(Iterable<Servant> servants) {
  final saved = <int, SvtStatus?>{
    for (final svt in servants)
      svt.collectionNo: db.curUser.servants.containsKey(svt.collectionNo)
          ? SvtStatus.fromJson(db.curUser.servants[svt.collectionNo]!.toJson())
          : null,
  };
  addTearDown(() {
    for (final entry in saved.entries) {
      if (entry.value == null) {
        db.curUser.servants.remove(entry.key);
      } else {
        db.curUser.servants[entry.key] = entry.value!;
      }
    }
  });
}

Event _registerCampaignEvent({
  required int eventId,
  required QuestPhase quest,
  required Map<int, int> additionRatesBySvtId,
}) {
  final campaigns = <EventCampaign>[];
  var idx = 1;
  for (final entry in additionRatesBySvtId.entries) {
    campaigns.add(
      EventCampaign(
        idx: idx++,
        target: CombineAdjustTarget.questFriendship,
        targetIds: [entry.key],
        calcType: EventCombineCalc.addition,
        value: entry.value,
      ),
    );
  }
  final event = Event(
    id: eventId,
    name: 'Target test campaign $eventId',
    startedAt: 50,
    endedAt: 250,
    campaignQuests: [EventQuest(questId: quest.id)],
    campaigns: campaigns,
  );
  db.gameData.events[event.id] = event;
  addTearDown(() => db.gameData.events.remove(event.id));
  return event;
}

Set<int> _excludeAllExceptSvts(Iterable<int> allowedIds) =>
    db.gameData.servantsById.keys.toSet()..removeAll(allowedIds);

Set<int> _excludeAllExceptCes(Iterable<int> allowedIds) =>
    db.gameData.craftEssencesById.keys.toSet()..removeAll(allowedIds);

void main() {
  setUpAll(() async {
    await S.load(const Locale('en'));
    await db.initiateForTest(testAppPath: const String.fromEnvironment('APP_PATH'));
    db.gameData = (await GameDataLoader.instance.reload(offline: true, silent: true))!;
  });

  group('1. Persistence & legacy JSON compatibility', () {
    test('BondTargetSettings and FormationBondOption round-trip JSON cleanly', () {
      for (final mode in BondOptimizeMode.values) {
        final settings = BondTargetSettings(
          enabled: true,
          targetServantIds: {100100, 200100, 300100},
          minTargetServantCount: 3,
          countLockedTargetServants: false,
          showBondLoss: false,
          optimizeMode: mode,
        );
        final restoredSettings = BondTargetSettings.fromJson(settings.toJson());
        expect(restoredSettings.enabled, isTrue);
        expect(restoredSettings.targetServantIds, {100100, 200100, 300100});
        expect(restoredSettings.minTargetServantCount, 3);
        expect(restoredSettings.countLockedTargetServants, isFalse);
        expect(restoredSettings.showBondLoss, isFalse);
        expect(restoredSettings.optimizeMode, mode);

        final option = FormationBondOption(maxCost: 118, bondTargetSettings: settings);
        final restoredOption = FormationBondOption.fromJson(option.toJson());
        expect(restoredOption.bondTargetSettings.enabled, isTrue);
        expect(restoredOption.bondTargetSettings.targetServantIds, {100100, 200100, 300100});
        expect(restoredOption.bondTargetSettings.minTargetServantCount, 3);
        expect(restoredOption.bondTargetSettings.countLockedTargetServants, isFalse);
        expect(restoredOption.bondTargetSettings.showBondLoss, isFalse);
        expect(restoredOption.bondTargetSettings.optimizeMode, mode);
      }
    });

    test('legacy JSON missing bondTargetSettings deserializes with defaults', () {
      final legacyOption = FormationBondOption.fromJson({'maxCost': 115, 'maxServants': 6});
      expect(legacyOption.maxCost, 115);
      expect(legacyOption.bondTargetSettings.enabled, isFalse);
      expect(legacyOption.bondTargetSettings.targetServantIds, isEmpty);
      expect(legacyOption.bondTargetSettings.minTargetServantCount, 1);
      expect(legacyOption.bondTargetSettings.countLockedTargetServants, isTrue);
      expect(legacyOption.bondTargetSettings.showBondLoss, isTrue);
      expect(legacyOption.bondTargetSettings.optimizeMode, BondOptimizeMode.totalBond);

      final legacyUser = User.fromJson({
        'formationBondOption': {'maxCost': 120},
      });
      expect(legacyUser.formationBondOption.maxCost, 120);
      expect(legacyUser.formationBondOption.bondTargetSettings.enabled, isFalse);
      expect(legacyUser.formationBondOption.bondTargetSettings.targetServantIds, isEmpty);
      expect(legacyUser.formationBondOption.bondTargetSettings.minTargetServantCount, 1);
      expect(legacyUser.formationBondOption.bondTargetSettings.countLockedTargetServants, isTrue);
      expect(legacyUser.formationBondOption.bondTargetSettings.showBondLoss, isTrue);
      expect(legacyUser.formationBondOption.bondTargetSettings.optimizeMode, BondOptimizeMode.totalBond);
    });

    test('FormationBondOption.copy deep-copies bondTargetSettings and targetServantIds', () {
      final original = FormationBondOption(
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {100100, 200100},
          minTargetServantCount: 2,
          countLockedTargetServants: true,
          showBondLoss: true,
          optimizeMode: BondOptimizeMode.totalBond,
        ),
      );
      final cloned = original.copy();
      cloned.bondTargetSettings
        ..enabled = false
        ..minTargetServantCount = 4
        ..countLockedTargetServants = false
        ..showBondLoss = false
        ..optimizeMode = BondOptimizeMode.targetBond
        ..targetServantIds.add(300100)
        ..targetServantIds.remove(100100);

      expect(original.bondTargetSettings.enabled, isTrue);
      expect(original.bondTargetSettings.minTargetServantCount, 2);
      expect(original.bondTargetSettings.countLockedTargetServants, isTrue);
      expect(original.bondTargetSettings.showBondLoss, isTrue);
      expect(original.bondTargetSettings.optimizeMode, BondOptimizeMode.totalBond);
      expect(original.bondTargetSettings.targetServantIds, {100100, 200100});
    });

    test('validate clamps minTargetServantCount to 0..5 while keeping targetServantIds', () {
      final quest = QuestPhase(bond: 1000);
      final low = FormationBondOption(
        bondTargetSettings: BondTargetSettings(
          enabled: false,
          targetServantIds: {100100, 200100},
          minTargetServantCount: -3,
        ),
      )..validate(quest);
      expect(low.bondTargetSettings.minTargetServantCount, 0);
      expect(low.bondTargetSettings.targetServantIds, {100100, 200100});

      final high = FormationBondOption(
        bondTargetSettings: BondTargetSettings(
          enabled: false,
          targetServantIds: {100100, 200100},
          minTargetServantCount: 9,
        ),
      )..validate(quest);
      expect(high.bondTargetSettings.minTargetServantCount, 5);
      expect(high.bondTargetSettings.targetServantIds, {100100, 200100});

      final mid = FormationBondOption(
        bondTargetSettings: BondTargetSettings(enabled: true, targetServantIds: {100100}, minTargetServantCount: 3),
      )..validate(quest);
      expect(mid.bondTargetSettings.minTargetServantCount, 3);
      expect(mid.bondTargetSettings.targetServantIds, {100100});
    });
  });

  group('2. Zero regression when disabled', () {
    test('enabled=false ignores populated targets, minCount, and targetBond mode', () {
      final servants = _pickServants(count: 6);
      final targetIds = servants.take(3).map((s) => s.id).toSet();
      final ceIds = [9401970, 9403520, 9403990];
      final quest = QuestPhase(id: 9910001, bond: 1000, openedAt: 100, closedAt: 200);
      _registerCampaignEvent(
        eventId: 9910002,
        quest: quest,
        additionRatesBySvtId: {servants[3].id: 500, servants[4].id: 500, servants[5].id: 500},
      );

      final baselineOption = FormationBondOption(
        maxServants: 3,
        maxCost: 60,
        enableEvent: false,
        frontlineBonus: true,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts(servants.map((s) => s.id)),
        excludedCes: _excludeAllExceptCes(ceIds),
      )..validate(quest);

      final disabledTargetOption = baselineOption.copy()
        ..bondTargetSettings = BondTargetSettings(
          enabled: false,
          targetServantIds: Set<int>.of(targetIds),
          minTargetServantCount: 3,
          countLockedTargetServants: false,
          showBondLoss: false,
          optimizeMode: BondOptimizeMode.targetBond,
        );

      final formation = BattleTeamSetup();
      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final baseline = FormationBondSolver.solve(
          option: baselineOption,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        final disabled = FormationBondSolver.solve(
          option: disabledTargetOption,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(baseline.provenOptimal, isTrue);
        expect(disabled.provenOptimal, isTrue);
        expect(disabled.best!.totalBond, baseline.best!.totalBond);
        expect(disabled.best!.totalCost, baseline.best!.totalCost);
        expect(disabled.best!.targetServantCount, 0);
        expect(disabled.best!.countedTargetServantCount, 0);
        expect(disabled.best!.targetBond, 0);
        expect(
          disabled.best!.slots.map((s) => (s.servantId, s.equip1?.id)).toList(),
          baseline.best!.slots.map((s) => (s.servantId, s.equip1?.id)).toList(),
        );
      }
      expect(disabledTargetOption.bondTargetSettings.targetServantIds, targetIds);
    });
  });

  group('3. Empty target list & minimum count edge cases', () {
    test('empty targetServantIds with minTargetServantCount == 0 solves normally', () {
      final servants = _pickServants(count: 4);
      final quest = QuestPhase(bond: 1000);
      final formation = BattleTeamSetup();
      final option = FormationBondOption(
        maxServants: 3,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts(servants.map((s) => s.id)),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(enabled: true, targetServantIds: {}, minTargetServantCount: 0),
      );
      FormationBondSolver.validateFormation(option: option, formation: formation, quest: quest);
      for (final useCeFirst in [true, false]) {
        final result = FormationBondSolver.solve(
          option: option,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
        );
        expect(result.provenOptimal, isTrue);
        expect(result.best, isNotNull);
        expect(result.best!.totalBond, 3000);
        expect(result.best!.targetServantCount, 0);
        expect(result.best!.countedTargetServantCount, 0);
        expect(result.best!.targetBond, 0);
      }
    });

    test('empty targetServantIds with minTargetServantCount > 0 throws BondTargetEmptyError', () async {
      final quest = QuestPhase(bond: 1000);
      final formation = BattleTeamSetup();
      for (final minCount in [1, 3]) {
        final option = FormationBondOption(
          enableEvent: false,
          favoriteSvtOnly: false,
          favoriteSvtEquipOnly: false,
          bondTargetSettings: BondTargetSettings(enabled: true, targetServantIds: {}, minTargetServantCount: minCount),
        );
        expect(
          () => FormationBondSolver.validateFormation(option: option, formation: formation, quest: quest),
          throwsA(isA<BondTargetEmptyError>()),
        );
        for (final useCeFirst in [true, false]) {
          expect(
            () => FormationBondSolver.solve(option: option, quest: quest, formation: formation, useCeFirst: useCeFirst),
            throwsA(isA<BondTargetEmptyError>()),
          );
        }
        var started = false;
        await expectLater(
          FormationBondSolver.solveProgressively(
            option: option,
            quest: quest,
            formation: formation,
            useWorkerIsolate: false,
            onSearchStarted: () => started = true,
          ),
          emitsError(isA<BondTargetEmptyError>()),
        );
        expect(started, isFalse);
      }
    });

    test(
      'minTargetServantCount == 0 allows 0 targets in Mode 1, breaks ties toward targets, and maximizes in Mode 2',
      () {
        final servants = _pickServants(count: 3);
        final target = servants[0];
        final strongerNonTarget = servants[1];
        final tiedNonTarget = servants[2];

        final quest = QuestPhase(id: 9910011, bond: 1000, openedAt: 100, closedAt: 200);
        _registerCampaignEvent(eventId: 9910012, quest: quest, additionRatesBySvtId: {strongerNonTarget.id: 500});

        final formation = BattleTeamSetup();
        // Case A: Mode 1 picks strongerNonTarget (0 targets) over target when minCount == 0; Mode 2 picks target.
        final optionTradeoff = FormationBondOption(
          maxServants: 1,
          maxCost: 999,
          enableEvent: false,
          frontlineBonus: false,
          favoriteSvtOnly: false,
          favoriteSvtEquipOnly: false,
          searchFixedAscensions: false,
          maxBond: 0,
          excludedSvts: _excludeAllExceptSvts([target.id, strongerNonTarget.id]),
          excludedCes: _excludeAllExceptCes(const []),
          bondTargetSettings: BondTargetSettings(
            enabled: true,
            targetServantIds: {target.id},
            minTargetServantCount: 0,
            optimizeMode: BondOptimizeMode.totalBond,
          ),
        )..validate(quest);

        // Case B: When totalBond is tied, Mode 1 with minCount == 0 breaks ties in favor of targetBond/targetCount.
        final optionTie = FormationBondOption(
          maxServants: 1,
          maxCost: 999,
          enableEvent: false,
          frontlineBonus: false,
          favoriteSvtOnly: false,
          favoriteSvtEquipOnly: false,
          searchFixedAscensions: false,
          maxBond: 0,
          excludedSvts: _excludeAllExceptSvts([target.id, tiedNonTarget.id]),
          excludedCes: _excludeAllExceptCes(const []),
          bondTargetSettings: BondTargetSettings(
            enabled: true,
            targetServantIds: {target.id},
            minTargetServantCount: 0,
            optimizeMode: BondOptimizeMode.totalBond,
          ),
        )..validate(quest);

        for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
          final mode1 = FormationBondSolver.solve(
            option: optionTradeoff,
            quest: quest,
            formation: formation,
            useCeFirst: useCeFirst,
            useStreamingCeFirst: streaming,
          );
          expect(mode1.best!.totalBond, 1500);
          expect(mode1.best!.targetServantCount, 0);
          expect(mode1.best!.slots.single.servantId, strongerNonTarget.id);

          final mode2Option = optionTradeoff.copy()..bondTargetSettings.optimizeMode = BondOptimizeMode.targetBond;
          final mode2 = FormationBondSolver.solve(
            option: mode2Option,
            quest: quest,
            formation: formation,
            useCeFirst: useCeFirst,
            useStreamingCeFirst: streaming,
          );
          expect(mode2.best!.totalBond, 1000);
          expect(mode2.best!.targetBond, 1000);
          expect(mode2.best!.targetServantCount, 1);
          expect(mode2.best!.slots.single.servantId, target.id);

          final tieRes = FormationBondSolver.solve(
            option: optionTie,
            quest: quest,
            formation: formation,
            useCeFirst: useCeFirst,
            useStreamingCeFirst: streaming,
          );
          expect(tieRes.best!.totalBond, 1000);
          expect(tieRes.best!.targetBond, 1000);
          expect(tieRes.best!.targetServantCount, 1);
          expect(tieRes.best!.slots.single.servantId, target.id);
        }
      },
    );
  });

  group('4. Hard constraint >= N and excess targets allowed', () {
    test('enforces >= N across all solver paths when unconstrained optimal has < N targets', () async {
      final targets5Star = _pickServants(cost: 16, count: 2);
      final targets4Star = _pickServants(cost: 12, count: 2);
      final nonTargets = _pickServants(cost: 7, count: 4);
      final targets = [...targets5Star, ...targets4Star];
      final pool = [...targets, ...nonTargets];
      final ceIds = [9401970, 9403520, 9403990];

      final quest = QuestPhase(id: 9910021, bond: 1000, openedAt: 100, closedAt: 200);
      _registerCampaignEvent(
        eventId: 9910022,
        quest: quest,
        additionRatesBySvtId: {for (final svt in nonTargets) svt.id: 500},
      );

      final formation = BattleTeamSetup();
      final baseOption = FormationBondOption(
        maxServants: 4,
        maxCost: 72,
        enableEvent: false,
        frontlineBonus: true,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        maxCandidateTeams: 20,
        excludedSvts: _excludeAllExceptSvts(pool.map((s) => s.id)),
        excludedCes: _excludeAllExceptCes(ceIds),
      )..validate(quest);

      final unconstrained = FormationBondSolver.solve(option: baseOption, quest: quest, formation: formation);
      expect(unconstrained.provenOptimal, isTrue);
      expect(unconstrained.best!.targetServantCount, 0);

      final constrainedOption = baseOption.copy()
        ..bondTargetSettings = BondTargetSettings(
          enabled: true,
          targetServantIds: targets.map((s) => s.id).toSet(),
          minTargetServantCount: 2,
          optimizeMode: BondOptimizeMode.totalBond,
        );

      final ceFirst = FormationBondSolver.solve(
        option: constrainedOption,
        quest: quest,
        formation: formation,
        useCeFirst: true,
      );
      final general = FormationBondSolver.solve(
        option: constrainedOption,
        quest: quest,
        formation: formation,
        useCeFirst: false,
      );
      final streaming = FormationBondSolver.solve(
        option: constrainedOption,
        quest: quest,
        formation: formation,
        useCeFirst: true,
        useStreamingCeFirst: true,
      );
      final asyncCeFirst = await FormationBondSolver.solveAsync(
        option: constrainedOption,
        quest: quest,
        formation: formation,
        useCeFirst: true,
      );
      final asyncGeneral = await FormationBondSolver.solveAsync(
        option: constrainedOption,
        quest: quest,
        formation: formation,
        useCeFirst: false,
      );

      final allResults = <BondSolverResult>[ceFirst, general, streaming, asyncCeFirst, asyncGeneral];
      for (final worker in [false, true]) {
        for (final useCeFirst in [true, false]) {
          final updates = await FormationBondSolver.solveProgressively(
            option: constrainedOption,
            quest: quest,
            formation: formation,
            useWorkerIsolate: worker,
            useCeFirst: useCeFirst,
          ).toList();
          allResults.add(updates.last);
        }
      }

      final expectedTotal = ceFirst.best!.totalBond;
      final expectedTarget = ceFirst.best!.targetBond;
      final expectedCount = ceFirst.best!.targetServantCount;
      expect(expectedCount, greaterThanOrEqualTo(2));
      expect(expectedTotal, lessThan(unconstrained.best!.totalBond));

      for (final result in allResults) {
        expect(result.provenOptimal, isTrue);
        expect(result.best, isNotNull);
        expect(result.best!.totalBond, expectedTotal);
        expect(result.best!.targetBond, expectedTarget);
        expect(result.best!.targetServantCount, expectedCount);
        expect(result.best!.countedTargetServantCount, greaterThanOrEqualTo(2));
        for (final candidate in result.candidates) {
          expect(candidate.countedTargetServantCount, greaterThanOrEqualTo(2));
          expect(candidate.totalCost, lessThanOrEqualTo(72));
          final checkOption = constrainedOption.copy();
          final applied = candidate.applyTo(formation, checkOption);
          final manual = checkOption.calcResults(quest, applied);
          expect(candidate.totalBond, manual.take(4).fold<int>(0, (sum, slot) => sum + slot.totalBond));
        }
      }
    });

    test('allows and selects N + 1 targets when fielding extra targets yields strictly higher total bond', () {
      final targets = _pickServants(cost: 7, count: 4);
      final nonTargets = _pickServants(cost: 7, count: 2, excludeIds: targets.map((s) => s.id).toSet());
      final pool = [...targets, ...nonTargets];

      final quest = QuestPhase(id: 9910031, bond: 1000, openedAt: 100, closedAt: 200);
      _registerCampaignEvent(
        eventId: 9910032,
        quest: quest,
        additionRatesBySvtId: {for (final svt in targets) svt.id: 500},
      );

      final option = FormationBondOption(
        maxServants: 4,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts(pool.map((s) => s.id)),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: targets.map((s) => s.id).toSet(),
          minTargetServantCount: 3,
          optimizeMode: BondOptimizeMode.totalBond,
        ),
      )..validate(quest);

      final formation = BattleTeamSetup();
      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final result = FormationBondSolver.solve(
          option: option,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(result.provenOptimal, isTrue);
        expect(result.best!.totalBond, 6000);
        expect(result.best!.targetBond, 6000);
        expect(result.best!.targetServantCount, 4);
        expect(result.best!.countedTargetServantCount, 4);
      }
    });
  });

  group('5. Dual optimization modes & 4-level lexicographic tie-breaking', () {
    test('Mode 1 maximizes totalBond while Mode 2 maximizes targetBond at lower totalBond', () {
      final targets = _pickServants(cost: 7, count: 2);
      final nonTarget = _pickServants(cost: 7, count: 1, excludeIds: targets.map((s) => s.id).toSet()).single;
      final t1 = targets[0];
      final t2 = targets[1];

      final quest = QuestPhase(id: 9910041, bond: 1000, openedAt: 100, closedAt: 200);
      _registerCampaignEvent(
        eventId: 9910042,
        quest: quest,
        additionRatesBySvtId: {t1.id: 200, t2.id: 100, nonTarget.id: 500},
      );

      final option = FormationBondOption(
        maxServants: 2,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts([t1.id, t2.id, nonTarget.id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {t1.id, t2.id},
          minTargetServantCount: 1,
          optimizeMode: BondOptimizeMode.totalBond,
        ),
      )..validate(quest);

      final formation = BattleTeamSetup();
      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final mode1 = FormationBondSolver.solve(
          option: option,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(mode1.best!.totalBond, 2700);
        expect(mode1.best!.targetBond, 1200);
        expect(mode1.best!.targetServantCount, 1);
        expect(mode1.best!.slots.map((s) => s.servantId).toSet(), {t1.id, nonTarget.id});

        final mode2Option = option.copy()..bondTargetSettings.optimizeMode = BondOptimizeMode.targetBond;
        final mode2 = FormationBondSolver.solve(
          option: mode2Option,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(mode2.best!.targetBond, 2300);
        expect(mode2.best!.totalBond, 2300);
        expect(mode2.best!.totalBond, lessThan(mode1.best!.totalBond));
        expect(mode2.best!.targetServantCount, 2);
        expect(mode2.best!.slots.map((s) => s.servantId).toSet(), {t1.id, t2.id});
      }
    });

    test('Mode 1 tie on totalBond prefers higher targetBond, and ties on both prefer higher targetServantCount', () {
      // Part A: totalBond tied at 2600, targetCount tied at 1, cost tied at 19 -> higher targetBond (1600 > 1200) wins.
      final targetHi = _pickServants(cost: 16, count: 1).single;
      final targetLo = _pickServants(cost: 12, count: 1).single;
      final nonTargetHi = _pickServants(cost: 7, count: 1).single;
      final nonTargetLo = _pickServants(cost: 3, count: 1).single;

      final questA = QuestPhase(id: 9910051, bond: 1000, openedAt: 100, closedAt: 200);
      _registerCampaignEvent(
        eventId: 9910052,
        quest: questA,
        additionRatesBySvtId: {targetHi.id: 600, targetLo.id: 200, nonTargetHi.id: 400},
      );

      final optionA = FormationBondOption(
        maxServants: 2,
        maxCost: 19,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts([targetHi.id, targetLo.id, nonTargetHi.id, nonTargetLo.id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {targetHi.id, targetLo.id},
          minTargetServantCount: 1,
          optimizeMode: BondOptimizeMode.totalBond,
        ),
      )..validate(questA);

      // Part B: totalBond tied at 3000 AND targetBond tied at 2000 -> higher targetServantCount (2 > 1) wins over cost.
      final targetBoosted = _pickServants(cost: 16, count: 1, excludeIds: {targetHi.id}).single;
      final targetsPlain = _pickServants(cost: 7, count: 2, excludeIds: {nonTargetHi.id});
      final nonTargetFiller = _pickServants(cost: 3, count: 1, excludeIds: {nonTargetLo.id}).single;

      final questB = QuestPhase(id: 9910053, bond: 1000, openedAt: 100, closedAt: 200);
      _registerCampaignEvent(eventId: 9910054, quest: questB, additionRatesBySvtId: {targetBoosted.id: 1000});

      final optionB = FormationBondOption(
        maxServants: 3,
        maxCost: 19,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts([
          targetBoosted.id,
          targetsPlain[0].id,
          targetsPlain[1].id,
          nonTargetFiller.id,
        ]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {targetBoosted.id, targetsPlain[0].id, targetsPlain[1].id},
          minTargetServantCount: 1,
          optimizeMode: BondOptimizeMode.totalBond,
        ),
      )..validate(questB);

      final formation = BattleTeamSetup();
      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final resA = FormationBondSolver.solve(
          option: optionA,
          quest: questA,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(resA.best!.totalBond, 2600);
        expect(resA.best!.targetBond, 1600);
        expect(resA.best!.slots.map((s) => s.servantId).toSet(), {targetHi.id, nonTargetLo.id});

        for (final mode in BondOptimizeMode.values) {
          final modeOptionB = optionB.copy()..bondTargetSettings.optimizeMode = mode;
          final resB = FormationBondSolver.solve(
            option: modeOptionB,
            quest: questB,
            formation: formation,
            useCeFirst: useCeFirst,
            useStreamingCeFirst: streaming,
          );
          expect(resB.best!.totalBond, 3000);
          expect(resB.best!.targetBond, 2000);
          expect(resB.best!.targetServantCount, 2);
          expect(resB.best!.totalCost, 17);
          expect(resB.best!.slots.map((s) => s.servantId).toSet(), {
            targetsPlain[0].id,
            targetsPlain[1].id,
            nonTargetFiller.id,
          });
        }
      }
    });

    test('Mode 2 tie on targetBond prefers higher totalBond', () {
      final target = _pickServants(cost: 7, count: 1).single;
      final nonTargets = _pickServants(cost: 7, count: 2, excludeIds: {target.id});
      final nonTargetHi = nonTargets[0];
      final nonTargetLo = nonTargets[1];

      final quest = QuestPhase(id: 9910061, bond: 1000, openedAt: 100, closedAt: 200);
      _registerCampaignEvent(eventId: 9910062, quest: quest, additionRatesBySvtId: {nonTargetHi.id: 1000});

      final option = FormationBondOption(
        maxServants: 2,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts([target.id, nonTargetHi.id, nonTargetLo.id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {target.id},
          minTargetServantCount: 1,
          optimizeMode: BondOptimizeMode.targetBond,
        ),
      )..validate(quest);

      final formation = BattleTeamSetup();
      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final res = FormationBondSolver.solve(
          option: option,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(res.best!.targetBond, 1000);
        expect(res.best!.totalBond, 3000);
        expect(res.best!.slots.map((s) => s.servantId).toSet(), {target.id, nonTargetHi.id});
      }
    });
  });

  group('6. Support servants, bond-capped, unowned, and locked target switch', () {
    test('support slot is never counted in targetServantCount, countedTargetServantCount, or targetBond', () {
      final servants = _pickServants(cost: 7, count: 3);
      final supportTarget = servants[0];
      final ownedTarget = servants[1];
      final nonTarget = servants[2];

      final quest = QuestPhase(bond: 1000);
      final formation = BattleTeamSetup();
      formation.svts[2] = PlayerSvtData.svt(supportTarget)..supportType = SupportSvtType.friend;

      // Support target alone cannot satisfy minCount = 1 when owned pool has no targets.
      final infeasibleOption = FormationBondOption(
        maxServants: 3,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts([nonTarget.id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {supportTarget.id},
          minTargetServantCount: 1,
        ),
      );
      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final res = FormationBondSolver.solve(
          option: infeasibleOption,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(res.provenOptimal, isTrue);
        expect(res.best, isNull);
        expect(res.maxAchievableTargetCount, 0);
      }

      // With an owned target available, support is still uncounted and contributes 0 targetBond.
      final feasibleOption = infeasibleOption.copy()
        ..excludedSvts = _excludeAllExceptSvts([ownedTarget.id, nonTarget.id])
        ..bondTargetSettings.targetServantIds = {supportTarget.id, ownedTarget.id};
      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final res = FormationBondSolver.solve(
          option: feasibleOption,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(res.provenOptimal, isTrue);
        expect(res.best, isNotNull);
        expect(res.best!.slots[2].isSupport, isTrue);
        expect(res.best!.slots[2].isTargetServant, isFalse);
        expect(res.best!.slots[2].countedAsTarget, isFalse);
        expect(res.best!.slots[2].bond, 0);
        expect(res.best!.targetServantCount, 1);
        expect(res.best!.countedTargetServantCount, 1);
        expect(res.best!.targetBond, 1000);
        expect(res.best!.totalBond, 2000);
      }
    });

    test('bond-capped targets via svt.status or svtBonus.isBondReachLimit are excluded from target count and bond', () {
      final servants = _pickServants(cost: 7, count: 3);
      _backupServantStatuses(servants);
      final cappedStatusTarget = servants[0];
      final validTarget = servants[1];
      final nonTarget = servants[2];

      cappedStatusTarget.status
        ..bond = 10
        ..cur.bondLimit = 10;
      expect(cappedStatusTarget.status.isReachBondLimit, isTrue);

      final quest = QuestPhase(bond: 1000);
      // 1) Free bond-capped target (with bondNotFullOnly: false) cannot satisfy minCount = 1.
      final freeCappedOption = FormationBondOption(
        maxServants: 2,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        bondNotFullOnly: false,
        excludedSvts: _excludeAllExceptSvts([cappedStatusTarget.id, nonTarget.id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {cappedStatusTarget.id},
          minTargetServantCount: 1,
        ),
      );
      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final res = FormationBondSolver.solve(
          option: freeCappedOption,
          quest: quest,
          formation: BattleTeamSetup(),
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(res.provenOptimal, isTrue);
        expect(res.best, isNull);
        expect(res.maxAchievableTargetCount, 0);
      }

      // 2) Locked slot marked isBondReachLimit == true via svtBonus is also never counted.
      final lockedFormation = BattleTeamSetup()..svts[0] = PlayerSvtData.svt(validTarget);
      final fixedCappedOption = FormationBondOption(
        maxServants: 2,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        bondNotFullOnly: false,
        excludedSvts: _excludeAllExceptSvts([nonTarget.id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {validTarget.id},
          minTargetServantCount: 1,
        ),
      )..svtBonus[0].isBondReachLimit = true;

      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final res = FormationBondSolver.solve(
          option: fixedCappedOption,
          quest: quest,
          formation: lockedFormation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(res.provenOptimal, isTrue);
        expect(res.best, isNull);
        expect(res.maxAchievableTargetCount, 0);
      }

      // 3) Locked cappedStatusTarget + validTarget in free pool -> only validTarget counts.
      final mixedFormation = BattleTeamSetup()..svts[0] = PlayerSvtData.svt(cappedStatusTarget);
      final mixedOption = FormationBondOption(
        maxServants: 2,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        bondNotFullOnly: false,
        excludedSvts: _excludeAllExceptSvts([validTarget.id, nonTarget.id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {cappedStatusTarget.id, validTarget.id},
          minTargetServantCount: 1,
        ),
      );
      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final res = FormationBondSolver.solve(
          option: mixedOption,
          quest: quest,
          formation: mixedFormation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(res.provenOptimal, isTrue);
        expect(res.best, isNotNull);
        expect(res.best!.slots[0].isTargetServant, isFalse);
        expect(res.best!.slots[0].countedAsTarget, isFalse);
        expect(res.best!.slots[1].servantId, validTarget.id);
        expect(res.best!.slots[1].isTargetServant, isTrue);
        expect(res.best!.slots[1].countedAsTarget, isTrue);
        expect(res.best!.targetServantCount, 1);
        expect(res.best!.countedTargetServantCount, 1);
        expect(res.best!.targetBond, 1000);
      }
    });

    test('unowned target servant with favorite == false is excluded when favoriteSvtOnly == true', () {
      final servants = _pickServants(cost: 7, count: 2);
      _backupServantStatuses(servants);
      final unownedTarget = servants[0];
      final ownedNonTarget = servants[1];
      unownedTarget.status.favorite = false;
      ownedNonTarget.status.favorite = true;

      final option = FormationBondOption(
        maxServants: 2,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: true,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts([unownedTarget.id, ownedNonTarget.id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {unownedTarget.id},
          minTargetServantCount: 1,
        ),
      );

      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final res = FormationBondSolver.solve(
          option: option,
          quest: QuestPhase(bond: 1000),
          formation: BattleTeamSetup(),
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(res.provenOptimal, isTrue);
        expect(res.best, isNull);
        expect(res.maxAchievableTargetCount, 0);
        expect(res.candidateSvtIds, isNot(contains(unownedTarget.id)));
      }
    });

    test('countLockedTargetServants toggles whether locked targets satisfy minTargetServantCount', () {
      final servants = _pickServants(cost: 7, count: 3);
      final lockedTarget = servants[0];
      final freeTarget = servants[1];
      final strongerNonTarget = servants[2];

      final quest = QuestPhase(id: 9910071, bond: 1000, openedAt: 100, closedAt: 200);
      _registerCampaignEvent(eventId: 9910072, quest: quest, additionRatesBySvtId: {strongerNonTarget.id: 500});

      final formation = BattleTeamSetup()..svts[0] = PlayerSvtData.svt(lockedTarget);

      // With only nonTarget in free pool: countLockedTargetServants=true succeeds, false is infeasible.
      final noFreeTargetOption = FormationBondOption(
        maxServants: 2,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts([strongerNonTarget.id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {lockedTarget.id, freeTarget.id},
          minTargetServantCount: 1,
          countLockedTargetServants: true,
        ),
      )..validate(quest);

      // With freeTarget also in pool and countLockedTargetServants=false: forces freeTarget into slot 1.
      final withFreeTargetOption = noFreeTargetOption.copy()
        ..excludedSvts = _excludeAllExceptSvts([freeTarget.id, strongerNonTarget.id])
        ..bondTargetSettings.countLockedTargetServants = false;

      for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
        final lockedCounted = FormationBondSolver.solve(
          option: noFreeTargetOption,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(lockedCounted.provenOptimal, isTrue);
        expect(lockedCounted.best, isNotNull);
        expect(lockedCounted.best!.slots[0].isTargetServant, isTrue);
        expect(lockedCounted.best!.slots[0].countedAsTarget, isTrue);
        expect(lockedCounted.best!.countedTargetServantCount, 1);
        expect(lockedCounted.best!.targetServantCount, 1);
        expect(lockedCounted.best!.totalBond, 2500);

        final lockedIgnoredInfeasible = FormationBondSolver.solve(
          option: noFreeTargetOption.copy()..bondTargetSettings.countLockedTargetServants = false,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(lockedIgnoredInfeasible.provenOptimal, isTrue);
        expect(lockedIgnoredInfeasible.best, isNull);
        expect(lockedIgnoredInfeasible.maxAchievableTargetCount, 0);

        final lockedIgnoredFeasible = FormationBondSolver.solve(
          option: withFreeTargetOption,
          quest: quest,
          formation: formation,
          useCeFirst: useCeFirst,
          useStreamingCeFirst: streaming,
        );
        expect(lockedIgnoredFeasible.provenOptimal, isTrue);
        expect(lockedIgnoredFeasible.best, isNotNull);
        expect(lockedIgnoredFeasible.best!.slots[0].isTargetServant, isTrue);
        expect(lockedIgnoredFeasible.best!.slots[0].countedAsTarget, isFalse);
        expect(lockedIgnoredFeasible.best!.slots[1].servantId, freeTarget.id);
        expect(lockedIgnoredFeasible.best!.slots[1].isTargetServant, isTrue);
        expect(lockedIgnoredFeasible.best!.slots[1].countedAsTarget, isTrue);
        expect(lockedIgnoredFeasible.best!.countedTargetServantCount, 1);
        expect(lockedIgnoredFeasible.best!.targetServantCount, 2);
        expect(lockedIgnoredFeasible.best!.targetBond, 2000);
        expect(lockedIgnoredFeasible.best!.totalBond, 2000);
      }
    });
  });

  group('7. Infeasible scenarios & maxAchievableTargetCount', () {
    test('never auto-lowers N and reports exact maxAchievableTargetCount across pool, slot, and cost limits', () async {
      final highCostTargets = _pickServants(cost: 16, count: 4);
      final nonTargets = _pickServants(cost: 7, count: 2);
      final quest = QuestPhase(bond: 1000);

      // 1) Zero valid targets available -> maxAchievableTargetCount == 0.
      final zeroOption = FormationBondOption(
        maxServants: 3,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts(nonTargets.map((s) => s.id)),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {highCostTargets[0].id, highCostTargets[1].id},
          minTargetServantCount: 2,
        ),
      );

      // 2) Pool size limit: 2 valid targets exist, minCount = 4 -> maxAchievableTargetCount == 2.
      final poolLimitedOption = zeroOption.copy()
        ..excludedSvts = _excludeAllExceptSvts([
          highCostTargets[0].id,
          highCostTargets[1].id,
          ...nonTargets.map((s) => s.id),
        ])
        ..bondTargetSettings.minTargetServantCount = 4;

      // 3) Slot limit with support: 4 valid targets exist, 3 slots with 1 support -> maxAchievableTargetCount == 2.
      final supportFormation = BattleTeamSetup()..svts[2].supportType = SupportSvtType.friend;
      final slotLimitedOption = zeroOption.copy()
        ..maxServants = 3
        ..excludedSvts = _excludeAllExceptSvts(highCostTargets.map((s) => s.id))
        ..bondTargetSettings.targetServantIds = highCostTargets.map((s) => s.id).toSet()
        ..bondTargetSettings.minTargetServantCount = 3;

      // 4) Cost limit: 3 valid cost-16 targets exist, maxCost = 35 -> at most 2 fit -> maxAchievableTargetCount == 2.
      final costLimitedOption = zeroOption.copy()
        ..maxServants = 4
        ..maxCost = 35
        ..excludedSvts = _excludeAllExceptSvts([...highCostTargets.take(3).map((s) => s.id), nonTargets[0].id])
        ..bondTargetSettings.targetServantIds = highCostTargets.take(3).map((s) => s.id).toSet()
        ..bondTargetSettings.minTargetServantCount = 3;

      final cases = <(FormationBondOption, BattleTeamSetup, int)>[
        (zeroOption, BattleTeamSetup(), 0),
        (poolLimitedOption, BattleTeamSetup(), 2),
        (slotLimitedOption, supportFormation, 2),
        (costLimitedOption, BattleTeamSetup(), 2),
      ];

      for (final (opt, form, expectedMax) in cases) {
        for (final (useCeFirst, streaming) in [(true, false), (false, false), (true, true)]) {
          final res = FormationBondSolver.solve(
            option: opt,
            quest: quest,
            formation: form,
            useCeFirst: useCeFirst,
            useStreamingCeFirst: streaming,
          );
          expect(res.provenOptimal, isTrue);
          expect(res.best, isNull);
          expect(res.maxAchievableTargetCount, expectedMax);
        }
        final progressive = await FormationBondSolver.solveProgressively(
          option: opt,
          quest: quest,
          formation: form,
          useWorkerIsolate: false,
        ).toList();
        expect(progressive.last.provenOptimal, isTrue);
        expect(progressive.last.best, isNull);
        expect(progressive.last.maxAchievableTargetCount, expectedMax);
      }
    });
  });

  group('8. Bond loss comparison & unconstrained baseline cache key', () {
    test('BondLossSummary.compute calculates exact loss/rate and avoids NaN on 0 baseline', () {
      final normal = BondLossSummary.compute(unconstrainedMaxBond: 10000, currentTotalBond: 8500);
      expect(normal.unconstrainedMaxBond, 10000);
      expect(normal.currentTotalBond, 8500);
      expect(normal.loss, 1500);
      expect(normal.lossRate, closeTo(15.0, 1e-9));

      final zeroLoss = BondLossSummary.compute(unconstrainedMaxBond: 5000, currentTotalBond: 5000);
      expect(zeroLoss.loss, 0);
      expect(zeroLoss.lossRate, 0.0);

      final zeroBaseline = BondLossSummary.compute(unconstrainedMaxBond: 0, currentTotalBond: 0);
      expect(zeroBaseline.loss, 0);
      expect(zeroBaseline.lossRate, 0.0);
      expect(zeroBaseline.lossRate.isNaN, isFalse);
      expect(zeroBaseline.lossRate.isFinite, isTrue);
    });

    test('solveUnconstrainedBaseline matches enabled=false and exceeds constrained totalBond in trade-off', () async {
      final target = _pickServants(cost: 7, count: 1).single;
      final nonTargets = _pickServants(cost: 7, count: 2, excludeIds: {target.id});

      final quest = QuestPhase(id: 9910081, bond: 1000, openedAt: 100, closedAt: 200);
      _registerCampaignEvent(
        eventId: 9910082,
        quest: quest,
        additionRatesBySvtId: {nonTargets[0].id: 500, nonTargets[1].id: 500},
      );

      final option = FormationBondOption(
        maxServants: 2,
        maxCost: 999,
        enableEvent: false,
        frontlineBonus: false,
        favoriteSvtOnly: false,
        favoriteSvtEquipOnly: false,
        searchFixedAscensions: false,
        maxBond: 0,
        excludedSvts: _excludeAllExceptSvts([target.id, nonTargets[0].id, nonTargets[1].id]),
        excludedCes: _excludeAllExceptCes(const []),
        bondTargetSettings: BondTargetSettings(
          enabled: true,
          targetServantIds: {target.id},
          minTargetServantCount: 1,
          optimizeMode: BondOptimizeMode.targetBond,
        ),
      )..validate(quest);

      final formation = BattleTeamSetup();
      final constrained = FormationBondSolver.solve(option: option, quest: quest, formation: formation);
      final disabled = FormationBondSolver.solve(
        option: option.copy()..bondTargetSettings.enabled = false,
        quest: quest,
        formation: formation,
      );
      final baselineSync = FormationBondSolver.solveUnconstrainedBaseline(
        option: option,
        quest: quest,
        formation: formation,
      );
      final baselineAsync = await FormationBondSolver.solveUnconstrainedBaselineAsync(
        option: option,
        quest: quest,
        formation: formation,
      );

      expect(baselineSync.provenOptimal, isTrue);
      expect(baselineAsync.provenOptimal, isTrue);
      expect(baselineSync.best!.totalBond, disabled.best!.totalBond);
      expect(baselineAsync.best!.totalBond, disabled.best!.totalBond);
      expect(baselineSync.best!.totalBond, 3000);
      expect(constrained.best!.totalBond, 2500);
      expect(baselineSync.best!.totalBond, greaterThanOrEqualTo(constrained.best!.totalBond));

      final summary = BondLossSummary.compute(
        unconstrainedMaxBond: baselineSync.best!.totalBond,
        currentTotalBond: constrained.best!.totalBond,
      );
      expect(summary.loss, 500);
      expect(summary.lossRate, closeTo(500 * 100.0 / 3000, 1e-9));
    });

    test('unconstrainedCacheKey ignores bondTargetSettings and teapotTimes, changes on real solver inputs', () {
      final servants = _pickServants(count: 2);
      final quest1 = QuestPhase(id: 94137202, phase: 1, bond: 1000);
      final quest2 = QuestPhase(id: 94137202, phase: 2, bond: 1000);
      final formation = BattleTeamSetup();
      final baseOption = FormationBondOption(
        maxCost: 113,
        teapotTimes: 1,
        favoriteSvtOnly: true,
        excludedSvts: {servants[0].id},
        bondTargetSettings: BondTargetSettings(
          enabled: false,
          targetServantIds: {},
          minTargetServantCount: 1,
          optimizeMode: BondOptimizeMode.totalBond,
        ),
      );

      final baseKey = FormationBondSolver.unconstrainedCacheKey(
        option: baseOption,
        quest: quest1,
        formation: formation,
      );

      final targetAndTeapotChanged = baseOption.copy()
        ..teapotTimes = 3
        ..maxCandidateTeams = 25
        ..bondTargetSettings = BondTargetSettings(
          enabled: true,
          targetServantIds: {servants[0].id, servants[1].id},
          minTargetServantCount: 3,
          countLockedTargetServants: false,
          showBondLoss: false,
          optimizeMode: BondOptimizeMode.targetBond,
        );
      expect(
        FormationBondSolver.unconstrainedCacheKey(option: targetAndTeapotChanged, quest: quest1, formation: formation),
        baseKey,
      );

      expect(
        FormationBondSolver.unconstrainedCacheKey(option: baseOption, quest: quest2, formation: formation),
        isNot(baseKey),
      );
      expect(
        FormationBondSolver.unconstrainedCacheKey(
          option: baseOption.copy()..maxCost = 100,
          quest: quest1,
          formation: formation,
        ),
        isNot(baseKey),
      );
      expect(
        FormationBondSolver.unconstrainedCacheKey(
          option: baseOption,
          quest: quest1,
          formation: formation.copy()..svts[0] = PlayerSvtData.svt(servants[1]),
        ),
        isNot(baseKey),
      );
      expect(
        FormationBondSolver.unconstrainedCacheKey(
          option: baseOption.copy()..excludedSvts.add(servants[1].id),
          quest: quest1,
          formation: formation,
        ),
        isNot(baseKey),
      );
      expect(
        FormationBondSolver.unconstrainedCacheKey(
          option: baseOption.copy()..favoriteSvtOnly = false,
          quest: quest1,
          formation: formation,
        ),
        isNot(baseKey),
      );
    });
  });

  group('9. Large target list performance', () {
    test('solves 120+ targetServantIds in both modes within 5000ms', () {
      final ownedPool = _pickServants(count: 130);
      _backupServantStatuses(ownedPool);
      for (final svt in ownedPool) {
        svt.status.favorite = true;
      }
      final targetIds = ownedPool.take(125).map((s) => s.id).toSet();
      expect(targetIds.length, greaterThanOrEqualTo(120));

      final bondCeIds = <int>{9401970, 9403520, 9403990, 9401060};
      var traitCeCount = 0;
      for (final ce in db.gameData.craftEssencesById.values) {
        if (ce.collectionNo <= 0 || bondCeIds.contains(ce.id)) continue;
        final bondFuncs = ce
            .getActivatedSkills(true)
            .values
            .expand((skills) => skills)
            .expand((skill) => skill.functions)
            .where((func) => func.funcType == FuncType.servantFriendshipUp)
            .toList();
        if (bondFuncs.isEmpty) continue;
        final hasTraitCondition = bondFuncs.any(
          (func) => func.functvals.isNotEmpty || func.getOverwriteTvalsList().isNotEmpty,
        );
        if (hasTraitCondition && traitCeCount >= 4) continue;
        if (hasTraitCondition) traitCeCount++;
        bondCeIds.add(ce.id);
        if (bondCeIds.length >= 10) break;
      }

      final quest = db.gameData.getQuestPhase(94137202, 1)!;
      final formation = BattleTeamSetup()..svts[2].supportType = SupportSvtType.friend;

      for (final mode in BondOptimizeMode.values) {
        final option = FormationBondOption(
          maxServants: 6,
          maxCost: 113,
          enableEvent: false,
          favoriteSvtOnly: true,
          favoriteSvtEquipOnly: false,
          searchFixedAscensions: false,
          maxBond: 0,
          maxCandidateTeams: 20,
          excludedSvts: _excludeAllExceptSvts(ownedPool.map((s) => s.id)),
          excludedCes: _excludeAllExceptCes(bondCeIds),
          bondTargetSettings: BondTargetSettings(
            enabled: true,
            targetServantIds: targetIds,
            minTargetServantCount: 3,
            optimizeMode: mode,
          ),
        );
        final watch = Stopwatch()..start();
        final result = FormationBondSolver.solve(option: option, quest: quest, formation: formation);
        watch.stop();

        expect(result.provenOptimal, isTrue);
        expect(result.best, isNotNull);
        expect(result.best!.countedTargetServantCount, greaterThanOrEqualTo(3));
        expect(result.best!.totalCost, lessThanOrEqualTo(113));
        expect(watch.elapsedMilliseconds, lessThan(5000));
        expect(result.elapsedMilliseconds, lessThan(5000));
      }
    });
  });

  group('10. Localization & infeasible results UI smoke test', () {
    test('target bond l10n strings resolve cleanly offline', () {
      expect(S.current.bond_target_badge, isNotEmpty);
      expect(S.current.bond_target_empty_error, isNotEmpty);
      expect(S.current.bond_target_infeasible_zero, isNotEmpty);
      expect(S.current.bond_target_infeasible_hint(3, 2), allOf(contains('3'), contains('2')));
      expect(S.current.bond_target_selected_count(125), contains('125'));
    });

    testWidgets('BondSolverResultsTab renders infeasible hint and zero-target messages offline', (tester) async {
      final quest = db.gameData.getQuestPhase(94137202, 1)!;
      final option = FormationBondOption(
        bondTargetSettings: BondTargetSettings(enabled: true, targetServantIds: {100100}, minTargetServantCount: 3),
      );
      BondSolverResult makeInfeasible(int maxAchievable) => BondSolverResult(
        best: null,
        ties: const [],
        candidates: const [],
        tieGroupCounts: const [],
        provenOptimal: true,
        allTiesCollected: true,
        visitedNodes: 10,
        elapsedMilliseconds: 5,
        maxCost: 113,
        fixedCost: 0,
        servantClassCount: 0,
        ownedCeClassCount: 0,
        placementInvariantCeClassCount: 0,
        receiverProfileCount: 1,
        itemCount: 0,
        maxAchievableTargetCount: maxAchievable,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BondSolverResultsTab(
              solved: makeInfeasible(2),
              formation: BattleTeamSetup(),
              option: option,
              teapotTimes: 1,
              quest: quest,
              runState: BondSolverRunState.completed,
              error: null,
              onCancel: null,
            ),
          ),
        ),
      );
      expect(find.text(S.current.bond_target_infeasible_hint(3, 2)), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BondSolverResultsTab(
              solved: makeInfeasible(0),
              formation: BattleTeamSetup(),
              option: option,
              teapotTimes: 1,
              quest: quest,
              runState: BondSolverRunState.completed,
              error: null,
              onCancel: null,
            ),
          ),
        ),
      );
      expect(find.text(S.current.bond_target_infeasible_zero), findsOneWidget);
    });
  });
}
