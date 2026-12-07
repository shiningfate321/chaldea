part of 'solver.dart';

// All freely selected CEs in this problem are wearer independent team sources.
// Their positions can therefore be assigned after their multiset is chosen.
// The servant subproblem is a small cost-constrained assignment by concrete ID.
class _CeFirstServant {
  final int id;
  final int limit;
  final int cost;
  final int profile;
  final int selfRate;
  final int selfValue;
  final bool isTarget;
  final bool countsForMin;

  const _CeFirstServant(
    this.id,
    this.limit,
    this.cost,
    this.profile,
    this.selfRate,
    this.selfValue, {
    this.isTarget = false,
    this.countsForMin = false,
  });
}

class _CeFirstSupportChoice {
  final List<int> rates;
  final List<int> values;
  final BondSolvedCe? ce;
  final Map<int, bool> candidates;
  final BondSolvedCe? ce3;
  final Map<int, bool> ce3Candidates;

  const _CeFirstSupportChoice(
    this.rates,
    this.values,
    this.ce, [
    this.candidates = const {},
    this.ce3,
    this.ce3Candidates = const {},
  ]);
}

class _CeFirstPosition {
  final bool support;
  final bool fixedServant;
  final bool searchAscensions;
  bool get variableServant => !fixedServant || searchAscensions;
  final bool bondLimit;
  final bool freeCe1;
  final bool freeCe3;
  final bool autoGrand;
  bool get requiresServant => fixedServant || fixedCe1 != null || autoGrand;
  final int first;
  final BondSolvedCe? fixedCe1;
  final BondSolvedCe? fixedCe3;
  final int fixedCe1Cost;
  final List<_CeFirstServant> servants;
  final List<_CeFirstSupportChoice> supportChoices;

  const _CeFirstPosition({
    required this.support,
    required this.fixedServant,
    this.searchAscensions = false,
    required this.bondLimit,
    required this.freeCe1,
    required this.freeCe3,
    this.autoGrand = false,
    required this.first,
    required this.fixedCe1,
    required this.fixedCe3,
    required this.fixedCe1Cost,
    required this.servants,
    required this.supportChoices,
  });

  _CeFirstPosition withGrandReward(Set<int> eligible) => _CeFirstPosition(
    support: false,
    fixedServant: false,
    bondLimit: bondLimit,
    freeCe1: freeCe1,
    freeCe3: true,
    autoGrand: true,
    first: first,
    fixedCe1: fixedCe1,
    fixedCe3: null,
    fixedCe1Cost: fixedCe1Cost,
    servants: servants.where((svt) => eligible.contains(svt.id)).toList(),
    supportChoices: const [],
  );
}

class _CeFirstProblem {
  final int maxCost;
  final int rateCap;
  final int fixedCost;
  final List<int> fixedRates;
  final List<int> fixedValues;
  final List<_CeFirstPosition> positions;
  final List<BondCeSource> ownCes;
  final Set<int> fixedCeIdentities;
  final List<_CeFirstSelection>? preparedOwnSelections;
  final bool streaming;
  final bool targetEnabled;
  final int minTargetCount;
  final BondOptimizeMode optimizeMode;

  const _CeFirstProblem({
    required this.maxCost,
    required this.rateCap,
    required this.fixedCost,
    required this.fixedRates,
    required this.fixedValues,
    required this.positions,
    required this.ownCes,
    required this.fixedCeIdentities,
    this.preparedOwnSelections,
    this.streaming = false,
    this.targetEnabled = false,
    this.minTargetCount = 0,
    this.optimizeMode = BondOptimizeMode.totalBond,
  });

  _CeFirstProblem asStreaming() => withPositions(positions);

  _CeFirstProblem withPositions(List<_CeFirstPosition> positions) => _CeFirstProblem(
    maxCost: maxCost,
    rateCap: rateCap,
    fixedCost: fixedCost,
    fixedRates: fixedRates,
    fixedValues: fixedValues,
    positions: positions,
    ownCes: ownCes,
    fixedCeIdentities: fixedCeIdentities,
    streaming: true,
    targetEnabled: targetEnabled,
    minTargetCount: minTargetCount,
    optimizeMode: optimizeMode,
  );
}

class _ConcreteBondSearchResult {
  final BondSolvedTeam? best;
  final List<BondSolvedTeam> ties;
  final List<BondSolvedTeam> candidates;
  final List<int> tieGroupCounts;
  final bool provenOptimal;
  final int evaluatedCombinations;
  final int? possibleCombinations;
  final int? firstFeasibleMilliseconds;

  const _ConcreteBondSearchResult(
    this.best,
    this.ties,
    this.candidates,
    this.tieGroupCounts,
    this.provenOptimal,
    this.evaluatedCombinations,
    this.possibleCombinations,
    this.firstFeasibleMilliseconds,
  );
}

class _CeFirstSolution {
  final BondSolvedTeam team;
  final String groupKey;
  final List<int> rates;
  final List<int> values;
  const _CeFirstSolution(this.team, this.groupKey, this.rates, this.values);
}

class _CeFirstNeighbor {
  final int position;
  final _CeFirstServant servant;
  final int bond;
  final int totalCost;
  final int totalBond;
  final int targetBond;
  final int targetCount;

  const _CeFirstNeighbor(
    this.position,
    this.servant,
    this.bond,
    this.totalCost,
    this.totalBond,
    this.targetBond,
    this.targetCount,
  );
}

class _CeFirstCombo {
  final List<int> ownCe1;
  final List<int> ownCe3;
  final List<int> supportChoices;
  final List<int> matchedIds;
  final int ceCost;
  final int upper;

  const _CeFirstCombo(this.ownCe1, this.ownCe3, this.supportChoices, this.matchedIds, this.ceCost, this.upper);
}

class _CeFirstServantCostGroup {
  final int cost;
  final List<List<_CeFirstServant>> byId;

  const _CeFirstServantCostGroup(this.cost, this.byId);
}

class _CeFirstScoredServant implements BondTargetAssignmentChoice {
  final _CeFirstServant servant;
  @override
  final int position;
  @override
  final int score;
  @override
  final int secondaryScore;

