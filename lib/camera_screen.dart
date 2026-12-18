import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'gallery_screen.dart';
import 'photo_store.dart';
import 'theme.dart';
import 'widgets.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  static const _zoomSteps = [0.5, 1.0, 2.0, 5.0];

  List<CameraDescription> _cameras = [];
  CameraController? _controller;
  int _index = 0;
  bool _initializing = true;
  bool _everStarted = false;
  bool _away = false;
  bool _busy = false;
  bool _shutterFlash = false;
  bool _permissionDenied = false;
  bool _permanentlyDenied = false;
  bool _controlsHidden = false;
  bool _hintShown = false;
  int _rotMode = 0; // 0 auto, 1 landscape, 2 portrait
  bool? _lastLandscape;
  String? _error;
  FlashMode _flash = FlashMode.off;
  double _minZoom = 1, _maxZoom = 1, _zoom = 1, _baseZoom = 1;
  File? _latest;
  String _toastText = '';
  bool _toastVisible = false;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applyImmersive();
    WakelockPlus.enable(); // screen stays fully awake while the app is open
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _toastTimer?.cancel();
    WakelockPlus.disable();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _applyImmersive() =>
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  @override
  void didChangeMetrics() {
    // Rotation or system bar changes: keep the native window immersive.
    _applyImmersive();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_away) return;
    if (state == AppLifecycleState.paused) {
      final c = _controller;
      if (c != null) {
        _controller = null;
        c.dispose();
      }
    } else if (state == AppLifecycleState.resumed) {
      _applyImmersive();
      WakelockPlus.enable();
      if (_initializing) return;
      if (_permissionDenied) {
        _boot();
      } else if (_controller == null && _cameras.isNotEmpty && _error == null) {
        _startCamera(_cameras[_index]);
      }
    }
  }

  Future<void> _boot() async {
    _initializing = true;
    setState(() {
      _error = null;
      _permissionDenied = false;
    });
    final status = await Permission.camera.request();
    if (!mounted) return;
    if (!status.isGranted) {
      setState(() {
        _initializing = false;
        _permissionDenied = true;
        _permanentlyDenied = status.isPermanentlyDenied;
      });
      return;
    }
    try {
      _cameras = await availableCameras();
    } catch (_) {
      _cameras = [];
    }
    if (!mounted) return;
    if (_cameras.isEmpty) {
      setState(() {
        _initializing = false;
        _error = 'No camera was found on this device.';
      });
      return;
    }
    final back = _cameras
        .indexWhere((c) => c.lensDirection == CameraLensDirection.back);
    _index = back < 0 ? 0 : back;
    await _startCamera(_cameras[_index]);
    _loadLatest();
  }

  Future<void> _releaseCamera() async {
    final c = _controller;
    if (c == null) return;
    _controller = null;
    try {
      c.removeListener(_onCamValue);
    } catch (_) {}
    if (mounted) setState(() {});
    await WidgetsBinding.instance.endOfFrame;
    try {
      await c.dispose();
    } catch (_) {}
  }

  Future<void> _startCamera(CameraDescription d) async {
    _initializing = true;
    await _releaseCamera();
    final c = CameraController(
      d,
      ResolutionPreset.veryHigh,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    try {
      await c.initialize();
      final mn = await c.getMinZoomLevel();
      final mx = await c.getMaxZoomLevel();
      final z = 1.0.clamp(mn, mx).toDouble();
      try {
        await c.setZoomLevel(z);
      } catch (_) {}
      if (d.lensDirection != CameraLensDirection.back) _flash = FlashMode.off;
      try {
        await c.setFlashMode(_flash);
      } catch (_) {
        _flash = FlashMode.off;
      }
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _controller = c;
        _minZoom = mn;
        _maxZoom = mx;
        _zoom = z;
        _error = null;
        _everStarted = true;
        _initializing = false;
      });
      c.addListener(_onCamValue);
      _lastLandscape = null;
      _onCamValue();
    } on CameraException catch (e) {
      try {
        await c.dispose();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _initializing = false;
        if (e.code.startsWith('CameraAccessDenied')) {
          _permissionDenied = true;
        } else {
          _error = 'The camera could not be opened. Another app may be using it.';
        }
      });
    } catch (_) {
      try {
        await c.dispose();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'The camera could not be opened.';
      });
    }
  }

  Future<void> _loadLatest() async {
    final f = await PhotoStore.list();
    if (mounted) setState(() => _latest = f.isEmpty ? null : f.first);
  }

  bool get _hasBoth =>
      _cameras.any((c) => c.lensDirection == CameraLensDirection.back) &&
      _cameras.any((c) => c.lensDirection == CameraLensDirection.front);

  bool get _flashSupported =>
      _controller?.description.lensDirection == CameraLensDirection.back;

  Future<void> _switchCamera() async {
    if (_busy || _initializing || !_hasBoth) return;
    final cur = _cameras[_index].lensDirection;
    final target = cur == CameraLensDirection.back
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    final i = _cameras.indexWhere((c) => c.lensDirection == target);
    if (i < 0) {
      _showToast('No other camera available');
      return;
    }
    _index = i;
    await _startCamera(_cameras[i]);
  }

  Future<void> _cycleFlash() async {
    final c = _controller;
    if (c == null) return;
    if (!_flashSupported) {
      _showToast('Flash is not available on this camera');
      return;
    }
    final next = _flash == FlashMode.off
        ? FlashMode.auto
        : _flash == FlashMode.auto
            ? FlashMode.always
            : FlashMode.off;
    try {
      await c.setFlashMode(next);
      if (mounted) setState(() => _flash = next);
    } on CameraException {
      _showToast('Flash is not available on this camera');
    }
  }

  Future<void> _capture() async {
    final c = _controller;
    if (c == null || _busy || !c.value.isInitialized || c.value.isTakingPicture) {
      return;
    }
    setState(() {
      _busy = true;
      _shutterFlash = true;
    });
    HapticFeedback.lightImpact();
    Future.delayed(const Duration(milliseconds: 110), () {
      if (mounted) setState(() => _shutterFlash = false);
    });
    try {
      final shot = await c.takePicture();
      final (file, inGallery) = await PhotoStore.save(shot.path);
      if (mounted) setState(() => _latest = file);
      _showToast(inGallery ? 'Photo saved' : 'Saved in K-Camera only');
    } on CameraException {
      _showToast('Could not take the photo');
    } catch (_) {
      _showToast('Could not save the photo');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setZoom(double z) {
    final c = _controller;
    if (c == null) return;
    final v = z.clamp(_minZoom, _maxZoom).toDouble();
    setState(() => _zoom = v);
    c.setZoomLevel(v).catchError((_) {});
  }

  void _showToast(String m) {
    if (!mounted) return;
    _toastTimer?.cancel();
    setState(() {
      _toastText = m;
      _toastVisible = true;
    });
    _toastTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _toastVisible = false);
    });
  }

  /// Auto mode: follow the phone's physical position (accelerometer), even
  /// when the system auto-rotate switch is off. Sensor-based orientation
  /// requests ignore the system rotation lock.
  void _onCamValue() {
    final c = _controller;
    if (_rotMode != 0 || c == null) return;
    final d = c.value.deviceOrientation;
    final landscape = d == DeviceOrientation.landscapeLeft ||
        d == DeviceOrientation.landscapeRight;
    if (_lastLandscape == landscape) return;
    _lastLandscape = landscape;
    SystemChrome.setPreferredOrientations(landscape
            ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
            : [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown])
        .then((_) => _applyImmersive());
  }

  void _hideControls() {
    setState(() => _controlsHidden = true);
    if (!_hintShown) {
      _hintShown = true;
      _showToast('Double-tap to show controls');
    }
  }

  void _showControls() {
    if (_controlsHidden) setState(() => _controlsHidden = false);
  }

  Future<void> _cycleRotation() async {
    _rotMode = (_rotMode + 1) % 3;
    if (_rotMode == 0) {
      _lastLandscape = null;
      if (_controller != null) {
        _onCamValue();
      } else {
        await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      }
    } else {
      await SystemChrome.setPreferredOrientations(_rotMode == 1
          ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : [DeviceOrientation.portraitUp]);
    }
    _applyImmersive();
    _showToast(_rotMode == 1
        ? 'Landscape'
        : _rotMode == 2
            ? 'Portrait'
            : 'Auto rotate');
  }

  Future<void> _openGallery() async {
    if (_busy || _initializing) return;
    _away = true;
    await _releaseCamera();
    if (!mounted) return;
    await Navigator.of(context).push(kFadeRoute(const GalleryScreen()));
    _away = false;
    _applyImmersive();
    _loadLatest();
    if (mounted && _cameras.isNotEmpty) await _startCamera(_cameras[_index]);
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final o = MediaQuery.orientationOf(context);
    final c = _controller;
    Widget body;
    if (_away) {
      body = const ColoredBox(color: Colors.black);
    } else if (_permissionDenied) {
      body = _MessageView(
        title: 'Camera access needed',
        message:
            'K-Camera needs the camera to show your live preview. Nothing leaves your phone.',
        button: _permanentlyDenied ? 'Open settings' : 'Allow camera',
        onTap: () => _permanentlyDenied ? openAppSettings() : _boot(),
      );
    } else if (_error != null) {
      body = _MessageView(
        title: 'Camera unavailable',
        message: _error!,
        button: 'Try again',
        onTap: _boot,
      );
    } else if (c == null || !c.value.isInitialized) {
      body = _everStarted
          ? const ColoredBox(color: Colors.black)
          : const _SplashView();
    } else {
      body = _cameraStack(c, o);
    }
    return Scaffold(backgroundColor: Colors.black, body: body);
  }

  Widget _cameraStack(CameraController c, Orientation o) {
    final portrait = o == Orientation.portrait;
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: _showControls,
          onScaleStart: (_) => _baseZoom = _zoom,
          onScaleUpdate: (d) {
            if (d.pointerCount < 2) return;
            _setZoom(_baseZoom * d.scale);
          },
          child: _preview(c, portrait),
        ),
        IgnorePointer(
          child: AnimatedOpacity(
            opacity: _controlsHidden ? 0 : 1,
            duration: const Duration(milliseconds: 180),
            child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: portrait ? Alignment.topCenter : Alignment.centerLeft,
                end: portrait ? Alignment.bottomCenter : Alignment.centerRight,
                colors: const [
                  Color(0x66000000),
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0x99000000),
                ],
                stops: portrait
                    ? const [0, 0.2, 0.65, 1]
                    : const [0, 0.15, 0.7, 1],
              ),
            ),
          ),
          ),
        ),
        IgnorePointer(
          ignoring: _controlsHidden,
          child: AnimatedOpacity(
            opacity: _controlsHidden ? 0 : 1,
            duration: const Duration(milliseconds: 180),
            child: portrait ? _portraitControls() : _landscapeControls(),
          ),
        ),
        IgnorePointer(
          child: AnimatedOpacity(
            opacity: _shutterFlash ? 0.55 : 0,
            duration: const Duration(milliseconds: 90),
            child: const ColoredBox(color: Colors.white),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(top: 74),
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _toastVisible ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: _ToastPill(text: _toastText),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _preview(CameraController c, bool portrait) {
    final ps = c.value.previewSize ?? const Size(4, 3);
    final w = ps.width, h = ps.height; // sensor size is landscape (w > h)
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: portrait ? h : w,
          height: portrait ? w : h,
          child: CameraPreview(c),
        ),
      ),
    );
  }

  Widget _portraitControls() {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [_rotateBtn(), _flashBtn(), _hideBtn()],
          ),
          const Spacer(),
          _zoomChips(),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [_thumbBtn(), _shutterBtn(), _flipBtn()],
          ),
        ],
      ),
    );
  }

  Widget _landscapeControls() {
    return SafeArea(
      minimum: const EdgeInsets.all(16),
      child: Stack(
        children: [
          Align(
            alignment: Alignment.topLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _flashBtn(),
                const SizedBox(width: 12),
                _rotateBtn(),
                const SizedBox(width: 12),
                _hideBtn(),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _flipBtn(),
                const SizedBox(height: 20),
                _shutterBtn(),
                const SizedBox(height: 20),
                _thumbBtn(),
              ],
            ),
          ),
          Align(alignment: Alignment.bottomCenter, child: _zoomChips()),
        ],
      ),
    );
  }

  Widget _flashBtn() {
    final icon = _flash == FlashMode.auto
        ? Icons.flash_auto_rounded
        : _flash == FlashMode.always
            ? Icons.flash_on_rounded
            : Icons.flash_off_rounded;
    return GlassIconButton(
      icon: icon,
      size: 46,
      active: _flash != FlashMode.off,
      dim: !_flashSupported,
      onTap: _cycleFlash,
    );
  }

  Widget _rotateBtn() {
    final icon = _rotMode == 1
        ? Icons.stay_current_landscape_rounded
        : _rotMode == 2
            ? Icons.stay_current_portrait_rounded
            : Icons.screen_rotation_rounded;
    return GlassIconButton(
      icon: icon,
      size: 46,
      active: _rotMode != 0,
      onTap: _cycleRotation,
    );
  }

  Widget _hideBtn() {
    return GlassIconButton(
      icon: Icons.visibility_off_outlined,
      size: 46,
      onTap: _hideControls,
    );
  }

  Widget _flipBtn() {
    if (!_hasBoth) return const SizedBox(width: 54, height: 54);
    return GlassIconButton(
      icon: Icons.flip_camera_android_rounded,
      size: 54,
      square: true,
      onTap: _switchCamera,
    );
  }

  Widget _thumbBtn() {
    final f = _latest;
    return Pressable(
      onTap: _openGallery,
      child: Container(
        width: 54,
        height: 54,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: KColors.glass,
          border: Border.all(color: const Color(0x99FFFFFF), width: 1.5),
        ),
        child: f == null
            ? const Icon(Icons.photo_library_outlined,
                color: Colors.white, size: 24)
            : Image.file(f,
                key: ValueKey(f.path), fit: BoxFit.cover, cacheWidth: 160),
      ),
    );
  }

  Widget _shutterBtn() {
    return Pressable(
      onTap: _capture,
      child: Container(
        width: 80,
        height: 80,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: KColors.gold, width: 3.5),
          boxShadow: const [
            BoxShadow(color: Color(0x66FFC21A), blurRadius: 18),
          ],
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _busy ? const Color(0xB3FFFFFF) : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _zoomChips() {
    final steps = _zoomSteps
        .where((s) => s >= _minZoom - 0.01 && s <= _maxZoom + 0.01)
        .toList();
    if (steps.isEmpty) return const SizedBox.shrink();
    var active = steps.first;
    for (final s in steps) {
      if ((s - _zoom).abs() < (active - _zoom).abs()) active = s;
    }
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: KColors.glass,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final s in steps)
            Pressable(
              onTap: () => _setZoom(s),
              child: Container(
                constraints: const BoxConstraints(minWidth: 46),
                height: 34,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: s == active ? KColors.gold : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  (s == active ? _zoom : s).toStringAsFixed(1),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: s == active ? KColors.ink : Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ToastPill extends StatelessWidget {
  const _ToastPill({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xCC14062B),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: KColors.goldSoft),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
                color: KColors.gold, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Text(text,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView();

  @override
  Widget build(BuildContext context) {
    return KBackground(
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              KLogo(size: 128),
              SizedBox(height: 22),
              Text('K-Camera',
                  style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      color: Colors.white)),
              SizedBox(height: 6),
              Text('Pure Camera. Full Screen.',
                  style: TextStyle(fontSize: 14, color: KColors.textDim)),
              SizedBox(height: 34),
              KProgressBar(),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.title,
    required this.message,
    required this.button,
    required this.onTap,
  });
  final String title;
  final String message;
  final String button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KBackground(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const KLogo(size: 96),
                const SizedBox(height: 24),
                Text(title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Text(message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 15, height: 1.4, color: KColors.textDim)),
                ),
                const SizedBox(height: 28),
                KPrimaryButton(label: button, onTap: onTap),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
