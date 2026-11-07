import 'dart:async';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vit_soniox/vit_soniox.dart';

class FakeWebsocket with WebsocketContract {
  final _incoming = StreamController<String>();
  final sent = <String>[];
  Object? connectError;

  /// Segura o `connect` até o teste liberar, para exercitar a corrida com
  /// `disconnect`.
  Completer<void>? connectGate;

  void receive(String message) => _incoming.add(message);

  @override
  Future<void> connect(String url, {String? apiKey}) async {
    if (connectError != null) throw connectError!;
    if (connectGate != null) await connectGate!.future;
  }

  @override
  void close() {}

  @override
  void send(String data) => sent.add(data);

  @override
  void sendBinary(Uint8List data) {}

  @override
  Stream<String> get stream => _incoming.stream;
}

SonioxWebsocket _session(FakeWebsocket websocket) => SonioxWebsocket(
  SonioxSessionConfig(apiKey: 'key', audio: AudioConfig.pcms16le()),
  websocket: websocket,
);

void main() {
  test('emits an error when Soniox sends an int error_code', () async {
    final websocket = FakeWebsocket();
    final session = _session(websocket);
    final errors = <SonioxError>[];
    final transcriptions = <SonioxTranscription>[];
    session.errors.listen(errors.add);
    session.transcription.listen(transcriptions.add);

    session.connect();
    await pumpEventQueue();
    websocket.receive(
      '{"tokens":[],"final_audio_proc_ms":0,"total_audio_proc_ms":0,'
      '"error_code":401,"error_type":"unauthenticated",'
      '"error_message":"Incorrect API key provided."}',
    );
    await pumpEventQueue();

    expect(errors, hasLength(1));
    expect(errors.single.code, 401);
    expect(errors.single.message, 'Incorrect API key provided.');
    expect(transcriptions, isEmpty);
  });

  test('still accepts a String error_code', () async {
    final websocket = FakeWebsocket();
    final session = _session(websocket);
    final errors = <SonioxError>[];
    session.errors.listen(errors.add);

    session.connect();
    await pumpEventQueue();
    websocket.receive('{"error_code":"408","error_message":"Timeout"}');
    await pumpEventQueue();

    expect(errors.single.code, 408);
    expect(errors.single.message, 'Timeout');
  });

  test('emits transcriptions for token messages', () async {
    final websocket = FakeWebsocket();
    final session = _session(websocket);
    final transcriptions = <SonioxTranscription>[];
    session.transcription.listen(transcriptions.add);

    session.connect();
    await pumpEventQueue();
    websocket.receive(
      '{"tokens":[{"text":"Hi","start_ms":0,"end_ms":10,'
      '"confidence":0.9,"is_final":true}]}',
    );
    await pumpEventQueue();

    expect(transcriptions.single.finalText, 'Hi');
  });

  test('reports a failed connect and allows retrying', () async {
    final websocket = FakeWebsocket()
      ..connectError = TimeoutException('no answer');
    final session = _session(websocket);
    final errors = <SonioxError>[];
    session.errors.listen(errors.add);

    session.connect();
    await pumpEventQueue();

    expect(errors, hasLength(1));
    expect(session.isConnected, isFalse);
    expect(session.isConnecting, isFalse);

    websocket.connectError = null;
    session.connect();
    await pumpEventQueue();
    expect(session.isConnected, isTrue);
    expect(websocket.sent, hasLength(1));
  });

  // Tradução: o token traduzido vem sem `confidence` nem `start_ms`/`end_ms`.
  // Antes o cast cru estourava e o evento inteiro era perdido.
  test('accepts a translated token without timestamps or confidence', () async {
    final websocket = FakeWebsocket();
    final session = _session(websocket);
    final transcriptions = <SonioxTranscription>[];
    session.transcription.listen(transcriptions.add);

    session.connect();
    await pumpEventQueue();
    websocket.receive(
      '{"tokens":[{"text":"Good","is_final":true,"language":"en",'
      '"translation_status":"translation","source_language":"pt"}]}',
    );
    await pumpEventQueue();

    final token = transcriptions.single.tokens.single;
    expect(token.text, 'Good');
    expect(token.isFinal, isTrue);
    expect(token.confidence, 0);
    expect(token.startMs, isNull);
    expect(token.endMs, isNull);
  });

  test('a spoken token without optional fields still parses', () {
    final token = TranscriptionToken.fromMap({'text': 'oi'});

    expect(token.text, 'oi');
    expect(token.isFinal, isFalse);
    expect(token.startMs, isNull);
  });

  test('disconnect while connecting does not send on a closed socket', () async {
    final gate = Completer<void>();
    final websocket = FakeWebsocket()..connectGate = gate;
    final session = _session(websocket);

    session.connect();
    await pumpEventQueue();
    session.disconnect();

    gate.complete();
    await pumpEventQueue();

    // Sem o guarda, `_send` estourava "Cannot add event after closing" no sink
    // já fechado (o app reconstrói a sessão no fim da captura).
    expect(websocket.sent, isEmpty);
    expect(session.isConnected, isFalse);
  });

  test('a message arriving after disconnect is dropped silently', () async {
    final websocket = FakeWebsocket();
    final session = _session(websocket);
    final transcriptions = <SonioxTranscription>[];
    session.transcription.listen(transcriptions.add);

    session.connect();
    await pumpEventQueue();
    websocket.receive(
      '{"tokens":[{"text":"oi","start_ms":0,"end_ms":1,"confidence":1,'
      '"is_final":true}]}',
    );
    await pumpEventQueue();
    expect(transcriptions, hasLength(1));

    session.disconnect();
    websocket.receive(
      '{"tokens":[{"text":" tarde","start_ms":1,"end_ms":2,"confidence":1,'
      '"is_final":true}]}',
    );
    await pumpEventQueue();

    expect(transcriptions, hasLength(1));
  });

  test('tokens of both kinds arrive in one message', () async {
    final websocket = FakeWebsocket();
    final session = _session(websocket);
    final transcriptions = <SonioxTranscription>[];
    session.transcription.listen(transcriptions.add);

    session.connect();
    await pumpEventQueue();
    websocket.receive(
      '{"tokens":['
      '{"text":"Bom dia","start_ms":0,"end_ms":10,"confidence":0.9,'
      '"is_final":true,"translation_status":"original"},'
      '{"text":"Good morning","is_final":true,'
      '"translation_status":"translation"}'
      ']}',
    );
    await pumpEventQueue();

    final tokens = transcriptions.single.tokens;
    expect(tokens, hasLength(2));
    expect(tokens.first.startMs, 0);
    expect(tokens.last.startMs, isNull);
  });
}
