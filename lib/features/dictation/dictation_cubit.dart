import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../core/voice_commands.dart';
import 'model_manager.dart';
import 'tinyasr_engine.dart';

enum DictationPhase { idle, probing, downloading, listening, refining, error }

class DictationState extends Equatable {
  const DictationState({
    this.phase = DictationPhase.idle,
    this.engineInfo,
    this.downloadProgress = 0,
    this.partialText = '',
    this.messageFa,
  });

  final DictationPhase phase;
  final EngineInfo? engineInfo;
  final double downloadProgress;
  final String partialText;
  final String? messageFa;

  bool get listening => phase == DictationPhase.listening;

  DictationState copyWith({
    DictationPhase? phase,
    EngineInfo? engineInfo,
    double? downloadProgress,
    String? partialText,
    String? messageFa,
  }) => DictationState(
    phase: phase ?? this.phase,
    engineInfo: engineInfo ?? this.engineInfo,
    downloadProgress: downloadProgress ?? this.downloadProgress,
    partialText: partialText ?? this.partialText,
    messageFa: messageFa,
  );

  @override
  List<Object?> get props => [
    phase,
    engineInfo?.status,
    downloadProgress,
    partialText,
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

  Future<void> probe() async {
    emit(state.copyWith(phase: DictationPhase.probing));
    _modelPaths = await modelManager.existingPaths();
    final info = await engine.probe(_modelPaths);
    emit(
      state.copyWith(
        phase: DictationPhase.idle,
        engineInfo: info,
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
      _partialSub = engine.partials.listen(
        (text) => emit(state.copyWith(partialText: text)),
      );
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      _audioSub = stream.listen(engine.feedPcm16);
      emit(
        state.copyWith(
          phase: DictationPhase.listening,
          partialText: '',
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

  Future<void> stopListening() async {
    if (!state.listening) return;
    emit(state.copyWith(phase: DictationPhase.refining));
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
    await _audioSub?.cancel();
    await _partialSub?.cancel();
    await _recorder.dispose();
    engine.dispose();
    return super.close();
  }
}
