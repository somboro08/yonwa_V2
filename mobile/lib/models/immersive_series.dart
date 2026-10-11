import 'package:equatable/equatable.dart';

class ImmersiveCommentReply extends Equatable {
  final String id;
  final String userName;
  final String? userAvatar;
  final String text;
  final int likesCount;
  final bool isLiked;
  final DateTime createdAt;

  const ImmersiveCommentReply({
    required this.id,
    required this.userName,
    this.userAvatar,
    required this.text,
    this.likesCount = 0,
    this.isLiked = false,
    required this.createdAt,
  });

  ImmersiveCommentReply copyWith({
    int? likesCount,
    bool? isLiked,
  }) {
    return ImmersiveCommentReply(
      id: id,
      userName: userName,
      userAvatar: userAvatar,
      text: text,
      likesCount: likesCount ?? this.likesCount,
      isLiked: isLiked ?? this.isLiked,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, userName, text, likesCount, isLiked, createdAt];
}

class ImmersiveComment extends Equatable {
  final String id;
  final String userName;
  final String? userAvatar;
  final String text;
  final int likesCount;
  final bool isLiked;
  final List<ImmersiveCommentReply> replies;
  final DateTime createdAt;

  const ImmersiveComment({
    required this.id,
    required this.userName,
    this.userAvatar,
    required this.text,
    this.likesCount = 0,
    this.isLiked = false,
    this.replies = const [],
    required this.createdAt,
  });

  ImmersiveComment copyWith({
    int? likesCount,
    bool? isLiked,
    List<ImmersiveCommentReply>? replies,
  }) {
    return ImmersiveComment(
      id: id,
      userName: userName,
      userAvatar: userAvatar,
      text: text,
      likesCount: likesCount ?? this.likesCount,
      isLiked: isLiked ?? this.isLiked,
      replies: replies ?? this.replies,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, userName, text, likesCount, isLiked, replies, createdAt];
}

class ImmersiveSeriesItem extends Equatable {
  final String id;
  final String title;
  final String description;
  final String artisanName;
  final String artisanId;
  final String? artisanAvatar;
  final String mediaUrl;
  final String mediaType; // 'video' or 'image'
  final String? duration; // ex: '0:45'
  final String? thumbnailUrl;
  final int viewsCount;
  final int savedCount;
  final String? experienceId;
  final String city;
  final String category;
  final int likesCount;
  final int commentsCount;
  final bool isLiked;
  final bool isSaved;
  final bool allowDownload;
  final List<ImmersiveComment> comments;
  final DateTime createdAt;

  const ImmersiveSeriesItem({
    required this.id,
    required this.title,
    required this.description,
    required this.artisanName,
    this.artisanId = 'artisan_default',
    this.artisanAvatar,
    required this.mediaUrl,
    this.mediaType = 'video',
    this.duration = '0:45',
    this.thumbnailUrl,
    this.viewsCount = 1250,
    this.savedCount = 0,
    this.experienceId,
    required this.city,
    required this.category,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.isLiked = false,
    this.isSaved = false,
    this.allowDownload = true,
    this.comments = const [],
    required this.createdAt,
  });

  bool get isVideo => mediaType == 'video';
  bool get isImage => mediaType == 'image';

  ImmersiveSeriesItem copyWith({
    String? title,
    String? description,
    String? artisanName,
    String? artisanId,
    String? artisanAvatar,
    String? mediaUrl,
    String? mediaType,
    String? duration,
    String? thumbnailUrl,
    int? viewsCount,
    int? savedCount,
    int? likesCount,
    int? commentsCount,
    bool? isLiked,
    bool? isSaved,
    bool? allowDownload,
    List<ImmersiveComment>? comments,
  }) {
    return ImmersiveSeriesItem(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      artisanName: artisanName ?? this.artisanName,
      artisanId: artisanId ?? this.artisanId,
      artisanAvatar: artisanAvatar ?? this.artisanAvatar,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      duration: duration ?? this.duration,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      viewsCount: viewsCount ?? this.viewsCount,
      savedCount: savedCount ?? this.savedCount,
      experienceId: experienceId,
      city: city,
      category: category,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      isLiked: isLiked ?? this.isLiked,
      isSaved: isSaved ?? this.isSaved,
      allowDownload: allowDownload ?? this.allowDownload,
      comments: comments ?? this.comments,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        title,
        mediaUrl,
        thumbnailUrl,
        mediaType,
        viewsCount,
        savedCount,
        likesCount,
        commentsCount,
        isLiked,
        isSaved,
        allowDownload,
        comments,
      ];
}
