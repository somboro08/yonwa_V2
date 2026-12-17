import 'package:equatable/equatable.dart';

class MessageModel extends Equatable {
  final String id;
  final String conversationId;
  final String senderId;
  final String content;
  final DateTime createdAt;
  final String? receiverId;
  final bool isRead;
  final String? attachmentPath;
  final String? attachmentName;
  final String? attachmentMimeType;
  final String? attachmentUrl;
  final Map<String, dynamic>? attachmentMetadata;

  const MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.content,
    required this.createdAt,
    this.receiverId,
    this.isRead = false,
    this.attachmentPath,
    this.attachmentName,
    this.attachmentMimeType,
    this.attachmentUrl,
    this.attachmentMetadata,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      senderId: json['sender_id'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      receiverId: json['receiver_id'] as String?,
      isRead: json['read'] as bool? ?? false,
      attachmentPath: json['attachment_path'] as String?,
      attachmentName: json['attachment_name'] as String?,
      attachmentMimeType: json['attachment_mime_type'] as String?,
      attachmentUrl: json['attachment_url'] as String?,
      attachmentMetadata: json['attachment_metadata'] is Map
          ? Map<String, dynamic>.from(json['attachment_metadata'] as Map)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'conversation_id': conversationId,
        'sender_id': senderId,
        'content': content,
        'created_at': createdAt.toIso8601String(),
        'receiver_id': receiverId,
        'read': isRead,
        'attachment_path': attachmentPath,
        'attachment_name': attachmentName,
        'attachment_mime_type': attachmentMimeType,
        'attachment_url': attachmentUrl,
        'attachment_metadata': attachmentMetadata,
      };

  @override
  List<Object?> get props => [id, content, createdAt, isRead, attachmentPath, attachmentMetadata];
}
