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
    await websocket.connect(url);

    try {
      isConnected = true;
      isConnecting = false;

      _send(config.toMap);

      websocket.stream.listen((message) {
        _rawMessageController.add(message);

        // Decode JSON string into a map
        final decoded = jsonDecode(message);

        if (decoded case {
          'error_code': String errorCode,
          'error_message': String errorMessage,
        }) {
          final error = SonioxError(
            code: int.tryParse(errorCode) ?? 0,
            message: errorMessage,
          );
          _errorController.add(error);
        } else if (decoded case {'tokens': List tokens}) {
          var parsedTokens = tokens.map((x) => TranscriptionToken.fromMap(x));
          var transcription = SonioxTranscription(
            tokens: parsedTokens.toList(),
          );
          if (transcription.isNotEmpty) {
            _transcriptionController.add(transcription);
          }
        } else {
          print('---- Unhandled event: $message');
        }
      });
    } on TimeoutException {
      disconnect();
    }
  }

  void disconnect() {
    isConnected = false;
    isConnecting = false;
    websocket.close();
    _transcriptionController.close();
    _rawMessageController.close();
    _errorController.close();
  }

  void addAudio(Uint8List data) => websocket.sendBinary(data);

  void _send(Map<String, dynamic> data) => websocket.send(jsonEncode(data));
}
