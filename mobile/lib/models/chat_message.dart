import 'package:equatable/equatable.dart';

enum ChatRole { user, assistant }

/// Persisté dans Supabase si connecté, sinon en local — effacé à la déconnexion.
class ChatMessage extends Equatable {
  final String id;
  final ChatRole role;
  final String content;
  final DateTime timestamp;
  final String? experienceId;

  const ChatMessage({required this.id, required this.role, required this.content, required this.timestamp, this.experienceId});

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.name,
        'content': content,
        'timestamp': timestamp.toIso8601String(),
        'experience_id': experienceId,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      role: json['role'] == 'user' ? ChatRole.user : ChatRole.assistant,
      content: json['content'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      experienceId: json['experience_id'] as String?,
    );
  }

  @override
  List<Object?> get props => [id, role, content, timestamp];
}
