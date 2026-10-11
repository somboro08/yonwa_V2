import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import '../core/constants/app_colors.dart';
import '../models/conversation.dart';
import '../providers/messaging_provider.dart';
import '../providers/auth_provider.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final Conversation conversation;
  const ChatScreen({super.key, required this.conversation});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;
  bool _markingRead = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() => setState(() {});

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    _controller.clear();
    setState(() => _sending = true);
    try {
      await ref.read(sendMessageProvider(widget.conversation.id)).send(text);
      _scrollToBottom();
    } catch (_) {
      if (mounted) {
        _controller.text = text;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message non envoyé. Vérifie ta connexion et réessaie.')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAndSendImage() async {
    if (_sending) return;
    final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1800);
    if (image == null || !mounted) return;
    setState(() => _sending = true);
    try {
      await ref.read(sendMessageProvider(widget.conversation.id)).sendImage(image);
      _scrollToBottom();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Photo non envoyée. Vérifie ta connexion et réessaie.')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final soft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final userId = ref.watch(authProvider).user?.id;
    final isParticipantOne = widget.conversation.participantOneId == userId;
    final otherName = isParticipantOne
        ? (widget.conversation.participantTwoName ?? 'Artisan')
        : (widget.conversation.participantOneName ?? 'Voyageur');
    final otherAvatar = isParticipantOne
        ? widget.conversation.participantTwoAvatar
        : widget.conversation.participantOneAvatar;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.accentBlue.withOpacity(.12),
            backgroundImage: otherAvatar == null || otherAvatar.isEmpty ? null : NetworkImage(otherAvatar),
            child: otherAvatar == null || otherAvatar.isEmpty
                ? Text(otherName.isEmpty ? '?' : otherName[0].toUpperCase(), style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700, fontSize: 14))
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(otherName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            Text(widget.conversation.experienceTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: soft, fontWeight: FontWeight.w400)),
          ])),
        ]),
      ),
      body: Column(children: [
        if (widget.conversation.experienceTitle.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            decoration: BoxDecoration(color: AppColors.accentBlue.withOpacity(.08), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.confirmation_number_outlined, color: AppColors.accentBlue, size: 16),
              const SizedBox(width: 8),
              Expanded(child: Text('À propos de ${widget.conversation.experienceTitle}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.accentBlue, fontSize: 12, fontWeight: FontWeight.w600))),
            ]),
          ),
        Expanded(
          child: ref.watch(messagesStreamProvider(widget.conversation.id)).when(
            data: (messages) {
              if (!_markingRead && userId != null && messages.any((m) => m.receiverId == userId && !m.isRead)) {
                _markingRead = true;
                Future.microtask(() async {
                  try { await ref.read(markMessagesReadProvider).call(widget.conversation.id); } catch (_) {}
                  _markingRead = false;
                });
              }
              if (messages.isEmpty) {
                return Center(child: Padding(padding: const EdgeInsets.all(32), child: Text('Dis bonjour à $otherName et commencez à organiser cette expérience.', textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 14, height: 1.45))));
              }
              _scrollToBottom();
              return ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final isMe = message.senderId == userId;
                  final showDate = index == 0 || !DateUtils.isSameDay(messages[index - 1].createdAt, message.createdAt);
                  final sameSenderNext = index < messages.length - 1 && messages[index + 1].senderId == message.senderId && DateUtils.isSameDay(messages[index + 1].createdAt, message.createdAt);
                  return Column(children: [
                    if (showDate) Padding(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      child: Row(children: [
                        Expanded(child: Divider(color: border)),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(_dateLabel(message.createdAt), style: TextStyle(color: soft, fontSize: 11, fontWeight: FontWeight.w600))),
                        Expanded(child: Divider(color: border)),
                      ]),
                    ),
                    Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: EdgeInsets.only(bottom: sameSenderNext ? 4 : 12),
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 7),
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76),
                        decoration: BoxDecoration(
                          color: isMe ? AppColors.accentBlue : surface,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft: Radius.circular(isMe ? 18 : (sameSenderNext ? 6 : 18)),
                            bottomRight: Radius.circular(isMe ? (sameSenderNext ? 6 : 18) : 18),
                          ),
                          boxShadow: isMe ? null : [BoxShadow(color: Colors.black.withOpacity(isDark ? .08 : .035), blurRadius: 8, offset: const Offset(0, 2))],
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          if (message.content.isNotEmpty) Align(alignment: Alignment.centerLeft, child: Text(message.content, style: TextStyle(color: isMe ? Colors.white : ink, fontSize: 14, height: 1.35))),
                          if (message.attachmentUrl != null) Padding(
                            padding: EdgeInsets.only(top: message.content.isEmpty ? 0 : 6),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(message.attachmentUrl!, width: 240, height: 180, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(width: 220, height: 80, alignment: Alignment.center, color: Colors.black12, child: const Text('Photo indisponible')),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(DateFormat('HH:mm', 'fr_FR').format(message.createdAt), style: TextStyle(color: isMe ? Colors.white.withOpacity(.72) : soft, fontSize: 10)),
                            if (isMe) ...[
                              const SizedBox(width: 4),
                              Icon(message.isRead ? Icons.done_all : Icons.done, size: 13, color: message.isRead ? const Color(0xFFB9E4FF) : Colors.white70),
                            ],
                          ]),
                        ]),
                      ),
                    ),
                  ]);
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Text('Impossible de charger les messages. Vérifie ta connexion.', textAlign: TextAlign.center, style: TextStyle(color: soft)))),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: surface, border: Border(top: BorderSide(color: border))),
          child: SafeArea(top: false, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            IconButton(onPressed: _sending ? null : _pickAndSendImage, tooltip: 'Joindre une photo', icon: const Icon(Icons.add_photo_alternate_outlined, color: AppColors.accentBlue)),
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Écrire un message…',
                  filled: true,
                  fillColor: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(23), borderSide: BorderSide.none),
                ),
                textInputAction: TextInputAction.newline,
              ),
            ),
            const SizedBox(width: 9),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: _controller.text.trim().isEmpty || _sending ? soft.withOpacity(.25) : AppColors.accentBlue, shape: BoxShape.circle),
              child: IconButton(
                onPressed: _controller.text.trim().isEmpty || _sending ? null : _send,
                icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 21),
              ),
            ),
          ])),
        ),
      ]),
    );
  }

  String _dateLabel(DateTime date) {
    if (DateUtils.isSameDay(date, DateTime.now())) return "Aujourd'hui";
    if (DateUtils.isSameDay(date, DateTime.now().subtract(const Duration(days: 1)))) return 'Hier';
    return DateFormat('d MMMM yyyy', 'fr_FR').format(date);
  }
}
