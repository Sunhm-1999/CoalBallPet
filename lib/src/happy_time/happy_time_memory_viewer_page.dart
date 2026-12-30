import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/infrastructure_providers.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'happy_time_memory_models.dart';
import 'happy_time_messages.dart';
import 'happy_time_widgets.dart';
import 'happy_time_video_surface.dart';

/// 快乐时光内一条回忆的全屏查看页（本地图片/视频，旧成片也在这里播放）。
class HappyTimeMemoryViewerPage extends StatefulWidget {
  const HappyTimeMemoryViewerPage({
    required this.entry,
    required this.messages,
    this.initialMediaIndex = 0,
    super.key,
  });

  final HappyTimeTimelineEntry entry;
  final HappyTimeMessageCatalog messages;
  final int initialMediaIndex;

  @override
  State<HappyTimeMemoryViewerPage> createState() =>
      _HappyTimeMemoryViewerPageState();
}

class _HappyTimeMemoryViewerPageState extends State<HappyTimeMemoryViewerPage> {
  late final PageController _pageController;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.entry.media.isEmpty
        ? 0
        : widget.initialMediaIndex.clamp(0, widget.entry.media.length - 1);
    _pageController = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.entry.media;
    final messages = widget.messages;
    final author = widget.entry.isLegacy
        ? messages.legacyAuthorName
        : widget.entry.petName.trim().isEmpty
        ? messages.legacyAuthorName
        : widget.entry.petName.trim();
    return Scaffold(
      backgroundColor: MediaViewerColors.viewerBackground,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: media.isEmpty
                  ? _UnavailableVideo(messages: messages)
                  : media.length > 1
                  ? PageView.builder(
                      controller: _pageController,
                      itemCount: media.length,
                      onPageChanged: (value) => setState(() => _index = value),
                      itemBuilder: (context, index) =>
                          _ViewerPhoto(media: media[index]),
                    )
                  : media.first.kind == HappyTimeMemoryMediaKind.video
                  ? _ViewerVideo(media: media.first, messages: messages)
                  : _ViewerPhoto(media: media.first),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      MediaViewerColors.viewerScrimStart,
                      MediaViewerColors.viewerScrimEnd,
                    ],
                  ),
                ),
                child: SizedBox(
                  height: 64,
                  child: Row(
                    children: [
                      SizedBox.square(
                        dimension: PetSizes.touchTarget,
                        child: Semantics(
                          button: true,
                          label: messages.viewerCloseLabel,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => Navigator.of(context).pop(),
                            child: const Center(
                              child: Icon(
                                LucideIcons.x,
                                size: PetIconSize.base,
                                color: MediaViewerColors.viewerText,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MediaViewerColors.viewerText,
                            fontSize: PetTextSize.bodyLarge,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                      if (media.length > 1)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            messages.viewerCounter(_index + 1, media.length),
                            style: const TextStyle(
                              color: MediaViewerColors.viewerText,
                              fontSize: PetTextSize.label,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewerPhoto extends StatelessWidget {
  const _ViewerPhoto({required this.media});

  final HappyTimeTimelineMedia media;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: SizedBox(
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            child: Center(
              child: HappyTimeImage(
                asset: media.assetPath.trim().isEmpty
                    ? PetAssets.petSamoyed
                    : media.assetPath,
                localPath: media.localPath.isEmpty ? null : media.localPath,
                url:
                    media.localPath.isEmpty &&
                        media.assetPath.isEmpty &&
                        media.remoteUrl.isNotEmpty
                    ? media.remoteUrl
                    : null,
                fit: BoxFit.contain,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ViewerVideo extends ConsumerStatefulWidget {
  const _ViewerVideo({required this.media, required this.messages});

  final HappyTimeTimelineMedia media;
  final HappyTimeMessageCatalog messages;

  @override
  ConsumerState<_ViewerVideo> createState() => _ViewerVideoState();
}

class _ViewerVideoState extends ConsumerState<_ViewerVideo> {
  bool _playing = true;
  bool _soundOn = true;
  bool _headersReady = true;
  int _durationMs = 0;
  Map<String, String> _headers = const <String, String>{};

  bool get _isRemote =>
      widget.media.localPath.trim().isEmpty &&
      widget.media.remoteUrl.trim().isNotEmpty;

  String get _url => widget.media.localPath.trim().isNotEmpty
      ? widget.media.localPath
      : widget.media.assetPath.trim().isNotEmpty
      ? widget.media.assetPath
      : widget.media.remoteUrl;

  @override
  void initState() {
    super.initState();
    _durationMs = widget.media.durationMs;
    _headersReady = !_isRemote;
    if (_isRemote) unawaited(_readHeaders());
  }

  Future<void> _readHeaders() async {
    Map<String, String> headers = const <String, String>{};
    try {
      final session = await ref.read(sessionStoreProvider).read();
      if (session != null) {
        headers = <String, String>{
          'Authorization': '${session.tokenType} ${session.accessToken}',
        };
      }
    } on Object {
      headers = const <String, String>{};
    }
    if (!mounted) return;
    setState(() {
      _headers = headers;
      _headersReady = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_headersReady) {
      return const Center(
        child: CircularProgressIndicator(color: MediaViewerColors.viewerText),
      );
    }
    if (_url.trim().isEmpty) {
      return _UnavailableVideo(messages: widget.messages);
    }
    final cover = HappyTimeImage(
      asset: widget.media.coverAsset.trim().isEmpty
          ? PetAssets.petSamoyed
          : widget.media.coverAsset,
      url: widget.media.coverUrl.trim().isEmpty ? null : widget.media.coverUrl,
      localPath: widget.media.coverLocalPath.trim().isEmpty
          ? null
          : widget.media.coverLocalPath,
      fit: BoxFit.contain,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _playing = !_playing),
          child: HappyTimeVideoSurface(
            url: _url,
            playing: _playing,
            soundOn: _soundOn,
            loop: true,
            httpHeaders: _headers,
            fallback: cover,
            onProgress: (position, duration) {
              final next = duration.inMilliseconds;
              if (next > 0 && next != _durationMs) {
                setState(() => _durationMs = next);
              }
            },
          ),
        ),
        if (!_playing)
          const Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: PetColors.mediaPlayBadgeScrim,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: 64,
                child: Icon(
                  LucideIcons.play,
                  size: PetIconSize.hero,
                  color: MediaViewerColors.viewerText,
                ),
              ),
            ),
          ),
        if (_durationMs > 0)
          Positioned(
            left: 20,
            bottom: 18,
            child: Text(
              happyTimeDurationLabel(_durationMs),
              style: const TextStyle(
                color: MediaViewerColors.viewerText,
                fontSize: PetTextSize.label,
              ),
            ),
          ),
        Positioned(
          right: 8,
          bottom: 4,
          child: Semantics(
            button: true,
            label: _soundOn
                ? widget.messages.muteLabel
                : widget.messages.unmuteLabel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _soundOn = !_soundOn),
              child: SizedBox.square(
                dimension: PetSizes.touchTarget,
                child: Center(
                  child: Icon(
                    _soundOn ? LucideIcons.volume2 : LucideIcons.volumeX,
                    size: 24,
                    color: MediaViewerColors.viewerText,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _UnavailableVideo extends StatelessWidget {
  const _UnavailableVideo({required this.messages});

  final HappyTimeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(
          messages.videoUnavailableLabel,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: MediaViewerColors.viewerText,
            fontSize: PetTextSize.body,
          ),
        ),
      ),
    );
  }
}
