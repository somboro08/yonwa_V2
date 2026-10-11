import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/experience.dart';

class AiAssistantException implements Exception {
  final String code;
  final String message;

  const AiAssistantException(this.code, this.message);

  @override
  String toString() => message;
}

/// Calls the authenticated Edge Function. Model credentials stay server-side.
class AiAssistantService {
  final SupabaseClient? _client;

  const AiAssistantService(this._client);

  Future<String> ask(
    String userMessage, {
    Experience? context,
    List<Map<String, String>>? history,
    List<Experience>? allExperiences,
    String? displayName,
    bool isArtisan = false,
  }) async {
    final client = _client;
    if (client == null) {
      throw const AiAssistantException(
        'SUPABASE_NOT_CONFIGURED',
        'Le service Yonwa est indisponible : la configuration Supabase manque.',
      );
    }
    if (client.auth.currentSession == null) {
      throw const AiAssistantException(
        'AUTH_REQUIRED',
        'Connecte-toi à Yonwa pour discuter avec Griot.',
      );
    }

    final catalog = (allExperiences ?? const <Experience>[])
        .map((experience) => {
              'id': experience.id,
              'title': experience.title,
              'city': experience.city,
              'category': experience.category,
              'guideName': experience.guideName,
              'duration': experience.duration,
              'priceFcfa': experience.priceFcfa,
              'tagline': experience.tagline,
              'description': experience.description,
            })
        .toList();
    final contextText = context == null
        ? ''
        : '${context.title} à ${context.city}, guidé par ${context.guideName}. '
            'Durée : ${context.duration}. Tarif : ${context.priceFcfa} FCFA. '
            '${context.description}';

    try {
      final response = await client.functions.invoke(
        'grio_agent',
        body: {
          'message': userMessage,
          'context': contextText,
          'catalog': catalog,
          'history': (history ?? const <Map<String, String>>[]).take(12).toList(),
          'user': {
            'displayName': displayName ?? 'Voyageur',
            'isArtisan': isArtisan,
          },
        },
      );
      if (response.status >= 200 && response.status < 300 && response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final message = data['message'];
        if (message is String && message.trim().isNotEmpty) return jsonEncode(data);
        throw const AiAssistantException(
          'AI_EMPTY_RESPONSE',
          'Griot a terminé sans produire de réponse. Réessaie avec une autre formulation.',
        );
      }
      throw AiAssistantException(
        'AI_HTTP_${response.status}',
        'Le serveur IA a répondu avec le statut ${response.status}. Réessaie dans un instant.',
      );
    } on FunctionException catch (error) {
      throw _toAssistantException(error);
    } on AiAssistantException {
      rethrow;
    } catch (error) {
      final details = error.toString().toLowerCase();
      if (details.contains('socket') || details.contains('network') || details.contains('host lookup')) {
        throw const AiAssistantException(
          'NETWORK_ERROR',
          'Connexion internet indisponible. Vérifie ton réseau puis réessaie.',
        );
      }
      throw AiAssistantException(
        'AI_CONNECTION_ERROR',
        'Impossible de joindre le service IA (${error.runtimeType}). Réessaie dans un instant.',
      );
    }
  }

  AiAssistantException _toAssistantException(FunctionException error) {
    final details = error.details;
    Map<String, dynamic>? payload;
    if (details is Map) {
      payload = Map<String, dynamic>.from(details);
    } else if (details is String) {
      try {
        final decoded = jsonDecode(details);
        if (decoded is Map) payload = Map<String, dynamic>.from(decoded);
      } catch (_) {
        // The edge runtime may return plain text instead of JSON.
      }
    }

    final code = payload?['code']?.toString() ?? 'AI_HTTP_${error.status}';
    final serverMessage = payload?['error']?.toString();
    final message = switch (code) {
      'AUTH_REQUIRED' || 'AUTH_INVALID' => 'Ta session a expiré. Reconnecte-toi puis réessaie.',
      'AI_CONFIG_MISSING' => 'Griot n’est pas configuré : ajoute GEMINI_API_KEY ou MISTRAL_API_KEY aux secrets Supabase.',
      'AI_INVALID_API_KEY' => 'La clé API Gemini/Mistral est invalide ou n’a pas les droits nécessaires. Vérifie les secrets Supabase.',
      'AI_QUOTA_EXCEEDED' => 'Le quota du fournisseur IA est atteint. Vérifie la facturation et les limites de Gemini ou Mistral.',
      'AI_MODEL_UNAVAILABLE' => 'Le modèle IA configuré est indisponible. Vérifie son nom et son accès pour cette clé.',
      'AI_PROVIDER_UNAVAILABLE' => 'Gemini et Mistral sont momentanément indisponibles. Réessaie plus tard.',
      'AI_EMPTY_RESPONSE' => 'Le modèle IA a renvoyé une réponse vide. Réessaie avec une autre formulation.',
      'AI_PROVIDER_REQUEST_REJECTED' => 'Griot n’a pas pu traiter la demande. Réessaie dans un instant.',
      'AI_REQUEST_INVALID' => 'La demande est invalide. Vérifie ton message puis réessaie.',
      'SUPABASE_NOT_CONFIGURED' => 'Le service Yonwa est indisponible : la configuration Supabase manque.',
      _ when error.status == 404 => 'La fonction Griot est introuvable. Déploie la fonction Supabase « grio_agent ».',
      _ when error.status == 401 || error.status == 403 => 'Accès refusé au service Griot. Reconnecte-toi et vérifie la configuration de la fonction Supabase.',
      _ => serverMessage != null && serverMessage.isNotEmpty
          ? serverMessage
          : 'Erreur du service Griot (HTTP ${error.status}). Réessaie dans un instant.',
    };
    return AiAssistantException(code, message);
  }
}
