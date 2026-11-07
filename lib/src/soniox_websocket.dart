import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'data/contracts/websocket_contract.dart' show WebsocketContract;
import 'data/error_model.dart' show SonioxError;
import 'data/soniox_session_config.dart' show SonioxSessionConfig;
import 'data/soniox_transcription.dart'
    show SonioxTranscription, TranscriptionToken;

class SonioxWebsocket {
  final SonioxSessionConfig config;
  final WebsocketContract websocket;

  SonioxWebsocket(this.config, {required this.websocket});

  // MARK: State

  bool _isConnected = false;
  bool get isConnected => _isConnected;
  set isConnected(bool value) {
    _isConnected = value;
    _connectionController.add(value);
  }

  bool isConnecting = false;

  /// Session already closed: guards against events (and a config send) that
  /// arrive after [disconnect] closed the controllers.
  bool _closed = false;

  StreamSubscription<String>? _socketSubscription;

  final _connectionController = StreamController<bool>.broadcast();

  final _transcriptionController =
      StreamController<SonioxTranscription>.broadcast();
  final _rawMessageController = StreamController<String>.broadcast();
  final _errorController = StreamController<SonioxError>.broadcast();

  Stream<bool> get connectionStream => _connectionController.stream;

  /// Stream broadcasting SonioxError objects emitted by the server.
  Stream<SonioxError> get errors => _errorController.stream;

  /// Stream broadcasting raw JSON messages received from the WebSocket.
  Stream<String> get rawMessages => _rawMessageController.stream;

  Stream<SonioxTranscription> get transcription =>
      _transcriptionController.stream;

  /// Stream of final transcription text extracted from SonioxTranscription.
  Stream<String> get finalTranscription => transcription
      .where((t) => t.finalText.isNotEmpty)
      .map((t) => t.finalText);

  /// Stream of non‑final transcription text extracted from SonioxTranscription.
  Stream<String> get nonFinaltranscription => transcription
      .where((t) => t.nonFinalText.isNotEmpty)
      .map((t) => t.nonFinalText);

  void connect() async {
    if (isConnected || isConnecting) return;
    isConnecting = true;

    String url = 'wss://stt-rt.soniox.com/transcribe-websocket';
    _closed = false;
    try {
      await websocket.connect(url, apiKey: config.apiKey);
    } catch (e) {
      // The contract lets connect throw (including timeouts). Report it on the
      // errors stream instead of leaving an unhandled exception and a session
      // stuck in isConnecting, which would make every later connect a no-op.
      isConnecting = false;
      _addError(SonioxError(code: 0, message: e.toString()));
      return;
    }

    // The session can be closed while `connect` is still awaiting (the app
    // rebuilds the session at the end of a capture): sending the config then
    // would throw "Cannot add event after closing" on a dead sink.
    if (_closed) {
      websocket.close();
      return;
    }

    isConnected = true;
    isConnecting = false;

    try {
      _send(config.toMap);
    } catch (e) {
      isConnected = false;
      _addError(SonioxError(code: 0, message: e.toString()));
      return;
    }

    _socketSubscription = websocket.stream.listen((message) {
      // Last message of a socket can arrive after `disconnect` closed the
      // controllers; adding there throws into the zone as an unhandled error.
      if (_closed) return;
      _rawMessageController.add(message);

      // Decode JSON string into a map
      final decoded = jsonDecode(message);

      // Soniox sends error_code as an int, and error responses also carry an
      // empty `tokens` list, so this must be checked before the tokens case.
      if (decoded case {'error_code': Object errorCode}) {
        final error = SonioxError(
          code: errorCode is int ? errorCode : int.tryParse('$errorCode') ?? 0,
          message: '${decoded['error_message'] ?? decoded['error_type'] ?? ''}',
        );
        _addError(error);
      } else if (decoded case {'tokens': List tokens}) {
        var parsedTokens = tokens.map((x) => TranscriptionToken.fromMap(x));
        var transcription = SonioxTranscription(
          tokens: parsedTokens.toList(),
        );
        if (transcription.isNotEmpty && !_transcriptionController.isClosed) {
          _transcriptionController.add(transcription);
        }
      } else {
        print('---- Unhandled event: $message');
      }
    });
  }

  void disconnect() {
    _closed = true;
    isConnected = false;
    isConnecting = false;
    _socketSubscription?.cancel();
    _socketSubscription = null;
    websocket.close();
    if (!_transcriptionController.isClosed) _transcriptionController.close();
    if (!_rawMessageController.isClosed) _rawMessageController.close();
    if (!_errorController.isClosed) _errorController.close();
  }

  void addAudio(Uint8List data) => websocket.sendBinary(data);

  void _send(Map<String, dynamic> data) => websocket.send(jsonEncode(data));

  void _addError(SonioxError error) {
    if (!_errorController.isClosed) _errorController.add(error);
  }
}
