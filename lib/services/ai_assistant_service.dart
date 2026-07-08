import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/experience.dart';

/// Appelle Mistral AI ou Gemini pour l'assistant. Contexte de l'expérience courante
/// injecté pour des réponses précises (durée, tarif, ce qui est inclus).
class AiAssistantService {
  static const _mistralEndpoint = 'https://api.mistral.ai/v1/chat/completions';
  static const _geminiEndpoint = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent';

  Future<String> ask(String userMessage, {Experience? context, List<Map<String, String>>? history}) async {
    final mistralKey = dotenv.env['MISTRAL_API_KEY'] ?? '';
    final geminiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

    final systemContext = context != null
        ? "Tu es l'assistant de la plateforme d'expériences culturelles béninoises. "
            "L'utilisateur regarde actuellement : ${context.title} à ${context.city}, "
            "guidé par ${context.guideName}. Durée : ${context.duration}. "
            "Tarif : ${context.priceFcfa} FCFA. Description : ${context.description}. "
            "Réponds en français, de façon chaleureuse et concise, et donne envie de réserver."
        : "Tu es l'assistant de la plateforme d'expériences culturelles béninoises. "
            "Aide l'utilisateur à trouver une expérience adaptée à ce qu'il cherche. Réponds en français, brièvement.";

    // 1. Tenter avec Mistral AI si la clé est disponible
    if (mistralKey.isNotEmpty) {
      try {
        final messages = <Map<String, String>>[
          {'role': 'system', 'content': systemContext},
        ];
        
        if (history != null) {
          messages.addAll(history);
        }
        
        messages.add({'role': 'user', 'content': userMessage});

        final response = await http.post(
          Uri.parse(_mistralEndpoint),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $mistralKey',
          },
          body: jsonEncode({
            'model': 'open-mistral-7b',
            'messages': messages,
            'max_tokens': 250,
          }),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          final text = data['choices']?[0]?['message']?['content'] as String?;
          if (text != null && text.trim().isNotEmpty) {
            return text.trim();
          }
        }
      } catch (_) {
        // Fallback en cas d'erreur
      }
    }

    // 2. Tenter avec Gemini si Mistral a échoué ou n'était pas configuré
    if (geminiKey.isNotEmpty) {
      try {
        final response = await http.post(
          Uri.parse('$_geminiEndpoint?key=$geminiKey'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': '$systemContext\n\nQuestion de l\'utilisateur : $userMessage'}
                ]
              }
            ]
          }),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'] as String?;
          if (text != null && text.trim().isNotEmpty) {
            return text.trim();
          }
        }
      } catch (_) {}
    }

    return _fallbackAnswer(userMessage, context);
  }

  String _fallbackAnswer(String userMessage, Experience? context) {
    if (context != null) {
      return "Je n'ai pas pu joindre le service IA à l'instant, mais voici ce que je sais : "
          "${context.title} dure ${context.duration} et coûte ${context.priceFcfa} FCFA, "
          "à ${context.city} avec ${context.guideName}.";
    }
    return "Je n'ai pas pu joindre le service IA à l'instant. Réessaie dans un moment.";
  }
}
