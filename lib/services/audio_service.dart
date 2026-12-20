import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'sound_synthesizer.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal() {
    _initAudio();
  }

  final AudioPlayer _player = AudioPlayer();
  bool isSoundEnabled = true;

  bool get soundEnabled => isSoundEnabled;
  void toggleSound() {
    isSoundEnabled = !isSoundEnabled;
  }

  late final Uint8List _moveWav;
  late final Uint8List _captureWav;
  late final Uint8List _checkWav;
  late final Uint8List _castleWav;
  late final Uint8List _gameOverWav;

  void _initAudio() {
    _moveWav = SoundSynthesizer.createMoveSound();
    _captureWav = SoundSynthesizer.createCaptureSound();
    _checkWav = SoundSynthesizer.createCheckSound();
    _castleWav = SoundSynthesizer.createCastleSound();
    _gameOverWav = SoundSynthesizer.createGameOverSound();
  }

  Future<void> playMove() async {
    HapticFeedback.lightImpact();
    if (!isSoundEnabled) return;
    try {
      await _player.stop();
      await _player.play(BytesSource(_moveWav));
    } catch (_) {}
  }

  Future<void> playCapture() async {
    HapticFeedback.mediumImpact();
    if (!isSoundEnabled) return;
    try {
      await _player.stop();
      await _player.play(BytesSource(_captureWav));
    } catch (_) {}
  }

  Future<void> playCheck() async {
    HapticFeedback.heavyImpact();
    if (!isSoundEnabled) return;
    try {
      await _player.stop();
      await _player.play(BytesSource(_checkWav));
    } catch (_) {}
  }

  Future<void> playCastle() async {
    HapticFeedback.mediumImpact();
    if (!isSoundEnabled) return;
    try {
      await _player.stop();
      await _player.play(BytesSource(_castleWav));
    } catch (_) {}
  }

  Future<void> playCheckmate() => playGameOver();

  Future<void> playGameOver() async {
    HapticFeedback.vibrate();
    if (!isSoundEnabled) return;
    try {
      await _player.stop();
      await _player.play(BytesSource(_gameOverWav));
    } catch (_) {}
  }
}
