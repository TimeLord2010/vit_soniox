class SonioxSessionConfig {
  /// Chave usada pelo TRANSPORTE para autenticar a conexão (header ou
  /// subprotocolo). Não vai no `start`: o Soniox recusa conexão sem chave a
  /// partir de 15/01/2027 e a chave no primeiro frame deixa de valer.
  final String apiKey;

  /// Input audio config
  final AudioConfig audio;
  final String model;
  final bool speakerDiarization;

  /// List of languages used to help transcription, in ISO language code format.
  ///
  /// Examples: en, es, ...
  final List<String> languageHints;

  /// When [languageStrict] is set to true, the model will strongly prefer
  /// producing output only in the specified languages in [languageHints].
  final bool languageStrict;

  final bool languageIdentification;

  /// Endpoint detection lets you know when a speaker has finished speaking.
  final bool endpointDetection;

  /// Maximum delay between the end of speech and returned endpoint.
  ///
  /// Allowed values for maximum delay are between 500ms and 3000ms.
  final int maxEndpointDelayMs;

  final SessionContext? context;

  /// Escape hatch for Soniox session parameters not yet covered by this class.
  ///
  /// Any key-value pairs provided here are merged into the session payload
  /// alongside the typed fields. Use this when Soniox introduces a new
  /// parameter that the package does not expose yet — pass it directly
  /// without waiting for a package update.
  ///
  /// Keys in [extraParams] override typed fields that share the same name,
  /// so handle with care.
  ///
  /// Example:
  /// ```dart
  /// extraParams: {'new_feature_flag': true, 'custom_timeout_ms': 5000}
  /// ```
  final Map<String, dynamic> extraParams;

  SonioxSessionConfig({
    required this.apiKey,
    required this.audio,
    this.model = 'stt-rt-v4',
    this.languageIdentification = false,
    this.speakerDiarization = false,
    this.languageStrict = true,
    this.languageHints = const [],
    this.context,
    this.endpointDetection = false,
    this.maxEndpointDelayMs = 2000,
    this.extraParams = const {},
  });

  Map<String, dynamic> get toMap {
    return {
      'model': model,
      'enable_speaker_diarization': speakerDiarization,
      'language_hints': languageHints,
      'language_hints_strict': languageHints.isEmpty ? false : languageStrict,
      'enable_language_identification': languageIdentification,
      'enable_endpoint_detection': endpointDetection,
      if (endpointDetection) 'max_endpoint_delay_ms': maxEndpointDelayMs,
      ...audio.toMap,
      'context': ?context?.toMap,
      ...extraParams,
    };
  }
}

class AudioConfig {
  /// Supported formats: auto, aac, aiff, amr, asf, flac, mp3, ogg, wav, webm.
  ///
  /// Learn more on:
  /// https://soniox.com/docs/stt/rt/real-time-transcription#audio-formats
  final String audioFormat;
  final int sampleRate;
  final int numChannels;

  AudioConfig({
    required this.audioFormat,
    required this.sampleRate,
    required this.numChannels,
  });

  factory AudioConfig.pcms16le({int sampleRate = 16000, int numChannels = 1}) {
    return AudioConfig(
      audioFormat: 'pcm_s16le',
      sampleRate: sampleRate,
      numChannels: numChannels,
    );
  }

  Map<String, dynamic> get toMap {
    return {
      'audio_format': audioFormat,
      'sample_rate': sampleRate,
      'num_channels': numChannels,
    };
  }
}

class SessionContext {
  final String? text;
  final List<String>? terms;

  SessionContext({required this.text, required this.terms});

  Map<String, dynamic> get toMap {
    return {'text': ?text, 'terms': ?terms};
  }
}
