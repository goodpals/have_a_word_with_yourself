import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'web_camera.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Have A Word With Yourself',
      debugShowCheckedModeBanner: false,
      theme: .dark(),
      home: const CameraFeedScreen(),
    );
  }
}

class CameraFeedScreen extends StatefulWidget {
  const CameraFeedScreen({super.key});

  @override
  State<CameraFeedScreen> createState() => _CameraFeedScreenState();
}

class _CameraFeedScreenState extends State<CameraFeedScreen> {
  static const _ultramarine = Color(0xFF2B4BFF);
  static const _brightYellow = Color(0xFFFFEA00);

  static final Uri _inspoUri = Uri.parse(
    'https://youtu.be/Iiaf92Yojuc?si=wYdhbQXohCJjnWyx&t=465',
  );
  static final Uri _srcUri = Uri.parse(
    'https://github.com/goodpals/have_a_word_with_yourself',
  );

  CameraController? _controller;
  WebCameraController? _webController;
  bool _isLoading = false;
  bool _showWithoutCamera = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _askCameraPermission();
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    _webController?.dispose();
    super.dispose();
  }

  bool _isNarrowScreen(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 600;

  BoxConstraints? _dialogConstraints(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    if (screenWidth >= 700 || (kIsWeb && screenWidth >= 600)) {
      return BoxConstraints(maxWidth: screenWidth * 0.5);
    }
    return null;
  }

  Future<void> _askCameraPermission() async {
    final shouldProceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final isNarrow = _isNarrowScreen(context);
        final titleSize = isNarrow ? 22.0 : 28.0;
        final bodySize = isNarrow ? 16.0 : 20.0;
        final buttonSize = isNarrow ? 15.0 : 18.0;

        return AlertDialog(
          scrollable: true,
          constraints: _dialogConstraints(context),
          backgroundColor: _ultramarine,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: _brightYellow, width: 3),
          ),
          title: Text(
            'Camera Permission',
            style: TextStyle(
              color: _brightYellow,
              fontSize: titleSize,
              fontWeight: .bold,
            ),
          ),
          content: Text(
            "Can we use your camera to show your video feed? We won't hack your phone promise xoxo",
            style: TextStyle(
              color: Colors.white,
              fontSize: bodySize,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: TextButton.styleFrom(
                foregroundColor: _brightYellow,
                textStyle: TextStyle(fontSize: buttonSize),
              ),
              child: const Text('No thanks'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: _brightYellow,
                foregroundColor: _ultramarine,
                textStyle: TextStyle(fontSize: buttonSize, fontWeight: .bold),
              ),
              child: const Text('Allow'),
            ),
          ],
        );
      },
    );

    if (!mounted) return;

    if (shouldProceed == true) {
      await _initializeCamera();
    } else {
      setState(() {
        _showWithoutCamera = true;
      });
    }
  }

  Future<void> _initializeCamera() async {
    setState(() {
      _isLoading = true;
      _showWithoutCamera = false;
      _statusMessage = null;
    });

    try {
      if (kIsWeb) {
        final webController = WebCameraController();
        await webController.initialize();

        if (!mounted) {
          webController.dispose();
          return;
        }

        _webController?.dispose();
        setState(() {
          _webController = webController;
          _isLoading = false;
        });
        return;
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _statusMessage = 'No cameras found on this device.';
        });
        return;
      }

      final controller = CameraController(
        cameras.firstWhere(
          (c) => c.lensDirection == .front,
          orElse: () => cameras.firstWhere(
            (c) => c.lensDirection == .external,
            orElse: () => cameras.first,
          ),
        ),
        .medium,
        enableAudio: false,
        fps: 30,
      );

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      await _controller?.dispose();
      setState(() {
        _controller = controller;
        _isLoading = false;
      });
    } on WebCameraDeniedException {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _showWithoutCamera = true;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      if (e.code.contains('AccessDenied')) {
        setState(() {
          _isLoading = false;
          _showWithoutCamera = true;
        });
      } else {
        setState(() {
          _isLoading = false;
          _statusMessage = 'Camera error: ${e.description ?? e.code}';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _statusMessage = 'Could not start the camera: $e';
      });
    }
  }

  Future<void> _openUrl(Uri uri) async {
    final launched = await launchUrl(
      uri,
      mode: kIsWeb ? .platformDefault : .inAppBrowserView,
      webOnlyWindowName: '_blank',
    );
    if (!launched) {
      await launchUrl(uri, mode: .externalApplication);
    }
  }

  WidgetSpan _inlineLink(String label, Uri uri, double fontSize) {
    return WidgetSpan(
      alignment: .baseline,
      baseline: .alphabetic,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => _openUrl(uri),
          child: Text(
            label,
            style: TextStyle(
              color: _brightYellow,
              fontSize: fontSize,
              fontWeight: .bold,
              decoration: .underline,
              decorationColor: _brightYellow,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showInfoModal() async {
    await showDialog<void>(
      context: context,
      builder: (context) {
        final isNarrow = _isNarrowScreen(context);
        final bodySize = isNarrow ? 16.0 : 20.0;
        final buttonSize = isNarrow ? 15.0 : 18.0;

        return AlertDialog(
          scrollable: true,
          constraints: _dialogConstraints(context),
          backgroundColor: _ultramarine,
          shape: RoundedRectangleBorder(
            borderRadius: .circular(20),
            side: const BorderSide(color: _brightYellow, width: 3),
          ),
          content: DefaultTextStyle(
            style: TextStyle(
              color: Colors.white,
              fontSize: bodySize,
              height: 1.45,
            ),
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              children: [
                const Text(
                  "This is a little site you can send to people you think should have a little word with themselves before they chat shit on the internet.\n\nIt doesn't do anything with the video, it's basically a digital mirror, check the source code below if you don't believe me\n\nThat said you should not be so trusting, probably dont share yr camera like this again if it isn't a verified app ok",
                ),
                const SizedBox(height: 16),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Idea by Andrew Maxwell on 8 Out Of 10 Cats ',
                      ),
                      _inlineLink('s14e8', _inspoUri, bodySize),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'check the '),
                      _inlineLink('source code', _srcUri, bodySize),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text("v 1.1"),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: _brightYellow,
                foregroundColor: _ultramarine,
                textStyle: TextStyle(fontSize: buttonSize, fontWeight: .bold),
              ),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFullScreenCameraPreview(CameraController controller) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return Center(child: CameraPreview(controller));
    }

    final isMobile =
        !kIsWeb &&
        (defaultTargetPlatform == .iOS || defaultTargetPlatform == .android);
    final isPortrait =
        isMobile && MediaQuery.orientationOf(context) == .portrait;

    return SizedBox.expand(
      child: ClipRect(
        child: FittedBox(
          fit: .cover,
          child: SizedBox(
            width: isPortrait ? previewSize.height : previewSize.width,
            height: isPortrait ? previewSize.width : previewSize.height,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final webController = _webController;
    final hasWebCamera = webController != null && webController.isInitialized;
    final hasNativeCamera =
        controller != null && controller.value.isInitialized;

    if (hasWebCamera || hasNativeCamera || _showWithoutCamera) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: .expand,
          children: [
            if (hasWebCamera)
              webController.buildView()
            else if (hasNativeCamera)
              _buildFullScreenCameraPreview(controller),
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'HAVE A WORD WITH YOURSELF',
                  textAlign: .center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 48,
                    fontWeight: .bold,
                    shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: .bottomRight,
                child: Padding(
                  padding: const .all(16),
                  child: Material(
                    color: _ultramarine,
                    shape: const CircleBorder(
                      side: BorderSide(color: _brightYellow, width: 3),
                    ),
                    elevation: 4,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _showInfoModal,
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: Transform.rotate(
                          angle: 20 * math.pi / 180,
                          child: const Icon(
                            Icons.question_mark_rounded,
                            color: _brightYellow,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.white)
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: .min,
                  children: [
                    if (_statusMessage != null) ...[
                      Text(
                        _statusMessage!,
                        textAlign: .center,
                        style: const TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _askCameraPermission,
                        child: const Text(
                          'Hi you need to share your camera to use this site',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}
