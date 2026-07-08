import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import '../providers/voice_chat_provider.dart';

class VoiceChatSheet extends ConsumerStatefulWidget {
  final Experience? experienceContext;
  const VoiceChatSheet({super.key, this.experienceContext});

  @override
  ConsumerState<VoiceChatSheet> createState() => _VoiceChatSheetState();
}

class _VoiceChatSheetState extends ConsumerState<VoiceChatSheet> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    ref.read(voiceChatProvider.notifier).setContext(widget.experienceContext);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _toggleRecording() {
    final state = ref.read(voiceChatProvider);
    final notifier = ref.read(voiceChatProvider.notifier);

    switch (state.status) {
      case VoiceChatStatus.idle:
        notifier.startRecording();
        _pulseController.repeat(reverse: true);
      case VoiceChatStatus.recording:
        _pulseController.stop();
        notifier.stopRecordingAndRespond();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final voiceState = ref.watch(voiceChatProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: voiceState.status == VoiceChatStatus.recording
                            ? Colors.red
                            : AppColors.accentBlue,
                        shape: BoxShape.circle,
                      ),
                      child: HugeIcon(
                        icon: voiceState.status == VoiceChatStatus.recording
                            ? HugeIcons.strokeRoundedMic01
                            : HugeIcons.strokeRoundedMic01,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Assistant Vocal Yonva',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                          Text(
                            _statusText(voiceState.status),
                            style: TextStyle(fontSize: 11.5, color: inkSoft),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              if (voiceState.error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const HugeIcon(
                          icon: HugeIcons.strokeRoundedAlert02,
                          color: AppColors.danger,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            voiceState.error!,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => ref.read(voiceChatProvider.notifier).clearError(),
                          child: const HugeIcon(
                            icon: HugeIcons.strokeRoundedRemove01,
                            color: AppColors.danger,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 16),

              if (voiceState.messages.isEmpty && voiceState.status == VoiceChatStatus.idle)
                Expanded(
                  child: _EmptyVoiceState(
                    ink: ink,
                    inkSoft: inkSoft,
                    isDark: isDark,
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: voiceState.messages.length + (voiceState.status == VoiceChatStatus.responding ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i == voiceState.messages.length) {
                        return const _TypingBubble();
                      }
                      final msg = voiceState.messages[i];
                      final isUser = msg.role.name == 'user';
                      return _VoiceBubble(
                        message: msg.content,
                        isUser: isUser,
                        isDark: isDark,
                        ink: ink,
                        inkSoft: inkSoft,
                        onSpeak: isUser ? null : () => ref.read(voiceChatProvider.notifier).speakLastResponse(),
                      );
                    },
                  ),
                ),

              if (voiceState.interimTranscript.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Text(
                    voiceState.interimTranscript,
                    style: TextStyle(
                      fontSize: 13,
                      color: inkSoft,
                      fontStyle: FontStyle.italic,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),

              if (voiceState.status == VoiceChatStatus.transcribing)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Transcription en cours...',
                    style: TextStyle(fontSize: 12, color: inkSoft),
                  ),
                ),

              if (voiceState.status == VoiceChatStatus.speaking)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const HugeIcon(
                        icon: HugeIcons.strokeRoundedPlay,
                        color: AppColors.accentBlue,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Réponse vocale en cours...',
                        style: TextStyle(fontSize: 12, color: AppColors.accentBlue),
                      ),
                    ],
                  ),
                ),

              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  10,
                  16,
                  MediaQuery.of(context).viewInsets.bottom + 16,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                voiceState.status == VoiceChatStatus.recording
                                    ? 'Appuyez sur le micro pour arrêter...'
                                    : voiceState.status == VoiceChatStatus.idle
                                        ? 'Appuyez sur le micro pour parler'
                                        : 'Patientez...',
                                style: TextStyle(
                                  color: inkSoft,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            if (voiceState.status == VoiceChatStatus.recording)
                              AnimatedBuilder(
                                animation: _pulseController,
                                builder: (context, _) {
                                  return Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: Colors.red.withValues(alpha: 0.5 + _pulseController.value * 0.5),
                                      shape: BoxShape.circle,
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: voiceState.status == VoiceChatStatus.idle ||
                              voiceState.status == VoiceChatStatus.recording
                          ? _toggleRecording
                          : null,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: voiceState.status == VoiceChatStatus.recording
                              ? Colors.red
                              : AppColors.accentBlue,
                          shape: BoxShape.circle,
                          boxShadow: voiceState.status == VoiceChatStatus.recording
                              ? [
                                  BoxShadow(
                                    color: Colors.red.withValues(alpha: 0.4),
                                    blurRadius: 12,
                                    spreadRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                        child: HugeIcon(
                          icon: voiceState.status == VoiceChatStatus.recording
                              ? HugeIcons.strokeRoundedRemove01
                              : HugeIcons.strokeRoundedMic01,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _statusText(VoiceChatStatus status) {
    switch (status) {
      case VoiceChatStatus.idle:
        return 'Appuyez sur le micro pour parler';
      case VoiceChatStatus.recording:
        return 'Enregistrement en cours...';
      case VoiceChatStatus.transcribing:
        return 'Transcription...';
      case VoiceChatStatus.responding:
        return "L'assistant réfléchit...";
      case VoiceChatStatus.speaking:
        return 'Réponse vocale...';
    }
  }
}

class _VoiceBubble extends StatelessWidget {
  final String message;
  final bool isUser;
  final bool isDark;
  final Color ink;
  final Color inkSoft;
  final VoidCallback? onSpeak;

  const _VoiceBubble({
    required this.message,
    required this.isUser,
    required this.isDark,
    required this.ink,
    required this.inkSoft,
    this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser)
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: AppColors.accentBlue,
                shape: BoxShape.circle,
              ),
              child: const HugeIcon(
                icon: HugeIcons.strokeRoundedMic01,
                color: Colors.white,
                size: 14,
              ),
            ),
          if (!isUser) const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isUser
                    ? AppColors.accentBlue
                    : (isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: isUser ? const Radius.circular(18) : Radius.zero,
                  bottomRight: isUser ? Radius.zero : const Radius.circular(18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 14,
                      color: isUser ? Colors.white : ink,
                      height: 1.4,
                    ),
                  ),
                  if (!isUser && onSpeak != null) ...[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: onSpeak,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedPlay,
                            color: AppColors.accentBlue,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Écouter',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.accentBlue,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (isUser) const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: AppColors.accentBlue,
              shape: BoxShape.circle,
            ),
            child: const HugeIcon(
              icon: HugeIcons.strokeRoundedMic01,
              color: Colors.white,
              size: 14,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.darkSurfaceRaised
                  : AppColors.lightSurfaceRaised,
              borderRadius: BorderRadius.circular(18),
            ),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (i) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _Dot(
                        delay: i * 0.15,
                        controller: _controller,
                      ),
                    );
                  }),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final double delay;
  final AnimationController controller;
  const _Dot({required this.delay, required this.controller});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final value = ((controller.value - delay) % 1.0).clamp(0.0, 1.0);
        final size = value < 0.5 ? 6.0 + value * 6 : 6.0 + (1.0 - value) * 6;
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft,
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }
}

class _EmptyVoiceState extends StatelessWidget {
  final Color ink;
  final Color inkSoft;
  final bool isDark;

  const _EmptyVoiceState({
    required this.ink,
    required this.inkSoft,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.accentBlue.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const HugeIcon(
              icon: HugeIcons.strokeRoundedMic01,
              color: AppColors.accentBlue,
              size: 36,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Assistant Vocal Yonva',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Appuyez sur le micro ci-dessous pour poser votre question à voix haute.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: inkSoft, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
