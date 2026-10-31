class SonioxTranscription {
  final List<TranscriptionToken> tokens;

  SonioxTranscription({required this.tokens});

  factory SonioxTranscription.fromMap(Map<String, dynamic> map) {
    List rawTokens = map['tokens'];
    var tokens = rawTokens.map((x) => TranscriptionToken.fromMap(x));
    return SonioxTranscription(tokens: tokens.toList());
  }

  Iterable<TranscriptionToken> get finalTokens {
    return tokens.where((x) => x.isFinal);
  }

  Iterable<TranscriptionToken> get nonFinalTokens {
    return tokens.where((x) => !x.isFinal);
  }

  String get finalText {
    return finalTokens.map((x) => x.text).join('');
  }

  String get nonFinalText {
    return nonFinalTokens.map((x) => x.text).join('');
  }

  bool get isEmpty => finalText.isEmpty && nonFinalText.isEmpty;

  bool get isNotEmpty => !isEmpty;

  bool get hasEndpoint => tokens.any((token) => token.isEndpoint);
}

class TranscriptionToken {
  final String text;
  final bool isFinal;
  final double confidence;
  final String? speaker;
  final int? startMs;
  final int? endMs;

  TranscriptionToken({
    required this.text,
    required this.isFinal,
    required this.confidence,
    this.speaker,
    this.startMs,
    this.endMs,
  });

  factory TranscriptionToken.fromMap(Map<String, dynamic> map) {
    return TranscriptionToken(
      text: map['text'] as String? ?? '',
      isFinal: map['is_final'] == true,
      // Os campos numéricos são OPCIONAIS no protocolo: o token traduzido
      // (`translation_status: "translation"`) não traz `confidence` nem
      // `start_ms`/`end_ms`. Cast cru aqui derrubava o parse do evento inteiro
      // — com tradução ligada, cada evento traduzido virava exceção não
      // tratada e nenhum token chegava aos listeners.
      confidence: (map['confidence'] as num?)?.toDouble() ?? 0,
      speaker: map['speaker'] as String?,
      startMs: (map['start_ms'] as num?)?.toInt(),
      endMs: (map['end_ms'] as num?)?.toInt(),
    );
  }

  bool get isEndpoint => text == '<end>';
}
