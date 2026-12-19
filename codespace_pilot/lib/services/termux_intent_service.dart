import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin MethodChannel wrapper around Android's `com.termux.RUN_COMMAND` intent.
class TermuxIntentService {
  static const MethodChannel _channel =
      MethodChannel('dev.codespacepilot.app/termux');

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> isTermuxInstalled() async {
    if (!isSupported) return false;
    try {
      final result = await _channel.invokeMethod<bool>('isTermuxInstalled');
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openTermux() async {
    if (!isSupported) return false;
    try {
      final result = await _channel.invokeMethod<bool>('openTermux');
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// Runs a command inside Termux using `com.termux.RUN_COMMAND`.
  /// Requires `allow-external-apps=true` in `~/.termux/termux.properties`.
  Future<bool> runCommand({
    String path = '/data/data/com.termux/files/usr/bin/bash',
    List<String> args = const [],
    String workdir = '/data/data/com.termux/files/home',
    bool background = true,
  }) async {
    if (!isSupported) return false;
    final result = await _channel.invokeMethod<bool>('runCommand', {
      'path': path,
      'args': args,
      'workdir': workdir,
      'background': background,
    });
    return result ?? false;
  }

  /// Attempts to start the bundled Python bridge inside Termux.
  Future<bool> startBridgeDaemon({
    int port = 8765,
    String token = '',
    String scriptPath = '~/codespace_pilot/bridge.py',
  }) {
    final tokenArg = token.isEmpty ? '' : ' --token "$token"';
    final shellCmd = 'python3 $scriptPath --port $port$tokenArg';
    return runCommand(
      args: ['-lc', shellCmd],
      background: false,
    );
  }
}
