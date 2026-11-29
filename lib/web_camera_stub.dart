import 'package:flutter/widgets.dart';

class WebCameraDeniedException implements Exception {
  const WebCameraDeniedException();
}

class WebCameraController {
  bool get isInitialized => false;

  Future<void> initialize() async {
    throw UnsupportedError('WebCameraController is only supported on web.');
  }

  Widget buildView() {
    throw UnsupportedError('WebCameraController is only supported on web.');
  }

  void dispose() {}
}
