import 'package:flutter/services.dart';

/// Platform sound engine contract (implemented natively via Kotlin AudioTrack).
abstract class SoundEngine {
  Future<void> playNote({
    required double freqHz,
    double velocity = 0.7,
    int timbre = 1,
    double pan = 0.0,
  });

  Future<void> setMuted(bool muted);
  Future<void> pause();
  Future<void> resume();
}

/// Platform tactile haptic feedback contract.
abstract class HapticService {
  Future<void> trigger(HapticKind kind);
}

enum HapticKind { detent, snap, crystal, victory }

/// Atomic offline key-value persistence contract.
abstract class KeyValueStore {
  Future<String?> getString(String key);
  Future<bool> putString(String key, String value);
  Future<bool> remove(String key);
}

/// Native Android bridge over MethodChannel('io.lumenfold/native').
/// Gracefully handles MissingPluginException in headless tests or unsupported hosts.
class NativePlatformBridge implements SoundEngine, HapticService, KeyValueStore {
  static const MethodChannel _channel = MethodChannel('io.lumenfold/native');

  @override
  Future<void> playNote({
    required double freqHz,
    double velocity = 0.7,
    int timbre = 1,
    double pan = 0.0,
  }) async {
    try {
      await _channel.invokeMethod<void>('playNote', {
        'freq': freqHz,
        'vel': velocity,
        'timbre': timbre,
        'pan': pan,
      });
    } on MissingPluginException {
      // Safe no-op in headless widget tests.
    } on PlatformException {
      // Non-fatal audio platform error.
    }
  }

  @override
  Future<void> setMuted(bool muted) async {
    try {
      await _channel.invokeMethod<void>('setAudioMuted', {'muted': muted});
    } on MissingPluginException {
      // No-op.
    } on PlatformException {
      // No-op.
    }
  }

  @override
  Future<void> pause() async {
    try {
      await _channel.invokeMethod<void>('pauseAudio');
    } on MissingPluginException {
      // No-op.
    } on PlatformException {
      // No-op.
    }
  }

  @override
  Future<void> resume() async {
    try {
      await _channel.invokeMethod<void>('resumeAudio');
    } on MissingPluginException {
      // No-op.
    } on PlatformException {
      // No-op.
    }
  }

  @override
  Future<void> trigger(HapticKind kind) async {
    try {
      await _channel.invokeMethod<void>('haptic', {'kind': kind.name});
    } on MissingPluginException {
      // Fallback to Flutter's built-in HapticFeedback safely.
      if (kind == HapticKind.detent) {
        await HapticFeedback.selectionClick();
      } else {
        await HapticFeedback.lightImpact();
      }
    } on PlatformException {
      // No-op.
    }
  }

  @override
  Future<String?> getString(String key) async {
    try {
      return await _channel.invokeMethod<String>('storageGet', {'key': key});
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> putString(String key, String value) async {
    try {
      final result = await _channel.invokeMethod<bool>('storagePut', {
        'key': key,
        'value': value,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> remove(String key) async {
    try {
      final result = await _channel.invokeMethod<bool>('storageRemove', {
        'key': key,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

/// Deterministic in-memory implementations for unit & widget testing.
class InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _data = {};

  InMemoryKeyValueStore([Map<String, String>? initial]) {
    if (initial != null) _data.addAll(initial);
  }

  @override
  Future<String?> getString(String key) async => _data[key];

  @override
  Future<bool> putString(String key, String value) async {
    _data[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    _data.remove(key);
    return true;
  }
}

class FakeSoundEngine implements SoundEngine {
  final List<({double freqHz, double velocity, int timbre, double pan})> notes = [];
  bool muted = false;
  int pauseCount = 0;
  int resumeCount = 0;

  @override
  Future<void> playNote({
    required double freqHz,
    double velocity = 0.7,
    int timbre = 1,
    double pan = 0.0,
  }) async {
    if (!muted) {
      notes.add((freqHz: freqHz, velocity: velocity, timbre: timbre, pan: pan));
    }
  }

  @override
  Future<void> setMuted(bool muted) async {
    this.muted = muted;
  }

  @override
  Future<void> pause() async {
    pauseCount++;
  }

  @override
  Future<void> resume() async {
    resumeCount++;
  }
}

class FakeHapticService implements HapticService {
  final List<HapticKind> events = [];

  @override
  Future<void> trigger(HapticKind kind) async {
    events.add(kind);
  }
}
