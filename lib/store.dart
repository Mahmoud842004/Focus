import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'sound.dart';
import 'ticker.dart';

String _two(int n) => n.toString().padLeft(2, '0');

class AppStore extends ChangeNotifier {
  late SharedPreferences _p;

  List<Topic> topics = [];
  List<StudySession> sessions = [];
  List<Task> tasks = [];
  bool hideDone = false;
  bool dark = true;
  bool soundOn = true;

  // Timer state
  int focusMinutes = 25;
  int breakMinutes = 5;
  bool isBreak = false;
  bool running = false; // true while a block is active (also while paused)
  bool paused = false;
  String? activeTopicId;
  DateTime? sessionStart;
  DateTime? targetEnd;

  Duration _pausedRemaining = Duration.zero;
  DateTime? _pauseStartedAt;
  int _pausedSeconds = 0;
  String? _doneLabel; // shown in the tab title after a block ends
  Timer? _fallbackTicker;

  Duration get remaining {
    if (paused) return _pausedRemaining;
    return targetEnd == null
        ? Duration.zero
        : targetEnd!.difference(DateTime.now());
  }

  // ---------------------------------------------------------------- load
  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    dark = _p.getBool('dark') ?? true;
    soundOn = _p.getBool('sound') ?? true;
    focusMinutes = _p.getInt('focusMin') ?? 25;
    breakMinutes = _p.getInt('breakMin') ?? 5;

