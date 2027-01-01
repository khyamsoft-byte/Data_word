/// Pure recording-session state for dictation («مکث و ادامه», Amir
/// 2027-01-01): pause/resume, elapsed timer and cancel, kept free of
/// microphone/engine dependencies so it is unit-testable.
///
/// Pause is at the audio-frame level: while paused, microphone frames
/// are dropped instead of being fed to TinyASR, and the timer stops.
/// The engine session itself stays open, so resuming continues the
/// same transcript.
class RecordingSession {
  bool _recording = false;
  bool _paused = false;
  Duration _elapsed = Duration.zero;

  bool get recording => _recording;
  bool get paused => _paused;
  bool get active => _recording && !_paused;
  Duration get elapsed => _elapsed;

  void start() {
    _recording = true;
    _paused = false;
    _elapsed = Duration.zero;
  }

  /// Pauses frame feeding + timer. No-op when not recording/paused.
  void pause() {
    if (_recording) _paused = true;
  }

  void resume() {
    if (_recording) _paused = false;
  }

  /// Whether a microphone frame should reach the engine right now.
  bool get acceptsFrames => active;

  /// Advances the timer by [step] (called once per second by the cubit);
  /// time spent paused does not count.
  void tick([Duration step = const Duration(seconds: 1)]) {
    if (active) _elapsed += step;
  }

  /// Ends the session (stop or cancel) and resets the timer.
  void finish() {
    _recording = false;
    _paused = false;
    _elapsed = Duration.zero;
  }

  /// «۰۱:۲۳» style label without Persian digits (UI localizes digits).
  String get elapsedLabel {
    final m = _elapsed.inMinutes.toString().padLeft(2, '0');
    final s = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