  const _CeFirstScoredServant(this.servant, this.position, this.score, [this.secondaryScore = 0]);
  @override
  int get cost => servant.cost;
  @override
  bool get isTarget => servant.isTarget;
  @override
  bool get countsForMin => servant.countsForMin;
}

class _CeFirstSearchInput {
  final _CeFirstProblem problem;
  final int? maxEvaluations;
  final int maxTies;
  final int maxCandidates;
  const _CeFirstSearchInput(this.problem, this.maxEvaluations, this.maxTies, this.maxCandidates);
}

class _CeFirstSelection {
  final List<int> ownCe1;
  final List<int> ownCe3;
  final List<int> matchedIds;
  final int cost;
  const _CeFirstSelection(this.ownCe1, this.ownCe3, this.matchedIds, this.cost);
}

/// Enumerates owned CE multisets independently of support sources. Null entries
/// are scheduler checkpoints, including branches rejected by COST or identity.
Iterable<_CeFirstSelection?> _ownCeSelections(_CeFirstProblem problem) sync* {
  final slots1 = problem.positions.where((p) => p.freeCe1).length;
  final slots3 = problem.positions.where((p) => p.freeCe3).length;
  final selected1 = <int>[];
  final selected3 = <int>[];
  final counts = List<int>.filled(problem.ownCes.length, 0);
  var cost = problem.fixedCost;
  var ticks = 0;

  Iterable<_CeFirstSelection?> third(int start) sync* {
    if (++ticks % 64 == 0) yield null;
    final matched = _matchCeIds(problem, [...selected1, ...selected3]);
    if (matched != null) {
      yield _CeFirstSelection(List.of(selected1), List.of(selected3), matched, cost);
    }
    // Adding more dimensions cannot repair an already impossible matching.
    if (matched == null || selected3.length == slots3) return;
    for (var i = start; i < problem.ownCes.length; i++) {
      if (++ticks % 64 == 0) yield null;
      if (!problem.ownCes[i].canAdd(counts[i])) continue;
      counts[i]++;
      selected3.add(i);
      yield* third(i);
      selected3.removeLast();
      counts[i]--;
    }
  }

  Iterable<_CeFirstSelection?> first(int start) sync* {
    if (++ticks % 64 == 0) yield null;
    // All CE costs are nonnegative. Equip3 cannot rescue an over-budget prefix.
    if (cost > problem.maxCost) return;
    yield* third(0);
    if (selected1.length == slots1) return;
    for (var i = start; i < problem.ownCes.length; i++) {
      if (++ticks % 64 == 0) yield null;
      if (!problem.ownCes[i].canAdd(counts[i])) continue;
      counts[i]++;
      selected1.add(i);
      cost += problem.ownCes[i].cost;
      yield* first(i);
      cost -= problem.ownCes[i].cost;
      selected1.removeLast();
      counts[i]--;
    }
  }

  yield* first(0);
}

List<int>? _matchCeIds(_CeFirstProblem problem, List<int> selected) =>
    matchBondCeIds(problem.ownCes, problem.fixedCeIdentities, selected);

class _CeFirstSearch {
  final _CeFirstProblem problem;
  final int maxTies;
  final int maxCandidates;
  final int? minimumBond;
  final bool collectCandidates;
  BondSolvedTeam? _best;
  final List<BondSolvedTeam> _ties = [];
  final List<BondSolvedTeam> _candidates = [];
  final Set<String> _candidateKeys = {};
  final Stopwatch _clock = Stopwatch();
  int? _firstFeasibleMilliseconds;
  _CeFirstSolution? _bestSolution;
  final List<int> _tieCounts = [];
  final List<String> _tieKeys = [];
  final Map<String, int> _tieIndex = {};
  int _evaluated = 0;
  int _workTicks = 0;
  BondAssignmentCache<_CeFirstScoredServant>? _assignmentCache;
  final _servantCostGroups = <int, List<_CeFirstServantCostGroup>>{};
  late final bool _targetEnabled = problem.targetEnabled;
  late final bool _maximizeTargetBond = _targetEnabled && problem.optimizeMode == BondOptimizeMode.targetBond;
  late final int _fixedCountedTargets = problem.positions.fold<int>(
    0,
    (sum, pos) => sum + (!pos.support && !pos.variableServant && pos.servants.single.countsForMin ? 1 : 0),
  );
  late final int _neededFreeTargets = _targetEnabled ? math.max(0, problem.minTargetCount - _fixedCountedTargets) : 0;
  int _computedUpper = 0;

  int _primaryBond(BondSolvedTeam team) => _maximizeTargetBond ? team.targetBond : team.totalBond;

  int _secondaryBond(BondSolvedTeam team) => _maximizeTargetBond ? team.totalBond : team.targetBond;

  bool _sameObjective(BondSolvedTeam a, BondSolvedTeam b) {
    if (!_targetEnabled) return a.totalBond == b.totalBond;
    return _primaryBond(a) == _primaryBond(b) &&
        _secondaryBond(a) == _secondaryBond(b) &&
        a.targetServantCount == b.targetServantCount;
  }

  _CeFirstSearch(
    this.problem, {
    this.maxTies = 20,
    this.maxCandidates = 100,
    this.minimumBond,
    this.collectCandidates = true,
  });

  _ConcreteBondSearchResult _snapshot(bool proven, int? possible) => _ConcreteBondSearchResult(
    _best,
    List<BondSolvedTeam>.unmodifiable(_ties),
    List<BondSolvedTeam>.unmodifiable(_candidates),
    List<int>.unmodifiable(_tieCounts),
    proven,
    _evaluated,
    possible,
    _firstFeasibleMilliseconds,
  );

  _CeFirstSolution? _evaluatedSolution;
  _ConcreteBondSearchResult solve({int? maxEvaluations, void Function(_ConcreteBondSearchResult)? onProgress}) {
    late _ConcreteBondSearchResult result;
    for (final _ in solveSteps(
      maxEvaluations: maxEvaluations,
      onProgress: onProgress,
      onComplete: (value) => result = value,
    )) {}
    return result;
  }

