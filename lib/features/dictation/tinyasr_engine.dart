import 'dart:async';
import 'dart:typed_data';

export 'tinyasr_engine_stub.dart' if (dart.library.io) 'tinyasr_engine_io.dart';

/// TinyASR (https://github.com/dkaraush/tinyasr, Apache-2.0) FFI boundary.
///
/// Native library: `libtinyasr.so` built from upstream with cdylib added
/// (upstream ships rlib/staticlib only) and placed in
/// android/app/src/main/jniLibs/arm64-v8a/. The library is loaded
/// dynamically so the app runs honestly without it: when the library or
/// the Persian model is missing, [probe] says exactly that in Persian and
/// dictation stays disabled instead of faking transcription.
///
/// C API (include/tinyasr.h, API v10): load model+VAD files, create a
/// session for language "fa", push mono float32 16 kHz PCM, receive JSON
/// events (commit / partial / eou / replace). Second-pass refinement and
/// punctuation are built into the session. See docs/ENGINE_STATUS.md.
enum EngineStatus {
  ready,
  modelMissing,
  nativeLibraryMissing,
  unsupportedPlatform,
  error,
}

class EngineInfo {
  const EngineInfo(this.status, this.messageFa);

  final EngineStatus status;
  final String messageFa;

  bool get ready => status == EngineStatus.ready;
}

typedef ModelPaths = (String model, String vad);

abstract interface class DictationEngine {
  Future<EngineInfo> probe(ModelPaths? paths);

  /// Partial transcript updates while listening (committed + open text).
  Stream<String> get partials;
  Future<void> start(ModelPaths paths);
  void feedPcm16(Uint8List chunk);

  /// Stops and returns the refined final transcript.
  Future<String> stop();

  /// Transcribes a WAV file (16-bit PCM; resampled in Dart if needed).
  Future<String> transcribeWavFile(ModelPaths paths, String audioPath);
  void dispose();
}

/// Minimal WAV (RIFF) decoder: 16-bit PCM, any channel count/sample rate,
/// converted to 16 kHz mono PCM16 for TinyASR.
abstract final class WavPcm {
  static Uint8List decodeTo16kMonoPcm16(Uint8List bytes) {
    if (bytes.length < 44 ||
        String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' ||
        String.fromCharCodes(bytes.sublist(8, 12)) != 'WAVE') {
      throw const FormatException(
        'فقط فایل صوتی WAV پشتیبانی می‌شود؛ فایل را به WAV تبدیل کنید.',
      );
    }
    final view = ByteData.sublistView(bytes);
    var channels = 1;
    var sampleRate = 16000;
    var bitsPerSample = 16;
    var dataOffset = -1;
    var dataLength = 0;
    var offset = 12;
    while (offset + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final size = view.getUint32(offset + 4, Endian.little);
      if (id == 'fmt ') {
        channels = view.getUint16(offset + 10, Endian.little);
        sampleRate = view.getUint32(offset + 12, Endian.little);
        bitsPerSample = view.getUint16(offset + 22, Endian.little);
      } else if (id == 'data') {
        dataOffset = offset + 8;
        dataLength = size.clamp(0, bytes.length - dataOffset);
        break;
      }
      offset += 8 + size + (size.isOdd ? 1 : 0);
    }
    if (dataOffset < 0 || bitsPerSample != 16) {
      throw const FormatException('فایل WAV باید PCM شانزده‌بیتی باشد.');
    }
    final frames = dataLength ~/ (2 * channels);
    final mono = Float64List(frames);
    for (var i = 0; i < frames; i++) {
      var sum = 0;
      for (var c = 0; c < channels; c++) {
        sum += view.getInt16(
          dataOffset + (i * channels + c) * 2,
          Endian.little,
        );
      }
      mono[i] = sum / channels;
    }
    // Linear resample to 16 kHz.
    final outFrames = (frames * 16000 / sampleRate).floor();
    final out = Uint8List(outFrames * 2);
    final outView = ByteData.view(out.buffer);
    for (var i = 0; i < outFrames; i++) {
      final src = i * sampleRate / 16000;
      final lo = src.floor().clamp(0, frames - 1);
      final hi = (lo + 1).clamp(0, frames - 1);
      final frac = src - lo;
      final value = mono[lo] * (1 - frac) + mono[hi] * frac;
      outView.setInt16(
        i * 2,
        value.round().clamp(-32768, 32767),
        Endian.little,
      );
    }
    return out;
  }
}
