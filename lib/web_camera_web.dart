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

  String? _domExceptionName(Object error) {
    if (error.isA<web.DOMException>()) {
      return (error as web.DOMException).name;
    }
    return null;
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
      final name = _domExceptionName(e);
      if (name == 'NotAllowedError' || name == 'PermissionDeniedError') {
        throw const WebCameraDeniedException();
      }
      if (name == 'OverconstrainedError' || name == 'NotFoundError') {
        try {
          stream = await mediaDevices
              .getUserMedia(
                web.MediaStreamConstraints(audio: false.toJS, video: true.toJS),
              )
              .toDart;
        } catch (fallbackError) {
          final fallbackName = _domExceptionName(fallbackError);
          if (fallbackName == 'NotAllowedError' ||
              fallbackName == 'PermissionDeniedError') {
            throw const WebCameraDeniedException();
          }
          rethrow;
        }
      } else {
        rethrow;
      }
    }

    final video = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..playsInline = true
      ..srcObject = stream
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.pointerEvents = 'none';

    final viewType = 'web-camera-feed-${_nextId++}';
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) => video);

    try {
      await video.play().toDart;
    } catch (_) {
      // Autoplay may already be active once attached to the DOM.
    }

    _stream = stream;
    _video = video;
    _viewType = viewType;
  }

  Widget buildView() {
    return SizedBox.expand(
      child: IgnorePointer(child: HtmlElementView(viewType: _viewType!)),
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
