import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Monitors network connectivity and exposes a [isConnected] stream.
/// Consume via [getIt<ConnectivityService>()] or listen in a StatefulWidget.
class ConnectivityService {
  ConnectivityService() {
    _init();
  }

  final Connectivity _connectivity = Connectivity();
  final StreamController<bool> _controller =
      StreamController<bool>.broadcast();

  bool _isConnected = true;

  bool get isConnected => _isConnected;
  Stream<bool> get statusStream => _controller.stream;

  void _init() {
    _connectivity.onConnectivityChanged.listen((List<ConnectivityResult> results) {
      final connected =
          results.any((r) => r != ConnectivityResult.none);
      if (connected != _isConnected) {
        _isConnected = connected;
        _controller.add(_isConnected);
        debugPrint('[Connectivity] Online: $_isConnected');
      }
    });

    // Check immediately on startup
    _connectivity.checkConnectivity().then((results) {
      _isConnected = results.any((r) => r != ConnectivityResult.none);
      _controller.add(_isConnected);
    });
  }

  void dispose() {
    _controller.close();
  }
}
