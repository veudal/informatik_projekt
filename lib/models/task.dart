import '../utils/format.dart';

/// Wie oft eine Aufgabe wiederholt wird.
enum TaskRepeat { once, weekly, monthly }

extension TaskRepeatLabel on TaskRepeat {
  String get label => switch (this) {
    TaskRepeat.once => 'Einmalig',
    TaskRepeat.weekly => 'Wöchentlich',
    TaskRepeat.monthly => 'Monatlich',
  };

  /// Wert im Backend; null = einmalig.
  String? get json => this == TaskRepeat.once ? null : name;

  static TaskRepeat fromJson(Object? value) => TaskRepeat.values.firstWhere(
    (r) => r.name == value,
    orElse: () => TaskRepeat.once,
  );
}

/// Ablauf: offen -> angenommen -> wartet auf Bestätigung -> erledigt.
/// Nach der Deadline (ohne Erledigung) gilt sie als abgelaufen.
enum TaskStatus { open, accepted, waitingForReview, done }

/// Der Filter oben in der Aufgabenliste.
enum TaskFilter { open, accepted, expired }

class Task {
  final String id;
  final String title;
  final String? description;

  /// Wer die Aufgabe erstellt hat; bei neuen setzt das der Server.
  final String? createdBy;

  /// Null = für jeden offen.
  final String? assigneeId;

  final int rewardCents;
  final TaskRepeat repeat;

  /// Tag der Deadline; die Uhrzeit zählt nur, wenn [hasTime] gesetzt ist.
  final DateTime deadline;
  final bool hasTime;

  final TaskStatus status;

  /// Abgelaufene Aufgabe, die per Wisch beendet wurde.
  final bool archived;

  /// Wann die Aufgabe bestätigt oder beendet wurde.
  final DateTime? completedAt;

  /// Kommentar der Eltern, wenn sie die Aufgabe zuletzt zurückgegeben haben.
  final String? returnComment;

  const Task({
    required this.id,
    required this.title,
    this.description,
    this.createdBy,
    this.assigneeId,
    required this.rewardCents,
    this.repeat = TaskRepeat.once,
    required this.deadline,
    this.hasTime = false,
    this.status = TaskStatus.open,
    this.archived = false,
    this.completedAt,
    this.returnComment,
  });

  /// Ende der Deadline: mit Uhrzeit genau dann, sonst Ende des Tages.
  DateTime get dueAt => hasTime
      ? deadline
      : DateTime(deadline.year, deadline.month, deadline.day, 23, 59, 59);

  /// Abgeschlossen: bestätigt oder nach Ablauf beendet.
  bool get isFinished => status == TaskStatus.done || archived;

  bool isExpired(DateTime now) =>
      status != TaskStatus.done && now.isAfter(dueAt);

  /// Noch von niemandem übernommen und nicht abgelaufen oder beendet.
  bool canAccept(DateTime now) => filter(now) == TaskFilter.open;

  /// Angenommen und noch nicht gemeldet, abgelaufen oder beendet.
  bool canMarkDone(DateTime now) =>
      status == TaskStatus.accepted && filter(now) == TaskFilter.accepted;

  /// In welchem Filter die Aufgabe erscheint. Direkt zugewiesene Aufgaben
  /// stehen immer unter "angenommen".
  TaskFilter filter(DateTime now) {
    if (isFinished || isExpired(now)) return TaskFilter.expired;
    if (status == TaskStatus.open) return TaskFilter.open;
    return TaskFilter.accepted;
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.parse(json['createdAt'].toString()).toLocal();
    final dueDate = json['dueDate']?.toString();
    final dueTime = dueDate == null ? null : json['dueTime']?.toString();
    final assigneeId = json['assignedTo']?.toString();
    final completedAt = json['completedAt']?.toString();
    return Task(
      id: json['id'].toString(),
      title: json['title'].toString(),
      description: json['description']?.toString(),
      createdBy: json['createdBy']?.toString(),
      assigneeId: assigneeId,
      rewardCents: (json['rewardCents'] as num).toInt(),
      repeat: TaskRepeatLabel.fromJson(json['recurrence']),
      // Aufgaben ohne Deadline legt die App nicht an; notfalls zählt der
      // Tag der Erstellung.
      deadline: dueDate == null
          ? DateTime(createdAt.year, createdAt.month, createdAt.day)
          : DateTime.parse(dueTime == null ? dueDate : '${dueDate}T$dueTime'),
      hasTime: dueTime != null,
      status: switch (json['status']) {
        'approved' => TaskStatus.done,
        'done' => TaskStatus.waitingForReview,
        _ => assigneeId == null ? TaskStatus.open : TaskStatus.accepted,
      },
      archived: json['archived'] == true,
      completedAt: completedAt == null
          ? null
          : DateTime.parse(completedAt).toLocal(),
      returnComment: json['returnComment']?.toString(),
    );
  }

  /// Status und Familie bestimmt der Server selbst.
  Map<String, dynamic> toJson() {
    final d = deadline;
    return {
      'title': title,
      'description': description,
      'assignedTo': assigneeId,
      'rewardCents': rewardCents,
      'dueDate': '${d.year}-${twoDigits(d.month)}-${twoDigits(d.day)}',
      'dueTime': hasTime
          ? '${twoDigits(d.hour)}:${twoDigits(d.minute)}:00'
          : null,
      'recurrence': repeat.json,
      'returnComment': returnComment,
    };
  }

  Task copyWith({TaskStatus? status, bool? archived, DateTime? completedAt}) {
    return Task(
      id: id,
      title: title,
      description: description,
      createdBy: createdBy,
      assigneeId: assigneeId,
      rewardCents: rewardCents,
      repeat: repeat,
      deadline: deadline,
      hasTime: hasTime,
      status: status ?? this.status,
      archived: archived ?? this.archived,
      completedAt: completedAt ?? this.completedAt,
      returnComment: returnComment,
    );
  }
}

/// Gespeicherte Vorlage (Favorit), aus der neue Aufgaben entstehen.
class TaskTemplate {
  final String id;
  final String title;
  final String? description;
  final int rewardCents;
  final TaskRepeat repeat;

  const TaskTemplate({
    required this.id,
    required this.title,
    this.description,
    required this.rewardCents,
    this.repeat = TaskRepeat.once,
  });

  factory TaskTemplate.fromJson(Map<String, dynamic> json) => TaskTemplate(
    id: json['id'].toString(),
    title: json['title'].toString(),
    description: json['description']?.toString(),
    rewardCents: (json['rewardCents'] as num).toInt(),
    repeat: TaskRepeatLabel.fromJson(json['recurrence']),
  );
}