  Iterable<void> solveSteps({
    int? maxEvaluations,
    void Function(_ConcreteBondSearchResult)? onProgress,
    required void Function(_ConcreteBondSearchResult) onComplete,
  }) sync* {
    if (maxTies < 1) throw ArgumentError.value(maxTies, 'maxTies');
    if (maxCandidates < 1) throw ArgumentError.value(maxCandidates, 'maxCandidates');
    if (maxEvaluations != null && maxEvaluations < 0) {
      throw ArgumentError.value(maxEvaluations, 'maxEvaluations');
    }
    _clock.start();
    final variablePositionsCount = problem.positions.where((p) => !p.support && p.variableServant).length;
    if (_neededFreeTargets > variablePositionsCount) {
      onComplete(_snapshot(true, problem.streaming ? null : 0));
      return;
    }
    // Only streaming candidate collection revisits the proof traversal. Keep
    // bounded and single-candidate requests free of cache key construction.
    if (problem.streaming &&
        maxEvaluations == null &&
        maxCandidates > 1 &&
        problem.positions.any((p) => !p.support && p.variableServant)) {
      _assignmentCache = BondAssignmentCache();
    }
    final combos = <_CeFirstCombo>[];
    final seeded = <_CeFirstCombo>{};
    var seedUpper = kImpossibleScore;
    void rememberSolution(_CeFirstSolution solution, int? possible) {
      final team = solution.team;
      _rememberCandidate(team);
      if (_best == null || _compareCandidate(team, _best!) < 0) {
        final newTier = _best == null || !_sameObjective(team, _best!);
        _firstFeasibleMilliseconds ??= _clock.elapsedMilliseconds;
        _best = team;
        _bestSolution = solution;
        if (newTier) {
          _ties.clear();
          _tieCounts.clear();
          _tieKeys.clear();
          _tieIndex.clear();
          _addTie(solution);
          onProgress?.call(_snapshot(false, possible));
        } else {
          _addTie(solution);
        }
      } else if (_sameObjective(team, _best!)) {
        _addTie(solution);
      }
    }

    final ce1Slots = [
      for (var p = 0; p < problem.positions.length; p++)
        if (problem.positions[p].freeCe1) p,
    ];
    final ce3Slots = [
      for (final (p, slot) in problem.positions.indexed)
        if (slot.autoGrand) p,
      for (final (p, slot) in problem.positions.indexed)
        if (slot.freeCe3 && !slot.autoGrand) p,
    ];
    final supportSlots = [
      for (var p = 0; p < problem.positions.length; p++)
        if (problem.positions[p].support) p,
    ];
    final supportSelection = List<int>.filled(supportSlots.length, 0);
    final upperServants = <List<_CeFirstServant>>[];
    for (final position in problem.positions) {
      final seen = <(int, int, int, bool, bool)>{};
      final distinct = <_CeFirstServant>[];
      for (final servant in position.servants) {
        if (++_workTicks % 64 == 0) yield null;
        // The upper bound ignores identity and COST. Equal receiver/self
        // effects (and target flags when enabled) have the same bound contribution.
        final key = _targetEnabled
            ? (servant.profile, servant.selfRate, servant.selfValue, servant.isTarget, servant.countsForMin)
            : (servant.profile, servant.selfRate, servant.selfValue, false, false);
        if (seen.add(key)) distinct.add(servant);
      }
      upperServants.add(distinct);
    }

    // Equal score functions and complete receiver domains have equal maxima
    // for every CE vector. Identity/COST remain part of the exact servant DP.
    final upperGroupAtPosition = List<int>.filled(problem.positions.length, -1);
    final upperGroupByKey = <(int, bool, bool, bool, String), int>{};
    final upperGroups = <(_CeFirstPosition, List<_CeFirstServant>)>[];
    for (final (p, position) in problem.positions.indexed) {
      if (++_workTicks % 64 == 0) yield null;
      if (position.support || position.bondLimit) continue;
      final key = (
        position.first,
        position.fixedServant,
        _targetEnabled ? position.variableServant : false,
        _targetEnabled ? position.requiresServant : false,
        upperServants[p]
            .map(
              (s) => _targetEnabled
                  ? '${s.profile},${s.selfRate},${s.selfValue},${s.isTarget ? 1 : 0},${s.countsForMin ? 1 : 0}'
                  : '${s.profile},${s.selfRate},${s.selfValue}',
            )
            .join(';'),
      );
      upperGroupAtPosition[p] = upperGroupByKey.putIfAbsent(key, () {
        upperGroups.add((position, upperServants[p]));
        return upperGroups.length - 1;
      });
    }
    final upperScores = List<int>.filled(upperGroups.length, 0);
    final upperTargetScores = List<int>.filled(upperGroups.length, kImpossibleScore);

    if (problem.streaming) {
      yield* _solveStreamingSteps(
        upperGroups,
        upperGroupAtPosition,
        upperScores,
        ce1Slots,
        ce3Slots,
        supportSlots,
        maxEvaluations: maxEvaluations,
        remember: rememberSolution,
        onProgress: onProgress,
        onComplete: onComplete,
      );
      return;
    }

    Iterable<void> collect(_CeFirstSelection selection) sync* {
      // Rejected combinations and bond-capped receivers must also yield.
      if (++_workTicks % 64 == 0) yield null;
      final selected1 = selection.ownCe1, selected3 = selection.ownCe3;
      final totalCost = selection.cost;
      final matched = selection.matchedIds;
      final selected = [...selected1, ...selected3];
      final rates = List<int>.of(problem.fixedRates);
      final values = List<int>.of(problem.fixedValues);
      for (final (s, p) in supportSlots.indexed) {
        final choice = problem.positions[p].supportChoices[supportSelection[s]];
        _addVector(rates, choice.rates);
        _addVector(values, choice.values);
      }
      for (final i in selected) {
        _addVector(rates, problem.ownCes[i].rates);
        _addVector(values, problem.ownCes[i].values);
      }
      yield* _computeUpperSteps(upperGroups, upperGroupAtPosition, upperScores, upperTargetScores, rates, values);
      final upper = _computedUpper;
      if (upper <= kImpossibleScore) return;
      final combo = _CeFirstCombo(selected1, selected3, List<int>.of(supportSelection), matched, totalCost, upper);
      combos.add(combo);
      // Establish a real lower bound before building the entire CE space.
      // A few improving upper-bound records provide bounded high-score seeds;
      // all remaining combinations still go through the exact proof below.
      if (seeded.length < 2 &&
          combo.upper > seedUpper &&
          (_best == null || combo.upper > _primaryBond(_best!)) &&
          (maxEvaluations == null || _evaluated < maxEvaluations)) {
        seedUpper = combo.upper;
        seeded.add(combo);
        _evaluated++;
        yield* _evaluateSteps(combo, ce1Slots, ce3Slots, supportSlots);
        final solution = _evaluatedSolution;
        if (solution != null) rememberSolution(solution, null);
      }
    }

    // Owned selections do not depend on support sources or their identities.
    // Fill lazily so the first feasible seed does not wait for a separate pass.
    final reuseOwnSelections =
        problem.preparedOwnSelections == null &&
        supportSlots.any((p) => problem.positions[p].supportChoices.length > 1);
    List<_CeFirstSelection>? ownedSelectionCache;
    Iterable<_CeFirstSelection?> reusableOwnSelections() sync* {
      final cached = ownedSelectionCache;
      if (cached != null) {
        yield* cached;
        return;
      }
      final pending = <_CeFirstSelection>[];
      for (final selection in _ownCeSelections(problem)) {
        if (selection != null) pending.add(selection);
        yield selection;
      }
      // Publish only a complete traversal, including an empty result list.
      ownedSelectionCache = pending;
    }

    Iterable<void> enumerateSupport(int index) sync* {
      if (index == supportSlots.length) {
        for (final selection
            in problem.preparedOwnSelections ??
                (reuseOwnSelections ? reusableOwnSelections() : _ownCeSelections(problem))) {
          if (selection == null) {
            yield null;
          } else {
            yield* collect(selection);
          }
        }
        return;
      }
      final choices = problem.positions[supportSlots[index]].supportChoices;
      for (var i = 0; i < choices.length; i++) {
        if (++_workTicks % 64 == 0) yield null;
        supportSelection[index] = i;
        yield* enumerateSupport(index + 1);
      }
    }

    yield* enumerateSupport(0);
    yield* bondSortSteps(combos, (a, b) {
      final score = b.upper.compareTo(a.upper);
      return score != 0 ? score : a.ceCost.compareTo(b.ceCost);
    });
    if (kDebugMode) {
      debugPrint(
        '[BondSolver] CE combinations prepared: ${_clock.elapsedMilliseconds}ms count=${combos.length} '
        'upperVariants=${upperServants.fold<int>(0, (sum, variants) => sum + variants.length)} '
        'seeds=${seeded.length}',
      );
    }
    onProgress?.call(_snapshot(false, combos.length));
    final progressClock = Stopwatch()..start();
    var lastProgressMs = 0;
    var scoreProven = false;
    void reportIfDue() {
      if (onProgress != null && _evaluated % 16 == 0 && progressClock.elapsedMilliseconds - lastProgressMs >= 250) {
        onProgress(_snapshot(scoreProven, combos.length));
        lastProgressMs = progressClock.elapsedMilliseconds;
      }
    }

    var nextCombo = 0;
    for (; nextCombo < combos.length; nextCombo++) {
      final combo = combos[nextCombo];
      if (_best != null && (_targetEnabled ? combo.upper < _primaryBond(_best!) : combo.upper <= _best!.totalBond)) {
        break;
      }
      if (seeded.contains(combo)) continue;
      if (maxEvaluations != null && _evaluated >= maxEvaluations) {
        onComplete(_snapshot(false, combos.length));
        return;
      }
      _evaluated++;
      yield* _evaluateSteps(combo, ce1Slots, ce3Slots, supportSlots);
      final solution = _evaluatedSolution;
      if (solution == null) {
        reportIfDue();
        continue;
      }
      rememberSolution(solution, combos.length);
      reportIfDue();
    }
    // The maximum score is proved above. Explore a bounded number of equal
    // upper-bound combinations for other effect groups without delaying proof.
    if (_best != null) {
      scoreProven = true;
      onProgress?.call(_snapshot(true, combos.length));
      if (_bestSolution != null) {
        yield* _rememberNearbyServantsSteps(_bestSolution!);
      }
      if (maxEvaluations != null) {
        onComplete(_snapshot(true, combos.length));
        return;
      }
      var tieEvaluations = 0;
      for (; nextCombo < combos.length && tieEvaluations < maxTies * 4 && _ties.length < maxTies; nextCombo++) {
        final combo = combos[nextCombo];
        if (combo.upper < _primaryBond(_best!)) break;
        if (seeded.contains(combo)) continue;
        tieEvaluations++;
        _evaluated++;
        yield* _evaluateSteps(combo, ce1Slots, ce3Slots, supportSlots);
        final solution = _evaluatedSolution;
        if (solution != null) {
          _rememberCandidate(solution.team);
          if (_candidates.length < maxCandidates && _sameObjective(solution.team, _best!)) {
            yield* _rememberNearbyServantsSteps(solution);
          }
          if (_sameObjective(solution.team, _best!)) {
            if (_compareCandidate(solution.team, _best!) < 0) _best = solution.team;
            _addTie(solution);
          }
        }
        reportIfDue();
      }
      var candidateEvaluations = 0;
      for (; nextCombo < combos.length && candidateEvaluations < maxCandidates * 4; nextCombo++) {
        final combo = combos[nextCombo];
        if (_candidates.length == maxCandidates && combo.upper < _primaryBond(_candidates.last)) break;
        if (seeded.contains(combo)) continue;
        candidateEvaluations++;
        _evaluated++;
        yield* _evaluateSteps(combo, ce1Slots, ce3Slots, supportSlots);
        final solution = _evaluatedSolution;
        if (solution != null) {
          _rememberCandidate(solution.team);
          if (_sameObjective(solution.team, _best!)) _addTie(solution);
        }
        reportIfDue();
      }
    }
    onComplete(_snapshot(true, combos.length));
  }

