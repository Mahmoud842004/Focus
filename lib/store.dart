import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class AppStore extends ChangeNotifier {
  late SharedPreferences _p;

  List<Topic> topics = [];
  List<StudySession> sessions = [];
  bool dark = true;

  // Timer state
  int focusMinutes = 25;
  int breakMinutes = 5;
  bool isBreak = false;
  bool running = false;
  String? activeTopicId;
  DateTime? sessionStart;
  DateTime? targetEnd;
  Timer? _ticker;

  Duration get remaining =>
      targetEnd == null ? Duration.zero : targetEnd!.difference(DateTime.now());

  // ---------------------------------------------------------------- load
  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    dark = _p.getBool('dark') ?? true;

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

    // Restore a running timer after a page refresh
    final tm = _p.getString('timer');
    if (tm != null) {
      final m = jsonDecode(tm) as Map<String, dynamic>;
      sessionStart = DateTime.parse(m['start']);
      targetEnd = DateTime.parse(m['end']);
      isBreak = m['isBreak'] ?? false;
      activeTopicId = m['topicId'];
      running = true;
      if (remaining <= Duration.zero) {
        _finish(endAt: targetEnd!, completed: true);
      } else {
        _startTicker();
      }
    }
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

  // --------------------------------------------------------------- timer
  void setActive(String? id) {
    activeTopicId = id;
    notifyListeners();
  }

  void setPreset(int focus, int brk) {
    focusMinutes = focus;
    breakMinutes = brk;
    notifyListeners();
  }

  void skipBreak() {
    isBreak = false;
    notifyListeners();
  }

  void start() {
    final now = DateTime.now();
    sessionStart = now;
    targetEnd =
        now.add(Duration(minutes: isBreak ? breakMinutes : focusMinutes));
    running = true;
    _p.setString(
      'timer',
      jsonEncode({
        'start': sessionStart!.toIso8601String(),
        'end': targetEnd!.toIso8601String(),
        'isBreak': isBreak,
        'topicId': activeTopicId,
      }),
    );
    _startTicker();
    notifyListeners();
  }

  void stop() => _finish(endAt: DateTime.now(), completed: false);

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (remaining <= Duration.zero) {
        _finish(endAt: targetEnd ?? DateTime.now(), completed: true);
      } else {
        notifyListeners();
      }
    });
  }

  void _finish({required DateTime endAt, required bool completed}) {
    _ticker?.cancel();
    if (sessionStart != null && !isBreak) {
      // Sessions shorter than one minute are ignored
      if (endAt.difference(sessionStart!).inSeconds >= 60) {
        sessions.add(StudySession(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          topicId: activeTopicId ?? '',
          start: sessionStart!,
          end: endAt,
          completed: completed,
        ));
        _saveSessions();
      }
    }
    // After a finished focus block we move to the break, and vice versa
    isBreak = completed ? !isBreak : false;
    running = false;
    sessionStart = null;
    targetEnd = null;
    _p.remove('timer');
    notifyListeners();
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

  bool? get isDark => null;

  String topicName(String id) {
    for (final t in topics) {
      if (t.id == id) return t.title;
    }
    return 'General';
  }
}