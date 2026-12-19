import 'dart:async';
import 'dart:convert';

import 'bridge_socket_stub.dart'
    if (dart.library.io) 'bridge_socket_io.dart';

/// Real bidirectional WebSocket client talking to `termux_bridge/bridge.py`
/// over loopback (`ws://127.0.0.1:8765`) on Android/desktop.
class BridgeClient {
  BridgeSocket? _socket;
  StreamSubscription<dynamic>? _subscription;
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get events => _events.stream;
  bool get isConnected => _socket?.isOpen ?? false;

  Future<void> connect({
    required String url,
    String token = '',
    Duration timeout = const Duration(seconds: 6),
  }) async {
    await disconnect();
    final socket = await connectBridgeSocket(url, timeout);
    _socket = socket;

    _subscription = socket.stream.listen(
      (dynamic data) {
        if (data is! String) return;
        try {
          final decoded = jsonDecode(data);
          if (decoded is Map<String, dynamic>) {
            _events.add(decoded);
          }
        } catch (_) {
          _events.add({'type': 'output', 'data': data});
        }
      },
      onError: (Object error) {
        _events.add({'type': 'error', 'message': 'Bridge error: $error'});
      },
      onDone: () {
        _events.add({
          'type': 'bridge_closed',
          'message': 'Disconnected from Termux bridge.',
        });
      },
      cancelOnError: false,
    );

    if (token.isNotEmpty) {
      send({'type': 'auth', 'token': token});
    }
  }

  void send(Map<String, dynamic> payload) {
    final socket = _socket;
    if (socket == null || !socket.isOpen) return;
    socket.sendText(jsonEncode(payload));
  }

  void checkEnv() => send({'type': 'check_env'});

  void listCodespaces() => send({'type': 'list_codespaces'});

  void sshConnect(String codespaceName, {int cols = 80, int rows = 28}) {
    send({
      'type': 'ssh_connect',
      'codespace': codespaceName,
      'cols': cols,
      'rows': rows,
    });
  }

  void sendInput(String data) {
    send({'type': 'send_input', 'data': data});
  }

  void resize(int cols, int rows) {
    send({'type': 'resize', 'cols': cols, 'rows': rows});
  }

  void disconnectSsh() => send({'type': 'disconnect'});

  Future<void> disconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    final socket = _socket;
    _socket = null;
    if (socket != null) {
      await socket.close();
    }
  }

  Future<void> dispose() async {
    await disconnect();
    await _events.close();
  }
}
