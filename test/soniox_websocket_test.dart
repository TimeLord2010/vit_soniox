import 'dart:async';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vit_soniox/vit_soniox.dart';

class FakeWebsocket with WebsocketContract {
  final _incoming = StreamController<String>();
  final sent = <String>[];
  Object? connectError;

  void receive(String message) => _incoming.add(message);

  @override
  Future<void> connect(String url) async {
    if (connectError != null) throw connectError!;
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
}
