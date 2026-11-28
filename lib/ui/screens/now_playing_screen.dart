import 'package:faith_stream_music_app/models/song.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/sharing_service.dart';
import '../../blocs/player/player_bloc.dart';
import '../../blocs/player/player_event.dart';
import '../../blocs/player/player_state.dart';
import '../../blocs/library/library_bloc.dart';
import '../../blocs/library/library_event.dart';
import '../../blocs/library/library_state.dart';
import '../../blocs/profile/profile_bloc.dart';
import '../../blocs/profile/profile_state.dart';
import '../../services/audio_player_service.dart';
import '../../services/download_service.dart';
import '../../config/app_theme.dart';
import '../widgets/playlist_selection_sheet.dart';
import '../widgets/gradient_background.dart';
import '../widgets/cover_image.dart';
import '../widgets/ad_overlay.dart';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  double? _downloadProgress; // null=idle, 0.0–1.0=in progress
  String? _downloadedSongId; // id of the downloaded song in this session

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: BlocBuilder<PlayerBloc, PlayerState>(
          builder: (context, state) {
            if (state is! PlayerPlaying &&
                state is! PlayerPaused &&
                !(state is PlayerLoading && state.song != null)) {
              return const Center(
                child: Text(
                  'No song playing',
                  style: TextStyle(color: Colors.white54),
                ),
              );
            }

            final song = state is PlayerLoading
                ? state.song!
                : (state is PlayerPlaying
                      ? state.song
                      : (state as PlayerPaused).song);

            final position = state is PlayerPlaying
                ? state.position
                : (state is PlayerPaused ? state.position : Duration.zero);

            final duration = state is PlayerPlaying
                ? state.duration
                : (state is PlayerPaused ? state.duration : Duration.zero);

            final isPlaying = state is PlayerPlaying;
            final repeatMode = state is PlayerPlaying
                ? state.repeatMode
                : (state is PlayerPaused ? state.repeatMode : PlayerRepeatMode.off);

            final isShuffleEnabled = state is PlayerPlaying
                ? state.isShuffleEnabled
                : (state is PlayerPaused ? state.isShuffleEnabled : false);

            final isLoading = state is PlayerLoading;

            return _buildScrollableUI(
              context,
              song,
              position,
              duration,
              isPlaying,
              repeatMode,
              isShuffleEnabled,
              isLoading: isLoading,
            );
          },
        ),
      ),
    );
  }

  Widget _buildScrollableUI(
    BuildContext context,
    Song song,
    Duration position,
    Duration duration,
    bool isPlaying,
    PlayerRepeatMode repeatMode,
    bool isShuffleEnabled, {
    bool isLoading = false,
  }) {
    final screenHeight = MediaQuery.of(context).size.height;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // ── Player section (fills the whole screen) ────────────────────────
        SliverToBoxAdapter(
          child: SizedBox(
            height: screenHeight,
            child: _buildPlayerUI(
              context,
              song,
              position,
              duration,
              isPlaying,
              repeatMode,
              isShuffleEnabled,
              isLoading: isLoading,
            ),
          ),
        ),

        // ── Scroll hint ────────────────────────────────────────────────────
        SliverToBoxAdapter(child: _buildScrollHint(context)),

        // ── Lyrics section ─────────────────────────────────────────────────
        SliverToBoxAdapter(child: _buildLyricsSection(context, song)),
      ],
    );
  }

  /// A small visual cue at the bottom that tells the user they can scroll down
  Widget _buildScrollHint(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Colors.white38,
            size: 28,
          ),
          Text(
            'Lyrics',
            style: TextStyle(
              color: Colors.white38,
              fontSize: 12,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildLyricsSection(BuildContext context, Song song) {
    final theme = Theme.of(context);
    final hasLyrics = song.lyrics != null && song.lyrics!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Row(
            children: [
              Icon(
                Icons.lyrics_outlined,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Lyrics',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Divider(color: Colors.white.withValues(alpha: 0.1), thickness: 1),
          const SizedBox(height: 16),

          // Lyrics content
          if (hasLyrics)
            Text(
              song.lyrics!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
                height: 2.0,
                fontSize: 15,
              ),
            )
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  children: [
                    Icon(
                      Icons.lyrics_outlined,
                      color: Colors.white24,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No lyrics available',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white38,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPlayerUI(
    BuildContext context,
    Song song,
    Duration position,
    Duration duration,
    bool isPlaying,
    PlayerRepeatMode repeatMode,
    bool isShuffleEnabled, {
    bool isLoading = false,
  }) {
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;
    final isDark = theme.brightness == Brightness.dark;

    final profileState = context.watch<ProfileBloc>().state;
    final isPremium =
        profileState is ProfileLoaded &&
        profileState.subscription != null &&
        profileState.subscription!.isActive;

    return SafeArea(
      bottom: false, // CustomScrollView handles bottom padding/lyrics
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 32, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: theme.colorScheme.onSurface,
                    size: 32,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'PLAYING FROM ALBUM',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.6,
                          ),
                          letterSpacing: 1.2,
                        ),
                      ),
                      Text(
                        song.albumTitle ?? 'Single',
                        style: TextStyle(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 48), // Spacer to balance the back button
              ],
            ),
          ),

          const Spacer(),

          // Album Art
          Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: isPremium
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: CoverImage(
                            url: song.coverImageUrl,
                            width: size.width * 0.85,
                            height: size.width * 0.85,
                            placeholder: _buildPlaceholderArt(size),
                          ),
                        )
                      : AdOverlay(
                          key: ValueKey('ad_${song.id}'),
                          songId: song.id,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CoverImage(
                              url: song.coverImageUrl,
                              width: size.width * 0.85,
                              height: size.width * 0.85,
                              placeholder: _buildPlaceholderArt(size),
                            ),
                          ),
                        ),
                ),
              )
              .animate()
              .fadeIn(duration: 600.ms)
              .scale(
                begin: const Offset(0.9, 0.9),
                end: const Offset(1, 1),
                curve: Curves.easeOutBack,
              ),

          const Spacer(),

          // Song Info
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      // Singer
                      if (song.singer != null && song.singer!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            song.singer!,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppTheme.darkPrimary,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      // Artist • Album
                      Text(
                        '${song.displayArtist}${song.albumTitle != null && song.albumTitle!.isNotEmpty ? ' • ${song.albumTitle}' : ''}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.5,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                BlocBuilder<LibraryBloc, LibraryState>(
                  builder: (context, state) {
                    final isFavorite =
                        state is LibraryLoaded && state.isFavorite(song.id);
                    return IconButton(
                      icon: Icon(
                        isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isFavorite
                            ? AppTheme.darkPrimary
                            : theme.colorScheme.onSurface.withValues(
                                alpha: 0.6,
                              ),
                        size: 28,
                      ),
                      onPressed: () {
                        context.read<LibraryBloc>().add(
                          LibraryToggleFavorite(song),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Progress Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _PlaybackProgressBar(
              position: position,
              duration: duration,
              isPlaying: isPlaying,
              isPremium: isPremium,
              theme: theme,
            ),
          ),

          const SizedBox(height: 16),

          // Controls
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.shuffle_rounded,
                    color: isShuffleEnabled
                        ? (isDark
                              ? AppTheme.darkPrimary
                              : AppTheme.lightPrimary)
                        : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  onPressed: () => context.read<PlayerBloc>().add(
                    const PlayerToggleShuffle(),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.skip_previous_rounded,
                    color: isPremium
                        ? theme.colorScheme.onSurface
                        : Colors.grey.withOpacity(0.5),
                    size: 48,
                  ),
                  onPressed: isPremium
                      ? () => context.read<PlayerBloc>().add(
                          const PlayerSkipPrevious(),
                        )
                      : null,
                ),
                GestureDetector(
                  onTap: () {
                    if (isPlaying) {
                      context.read<PlayerBloc>().add(const PlayerPause());
                    } else {
                      context.read<PlayerBloc>().add(const PlayerPlay());
                    }
                  },
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.onSurface,
                    ),
                    child: Center(
                      child: isLoading
                          ? CircularProgressIndicator(
                              color: theme.colorScheme.surface,
                              strokeWidth: 3,
                            )
                          : Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: theme.colorScheme.surface,
                              size: 48,
                            ),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.skip_next_rounded,
                    color: isPremium
                        ? theme.colorScheme.onSurface
                        : Colors.grey.withOpacity(0.5),
                    size: 48,
                  ),
                  onPressed: isPremium
                      ? () => context.read<PlayerBloc>().add(
                          const PlayerSkipNext(),
                        )
                      : null,
                ),
                IconButton(
                  icon: Icon(
                    repeatMode == PlayerRepeatMode.one
                        ? Icons.repeat_one_rounded
                        : Icons.repeat_rounded,
                    color: repeatMode != PlayerRepeatMode.off
                        ? (isDark
                              ? AppTheme.darkPrimary
                              : AppTheme.lightPrimary)
                        : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  onPressed: () => context.read<PlayerBloc>().add(
                    const PlayerToggleRepeat(),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Bottom Actions
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.playlist_add_rounded,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (context) => PlaylistSelectionSheet(song: song),
                    );
                  },
                ),
                IconButton(
                  icon: Icon(
                    Icons.share_outlined,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                  onPressed: () {
                    SharingService().shareSong(
                      id: song.id,
                      title: song.title,
                      artist: song.displayArtist,
                    );
                  },
                ),
                if (isPremium) _buildDownloadButton(context, song, theme),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildDownloadButton(
    BuildContext context,
    Song song,
    ThemeData theme,
  ) {
    final ds = context.read<DownloadService>();
    final isDownloaded =
        ds.isDownloaded(song.id) || _downloadedSongId == song.id;

    if (_downloadProgress != null) {
      return SizedBox(
        width: 48,
        height: 48,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: CircularProgressIndicator(
            value: _downloadProgress,
            strokeWidth: 2.5,
            color: Colors.white,
            backgroundColor: Colors.white24,
          ),
        ),
      );
    }

    return IconButton(
      icon: Icon(
        isDownloaded
            ? Icons.download_done_rounded
            : Icons.download_for_offline_outlined,
        color: isDownloaded
            ? Colors.greenAccent
            : theme.colorScheme.onSurface.withValues(alpha: 0.7),
      ),
      onPressed: isDownloaded ? null : () => _triggerDownload(context, song),
    );
  }

  Future<void> _triggerDownload(BuildContext context, Song song) async {
    final ds = context.read<DownloadService>();
    if (ds.isDownloaded(song.id)) {
      setState(() => _downloadedSongId = song.id);
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    const warningKey = 'download_device_warning_shown';
    if (!prefs.containsKey(warningKey)) {
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.phone_android, color: Colors.amber, size: 20),
              SizedBox(width: 8),
              Text(
                'Device Downloads',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ],
          ),
          content: const Text(
            'Downloads are saved on this device only. '
            'Switching to another device will not transfer your downloads.',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.white38),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Got It',
                style: TextStyle(color: Colors.greenAccent),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      await prefs.setBool(warningKey, true);
    }

    if (!mounted) return;
    setState(() => _downloadProgress = 0.0);

    final success = await ds.downloadSong(
      song,
      onProgress: (p) {
        if (mounted) setState(() => _downloadProgress = p);
      },
    );

    if (mounted) {
      setState(() {
        _downloadProgress = null;
        if (success) _downloadedSongId = song.id;
      });
      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Download failed. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildPlaceholderArt(Size size) {
    return Container(
      width: size.width * 0.85,
      height: size.width * 0.85,
      color: Colors.white10,
      child: const Icon(
        Icons.music_note_rounded,
        size: 80,
        color: Colors.white24,
      ),
    );
  }
}

class _PlaybackProgressBar extends StatefulWidget {
  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final bool isPremium;
  final ThemeData theme;

  const _PlaybackProgressBar({
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.isPremium,
    required this.theme,
  });

  @override
  State<_PlaybackProgressBar> createState() => _PlaybackProgressBarState();
}

class _PlaybackProgressBarState extends State<_PlaybackProgressBar> {
  bool _isDragging = false;
  double _dragValue = 0;
  bool _wasPlayingBeforeDrag = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: widget.isPremium
                ? widget.theme.colorScheme.onSurface
                : Colors.grey,
            inactiveTrackColor: widget.theme.colorScheme.onSurface.withValues(
              alpha: 0.1,
            ),
            thumbColor: widget.isPremium
                ? widget.theme.colorScheme.onSurface
                : Colors.grey,
            overlayColor: widget.theme.colorScheme.onSurface.withValues(
              alpha: 0.1,
            ),
          ),
          child: Slider(
            value: _isDragging
                ? _dragValue
                : widget.position.inSeconds.toDouble().clamp(
                    0.0,
                    (widget.duration.inSeconds.toDouble() > 0
                        ? widget.duration.inSeconds.toDouble()
                        : 1.0),
                  ),
            max: widget.duration.inSeconds.toDouble() > 0
                ? widget.duration.inSeconds.toDouble()
                : 1.0,
            onChangeStart: widget.isPremium
                ? (value) {
                    setState(() {
                      _isDragging = true;
                      _dragValue = value;
                      _wasPlayingBeforeDrag = widget.isPlaying;
                    });
                    if (widget.isPlaying) {
                      context.read<PlayerBloc>().add(const PlayerPause());
                    }
                  }
                : null,
            onChanged: widget.isPremium
                ? (value) {
                    setState(() {
                      _dragValue = value;
                    });
                  }
                : null,
            onChangeEnd: widget.isPremium
                ? (value) {
                    context.read<PlayerBloc>().add(
                      PlayerSeek(Duration(seconds: value.toInt())),
                    );
                    if (_wasPlayingBeforeDrag) {
                      context.read<PlayerBloc>().add(const PlayerPlay());
                    }
                    setState(() {
                      _isDragging = false;
                    });
                  }
                : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _formatDurationLocal(
                  _isDragging
                      ? Duration(seconds: _dragValue.toInt())
                      : widget.position,
                ),
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
              Text(
                _formatDurationLocal(widget.duration),
                style: TextStyle(
                  color: widget.theme.colorScheme.onSurface.withValues(
                    alpha: 0.6,
                  ),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatDurationLocal(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(duration.inMinutes.remainder(60))}:${twoDigits(duration.inSeconds.remainder(60))}';
  }
}
