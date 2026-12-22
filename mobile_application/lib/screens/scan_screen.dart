import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme/app_theme.dart';
import 'review_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _scanLineCtrl;
  final ImagePicker _picker = ImagePicker();

  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  bool _isInitializing = true;
  bool _permissionGranted = false;
  bool _permanentlyDenied = false;
  bool _isCapturing = false;
  String? _cameraError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scanLineCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _initCameraWithPermission();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _setupCamera(_selectedCameraIndex);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scanLineCtrl.dispose();
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _initCameraWithPermission() async {
    setState(() {
      _isInitializing = true;
      _cameraError = null;
    });

    final status = await Permission.camera.request();
    if (!mounted) return;

    if (status.isGranted) {
      setState(() {
        _permissionGranted = true;
        _permanentlyDenied = false;
      });
      await _setupCamera(_selectedCameraIndex);
    } else {
      setState(() {
        _permissionGranted = false;
        _permanentlyDenied = status.isPermanentlyDenied;
        _isInitializing = false;
      });
    }
  }

  Future<void> _setupCamera(int index) async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _cameraError = 'No camera detected on this device.';
            _isInitializing = false;
          });
        }
        return;
      }

      final safeIndex = index % _cameras.length;
      final previous = _cameraController;
      final controller = CameraController(
        _cameras[safeIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );

      await previous?.dispose();
      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _selectedCameraIndex = safeIndex;
        _isInitializing = false;
        _cameraError = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = 'Unable to start camera preview.';
          _isInitializing = false;
        });
      }
    }
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2) {
      _showMessage('Only one camera is available on this device.');
      return;
    }
    setState(() => _isInitializing = true);
    await _setupCamera((_selectedCameraIndex + 1) % _cameras.length);
  }

  Future<void> _capturePhoto() async {
    if (_isCapturing) return;

    final controller = _cameraController;
    if (controller != null && controller.value.isInitialized) {
      setState(() => _isCapturing = true);
      try {
        final XFile file = await controller.takePicture();
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        _openReview(bytes, file.name);
      } catch (e) {
        _showMessage('Could not capture photo. Please try again.');
      } finally {
        if (mounted) setState(() => _isCapturing = false);
      }
    } else {
      // Fallback to native camera intent if live preview isn't active
      await _pickFromSource(ImageSource.camera);
    }
  }

  Future<void> _pickFromGallery() async {
    if (!_permissionGranted) {
      // Request photo/media permission cleanly
      final photosStatus = await Permission.photos.request();
      if (!photosStatus.isGranted && !photosStatus.isLimited) {
        final storageStatus = await Permission.storage.request();
        if (!storageStatus.isGranted && mounted) {
          _showMessage('Photo library permission is required to pick an image.');
          return;
        }
      }
    }
    await _pickFromSource(ImageSource.gallery);
  }

  Future<void> _pickFromSource(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        imageQuality: 92,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      _openReview(bytes, file.name);
    } catch (e) {
      _showMessage('Unable to access ${source == ImageSource.camera ? 'camera' : 'gallery'}.');
    }
  }

  void _openReview(Uint8List bytes, String filename) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReviewScreen(
          imageBytes: bytes,
          filename: filename.isNotEmpty ? filename : 'leaf_capture.jpg',
          hintClass: 'Rust',
        ),
      ),
    );
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppTheme.forestDark,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool cameraReady =
        _cameraController != null && _cameraController!.value.isInitialized;

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar (matches camera.png)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppTheme.forestDark,
                    ),
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Scan a leaf',
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.forestDark,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.forestDark,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      cameraReady ? 'LIVE CAMERA' : 'CAMERA',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Viewfinder Card
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    color: const Color(0xFF0A2416),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (cameraReady)
                          FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width: _cameraController!
                                      .value.previewSize?.height ??
                                  720,
                              height: _cameraController!
                                      .value.previewSize?.width ??
                                  1280,
                              child: CameraPreview(_cameraController!),
                            ),
                          )
                        else if (_isInitializing)
                          const Center(
                            child: CircularProgressIndicator(
                              color: AppTheme.limeAccent,
                            ),
                          )
                        else
                          _PermissionOrErrorView(
                            permanentlyDenied: _permanentlyDenied,
                            errorMessage: _cameraError,
                            onRequestPermission: _permanentlyDenied
                                ? openAppSettings
                                : _initCameraWithPermission,
                          ),

                        // Dark subtle vignette
                        IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.35),
                                  Colors.transparent,
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.65),
                                ],
                                stops: const [0.0, 0.25, 0.65, 1.0],
                              ),
                            ),
                          ),
                        ),

                        // Top viewfinder labels
                        Positioned(
                          top: 16,
                          left: 16,
                          right: 16,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'CAMERA PREVIEW',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.circle,
                                      size: 7,
                                      color: cameraReady
                                          ? AppTheme.limeAccent
                                          : Colors.amber,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      cameraReady ? 'Ready' : 'Waiting',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Lime-green corner reticle + animated scan line
                        if (cameraReady)
                          IgnorePointer(
                            child: Center(
                              child: SizedBox(
                                width: 240,
                                height: 260,
                                child: Stack(
                                  children: [
                                    CustomPaint(
                                      size: const Size(240, 260),
                                      painter: _ReticlePainter(),
                                    ),
                                    AnimatedBuilder(
                                      animation: _scanLineCtrl,
                                      builder: (_, _) {
                                        return Positioned(
                                          top: 12 +
                                              (_scanLineCtrl.value * 234),
                                          left: 6,
                                          right: 6,
                                          child: Container(
                                            height: 2,
                                            decoration: BoxDecoration(
                                              color: AppTheme.limeAccent,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: AppTheme.limeAccent
                                                      .withValues(alpha: 0.7),
                                                  blurRadius: 8,
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                        // Bottom viewfinder guidance text
                        const Positioned(
                          left: 20,
                          right: 20,
                          bottom: 20,
                          child: Column(
                            children: [
                              Text(
                                'Keep the marked area in frame',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Hold steady and include the full leaf edge.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Daylight tip
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.wb_sunny_outlined,
                  size: 16,
                  color: AppTheme.textSecondary,
                ),
                SizedBox(width: 6),
                Text(
                  'Use even daylight for a clearer reading',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Capture Controls Row (Gallery | Shutter | Flip Camera)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _CircleControlButton(
                  icon: Icons.photo_library_outlined,
                  onTap: _pickFromGallery,
                ),
                const SizedBox(width: 26),
                GestureDetector(
                  onTap: _isCapturing ? null : _capturePhoto,
                  child: Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      color: AppTheme.forestDark,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.limeSoft,
                        width: 4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.forestDark.withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _isCapturing
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.camera_alt_outlined,
                            color: Colors.white,
                            size: 30,
                          ),
                  ),
                ),
                const SizedBox(width: 26),
                _CircleControlButton(
                  icon: Icons.cached_rounded,
                  onTap: _flipCamera,
                ),
              ],
            ),

            const SizedBox(height: 12),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                'Tap shutter to capture a leaf or select an image from your gallery',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textMuted,
                ),
              ),
            ),

            const SizedBox(height: 14),
          ],
        ),
      ),
    );
  }
}

class _PermissionOrErrorView extends StatelessWidget {
  final bool permanentlyDenied;
  final String? errorMessage;
  final VoidCallback onRequestPermission;

  const _PermissionOrErrorView({
    required this.permanentlyDenied,
    required this.errorMessage,
    required this.onRequestPermission,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.camera_alt_outlined,
                color: AppTheme.limeAccent,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              errorMessage ??
                  (permanentlyDenied
                      ? 'Camera permission is disabled in settings'
                      : 'Camera permission is needed to scan leaves'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: onRequestPermission,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.limeAccent,
                foregroundColor: AppTheme.forestDark,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              child: Text(
                permanentlyDenied ? 'Open Settings' : 'Allow Camera Access',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleControlButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleControlButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppTheme.cardWhite,
          shape: BoxShape.circle,
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Icon(icon, color: AppTheme.forestDark, size: 22),
      ),
    );
  }
}

class _ReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.limeAccent
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const r = 16.0;
    const arm = 28.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, arm)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(arm, 0),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - arm, 0)
        ..lineTo(size.width - r, 0)
        ..quadraticBezierTo(size.width, 0, size.width, r)
        ..lineTo(size.width, arm),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - arm)
        ..lineTo(0, size.height - r)
        ..quadraticBezierTo(0, size.height, r, size.height)
        ..lineTo(arm, size.height),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - arm, size.height)
        ..lineTo(size.width - r, size.height)
        ..quadraticBezierTo(
            size.width, size.height, size.width, size.height - r)
        ..lineTo(size.width, size.height - arm),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
