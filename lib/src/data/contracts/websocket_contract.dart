import 'dart:typed_data';

/// Contract for WebSocket implementations used by [SonioxWebsocket].
///
/// Implement this mixin to provide a custom WebSocket transport layer,
/// for example using a platform-specific package or a mock for testing.
mixin WebsocketContract {
  /// Opens the WebSocket connection to [url].
  ///
  /// Should complete once the connection is established and ready to use.
  /// Throw if the connection cannot be established.
  Future<void> connect(String url);

  /// Closes the WebSocket connection and releases any underlying resources.
  ///
  /// Should be idempotent — calling it on an already-closed connection must
  /// not throw.
  void close();

  /// Sends raw binary [data] over the connection.
  ///
  /// Used to stream PCM audio frames to the Soniox server.
  void sendBinary(Uint8List data);

  /// Sends a text [data] message over the connection.
  ///
  /// Used to transmit the session configuration JSON at the start of a session.
  void send(String data);

  /// Emits text messages received from the server.
  ///
  /// Each event is a JSON-encoded Soniox response containing transcription
  /// tokens. The stream should close when the connection is terminated.
  Stream<String> get stream;
}
