import 'dart:async';

abstract class BridgeSocket {
  bool get isOpen;
  Stream<dynamic> get stream;
  void sendText(String data);
  Future<void> close();
}

Future<BridgeSocket> connectBridgeSocket(String url, Duration timeout) {
  throw UnsupportedError(
    'Live Termux WebSocket bridge requires Android/desktop. Tap "Try Demo" in the web preview.',
  );
}
