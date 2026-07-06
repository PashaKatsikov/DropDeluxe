import 'dart:async';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// One of the small rotating daily objectives described in the game design
/// doc (place N balls, reach a score, survive X seconds, etc).
class DailyChallenge {
  const DailyChallenge({
    required this.title,
    required this.description,
    required this.target,
    required this.metric,
  });

  final String title;
  final String description;
  final int target;
  final ChallengeMetric metric;
}

enum ChallengeMetric { ballsPlaced, score, survivalSeconds, gamesPlayed }

const List<DailyChallenge> kDailyChallengeTemplates = [
  DailyChallenge(
    title: 'Steady Hands',
    description: 'Place 75 balls in total today',
    target: 75,
    metric: ChallengeMetric.ballsPlaced,
  ),
  DailyChallenge(
    title: 'High Roller',
    description: 'Score 20,000 points in a single run',
    target: 20000,
    metric: ChallengeMetric.score,
  ),
  DailyChallenge(
    title: 'Rock Solid',
    description: 'Keep your balance for 3 minutes straight',
    target: 180,
    metric: ChallengeMetric.survivalSeconds,
  ),
  DailyChallenge(
    title: 'Warm Up',
    description: 'Play 5 rounds today',
    target: 5,
    metric: ChallengeMetric.gamesPlayed,
  ),
  DailyChallenge(
    title: 'Precision Streak',
    description: 'Place 25 balls in a row without a big tilt',
    target: 25,
    metric: ChallengeMetric.ballsPlaced,
  ),
];

/// Thin wrapper around [SharedPreferences] that stores best scores and
/// tracks progress towards the current day's challenge.
class ScoreService {
  ScoreService._(this._prefs);

  final SharedPreferences _prefs;

  static Future<ScoreService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return ScoreService._(prefs);
  }

  static const _kBestScore = 'best_score';
  static const _kBestBalls = 'best_balls';
  static const _kBestSurvival = 'best_survival_seconds';
  static const _kGamesPlayed = 'games_played';
  static const _kChallengeDate = 'challenge_date';
  static const _kChallengeIndex = 'challenge_index';
  static const _kChallengeProgress = 'challenge_progress';
  static const _kChallengeCompleted = 'challenge_completed';

  int get bestScore => _prefs.getInt(_kBestScore) ?? 0;
  int get bestBalls => _prefs.getInt(_kBestBalls) ?? 0;
  int get bestSurvivalSeconds => _prefs.getInt(_kBestSurvival) ?? 0;
  int get gamesPlayed => _prefs.getInt(_kGamesPlayed) ?? 0;

  /// Persists the outcome of a finished run, returning `true` if a new
  /// record (score) was set.
  Future<bool> submitRunResult({
    required int score,
    required int ballsPlaced,
    required int survivalSeconds,
  }) async {
    final isNewBest = score > bestScore;
    if (isNewBest) {
      await _prefs.setInt(_kBestScore, score);
    }
    if (ballsPlaced > bestBalls) {
      await _prefs.setInt(_kBestBalls, ballsPlaced);
    }
    if (survivalSeconds > bestSurvivalSeconds) {
      await _prefs.setInt(_kBestSurvival, survivalSeconds);
    }
    await _prefs.setInt(_kGamesPlayed, gamesPlayed + 1);
    await _updateChallengeProgress(
      ballsPlaced: ballsPlaced,
      score: score,
      survivalSeconds: survivalSeconds,
    );
    return isNewBest;
  }

  DailyChallenge get todayChallenge {
    final index = _todayChallengeIndex();
    return kDailyChallengeTemplates[index];
  }

  int _todayChallengeIndex() {
    final now = DateTime.now();
    final dayKey = now.year * 1000 + now.day + now.month * 31;
    return dayKey % kDailyChallengeTemplates.length;
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  int get challengeProgress {
    _ensureChallengeIsForToday();
    return _prefs.getInt(_kChallengeProgress) ?? 0;
  }

  bool get challengeCompleted {
    _ensureChallengeIsForToday();
    return _prefs.getBool(_kChallengeCompleted) ?? false;
  }

  void _ensureChallengeIsForToday() {
    final storedDate = _prefs.getString(_kChallengeDate);
    final storedIndex = _prefs.getInt(_kChallengeIndex);
    final todayIndex = _todayChallengeIndex();
    if (storedDate != _todayKey() || storedIndex != todayIndex) {
      // Reset progress synchronously in memory; persisted lazily below.
      unawaited(_prefs.setString(_kChallengeDate, _todayKey()));
      unawaited(_prefs.setInt(_kChallengeIndex, todayIndex));
      unawaited(_prefs.setInt(_kChallengeProgress, 0));
      unawaited(_prefs.setBool(_kChallengeCompleted, false));
    }
  }

  Future<void> _updateChallengeProgress({
    required int ballsPlaced,
    required int score,
    required int survivalSeconds,
  }) async {
    _ensureChallengeIsForToday();
    if (challengeCompleted) return;

    final challenge = todayChallenge;
    final int contribution = switch (challenge.metric) {
      ChallengeMetric.ballsPlaced => ballsPlaced,
      ChallengeMetric.score => score,
      ChallengeMetric.survivalSeconds => survivalSeconds,
      ChallengeMetric.gamesPlayed => 1,
    };

    final bool accumulates = switch (challenge.metric) {
      ChallengeMetric.ballsPlaced => true,
      ChallengeMetric.gamesPlayed => true,
      ChallengeMetric.score => false,
      ChallengeMetric.survivalSeconds => false,
    };

    final current = challengeProgress;
    final updated = accumulates
        ? current + contribution
        : max(current, contribution);

    await _prefs.setInt(_kChallengeProgress, updated);
    if (updated >= challenge.target) {
      await _prefs.setBool(_kChallengeCompleted, true);
    }
  }
}
