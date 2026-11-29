import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class WebCameraDeniedException implements Exception {
  const WebCameraDeniedException();
}

class WebCameraController {
  static int _nextId = 0;

  web.MediaStream? _stream;
  web.HTMLVideoElement? _video;
  String? _viewType;

  bool get isInitialized => _viewType != null && _stream != null;

  bool _isPermissionDenied(Object error) {
    if (error.isA<web.DOMException>()) {
      final name = (error as web.DOMException).name;
      if (name == 'NotAllowedError' || name == 'PermissionDeniedError') {
        return true;
      }
    }
    final text = error.toString();
    return text.contains('NotAllowedError') ||
        text.contains('PermissionDeniedError');
  }

  Future<void> initialize() async {
    final mediaDevices = web.window.navigator.mediaDevices;

    web.MediaStream stream;
    try {
      stream = await mediaDevices
          .getUserMedia(
            web.MediaStreamConstraints(
              audio: false.toJS,
              video: {'facingMode': 'user'}.jsify()!,
            ),
          )
          .toDart;
    } catch (e) {
      if (_isPermissionDenied(e)) {
        throw const WebCameraDeniedException();
      }
      try {
        stream = await mediaDevices
            .getUserMedia(
              web.MediaStreamConstraints(audio: false.toJS, video: true.toJS),
            )
            .toDart;
      } catch (fallbackError) {
        if (_isPermissionDenied(fallbackError)) {
          throw const WebCameraDeniedException();
        }
        rethrow;
      }
    }

    final video = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..playsInline = true
      ..setAttribute('autoplay', '')
      ..setAttribute('muted', '')
      ..setAttribute('playsinline', '')
      ..srcObject = stream
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.pointerEvents = 'none';

    final container = web.HTMLDivElement()
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.overflow = 'hidden'
      ..style.pointerEvents = 'none'
      ..append(video);

    final viewType = 'web-camera-feed-${_nextId++}';
    ui_web.platformViewRegistry.registerViewFactory(
      viewType,
      (int _) => container,
    );

    _stream = stream;
    _video = video;
    _viewType = viewType;
  }

  Widget buildView() {
    return SizedBox.expand(
      child: IgnorePointer(
        child: HtmlElementView(
          viewType: _viewType!,
          onPlatformViewCreated: (_) {
            _video?.play().toDart.catchError((_) => null);
          },
        ),
      ),
    );
  }

  void dispose() {
    final tracks = _stream?.getTracks().toDart ?? const [];
    for (final track in tracks) {
      track.stop();
    }
    _stream = null;
    if (_video != null) {
      _video!.srcObject = null;
      _video = null;
    }
    _viewType = null;
  }
}
