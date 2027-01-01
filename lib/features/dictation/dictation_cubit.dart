import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../core/voice_commands.dart';
import 'live_text.dart';
import 'model_manager.dart';
import 'recording_session.dart';
import 'tinyasr_engine.dart';

enum DictationPhase {
  idle,
  probing,
  downloading,
  listening,
  paused,
  refining,
  error,
}

class DictationState extends Equatable {
  const DictationState({
    this.phase = DictationPhase.idle,
    this.engineInfo,
    this.downloadProgress = 0,
    this.partialText = '',
    this.finalText = '',
    this.elapsedLabel = '00:00',
    this.modelDownloaded = false,
    this.modelSizeBytes = 0,
    this.messageFa,
  });

  final DictationPhase phase;
  final EngineInfo? engineInfo;
  final double downloadProgress;

  /// Live transcript while recording («متن زنده»).
  final String partialText;

  /// Refined transcript of the last finished dictation («متن نهایی»).
  final String finalText;

  /// Recording timer label, e.g. 01:23 (paused time excluded).
  final String elapsedLabel;

  /// Whether the TinyASR library/model is downloaded and ready offline.
  final bool modelDownloaded;
  final int modelSizeBytes;
  final String? messageFa;

  bool get listening => phase == DictationPhase.listening;
  bool get paused => phase == DictationPhase.paused;
  bool get recording => listening || paused;

  DictationState copyWith({
    DictationPhase? phase,
    EngineInfo? engineInfo,
    double? downloadProgress,
    String? partialText,
    String? finalText,
    String? elapsedLabel,
    bool? modelDownloaded,
    int? modelSizeBytes,
    String? messageFa,
  }) => DictationState(
    phase: phase ?? this.phase,
    engineInfo: engineInfo ?? this.engineInfo,
    downloadProgress: downloadProgress ?? this.downloadProgress,
    partialText: partialText ?? this.partialText,
    finalText: finalText ?? this.finalText,
    elapsedLabel: elapsedLabel ?? this.elapsedLabel,
    modelDownloaded: modelDownloaded ?? this.modelDownloaded,
    modelSizeBytes: modelSizeBytes ?? this.modelSizeBytes,
    messageFa: messageFa,
  );

  @override
  List<Object?> get props => [
    phase,
    engineInfo?.status,
    downloadProgress,
    partialText,
    finalText,
    elapsedLabel,
    modelDownloaded,
    modelSizeBytes,
    messageFa,
  ];
}

/// Orchestrates microphone -> TinyASR -> editor insertion.
/// [onFinalText] receives the refined transcript with spoken punctuation
/// commands applied; the editor inserts it at the cursor.
class DictationCubit extends Cubit<DictationState> {
  DictationCubit({
    required this.engine,
    required this.modelManager,
    required this.onFinalText,
  }) : super(const DictationState());

  final DictationEngine engine;
  final ModelManager modelManager;
  final void Function(String text) onFinalText;

  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<dynamic>? _audioSub;
  StreamSubscription<String>? _partialSub;
  ModelPaths? _modelPaths;
  final RecordingSession _session = RecordingSession();
  final DictationSegment _segment = DictationSegment();
  Timer? _timer;

  Future<void> probe() async {
    emit(state.copyWith(phase: DictationPhase.probing));
    _modelPaths = await modelManager.existingPaths();
    final info = await engine.probe(_modelPaths);
    emit(
      state.copyWith(
        phase: DictationPhase.idle,
        engineInfo: info,
        modelDownloaded: _modelPaths != null,
        modelSizeBytes: await modelManager.downloadedBytes(),
        messageFa: info.ready ? null : info.messageFa,
      ),
    );
  }

  Future<void> downloadModel() async {
    emit(
      state.copyWith(phase: DictationPhase.downloading, downloadProgress: 0),
    );
    try {
      _modelPaths = await modelManager.download(
        (p) => emit(state.copyWith(downloadProgress: p)),
      );
      await probe();
    } on StateError catch (e) {
      emit(state.copyWith(phase: DictationPhase.error, messageFa: e.message));
    }
  }

  /// Deletes the downloaded library/model to free space.
  Future<void> deleteModel() async {
    if (state.recording) return;
    try {
      await modelManager.deleteModel();
      _modelPaths = null;
      await probe();
      emit(state.copyWith(messageFa: 'کتابخانه تایپ صوتی حذف شد.'));
    } on StateError catch (e) {
      emit(state.copyWith(phase: DictationPhase.error, messageFa: e.message));
    } catch (_) {
      emit(
        state.copyWith(
          phase: DictationPhase.error,
          messageFa: 'حذف کتابخانه ممکن نشد.',
        ),
      );
    }
  }

