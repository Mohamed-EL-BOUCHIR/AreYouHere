import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../models/presence.dart';
import '../../models/session.dart';
import '../../services/app_repository.dart';
import '../../utils/local_video_controller.dart';
import '../../widgets/app_video_player.dart';

class ProfCameraAttendanceScreen extends StatefulWidget {
  final AttendanceSession session;
  final bool initialRecording;

  const ProfCameraAttendanceScreen({
    super.key,
    required this.session,
    this.initialRecording = true,
  });

  @override
  State<ProfCameraAttendanceScreen> createState() => _ProfCameraAttendanceScreenState();
}

class _ProfCameraAttendanceScreenState extends State<ProfCameraAttendanceScreen>
    with WidgetsBindingObserver {
  final AppRepository _repo = AppRepository();
  final ImagePicker _imagePicker = ImagePicker();

  late AttendanceSession _currentSession;
  List<Presence> _presences = [];
  late bool _isRecording;
  bool _isProcessing = false;
  String _searchQuery = '';

  String? _recordedVideoPath;
  bool _isPickingVideo = false;
  bool _isCheckingPermission = false;
  bool _cameraPermissionDenied = false;
  bool _cameraPermissionBlocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentSession = widget.session;
    _isRecording = widget.initialRecording;
    _loadPresences();

    if (_isRecording) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _requestCameraPermission();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When the user comes back from the app settings or from the camera app,
    // refresh the permission state so the screen reflects it.
    if (state == AppLifecycleState.resumed && _isRecording && _cameraPermissionDenied) {
      _refreshCameraPermissionStatus();
    }
  }

  void _loadPresences() {
    setState(() {
      _presences = _repo.getPresencesForSession(_currentSession.idSeance);
    });
  }

  /// True on phones, where the app has to ask for the camera itself.
  bool get _needsCameraPermission {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// The phone camera app is opened on phones (and mobile browsers). On
  /// desktop the platform falls back to a file picker.
  bool get _usesCameraSource => kIsWeb || _needsCameraPermission;

  Future<bool> _refreshCameraPermissionStatus() async {
    if (!_needsCameraPermission) return true;
    try {
      final status = await Permission.camera.status;
      final granted = status.isGranted;
      if (mounted) {
        setState(() {
          _cameraPermissionDenied = !granted;
          _cameraPermissionBlocked = !granted && status.isPermanentlyDenied;
        });
      }
      return granted;
    } catch (_) {
      return true;
    }
  }

  Future<bool> _requestCameraPermission() async {
    if (!_needsCameraPermission) return true;

    setState(() => _isCheckingPermission = true);
    try {
      var status = await Permission.camera.status;
      if (!status.isGranted) {
        status = await Permission.camera.request();
      }

      final granted = status.isGranted;
      if (mounted) {
        setState(() {
          _cameraPermissionDenied = !granted;
          _cameraPermissionBlocked = !granted && status.isPermanentlyDenied;
        });
      }
      return granted;
    } catch (_) {
      // If the permission API is unavailable, let the camera app handle it.
      return true;
    } finally {
      if (mounted) setState(() => _isCheckingPermission = false);
    }
  }

  Future<void> _recordVideo() async {
    if (_isPickingVideo) return;

    final granted = await _requestCameraPermission();
    if (!granted) return;

    setState(() => _isPickingVideo = true);
    try {
      final XFile? video = await _imagePicker.pickVideo(
        source: _usesCameraSource ? ImageSource.camera : ImageSource.gallery,
        maxDuration: const Duration(minutes: 5),
      );

      if (video != null && mounted) {
        setState(() => _recordedVideoPath = video.path);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the camera to record the video.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingVideo = false);
    }
  }

  Future<void> _openSettings() async {
    final opened = await openAppSettings();
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Open the app settings and allow camera access.')),
      );
    }
  }

  Future<void> _stopAndAnalyse() async {
    if (_recordedVideoPath == null) return;

    setState(() => _isProcessing = true);
    try {
      final updatedList = await _repo.processCameraScan(_currentSession.idSeance);
      if (mounted) {
        setState(() {
          _presences = updatedList;
          _isRecording = false;
          _isProcessing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isRecording = false;
          _isProcessing = false;
        });
      }
    }
  }

  String _getInitials(String name) {
    if (name.isEmpty) return 'ST';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  Future<void> _togglePresence(Presence presence, PresenceStatus targetStatus) async {
    await _repo.updatePresenceStatus(presence.idPresence, targetStatus);
    _loadPresences();
  }

  Future<void> _confirmAttendance() async {
    try {
      final closed = await _repo.closeSession(_currentSession.idSeance);
      if (mounted) {
        setState(() => _currentSession = closed);
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isRecording) {
      return _buildRecordingView();
    } else {
      return _buildResultsView(isDark);
    }
  }

  // --- RECORDING VIEW ---
  Widget _buildRecordingView() {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Text(
                    'Film the class',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: 12),

              // Real camera recording preview.
              Expanded(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2B2F3A), Color(0xFF14161C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_recordedVideoPath != null)
                        AppVideoPlayer(
                          key: ValueKey(_recordedVideoPath),
                          createController: () => createLocalVideoController(_recordedVideoPath!),
                        )
                      else
                        _buildCameraPlaceholder(),

                      // Recorded badge top-left.
                      if (_recordedVideoPath != null)
                        Positioned(
                          top: 16,
                          left: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF16A34A).withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.check, color: Colors.white, size: 13),
                                SizedBox(width: 5),
                                Text(
                                  'Recorded',
                                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Session label top-right.
                      Positioned(
                        top: 16,
                        right: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${_currentSession.title ?? "Mobile dev"} · CS2-A',
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (_recordedVideoPath != null)
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 54,
                        child: OutlinedButton(
                          onPressed: _isProcessing ? null : _recordVideo,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
                          ),
                          child: const Text('Retake', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          onPressed: _isProcessing ? null : _stopAndAnalyse,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF0F172A),
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
                          ),
                          child: _isProcessing
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0F172A)),
                                )
                              : const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.stop, color: Color(0xFFE5484D), size: 18),
                                    SizedBox(width: 8),
                                    Text(
                                      'Stop and analyse',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                _buildRecordButton(),

              const SizedBox(height: 10),
              Text(
                _recordedVideoPath != null
                    ? 'The video stays on this device and is only used for attendance.'
                    : 'The phone camera will open. Film the class from left to right.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraPlaceholder() {
    final denied = _cameraPermissionDenied;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              denied ? Icons.no_photography_outlined : Icons.videocam_outlined,
              color: Colors.white,
              size: 34,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            denied ? 'Camera access needed' : 'Record the class',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            denied
                ? (_cameraPermissionBlocked
                    ? 'Camera access is blocked. Enable it in the app settings, then come back here.'
                    : 'Allow camera access to film the class and detect who is present.')
                : 'A short video of the classroom is enough. Move slowly from left to right.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFCBD0D8), fontSize: 13, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordButton() {
    final blocked = _cameraPermissionBlocked;
    final denied = _cameraPermissionDenied;
    final busy = _isPickingVideo || _isCheckingPermission;

    return SizedBox(
      height: 54,
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: busy
            ? null
            : blocked
                ? _openSettings
                : denied
                    ? _requestCameraPermission
                    : _recordVideo,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF0F172A),
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.6),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
        ),
        icon: busy
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0F172A)),
              )
            : Icon(blocked || denied ? Icons.lock_outline : Icons.videocam, size: 20),
        label: Text(
          blocked
              ? 'Open settings'
              : denied
                  ? 'Allow camera access'
                  : 'Record the class video',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  // --- RESULTS VIEW (Results.dc.html) ---
  Widget _buildResultsView(bool isDark) {
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE6E8EC);
    final buttonBg = isDark ? Colors.white : const Color(0xFF0F172A);
    final buttonFg = isDark ? const Color(0xFF0F172A) : Colors.white;

    final presentsCount = _presences.where((p) => p.statut == PresenceStatus.PRESENT).length;
    final absentsCount = _presences.where((p) => p.statut == PresenceStatus.ABSENT).length;
    final pendingCount = _presences.where((p) => p.statut == PresenceStatus.A_VERIFIER).length;
    final totalCount = _presences.isEmpty ? 25 : _presences.length;

    final filteredList = _presences.where((p) {
      if (_searchQuery.isEmpty) return true;
      return p.studentFullName.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Attendance Results',
          style: TextStyle(color: textPrimary, fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Title & Subtitle from Mockup
              Text(
                '$presentsCount of $totalCount present',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${_currentSession.title ?? "Mobile development"}, today',
                style: TextStyle(fontSize: 14, color: textMuted),
              ),
              const SizedBox(height: 12),

              // Indigo Progress Bar
              Container(
                height: 8,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: (presentsCount / (totalCount > 0 ? totalCount : 1)).clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF4F46E5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Status Pills Row from Mockup
              Row(
                children: [
                  _buildPill('$presentsCount present', const Color(0xFFDCFCE7), const Color(0xFF15803D)),
                  const SizedBox(width: 8),
                  _buildPill('$absentsCount absent', const Color(0xFFFEE2E2), const Color(0xFFB91C1C)),
                  const SizedBox(width: 8),
                  _buildPill('$pendingCount to review', const Color(0xFFFEF3C7), const Color(0xFFB45309)),
                ],
              ),
              const SizedBox(height: 14),

              // Search Field from Mockup
              SizedBox(
                height: 44,
                child: TextField(
                  onChanged: (val) => setState(() => _searchQuery = val),
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search a student to change manually',
                    hintStyle: TextStyle(color: textMuted, fontSize: 14),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Student Presences List
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: filteredList.isEmpty
                      ? Center(child: Text('No students found.', style: TextStyle(color: textMuted)))
                      : ListView.separated(
                          itemCount: filteredList.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                          itemBuilder: (ctx, idx) {
                            final item = filteredList[idx];
                            final isPresent = item.statut == PresenceStatus.PRESENT;
                            final isAbsent = item.statut == PresenceStatus.ABSENT;

                            String statusLabel = 'Recognised';
                            Color statusColor = textMuted;
                            if (item.statut == PresenceStatus.ABSENT) {
                              statusLabel = 'Not found';
                            } else if (item.statut == PresenceStatus.A_VERIFIER) {
                              statusLabel = 'Low confidence, check';
                              statusColor = const Color(0xFFB45309);
                            }

                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Center(
                                      child: Text(
                                        _getInitials(item.studentFullName),
                                        style: const TextStyle(
                                          color: Color(0xFF4F46E5),
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.studentFullName,
                                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: textPrimary),
                                        ),
                                        Text(
                                          statusLabel,
                                          style: TextStyle(fontSize: 13, color: statusColor),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Override checkmark & cross buttons
                                  Row(
                                    children: [
                                      GestureDetector(
                                        onTap: () => _togglePresence(item, PresenceStatus.PRESENT),
                                        child: Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: isPresent ? const Color(0xFF16A34A) : cardBg,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: isPresent ? const Color(0xFF16A34A) : borderColor),
                                          ),
                                          child: Center(
                                            child: Icon(
                                              Icons.check,
                                              size: 18,
                                              color: isPresent ? Colors.white : textMuted,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      GestureDetector(
                                        onTap: () => _togglePresence(item, PresenceStatus.ABSENT),
                                        child: Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: isAbsent ? const Color(0xFFE5484D) : cardBg,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: isAbsent ? const Color(0xFFE5484D) : borderColor),
                                          ),
                                          child: Center(
                                            child: Icon(
                                              Icons.close,
                                              size: 18,
                                              color: isAbsent ? Colors.white : textMuted,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ),
              const SizedBox(height: 8),

              Text(
                'Tap ✓ for present or ✕ for absent to set anyone by hand',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: textMuted),
              ),
              const SizedBox(height: 12),

              // Confirm Button from Mockup
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _confirmAttendance,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: buttonBg,
                    foregroundColor: buttonFg,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text(
                    'Confirm attendance',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
