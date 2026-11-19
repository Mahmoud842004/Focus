class Topic {
  final String id;
  String title;
  String phase;
  int status; // 0 = not started, 1 = in progress, 2 = done

  Topic({
    required this.id,
    required this.title,
    this.phase = '',
    this.status = 0,
  });

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'phase': phase, 'status': status};

  factory Topic.fromJson(Map<String, dynamic> j) => Topic(
        id: j['id'],
        title: j['title'],
        phase: j['phase'] ?? '',
        status: j['status'] ?? 0,
      );
}

class StudySession {
  final String id;
  final String topicId;
  final DateTime start;
  final DateTime end;
  final bool completed;

  /// Seconds spent paused inside this session (not counted as study time).
  final int pausedSeconds;

  StudySession({
    required this.id,
    required this.topicId,
    required this.start,
    required this.end,
    this.completed = true,
    this.pausedSeconds = 0,
  });

  /// Net study time = (end - start) minus the time spent paused.
  Duration get duration {
    final d = end.difference(start) - Duration(seconds: pausedSeconds);
    return d.isNegative ? Duration.zero : d;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'topicId': topicId,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'completed': completed,
        'pausedSeconds': pausedSeconds,
      };

  factory StudySession.fromJson(Map<String, dynamic> j) => StudySession(
        id: j['id'],
        topicId: j['topicId'],
        start: DateTime.parse(j['start']),
        end: DateTime.parse(j['end']),
        completed: j['completed'] ?? true,
        pausedSeconds: j['pausedSeconds'] ?? 0,
      );
}

/// A to-do item that belongs to one calendar day.
class Task {
  final String id;
  String title;
  final String date; // yyyy-MM-dd
  bool done;

  Task({
    required this.id,
    required this.title,
    required this.date,
    this.done = false,
  });

  static String keyOf(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'date': date, 'done': done};

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'],
        title: j['title'],
        date: j['date'],
        done: j['done'] ?? false,
      );
}