  Iterable<void> _computeUpperSteps(
    List<(_CeFirstPosition, List<_CeFirstServant>)> upperGroups,
    List<int> upperGroupAtPosition,
    List<int> upperScores,
    List<int> upperTargetScores,
    List<int> rates,
    List<int> values,
  ) sync* {
    for (final (g, group) in upperGroups.indexed) {
      final (position, servants) = group;
      if (!_targetEnabled) {
        var highest = (position.fixedServant || (position.requiresServant && servants.isEmpty)) ? kImpossibleScore : 0;
        for (final servant in servants) {
          if (++_workTicks % 64 == 0) yield null;
          highest = math.max(highest, _score(position, servant, rates, values));
        }
        upperScores[g] = highest;
      } else if (!_maximizeTargetBond) {
        var bestAny = position.requiresServant ? kImpossibleScore : 0;
        var bestTarget = kImpossibleScore;
        for (final servant in servants) {
          if (++_workTicks % 64 == 0) yield null;
          final s = _score(position, servant, rates, values);
          if (s > bestAny) bestAny = s;
          if (servant.countsForMin && s > bestTarget) bestTarget = s;
        }
        upperScores[g] = bestAny;
        upperTargetScores[g] = bestTarget;
      } else {
        var bestAny = !position.variableServant
            ? (servants.single.isTarget ? _score(position, servants.single, rates, values) : 0)
            : (position.requiresServant && servants.isEmpty ? kImpossibleScore : 0);
        var bestTarget = kImpossibleScore;
        for (final servant in servants) {
          if (++_workTicks % 64 == 0) yield null;
          final s = servant.isTarget ? _score(position, servant, rates, values) : 0;
          if (position.variableServant && servant.isTarget && s > bestAny) bestAny = s;
          if (servant.countsForMin && s > bestTarget) bestTarget = s;
        }
        upperScores[g] = bestAny;
        upperTargetScores[g] = bestTarget;
      }
    }
    var upper = 0;
    var impossible = false;
    List<int>? penalties;
    if (_targetEnabled && _neededFreeTargets > 0) penalties = [];
    for (final (p, group) in upperGroupAtPosition.indexed) {
      if (group < 0) continue;
      final bestAny = upperScores[group];
      if (bestAny == kImpossibleScore) {
        impossible = true;
        break;
      }
      upper += bestAny;
      if (penalties != null && problem.positions[p].variableServant) {
        final bestTarget = upperTargetScores[group];
        if (bestTarget != kImpossibleScore) {
          penalties.add(bestAny - bestTarget);
        }
      }
    }
    if (impossible) {
      _computedUpper = kImpossibleScore;
    } else if (penalties != null) {
      if (penalties.length < _neededFreeTargets) {
        _computedUpper = kImpossibleScore;
      } else {
        penalties.sort();
        for (var i = 0; i < _neededFreeTargets; i++) {
          upper -= penalties[i];
        }
        _computedUpper = upper;
      }
    } else {
      _computedUpper = upper;
    }
  }

