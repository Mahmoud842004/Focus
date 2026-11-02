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

  StudySession({
    required this.id,
    required this.topicId,
    required this.start,
    required this.end,
    this.completed = true,
  });

  Duration get duration => end.difference(start);

  Map<String, dynamic> toJson() => {
        'id': id,
        'topicId': topicId,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'completed': completed,
      };

  factory StudySession.fromJson(Map<String, dynamic> j) => StudySession(
        id: j['id'],
        topicId: j['topicId'],
        start: DateTime.parse(j['start']),
        end: DateTime.parse(j['end']),
        completed: j['completed'] ?? true,
      );
}