  Future<void> startListening() async {
    if (state.engineInfo?.ready != true) {
      await probe();
      if (state.engineInfo?.ready != true) return;
    }
    final permission = await Permission.microphone.request();
    if (!permission.isGranted) {
      emit(
        state.copyWith(
          phase: DictationPhase.error,
          messageFa: 'برای تایپ صوتی باید اجازه دسترسی به میکروفون بدهید.',
        ),
      );
      return;
    }
    try {
      await engine.start(_modelPaths!);
      _segment.restart();
      _partialSub = engine.partials.listen((text) {
        _segment.update(text);
        emit(state.copyWith(partialText: text));
      });
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      _session.start();
      _audioSub = stream.listen((chunk) {
        // Pause = drop microphone frames; the engine session and the
        // live transcript stay intact for resume.
        if (_session.acceptsFrames) engine.feedPcm16(chunk);
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        _session.tick();
        if (!isClosed) {
          emit(state.copyWith(elapsedLabel: _session.elapsedLabel));
        }
      });
      emit(
        state.copyWith(
          phase: DictationPhase.listening,
          partialText: '',
          finalText: '',
          elapsedLabel: '00:00',
          messageFa: null,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          phase: DictationPhase.error,
          messageFa: 'شروع ضبط صدا ممکن نشد.',
        ),
      );
    }
  }

  /// «مکث»: stops feeding microphone frames and freezes the timer;
  /// the live transcript is kept.
  void pauseListening() {
    if (!state.listening) return;
    _session.pause();
    emit(state.copyWith(phase: DictationPhase.paused));
  }

  /// «ادامه»: resumes frame feeding in the same session/transcript.
  void resumeListening() {
    if (!state.paused) return;
    _session.resume();
    emit(state.copyWith(phase: DictationPhase.listening));
  }

  /// «لغو»: discards the recording and its live text; nothing is
  /// inserted into the document.
  Future<void> cancelListening() async {
    if (!state.recording) return;
    _timer?.cancel();
    _session.finish();
    _segment.restart();
    await _audioSub?.cancel();
    await _recorder.stop();
    await _partialSub?.cancel();
    try {
      await engine.stop(); // discard refined text on purpose
    } catch (_) {}
    emit(
      state.copyWith(
        phase: DictationPhase.idle,
        partialText: '',
        finalText: '',
        elapsedLabel: '00:00',
        messageFa: 'ضبط لغو شد و متنی درج نشد.',
      ),
    );
  }

  /// «ری‌استارت»: discards only this dictation turn's segment and
  /// starts a fresh engine session; document text is untouched
  /// (insertion happens once, at stop).
  Future<void> restartListening() async {
    if (!state.recording) return;
    _segment.restart();
    _session.start();
    await _partialSub?.cancel();
    try {
      await engine.stop(); // discard this turn's transcript
      await engine.start(_modelPaths!);
    } catch (_) {
      emit(
        state.copyWith(
          phase: DictationPhase.error,
          partialText: '',
          messageFa: 'شروع دوباره ضبط ممکن نشد.',
        ),
      );
      return;
    }
    _partialSub = engine.partials.listen((text) {
      _segment.update(text);
      emit(state.copyWith(partialText: text));
    });
    emit(
      state.copyWith(
        phase: DictationPhase.listening,
        partialText: '',
        elapsedLabel: '00:00',
        messageFa: null,
      ),
    );
  }

  Future<void> stopListening() async {
    if (!state.recording) return;
    emit(state.copyWith(phase: DictationPhase.refining));
    _timer?.cancel();
    _session.finish();
    await _audioSub?.cancel();
    await _recorder.stop();
    await _partialSub?.cancel();
    try {
      final refined = await engine.stop();
      final text = VoiceCommands.apply(refined);
      if (text.isNotEmpty) onFinalText(text);
      emit(
        state.copyWith(
          phase: DictationPhase.idle,
          partialText: '',
          finalText: text,
          elapsedLabel: '00:00',
          messageFa: text.isEmpty ? 'متنی از صدا تشخیص داده نشد.' : null,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          phase: DictationPhase.error,
          messageFa: 'تبدیل صدا به متن کامل نشد.',
        ),
      );
    }
  }

  /// Imports an audio file and transcribes it into the document.
  Future<void> transcribeAudioFile(String path) async {
    if (state.engineInfo?.ready != true) {
      await probe();
      if (state.engineInfo?.ready != true) return;
    }
    emit(state.copyWith(phase: DictationPhase.refining));
    try {
      final text = VoiceCommands.apply(
        await engine.transcribeWavFile(_modelPaths!, path),
      );
      if (text.isNotEmpty) onFinalText(text);
      emit(
        state.copyWith(
          phase: DictationPhase.idle,
          messageFa: text.isEmpty ? 'متنی از فایل صوتی تشخیص داده نشد.' : null,
        ),
      );
    } on FormatException catch (e) {
      emit(state.copyWith(phase: DictationPhase.error, messageFa: e.message));
    } catch (_) {
      emit(
        state.copyWith(
          phase: DictationPhase.error,
          messageFa: 'تبدیل فایل صوتی به متن ممکن نشد.',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    await _audioSub?.cancel();
    await _partialSub?.cancel();
    await _recorder.dispose();
    engine.dispose();
    return super.close();
  }
}