  void _rememberCandidate(BondSolvedTeam team) {
    if (_candidates.length == maxCandidates && _compareCandidate(team, _candidates.last) >= 0) return;
    final key = team._signature;
    if (!_candidateKeys.add(key)) return;
    var index = 0;
    while (index < _candidates.length && _compareCandidate(_candidates[index], team) <= 0) {
      index++;
    }
    _candidates.insert(index, team);
    if (_candidates.length > maxCandidates) {
      _candidateKeys.remove(_candidates.removeLast()._signature);
    }
  }

  int _compareCandidate(BondSolvedTeam a, BondSolvedTeam b) {
    if (_targetEnabled) {
      final primary = _primaryBond(b).compareTo(_primaryBond(a));
      if (primary != 0) return primary;
      final secondary = _secondaryBond(b).compareTo(_secondaryBond(a));
      if (secondary != 0) return secondary;
      final targets = b.targetServantCount.compareTo(a.targetServantCount);
      if (targets != 0) return targets;
      return b.totalCost.compareTo(a.totalCost);
    }
    final score = b.totalBond.compareTo(a.totalBond);
    return score != 0 ? score : b.totalCost.compareTo(a.totalCost);
  }

  void _addTie(_CeFirstSolution solution) {
    final index = _tieIndex[solution.groupKey];
    if (index != null) {
      _tieCounts[index]++;
      if (_compareCandidate(solution.team, _ties[index]) < 0) _ties[index] = solution.team;
    } else if (_ties.length < maxTies) {
      _tieIndex[solution.groupKey] = _ties.length;
      _tieKeys.add(solution.groupKey);
      _ties.add(solution.team);
      _tieCounts.add(1);
    } else if (identical(solution.team, _best)) {
      final last = _ties.length - 1;
      _tieIndex.remove(_tieKeys[last]);
      _tieKeys[last] = solution.groupKey;
      _tieIndex[solution.groupKey] = last;
      _ties[last] = solution.team;
      _tieCounts[last] = 1;
    }
  }

  static void _addVector(List<int> target, List<int> source) {
    for (var i = 0; i < target.length; i++) {
      target[i] += source[i];
    }
  }

  int _score(_CeFirstPosition position, _CeFirstServant servant, List<int> rates, List<int> values) {
    if (position.bondLimit) return 0;
    final profile = servant.profile;
    final rate = math.min(problem.rateCap, servant.selfRate + rates[profile]);
    return (position.first * (1 + rate / 1000)).floor() + servant.selfValue + values[profile];
  }

  void _rememberAssignment(String? key, Map<int, _CeFirstScoredServant>? servants) {
    final cache = _assignmentCache;
    if (key != null) cache?.remember(key, servants);
  }

  Iterable<void> _prepareServantCostGroupsSteps(int p) sync* {
    if (_servantCostGroups.containsKey(p)) return;
    final byCost = <int, Map<int, List<_CeFirstServant>>>{};
    for (final servant in problem.positions[p].servants) {
      if (++_workTicks % 64 == 0) yield null;
      byCost.putIfAbsent(servant.cost, () => {}).putIfAbsent(servant.id, () => []).add(servant);
    }
    final groups = <_CeFirstServantCostGroup>[];
    for (final entry in byCost.entries) {
      if (++_workTicks % 64 == 0) yield null;
      final byId = <List<_CeFirstServant>>[];
      for (final variants in entry.value.values) {
        if (++_workTicks % 64 == 0) yield null;
        byId.add(List.unmodifiable(variants));
      }
      groups.add(_CeFirstServantCostGroup(entry.key, List.unmodifiable(byId)));
    }
    // Only grouping is invariant. Scores and the best ascension are selected
    // again for each source vector, retaining first-seen COST/ID/tie order.
    _servantCostGroups[p] = List.unmodifiable(groups);
  }

