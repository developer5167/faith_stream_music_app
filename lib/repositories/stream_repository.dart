import '../utils/exceptions.dart';
import 'dart:async';
import '../services/api_client.dart';
import '../utils/api_response.dart';

class StreamRepository {
  final ApiClient _apiClient;
  final _streamLoggedController = StreamController<void>.broadcast();

  Stream<void> get onStreamLogged => _streamLoggedController.stream;

  StreamRepository(this._apiClient);

  /// Log a stream event to the backend
  /// This should be called when a user plays a song for analytics/payment tracking
  Future<ApiResponse<void>> logStream({
    required String songId,
    required int durationListened, // in seconds
  }) async {
    try {
      await _apiClient.post(
        '/stream/log',
        data: {'song_id': songId, 'duration_listened': durationListened},
      );

      // Notify listeners that a stream was logged
      _streamLoggedController.add(null);

      return ApiResponse.success(
        data: null,
        message: 'Stream logged successfully',
      );
    } catch (e) {
      return ApiResponse.error(message: 'Failed to log stream: $e');
    }
  }

  /// Log only "Recently Played" without risking double-count on stream analytics.
  /// Called immediately when a song starts playing (before 30s threshold).
  Future<void> logRecentlyPlayed({required String songId}) async {
    try {
      await _apiClient.post('/stream/log-played', data: {'song_id': songId});
    } catch (_) {
      // Silently ignore — recently played is best-effort, not critical
    }
  }

  /// Playable URL for a song (signed file or HLS playlist). Free users get a
  /// limited number of plays per song per day; the error message is then
  /// the server's reason, e.g. DAILY_LIMIT_REACHED.
  Future<ApiResponse<String>> getStreamUrl(String songId) =>
      _signedUrl('/stream/$songId/url');

  /// Short-lived link to download a song for offline use (subscribers only).
  Future<ApiResponse<String>> getDownloadUrl(String songId) =>
      _signedUrl('/stream/$songId/download-url');

  Future<ApiResponse<String>> _signedUrl(String path) async {
    try {
      final response = await _apiClient.get(path);
      final url = response.data['url'] as String?;
      if (url == null || url.isEmpty) {
        return ApiResponse.error(message: 'Audio not available');
      }
      return ApiResponse.success(data: url, message: 'OK');
    } on AppException catch (e) {
      return ApiResponse.error(message: e.message);
    } catch (e) {
      return ApiResponse.error(message: 'Audio not available: $e');
    }
  }

  Future<ApiResponse<bool>> checkPlayLimit(String songId) async {
    try {
      final response = await _apiClient.get('/stream/$songId/check-limit');
      final canPlay = response.data['canPlay'] == true;
      if (!canPlay) {
        return ApiResponse.error(
          message: response.data['reason'] ?? 'Daily limit reached',
        );
      }
      return ApiResponse.success(data: true, message: 'OK');
    } catch (e) {
      return ApiResponse.error(message: 'Failed to verify play limit: $e');
    }
  }

  void dispose() {
    _streamLoggedController.close();
  }
}
