import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/audio_haptic_service.dart';
import '../../core/services/inactivity_notification_service.dart';
import '../../core/theme/calico_theme_controller.dart';
import '../../core/tutorial/tutorial_coordinator.dart';
import '../../core/widgets/calico_button.dart';
import '../../core/widgets/calico_icon_button.dart';
import '../../core/widgets/calico_tap.dart';
import 'story_service.dart';

class StoriesRing extends StatefulWidget {
  const StoriesRing({
    super.key,
    required this.uid,
    required this.userName,
    required this.isOffline,
    required this.storyService,
    this.tutorialCoordinator,
  });

  final String uid;
  final String userName;
  final bool isOffline;
  final StoryService storyService;
  final TutorialCoordinator? tutorialCoordinator;

  @override
  State<StoriesRing> createState() => _StoriesRingState();
}

class _StoriesRingState extends State<StoriesRing> {
  final ImagePicker _picker = ImagePicker();
  bool _uploading = false;

  Future<void> _addStory() async {
    if (widget.tutorialCoordinator?.isActive == true) return;
    unawaited(InactivityNotificationService.instance.markActive());
    if (widget.isOffline) {
      AudioHapticService.instance.playError();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Story uploads require an active internet connection.'),
        ),
      );
      return;
    }

    ImageSource? source;
    if (kIsWeb) {
      source = ImageSource.gallery;
    } else {
      widget.tutorialCoordinator?.beginModalOverlay();
      try {
        source = await showModalBottomSheet<ImageSource>(
          context: context,
          builder: (sheetCtx) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Share a 24h Cat Story',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    CalicoButton(
                      label: 'Take Photo',
                      icon: Icons.camera_alt_rounded,
                      onPressed: () =>
                          Navigator.of(sheetCtx).pop(ImageSource.camera),
                    ),
                    const SizedBox(height: 10),
                    CalicoButton(
                      label: 'Choose from Gallery',
                      icon: Icons.photo_library_rounded,
                      variant: CalicoButtonVariant.secondary,
                      onPressed: () =>
                          Navigator.of(sheetCtx).pop(ImageSource.gallery),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      } finally {
        widget.tutorialCoordinator?.endModalOverlay();
      }
    }

    if (source == null || !mounted) return;
    final file = await _picker.pickImage(source: source, maxWidth: 1400);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;

    setState(() => _uploading = true);
    try {
      await widget.storyService.createStory(
        uid: widget.uid,
        userName: widget.userName,
        imageBytes: bytes,
      );
      AudioHapticService.instance.playQuestWin();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('24h Story shared to the ring.')),
        );
      }
    } catch (_) {
      AudioHapticService.instance.playError();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not upload story right now.')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _openStoryViewer(
    List<StoryItem> stories,
    int initialIndex,
  ) async {
    if (widget.tutorialCoordinator?.isActive == true) return;
    unawaited(InactivityNotificationService.instance.markActive());
    widget.tutorialCoordinator?.beginModalOverlay();
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _StoryViewerPage(
            stories: stories,
            initialIndex: initialIndex,
            currentUid: widget.uid,
            storyService: widget.storyService,
          ),
        ),
      );
    } finally {
      widget.tutorialCoordinator?.endModalOverlay();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);

    return StreamBuilder<List<StoryItem>>(
      stream: widget.storyService.watchActiveStories(),
      builder: (context, snapshot) {
        final stories = snapshot.data ?? const <StoryItem>[];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '24h Cat Stories',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (widget.isOffline)
                  Text(
                    'Offline (view cached)',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 98,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: stories.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return CalicoTap(
                      enabled: !_uploading,
                      onTap: _addStory,
                      child: SizedBox(
                        width: 72,
                        child: Column(
                          children: [
                            Container(
                              width: 66,
                              height: 66,
                              decoration: BoxDecoration(
                                color: palette.surfaceAlt,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: widget.isOffline
                                      ? palette.border
                                      : palette.primary,
                                  width: 2.2,
                                ),
                              ),
                              child: _uploading
                                  ? const Padding(
                                      padding: EdgeInsets.all(18),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : Icon(
                                      Icons.add_a_photo_rounded,
                                      color: widget.isOffline
                                          ? palette.textSecondary
                                          : palette.primary,
                                    ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Add Story',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final story = stories[index - 1];
                  return CalicoTap(
                    sfx: CalicoSfxType.boop,
                    onTap: () =>
                        unawaited(_openStoryViewer(stories, index - 1)),
                    child: SizedBox(
                      width: 72,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [palette.primary, palette.accent],
                              ),
                            ),
                            child: ClipOval(
                              child: SizedBox(
                                width: 60,
                                height: 60,
                                child: CachedNetworkImage(
                                  imageUrl: story.imageUrl,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) =>
                                      Container(color: palette.surfaceAlt),
                                  errorWidget: (_, _, _) => Container(
                                    color: palette.surfaceAlt,
                                    child: Icon(
                                      Icons.pets_rounded,
                                      color: palette.primary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            story.userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            if (stories.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'No active 24h stories yet. Tap Add Story to share a neighborhood cat moment.',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StoryViewerPage extends StatefulWidget {
  const _StoryViewerPage({
    required this.stories,
    required this.initialIndex,
    required this.currentUid,
    required this.storyService,
  });

  final List<StoryItem> stories;
  final int initialIndex;
  final String currentUid;
  final StoryService storyService;

  @override
  State<_StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<_StoryViewerPage> {
  late int _index;
  late final Set<String> _boopedLocally = <String>{};

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.stories.length - 1);
  }

  StoryItem get _current => widget.stories[_index];

  void _prev() {
    if (_index > 0) {
      setState(() => _index--);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _next() {
    if (_index < widget.stories.length - 1) {
      setState(() => _index++);
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _boop() async {
    if (_current.boopedBy.contains(widget.currentUid) ||
        _boopedLocally.contains(_current.id)) {
      return;
    }
    try {
      final ok = await widget.storyService.boopStory(
        story: _current,
        currentUid: widget.currentUid,
      );
      if (ok && mounted) {
        AudioHapticService.instance.playBoop();
        setState(() => _boopedLocally.add(_current.id));
      }
    } catch (_) {
      AudioHapticService.instance.playError();
    }
  }

  Future<void> _delete() async {
    try {
      await widget.storyService.deleteStory(story: _current);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      AudioHapticService.instance.playError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final isOwner = _current.userId == widget.currentUid;
    final alreadyBooped =
        _current.boopedBy.contains(widget.currentUid) ||
        _boopedLocally.contains(_current.id);
    final displayBoops =
        _current.boops +
        (_boopedLocally.contains(_current.id) &&
                !_current.boopedBy.contains(widget.currentUid)
            ? 1
            : 0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTapUp: (details) {
                  final width = MediaQuery.sizeOf(context).width;
                  if (details.localPosition.dx < width * 0.35) {
                    _prev();
                  } else {
                    _next();
                  }
                },
                child: CachedNetworkImage(
                  imageUrl: _current.imageUrl,
                  fit: BoxFit.contain,
                  placeholder: (_, _) => const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                  errorWidget: (_, _, _) => const Center(
                    child: Icon(
                      Icons.broken_image_rounded,
                      color: Colors.white,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Column(
                children: [
                  Row(
                    children: List.generate(widget.stories.length, (i) {
                      return Expanded(
                        child: Container(
                          height: 3.5,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i <= _index
                                ? palette.primary
                                : Colors.white.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _current.userName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (isOwner)
                        CalicoIconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
                          tooltip: 'Delete Story',
                          onPressed: _delete,
                        ),
                      const SizedBox(width: 8),
                      CalicoIconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$displayBoops boops',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  CalicoButton(
                    label: alreadyBooped ? 'Booped' : 'Boop Story',
                    icon: Icons.favorite_rounded,
                    expanded: false,
                    sfx: CalicoSfxType.boop,
                    onPressed: alreadyBooped ? null : _boop,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