  Iterable<void> _evaluateSteps(
    _CeFirstCombo combo,
    List<int> ce1Slots,
    List<int> ce3Slots,
    List<int> supportSlots,
  ) sync* {
    _evaluatedSolution = null;
    final rates = List<int>.of(problem.fixedRates);
    final values = List<int>.of(problem.fixedValues);
    for (final (s, p) in supportSlots.indexed) {
      if (++_workTicks % 64 == 0) yield null;
      final source = problem.positions[p].supportChoices[combo.supportChoices[s]];
      _addVector(rates, source.rates);
      _addVector(values, source.values);
    }
    for (final i in [...combo.ownCe1, ...combo.ownCe3]) {
      if (++_workTicks % 64 == 0) yield null;
      _addVector(rates, problem.ownCes[i].rates);
      _addVector(values, problem.ownCes[i].values);
    }
    final freePositions = [
      for (var p = 0; p < problem.positions.length; p++)
        if (!problem.positions[p].support && problem.positions[p].variableServant) p,
    ];
    if (_neededFreeTargets > freePositions.length) return;
    var fixedScore = 0;
    var fixedSecondaryScore = 0;
    for (final position in problem.positions) {
      if (++_workTicks % 64 == 0) yield null;
      if (position.support || position.variableServant) continue;
      final servant = position.servants.single;
      final slotBond = position.bondLimit ? 0 : _score(position, servant, rates, values);
      if (_targetEnabled) {
        if (_maximizeTargetBond) {
          fixedScore += servant.isTarget ? slotBond : 0;
          fixedSecondaryScore += slotBond;
        } else {
          fixedScore += slotBond;
          fixedSecondaryScore += servant.isTarget ? slotBond : 0;
        }
      } else {
        if (!position.bondLimit) fixedScore += slotBond;
      }
    }
    final maximumServantCost = freePositions.fold<int>(
      0,
      (sum, p) => sum + problem.positions[p].servants.fold<int>(0, (highest, svt) => math.max(highest, svt.cost)),
    );
    final remainingCost = math.min(problem.maxCost - combo.ceCost, maximumServantCost);
    if (remainingCost < 0) return;
    final mandatoryMask = freePositions.indexed.fold<int>(0, (mask, entry) {
      final (bit, p) = entry;
      return problem.positions[p].requiresServant ? mask | (1 << bit) : mask;
    });
    final freeCe1Mask = freePositions.indexed.fold<int>(0, (mask, entry) {
      final (bit, p) = entry;
      return problem.positions[p].freeCe1 ? mask | (1 << bit) : mask;
    });
    final guaranteedCe1Slots = ce1Slots.where((p) => !problem.positions[p].variableServant).length;

    // CE identity and source assembly are still evaluated per combination.
    // Only the exact servant assignment is reusable within this request.
    final assignmentKey = _assignmentCache?.key(rates, values, remainingCost, combo.ownCe1.length);
    final cachedAssignment = assignmentKey == null ? null : _assignmentCache![assignmentKey];
    late final Map<int, _CeFirstScoredServant> selectedServants;
    if (cachedAssignment != null) {
      final cachedServants = cachedAssignment.servants;
      if (cachedServants == null) return;
      selectedServants = cachedServants;
    } else {
      // A candidate outside the best F distinct IDs of the same cost at a
      // position can be replaced by one of those F: at most F-1 other free
      // positions can occupy them. This preserves the optimum exactly.
      final topPerPosition = <int, List<_CeFirstScoredServant>>{};
      for (final (bit, p) in freePositions.indexed) {
        if (++_workTicks % 64 == 0) yield null;
        final position = problem.positions[p];
        var groups = _servantCostGroups[p];
        if (groups == null) {
          yield* _prepareServantCostGroupsSteps(p);
          groups = _servantCostGroups[p]!;
        }
        final selected = <_CeFirstScoredServant>[];
        for (final group in groups) {
          if (++_workTicks % 64 == 0) yield null;
          if (group.cost > remainingCost) continue;
          if (!_targetEnabled) {
            final ordered = <_CeFirstScoredServant>[];
            for (final variants in group.byId) {
              _CeFirstServant? best;
              var bestScore = 0;
              for (final servant in variants) {
                if (++_workTicks % 64 == 0) yield null;
                final score = _score(position, servant, rates, values);
                if (best == null || score > bestScore) {
                  best = servant;
                  bestScore = score;
                }
              }
              ordered.add(_CeFirstScoredServant(best!, bit, bestScore));
            }
            ordered.sort((a, b) => b.score.compareTo(a.score));
            selected.addAll(ordered.take(freePositions.length));
          } else {
            final targetBucket = <_CeFirstScoredServant>[];
            final nonTargetBucket = <_CeFirstScoredServant>[];
            for (final variants in group.byId) {
              _CeFirstServant? best;
              var bestBond = 0;
              for (final servant in variants) {
                if (++_workTicks % 64 == 0) yield null;
                final slotBond = _score(position, servant, rates, values);
                if (best == null || slotBond > bestBond) {
                  best = servant;
                  bestBond = slotBond;
                }
              }
              final chosen = best!;
              final primary = _maximizeTargetBond ? (chosen.isTarget ? bestBond : 0) : bestBond;
              final secondary = _maximizeTargetBond ? bestBond : (chosen.isTarget ? bestBond : 0);
              final scored = _CeFirstScoredServant(chosen, bit, primary, secondary);
              if (chosen.countsForMin || chosen.isTarget) {
                targetBucket.add(scored);
              } else {
                nonTargetBucket.add(scored);
              }
            }
            int compareBucket(_CeFirstScoredServant a, _CeFirstScoredServant b) {
              final s = b.score.compareTo(a.score);
              return s != 0 ? s : b.secondaryScore.compareTo(a.secondaryScore);
            }

            targetBucket.sort(compareBucket);
            nonTargetBucket.sort(compareBucket);
            selected.addAll(targetBucket.take(freePositions.length));
            selected.addAll(nonTargetBucket.take(freePositions.length));
          }
        }
        topPerPosition[bit] = selected;
      }
      final byId = <int, List<_CeFirstScoredServant>>{};
      for (final choices in topPerPosition.values) {
        if (++_workTicks % 64 == 0) yield null;
        for (final choice in choices) {
          if (++_workTicks % 64 == 0) yield null;
          byId.putIfAbsent(choice.servant.id, () => []).add(choice);
        }
      }

      final masks = 1 << freePositions.length;
      final width = remainingCost + 1;
      final targetStride = _neededFreeTargets + 1;
      late List<BondAssignmentState<_CeFirstScoredServant>?> states;
      yield* bondAssignmentSteps<_CeFirstScoredServant>(
        positions: freePositions.length,
        budget: remainingCost,
        byId: byId,
        minTargets: _neededFreeTargets,
        trackTargetTieBreak: _targetEnabled,
        onComplete: (table) => states = table,
      );
      BondAssignmentState<_CeFirstScoredServant>? winner;
      var winnerCost = 0;
      for (var mask = 0; mask < masks; mask++) {
        if (++_workTicks % 64 == 0) yield null;
        if ((mask & mandatoryMask) != mandatoryMask) continue;
        if (guaranteedCe1Slots + _bitCount(mask & freeCe1Mask) < combo.ownCe1.length) continue;
        for (var cost = 0; cost < width; cost++) {
          if (cost % 64 == 0) yield null;
          final state = states[(mask * targetStride + _neededFreeTargets) * width + cost];
          if (state == null) continue;
          if (_isBetterWinner(state, cost, winner, winnerCost)) {
            winner = state;
            winnerCost = cost;
          }
        }
      }
      if (winner == null) {
        _rememberAssignment(assignmentKey, null);
        return;
      }
      selectedServants = <int, _CeFirstScoredServant>{};
      for (var path = winner.path; path != null; path = path.previous) {
        if (++_workTicks % 64 == 0) yield null;
        selectedServants[freePositions[path.choice.position]] = path.choice;
      }
      _rememberAssignment(assignmentKey, selectedServants);
    }
    final ce1At = <int, BondSolvedCe>{};
    final ce1VariantsAt = <int, Map<int, bool>>{};
    var assigned = 0;
    for (final p in ce1Slots) {
      if (++_workTicks % 64 == 0) yield null;
      if (problem.positions[p].variableServant && !selectedServants.containsKey(p)) continue;
      if (assigned == combo.ownCe1.length) break;
      final cls = problem.ownCes[combo.ownCe1[assigned]];
      final id = combo.matchedIds[assigned];
      ce1At[p] = BondSolvedCe(id, cls.limits[id]!);
      ce1VariantsAt[p] = cls.limits;
      assigned++;
    }
    if (assigned != combo.ownCe1.length) return;
    final ce3At = <int, BondSolvedCe>{};
    final ce3VariantsAt = <int, Map<int, bool>>{};
    for (var i = 0; i < combo.ownCe3.length; i++) {
      if (++_workTicks % 64 == 0) yield null;
      final cls = problem.ownCes[combo.ownCe3[i]];
      final id = combo.matchedIds[combo.ownCe1.length + i];
      ce3At[ce3Slots[i]] = BondSolvedCe(id, cls.limits[id]!);
      ce3VariantsAt[ce3Slots[i]] = cls.limits;
    }
    final supportChoiceAt = <int, _CeFirstSupportChoice>{};
    for (final (i, p) in supportSlots.indexed) {
      if (++_workTicks % 64 == 0) yield null;
      supportChoiceAt[p] = problem.positions[p].supportChoices[combo.supportChoices[i]];
    }
    final slots = <BondSolvedSlot>[];
    var totalCost = 0;
    for (final (p, position) in problem.positions.indexed) {
      if (++_workTicks % 64 == 0) yield null;
      final servant = !position.variableServant ? position.servants.single : selectedServants[p]?.servant;
      final ce1 = position.fixedCe1 ?? ce1At[p] ?? supportChoiceAt[p]?.ce;
      final ce3 = position.fixedCe3 ?? ce3At[p] ?? supportChoiceAt[p]?.ce3;
      final bond = servant == null || position.bondLimit ? 0 : _score(position, servant, rates, values);
      final servantVariants = servant == null
          ? const <int, int>{}
          : position.fixedServant
          ? {servant.id: servant.limit}
          : {
              for (final alternative in position.servants)
                if (alternative.cost == servant.cost &&
                    (!_targetEnabled ||
                        (alternative.isTarget == servant.isTarget &&
                            alternative.countsForMin == servant.countsForMin)) &&
                    _score(position, alternative, rates, values) == bond)
                  alternative.id: alternative.limit,
              servant.id: servant.limit,
            };
      final cost = position.support
          ? 0
          : (servant?.cost ?? 0) +
                (ce1 == null ? 0 : (position.fixedCe1 != null ? position.fixedCe1Cost : _chosenCeCost(combo, ce1.id)));
      totalCost += cost;
      slots.add(
        BondSolvedSlot(
          position: p,
          servantId: servant?.id,
          limitCount: servant?.limit,
          equip1: ce1,
          equip3: ce3,
          isSupport: position.support,
          fixedServant: position.fixedServant,
          enableGrand: position.autoGrand,
          fixedEquip1: position.fixedCe1 != null,
          fixedEquip3: position.fixedCe3 != null,
          isTargetServant: servant?.isTarget ?? false,
          countedAsTarget: servant?.countsForMin ?? false,
          bond: bond,
          cost: cost,
          servantCandidates: servant == null ? const [] : [servant.id],
          equip1Candidates: ce1 == null ? const [] : [ce1.id],
          equip3Candidates: ce3 == null ? const [] : [ce3.id],
          servantVariants: servantVariants,
          equip1Variants: position.fixedCe1 != null
              ? {ce1!.id: ce1.limitBreak}
              : ce1VariantsAt[p] ?? supportChoiceAt[p]?.candidates ?? const {},
          equip3Variants: position.fixedCe3 != null
              ? {ce3!.id: ce3.limitBreak}
              : ce3VariantsAt[p] ?? supportChoiceAt[p]?.ce3Candidates ?? const {},
        ),
      );
    }
    final total = slots.fold<int>(0, (v, slot) => v + slot.bond);
    final team = BondSolvedTeam(total, totalCost, slots);
    assert(_primaryBond(team) == fixedScore + selectedServants.values.fold<int>(0, (v, c) => v + c.score));
    assert(
      !_targetEnabled ||
          _secondaryBond(team) ==
              fixedSecondaryScore + selectedServants.values.fold<int>(0, (v, c) => v + c.secondaryScore),
    );
    assert(totalCost == combo.ceCost + selectedServants.values.fold<int>(0, (v, c) => v + c.servant.cost));
    final groupKey = [
      for (final (p, position) in problem.positions.indexed)
        '${!position.variableServant ? position.servants.single.profile : selectedServants[p]?.servant.profile ?? -1}'
            ':${slots[p].bond}'
            '${_targetEnabled ? ':${slots[p].isTargetServant ? 1 : 0}' : ''}',
      rates.join(','),
      values.join(','),
    ].join('|');
    _evaluatedSolution = _CeFirstSolution(team, groupKey, rates, values);
  }