    final t = _p.getString('topics');
    if (t != null) {
      topics = (jsonDecode(t) as List)
          .map((e) => Topic.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    final s = _p.getString('sessions');
    if (s != null) {
      sessions = (jsonDecode(s) as List)
          .map((e) => StudySession.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final tk = _p.getString('tasks');
    if (tk != null) {
      tasks = (jsonDecode(tk) as List)
          .map((e) => Task.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    hideDone = _p.getBool('hideDone') ?? false;

    // Restore a running / paused timer after a page refresh
    final tm = _p.getString('timer');
    if (tm != null) {
      final m = jsonDecode(tm) as Map<String, dynamic>;
      sessionStart = DateTime.parse(m['start']);
      targetEnd = DateTime.parse(m['end']);
      isBreak = m['isBreak'] ?? false;
      activeTopicId = m['topicId'];
      _pausedSeconds = m['pausedSeconds'] ?? 0;
      running = true;
      if (m['paused'] == true && m['pauseStartedAt'] != null) {
        paused = true;
        _pausedRemaining = Duration(milliseconds: m['pausedRemainingMs'] ?? 0);
        _pauseStartedAt = DateTime.parse(m['pauseStartedAt']);
      } else if (remaining <= Duration.zero) {
        _finish(endAt: targetEnd!, completed: true, announce: false);
      } else {
        _startTicker();
      }
    }
    _updateTitle();
  }

  void toggleTheme() {
    dark = !dark;
    _p.setBool('dark', dark);
    notifyListeners();
  }

  // -------------------------------------------------------------- topics
  void addTopic(String title, String phase) {
    topics.add(Topic(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      phase: phase,
    ));
    _saveTopics();
  }

  void cycleStatus(Topic t) {
    t.status = (t.status + 1) % 3;
    _saveTopics();
  }

  void deleteTopic(Topic t) {
    topics.remove(t);
    if (activeTopicId == t.id) activeTopicId = null;
    _saveTopics();
  }

  void _saveTopics() {
    _p.setString('topics', jsonEncode(topics.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  // ------------------------------------------------------------ settings
  void setActive(String? id) {
    activeTopicId = id;
    notifyListeners();
  }

  void setPreset(int focus, int brk) {
    focusMinutes = focus;
    breakMinutes = brk;
    _p.setInt('focusMin', focus);
    _p.setInt('breakMin', brk);
    notifyListeners();
  }

  void setSound(bool on) {
    soundOn = on;
    _p.setBool('sound', on);
    notifyListeners();
  }

  void skipBreak() {
    isBreak = false;
    notifyListeners();
  }

  // --------------------------------------------------------------- timer
  void _persistTimer() {
    _p.setString(
      'timer',
      jsonEncode({
        'start': sessionStart!.toIso8601String(),
        'end': targetEnd!.toIso8601String(),
        'isBreak': isBreak,
        'topicId': activeTopicId,
        'pausedSeconds': _pausedSeconds,
        'paused': paused,
        'pausedRemainingMs': _pausedRemaining.inMilliseconds,
        'pauseStartedAt': _pauseStartedAt?.toIso8601String(),
      }),
    );
  }

  /// True when the selected topic still exists.
  bool get hasTopic => topics.any((t) => t.id == activeTopicId);

  /// A focus session needs a topic; breaks don't.
  bool get canStart => isBreak || hasTopic;

  void start() {
    if (!canStart) return;
    primeAudio(); // runs inside a click, so the browser allows sound later
    final now = DateTime.now();
    sessionStart = now;
    targetEnd =
        now.add(Duration(minutes: isBreak ? breakMinutes : focusMinutes));
    running = true;
    paused = false;
    _pausedSeconds = 0;
    _pauseStartedAt = null;
    _doneLabel = null;
    _persistTimer();
    _startTicker();
    _updateTitle();
    notifyListeners();
  }

  void pause() {
    if (!running || paused) return;
    final now = DateTime.now();
    _pausedRemaining = targetEnd!.difference(now);
    if (_pausedRemaining.isNegative) _pausedRemaining = Duration.zero;
    _pauseStartedAt = now;
    paused = true;
    _stopTicker();
    _persistTimer();
    _updateTitle();
    notifyListeners();
  }

  void resume() {
    if (!running || !paused) return;
    primeAudio();
    final now = DateTime.now();
    _pausedSeconds += now.difference(_pauseStartedAt!).inSeconds;
    targetEnd = now.add(_pausedRemaining);
    paused = false;
    _pauseStartedAt = null;
    _persistTimer();
    _startTicker();
    _updateTitle();
    notifyListeners();
  }

  void stop() {
    // If stopped while paused, the study time ends at the moment of the pause.
    final end = (paused && _pauseStartedAt != null)
        ? _pauseStartedAt!
        : DateTime.now();
    _finish(endAt: end, completed: false);
  }

  void _startTicker() {
    _stopTicker();

    void tick() {
      if (!running || paused) return;
      if (remaining <= Duration.zero) {
        _finish(endAt: targetEnd ?? DateTime.now(), completed: true);
      } else {
        _updateTitle();
        notifyListeners();
      }
    }

    try {
      startWorkerTicker(tick); // Web Worker: not slowed down in background tabs
    } catch (_) {
      _fallbackTicker =
          Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
  }

  void _stopTicker() {
    _fallbackTicker?.cancel();
    _fallbackTicker = null;
    try {
      stopWorkerTicker();
    } catch (_) {}
  }

  void _finish({
    required DateTime endAt,
    required bool completed,
    bool announce = true,
  }) {
    _stopTicker();
    final wasBreak = isBreak;

    // Focus ended -> rising chime, break ended -> falling chime
    if (completed && announce && soundOn) {
      playChime(sessionEnd: !wasBreak);
    }

    if (sessionStart != null && !wasBreak) {
      // Net study time (without pauses) must be at least one minute
      final net = endAt.difference(sessionStart!).inSeconds - _pausedSeconds;
      if (net >= 60) {
        sessions.add(StudySession(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          topicId: activeTopicId ?? '',
          start: sessionStart!,
          end: endAt,
          completed: completed,
          pausedSeconds: _pausedSeconds,
        ));
        _saveSessions();
      }
    }

    _doneLabel = (completed && announce)
        ? (wasBreak ? 'Break over' : 'Session done')
        : null;

    // After a finished focus block we move to the break, and vice versa
    isBreak = completed ? !isBreak : false;
    running = false;
    paused = false;
    _pausedSeconds = 0;
    _pauseStartedAt = null;
    _pausedRemaining = Duration.zero;
    sessionStart = null;
    targetEnd = null;
    _p.remove('timer');
    _updateTitle();
    notifyListeners();
  }

  /// Shows the countdown in the browser tab title, so it is visible even when
  /// you are on another tab.
  void _updateTitle() {
    String label;
    if (!running) {
      label = _doneLabel != null ? '✓ $_doneLabel' : 'Focus';
    } else {
      final r = remaining.isNegative ? Duration.zero : remaining;
      final t = '${_two(r.inMinutes)}:${_two(r.inSeconds % 60)}';
      if (paused) {
        label = 'Paused $t';
      } else {
        label = '$t · ${isBreak ? 'Break' : 'Focus'}';
      }
    }
    SystemChrome.setApplicationSwitcherDescription(
      ApplicationSwitcherDescription(label: label),
    );
  }

  void deleteSession(StudySession s) {
    sessions.remove(s);
    _saveSessions();
    notifyListeners();
  }

  void _saveSessions() {
    _p.setString(
        'sessions', jsonEncode(sessions.map((e) => e.toJson()).toList()));
  }

  // --------------------------------------------------------------- tasks
  List<Task> tasksOn(DateTime day) {
    final key = Task.keyOf(day);
    return tasks.where((t) => t.date == key).toList();
  }

  void addTask(String title, DateTime day) {
    tasks.add(Task(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      date: Task.keyOf(day),
    ));
    _saveTasks();
  }

  void toggleTask(Task t) {
    t.done = !t.done;
    _saveTasks();
  }

  void deleteTask(Task t) {
    tasks.remove(t);
    _saveTasks();
  }

  void setHideDone(bool v) {
    hideDone = v;
    _p.setBool('hideDone', v);
    notifyListeners();
  }

  void _saveTasks() {
    _p.setString('tasks', jsonEncode(tasks.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  // --------------------------------------------------------------- stats
  DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

  List<StudySession> sessionsOn(DateTime day) =>
      sessions.where((s) => _d(s.start) == _d(day)).toList()
        ..sort((a, b) => a.start.compareTo(b.start));

  Duration totalOn(DateTime day) =>
      sessionsOn(day).fold(Duration.zero, (a, s) => a + s.duration);

  Duration get weekTotal {
    var sum = Duration.zero;
    for (var i = 0; i < 7; i++) {
      sum += totalOn(DateTime.now().subtract(Duration(days: i)));
    }
    return sum;
  }

  Duration get allTime =>
      sessions.fold(Duration.zero, (a, s) => a + s.duration);

  Duration totalForTopic(String id) => sessions
      .where((s) => s.topicId == id)
      .fold(Duration.zero, (a, s) => a + s.duration);

  int get streak {
    var n = 0;
    var day = DateTime.now();
    if (totalOn(day) == Duration.zero) {
      day = day.subtract(const Duration(days: 1));
    }
    while (totalOn(day) > Duration.zero) {
      n++;
      day = day.subtract(const Duration(days: 1));
    }
    return n;
  }

  String topicName(String id) {
    for (final t in topics) {
      if (t.id == id) return t.title;
    }
    return 'General';
  }
}