import '../utils/exceptions.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';
import 'package:audio_service/audio_service.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/song.dart';
import '../repositories/stream_repository.dart';

enum PlayerRepeatMode { off, one, all }

class AudioPlayerService {
  final StreamRepository _streamRepository;
  final AudioPlayer _player = AudioPlayer();
  List<Song> _playlist = [];
  int _currentIndex = 0;
  PlayerRepeatMode _repeatMode = PlayerRepeatMode.off;
  bool _isShuffleEnabled = false;
  List<int> _shuffleIndices = [];

  // Getters
  AudioPlayer get player => _player;
  List<Song> get playlist => _playlist;
  int get currentIndex => _player.currentIndex ?? 0;
  Song? get currentSong =>
      (_playlist.isNotEmpty &&
          _player.currentIndex != null &&
          _player.currentIndex! < _playlist.length)
      ? _playlist[_player.currentIndex!]
      : null;
  PlayerRepeatMode get repeatMode => _repeatMode;
  bool get isShuffleEnabled => _isShuffleEnabled;

  // Streams
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<bool> get playingStream => _player.playingStream;
  Stream<int?> get currentIndexStream => _player.currentIndexStream;

  AudioPlayerService(this._streamRepository) {
    _init();
  }

  void _init() async {
    // Request notification permission for Android 13+
    try {
      if (await Permission.notification.isDenied) {
        await Permission.notification.request();
      }
    } catch (e) {
      print('Error requesting notification permission: $e');
    }

    // Configure audio session for background playback
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (e) {
      print('Error configuring audio session: $e');
    }
  }

  bool _isAdPlaying = false;

  void setAdPlaying(bool value) {
    _isAdPlaying = value;
    if (value) {
      _player.pause();
    }
  }

  Future<void> playSong(Song song, {List<Song>? queue}) async {
    try {
      if (queue != null && queue.isNotEmpty) {
        _playlist = queue;
        _currentIndex = queue.indexOf(song);
        if (_currentIndex == -1) {
          _playlist.insert(0, song);
          _currentIndex = 0;
        }
      } else {
        _playlist = [song];
        _currentIndex = 0;
      }

      await _loadAndPlay(song);
    } catch (e) {
      print('Error playing song: $e');
      rethrow;
    }
  }

  Future<void> _loadAndPlay(Song song) async {
    try {
      // Each song plays from a URL the API signs (it enforces the free-tier
      // limit and starts play counting), or from a downloaded file. Queued
      // songs that can't be played right now are dropped from the queue;
      // the chosen song must play, else its reason is the error.
      final sources = await Future.wait(_playlist.map(_sourceFor));
      final List<Song> playable = [];
      final List<AudioSource> audioSources = [];
      for (var i = 0; i < _playlist.length; i++) {
        final s = _playlist[i];
        final source = sources[i];
        if (source.$1 != null) {
          playable.add(s);
          audioSources.add(source.$1!);
        } else if (s.id == song.id) {
          throw AppException(source.$2 ?? 'Audio not available');
        }
      }
      _playlist = playable;
      _currentIndex = playable.indexWhere((s) => s.id == song.id);

      // Use ConcatenatingAudioSource for queue support
      final playlist = ConcatenatingAudioSource(children: audioSources);

      await _player.setAudioSource(
        playlist,
        initialIndex: _currentIndex,
        initialPosition: Duration.zero,
      );

      if (!_isAdPlaying) {
        await _player.play();
      }
    } catch (e) {
      print('Error loading song: $e');
      rethrow;
    }
  }

  /// (source, null) when playable, else (null, reason).
  Future<(AudioSource?, String?)> _sourceFor(Song s) async {
    final tag = MediaItem(
      id: s.id,
      title: s.title,
      artist: s.displayArtist,
      artUri: s.coverImageUrl != null ? Uri.parse(s.coverImageUrl!) : null,
    );
    if (s.audioUrl != null && s.audioUrl!.startsWith('file://')) {
      return (AudioSource.uri(Uri.parse(s.audioUrl!), tag: tag), null);
    }
    final res = await _streamRepository.getStreamUrl(s.id);
    if (res.success && res.data != null) {
      return (AudioSource.uri(Uri.parse(res.data!), tag: tag), null);
    }
    return (null, res.message);
  }

  Future<void> play() async {
    if (!_isAdPlaying) {
      await _player.play();
    }
  }

  Future<void> pause() async {
    await _player.pause();
  }

  Future<void> stop() async {
    await _player.stop();
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  Future<void> skipToNext() async {
    if (_player.hasNext) {
      await _player.seekToNext();
    }
  }

  Future<void> skipToPrevious() async {
    // If song has been playing for more than 3 seconds, restart it
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }

    if (_player.hasPrevious) {
      await _player.seekToPrevious();
    }
  }

  void toggleRepeatMode() {
    switch (_repeatMode) {
      case PlayerRepeatMode.off:
        _repeatMode = PlayerRepeatMode.all;
        _player.setLoopMode(LoopMode.all);
        break;
      case PlayerRepeatMode.all:
        _repeatMode = PlayerRepeatMode.one;
        _player.setLoopMode(LoopMode.one);
        break;
      case PlayerRepeatMode.one:
        _repeatMode = PlayerRepeatMode.off;
        _player.setLoopMode(LoopMode.off);
        break;
    }
  }

  void toggleShuffle() {
    _isShuffleEnabled = !_isShuffleEnabled;
    _player.setShuffleModeEnabled(_isShuffleEnabled);
  }

  Future<void> addToQueue(Song song) async {
    _playlist.add(song);

    // Add to audio source if it's the correct type
    if (_player.audioSource is ConcatenatingAudioSource) {
      String finalUrl = '';
      try {
        final res = await _streamRepository.getStreamUrl(song.id);
        if (res.success && res.data != null) {
          finalUrl = res.data!;
        }
      } catch (_) {}

      if (finalUrl.isEmpty) {
        finalUrl = song.audioUrl ?? '';
      }

      final source = AudioSource.uri(
        Uri.parse(finalUrl),
        tag: MediaItem(
          id: song.id,
          title: song.title,
          artist: song.displayArtist,
          artUri: song.coverImageUrl != null
              ? Uri.parse(song.coverImageUrl!)
              : null,
        ),
      );

      final playlist = _player.audioSource as ConcatenatingAudioSource;
      await playlist.add(source);
    }
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _playlist.length) return;

    if (index == currentIndex) {
      // Can't remove currently playing song via this method for simplicity
      // In a real app, you'd handle this case more gracefully
      return;
    }

    _playlist.removeAt(index);

    if (_player.audioSource is ConcatenatingAudioSource) {
      final playlist = _player.audioSource as ConcatenatingAudioSource;
      await playlist.removeAt(index);
    }
  }

  void clearQueue() {
    _playlist.clear();
    _currentIndex = 0;
    _shuffleIndices.clear();
    _player.stop();
  }

  Future<void> setVolume(double volume) async {
    await _player.setVolume(volume.clamp(0.0, 1.0));
  }

  Future<void> setSpeed(double speed) async {
    await _player.setSpeed(speed.clamp(0.5, 2.0));
  }

  void dispose() {
    _player.dispose();
  }
}