  bool _isBetterWinner(
    BondAssignmentState<_CeFirstScoredServant> state,
    int cost,
    BondAssignmentState<_CeFirstScoredServant>? winner,
    int winnerCost,
  ) {
    if (winner == null) return true;
    if (state.score != winner.score) return state.score > winner.score;
    if (_targetEnabled) {
      if (state.secondaryScore != winner.secondaryScore) return state.secondaryScore > winner.secondaryScore;
      if (state.targetCount != winner.targetCount) return state.targetCount > winner.targetCount;
    }
    return cost < winnerCost;
  }

  /// A one-servant substitution keeps every CE source unchanged in the
  /// separable path. Score only that receiver and retain feasible alternatives.
  Iterable<void> _rememberNearbyServantsSteps(_CeFirstSolution solution) sync* {
    final team = solution.team;
    final currentCountedTargets = team.countedTargetServantCount;
    final neighbors = <_CeFirstNeighbor>[];
    for (final (p, position) in problem.positions.indexed) {
      if (++_workTicks % 64 == 0) yield null;
      if (position.support || position.fixedServant) continue;
      final slot = team.slots[p];
      if (slot.servantId == null) continue;
      final current = position.servants.firstWhere(
        (servant) => servant.id == slot.servantId && servant.limit == slot.limitCount,
      );
      final occupiedIds = <int>{
        for (final other in team.slots)
          if (other.position != p && other.servantId != null) other.servantId!,
      };
      for (final servant in position.servants) {
        if (++_workTicks % 64 == 0) yield null;
        if (servant.id == current.id && servant.limit == current.limit) continue;
        if (occupiedIds.contains(servant.id)) continue;
        if (_targetEnabled) {
          final nextCounted = currentCountedTargets - (slot.countedAsTarget ? 1 : 0) + (servant.countsForMin ? 1 : 0);
          if (nextCounted < problem.minTargetCount) continue;
        }
        final totalCost = team.totalCost - current.cost + servant.cost;
        if (totalCost > problem.maxCost) continue;
        final bond = _score(position, servant, solution.rates, solution.values);
        final totalBond = team.totalBond - slot.bond + bond;
        final targetBond = team.targetBond - (slot.isTargetServant ? slot.bond : 0) + (servant.isTarget ? bond : 0);
        final targetCount = team.targetServantCount - (slot.isTargetServant ? 1 : 0) + (servant.isTarget ? 1 : 0);
        final primary = _maximizeTargetBond ? targetBond : totalBond;
        if (_candidates.length == maxCandidates && primary < _primaryBond(_candidates.last)) continue;
        neighbors.add(_CeFirstNeighbor(p, servant, bond, totalCost, totalBond, targetBond, targetCount));
      }
    }
    neighbors.sort((a, b) {
      if (_targetEnabled) {
        final pa = _maximizeTargetBond ? a.targetBond : a.totalBond;
        final pb = _maximizeTargetBond ? b.targetBond : b.totalBond;
        final primary = pb.compareTo(pa);
        if (primary != 0) return primary;
        final sa = _maximizeTargetBond ? a.totalBond : a.targetBond;
        final sb = _maximizeTargetBond ? b.totalBond : b.targetBond;
        final secondary = sb.compareTo(sa);
        if (secondary != 0) return secondary;
        final targets = b.targetCount.compareTo(a.targetCount);
        if (targets != 0) return targets;
        return b.totalCost.compareTo(a.totalCost);
      }
      final score = b.totalBond.compareTo(a.totalBond);
      return score != 0 ? score : b.totalCost.compareTo(a.totalCost);
    });
    for (final neighbor in neighbors.take(maxCandidates)) {
      if (++_workTicks % 64 == 0) yield null;
      final original = team.slots[neighbor.position];
      final position = problem.positions[neighbor.position];
      final current = position.servants.firstWhere(
        (servant) => servant.id == original.servantId && servant.limit == original.limitCount,
      );
      final replacement = BondSolvedSlot(
        position: original.position,
        servantId: neighbor.servant.id,
        limitCount: neighbor.servant.limit,
        equip1: original.equip1,
        equip3: original.equip3,
        isSupport: false,
        fixedServant: false,
        enableGrand: original.enableGrand,
        fixedEquip1: original.fixedEquip1,
        fixedEquip3: original.fixedEquip3,
        isTargetServant: neighbor.servant.isTarget,
        countedAsTarget: neighbor.servant.countsForMin,
        bond: neighbor.bond,
        cost: original.cost - current.cost + neighbor.servant.cost,
        servantCandidates: [neighbor.servant.id],
        equip1Candidates: original.equip1Candidates,
        equip3Candidates: original.equip3Candidates,
        servantVariants: {neighbor.servant.id: neighbor.servant.limit},
        equip1Variants: original.equip1Variants,
        equip3Variants: original.equip3Variants,
      );
      final slots = List<BondSolvedSlot>.of(team.slots)..[neighbor.position] = replacement;
      _rememberCandidate(BondSolvedTeam(neighbor.totalBond, neighbor.totalCost, slots));
    }
  }

  int _chosenCeCost(_CeFirstCombo combo, int id) {
    for (var i = 0; i < combo.ownCe1.length; i++) {
      if (combo.matchedIds[i] == id) return problem.ownCes[combo.ownCe1[i]].cost;
    }
    return 0;
  }

  int _bitCount(int value) {
    var count = 0;
    while (value != 0) {
      value &= value - 1;
      count++;
    }
    return count;
  }
}
