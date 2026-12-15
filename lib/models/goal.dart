class Goal {
  final String id;
  final String familyId;
  final String? ownerId;
  final String name;
  final int targetCents;
  final int currentCents;
  final String status;

  /// Abschluss vom Backend: 'open', 'collected' (Geld abgeholt) oder
  /// 'refunded' (abgelaufen, zurückgezahlt). Unabhängig von [status] –
  /// den setzt die Datenbank beim Erreichen automatisch auf 'reached'.
  final String payoutStatus;
  final DateTime? deadline;
  final List<String> participantIds;
  final DateTime? createdAt;

  const Goal({
    required this.id,
    required this.familyId,
    required this.name,
    required this.targetCents,
    this.ownerId,
    this.currentCents = 0,
    this.status = 'active',
    this.payoutStatus = 'open',
    this.deadline,
    this.participantIds = const [],
    this.createdAt,
  });

  /// Fortschritt zwischen 0.0 und 1.0.
  double get progress {
    if (targetCents <= 0) return 0;
    return (currentCents / targetCents).clamp(0.0, 1.0);
  }

  /// Zielbetrag vollständig eingezahlt.
  bool get isReached => targetCents > 0 && currentCents >= targetCents;

  /// Einzahlungszeitraum vorbei (das Enddatum selbst zählt noch dazu).
  bool get isPastDeadline {
    final d = deadline;
    if (d == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.isAfter(DateTime(d.year, d.month, d.day));
  }

  /// Offen, erledigt oder abgelaufen.
  /// Erreichte Ziele sind immer erledigt: Nach Ablauf kann nicht mehr
  /// eingezahlt werden, ein erreichtes Ziel wurde also rechtzeitig erreicht.
  GoalState get state {
    if (isCollected) return GoalState.done;
    if (isRefunded) return GoalState.expired;
    if (isReached) return GoalState.done;
    if (isPastDeadline) return GoalState.expired;
    return GoalState.open;
  }

  /// Nur offene Ziele nehmen noch Einzahlungen an.
  bool get acceptsDeposits => state == GoalState.open;

  /// Gesammeltes Geld wurde auf das Familienkonto abgeholt.
  bool get isCollected => payoutStatus == 'collected';

  /// Ziel abgelaufen, Einzahlungen wurden an die Einzahler zurückgezahlt.
  bool get isRefunded => payoutStatus == 'refunded';

  /// Erreicht, aber das Geld liegt noch im Ziel.
  bool get canCollect => isReached && !isCollected && !isRefunded;

  factory Goal.fromJson(Map<String, dynamic> json) {
    final deadline = json['deadline'];
    final createdAt = json['createdAt'];
    final participants = json['participantIds'];
    return Goal(
      id: json['id']?.toString() ?? '',
      familyId: json['familyId']?.toString() ?? '',
      ownerId: json['ownerId']?.toString(),
      name: json['goalName']?.toString() ?? '',
      targetCents: (json['targetCents'] as num?)?.toInt() ?? 0,
      currentCents: (json['currentCents'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'active',
      payoutStatus: json['payoutStatus']?.toString() ?? 'open',
      deadline: deadline != null
          ? DateTime.tryParse(deadline.toString())
          : null,
      participantIds: participants is List
          ? participants.map((p) => p.toString()).toList()
          : const [],
      createdAt: createdAt != null
          ? DateTime.tryParse(createdAt.toString())
          : null,
    );
  }
}

enum GoalState { open, done, expired }
