
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:informatik_projekt/services/api_service_base.dart';
import 'package:informatik_projekt/services/exceptions/api_exception.dart';

import '../../models/goal.dart';
import '../../models/goal_contribution.dart';

mixin GoalService on ApiServiceBase {
  /// Bucht das gesammelte Geld eines erreichten Ziels auf das Familienkonto.
  Future<void> collectGoal(String goalId) async {
    final response = await post('/goals/$goalId/collect', ok: null);
    if (!ApiServiceBase.okOrCreated.contains(response.statusCode)) {
      throw ApiException(errorMessage(response), response.statusCode);
    }
  }

  Future<Goal> createGoal({
    required String familyId,
    required String name,
    required int targetCents,
    DateTime? deadline,
    List<String> participantIds = const [],
  }) async {
    final response = await post(
      '/goals',
      body: {
        'familyId': familyId,
        'goalName': name,
        'targetCents': targetCents,
        if (deadline != null)
          'deadline': deadline.toIso8601String().substring(0, 10),
        'participantIds': participantIds,
      },
      ok: ApiServiceBase.okOrCreated,
      error: 'Fehler beim Erstellen des Ziels',
    );
    return Goal.fromJson(jsonMap(response));
  }

  Future<List<GoalContribution>> getContributionsForGoal(String goalId) async {
    final response = await get(
      '/goal-contributions/goal/$goalId',
      error: 'Fehler beim Laden der Einzahlungen',
    );
    return jsonList(
      response,
      'contribution',
      lenient: true,
    ).map(GoalContribution.fromJson).toList();
  }

  Future<GoalContribution> createGoalContribution({
    required String goalId,
    required int amountCents,
  }) async {
    final response = await post(
      '/goal-contributions',
      body: {'goalId': goalId, 'amountCents': amountCents},
      ok: null,
    );
    if (ApiServiceBase.okOrCreated.contains(response.statusCode)) {
      return GoalContribution.fromJson(jsonMap(response));
    }
    throw ApiException(errorMessage(response), response.statusCode);
  }

  String errorMessage(http.Response response) {
    final message = serverMessage(response);
    if (message != null) return message;

    return switch (response.statusCode) {
      HttpStatus.badRequest => 'Ungültiger Betrag oder nicht genügend Guthaben.',
      HttpStatus.forbidden => 'Du darfst in dieses Ziel nicht einzahlen.',
      HttpStatus.notFound => 'Ziel oder Konto wurde nicht gefunden.',
      >= HttpStatus.internalServerError => 'Serverfehler. Bitte versuche es später erneut.',
      _ => 'Einzahlung fehlgeschlagen (Status: ${response.statusCode}).',
    };
  }
}
