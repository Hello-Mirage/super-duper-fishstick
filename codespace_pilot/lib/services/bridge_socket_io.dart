import 'dart:async';
import 'dart:io';

abstract class BridgeSocket {
  bool get isOpen;
  Stream<dynamic> get stream;
  void sendText(String data);
  Future<void> close();
}

class _IoBridgeSocket implements BridgeSocket {
  _IoBridgeSocket(this._socket);

  final WebSocket _socket;

  @override
  bool get isOpen => _socket.readyState == WebSocket.open;

  @override
  Stream<dynamic> get stream => _socket;

  @override
  void sendText(String data) {
    if (isOpen) {
      _socket.add(data);
    }
  }

  @override
  Future<void> close() => _socket.close();
}

Future<BridgeSocket> connectBridgeSocket(String url, Duration timeout) async {
  final socket = await WebSocket.connect(url).timeout(timeout);
  return _IoBridgeSocket(socket);
}
