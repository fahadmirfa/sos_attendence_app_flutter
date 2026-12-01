import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sos_attendence_app/screens/home/qr_scanner_screen.dart';

import '../../models/attendance_submission_result.dart';
import '../../providers/auth_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../screens/history/official_visit_history_screen.dart';
import '../../services/api_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/attendance_card.dart';
import '../../widgets/custom_bottom_navigation.dart';
import '../history/history_screen.dart';
import '../profile/profile_screen.dart';
import 'official_visit_screen.dart';

/*
 * Is screen ka maqsad dashboard, history aur profile tabs ko ek jagah dikhana hai.
 */
class HomeScreen extends StatefulWidget {
  /*
   * Is constructor ka maqsad main home screen widget banana hai.
   */
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _historyScreenKey = GlobalKey<HistoryScreenState>();
  int _lastHistoryRefreshGeneration = -1;
  late final List<Widget> _homePages = [
    const _DashboardContent(),
    HistoryScreen(key: _historyScreenKey),
    const ProfileScreen(),
  ];

  final ApiService _apiService = ApiService();
  bool _faceEnrollmentInProgress = false;
  bool _failureDialogVisible = false;
  Timer? _reminderTimer;
  DateTime? _remindAt;
  String? _pendingFailureMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_enrollEmployeeFace());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _remindAt != null &&
        !DateTime.now().isBefore(_remindAt!)) {
      _showReminder();
    }
  }

  Future<void> _enrollEmployeeFace() async {
    if (_faceEnrollmentInProgress || !mounted) return;
    _faceEnrollmentInProgress = true;
    String? failureMessage;

    try {
      final auth = context.read<AuthProvider>();
      final imageUrl = auth.employeeImageUrl.trim();
      if (imageUrl.isEmpty || imageUrl.toLowerCase() == 'null') {
        throw const ApiException(
          'Your employee profile does not include an image URL.',
          kind: ApiFailureKind.invalidResponse,
        );
      }

      final imageBytes = await _apiService.downloadProfileImage(imageUrl);
      final pathSegments = Uri.parse(imageUrl).pathSegments;
      final filename = pathSegments.isEmpty || pathSegments.last.isEmpty
          ? 'employee_profile.jpg'
          : pathSegments.last;

      await _apiService.registerEmployeeFace(
        employeeId: auth.employeeCode,
        imageBytes: imageBytes,
        filename: filename,
      );
    } on ApiException catch (error) {
      // An existing enrollment is already ready and should not interrupt Home.
      if (error.statusCode == 400 &&
          error.message.toLowerCase().contains('already registered')) {
        return;
      }
      failureMessage = error.message;
    } catch (_) {
      failureMessage =
          'Face registration could not be completed. Please try again.';
    } finally {
      _faceEnrollmentInProgress = false;
    }

    if (failureMessage != null && mounted) {
      await _handleFaceEnrollmentFailure(failureMessage);
    }
  }

  Future<void> _handleFaceEnrollmentFailure(String message) async {
    _pendingFailureMessage = message;
    _reminderTimer?.cancel();
    _remindAt = null;
    final shouldRetry = await _showFaceEnrollmentError(message);
    if (!mounted) return;
    if (shouldRetry) {
      _pendingFailureMessage = null;
      await _enrollEmployeeFace();
    } else {
      _scheduleReminder();
    }
  }

  void _scheduleReminder() {
    _reminderTimer?.cancel();
    _remindAt = DateTime.now().add(const Duration(minutes: 2));
    _reminderTimer = Timer(const Duration(minutes: 2), _showReminder);
  }

  void _showReminder() {
    if (!mounted ||
        _failureDialogVisible ||
        _pendingFailureMessage == null ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _reminderTimer?.cancel();
    _remindAt = null;
    unawaited(_handleFaceEnrollmentFailure(_pendingFailureMessage!));
  }

  Future<bool> _showFaceEnrollmentError(String message) async {
    _failureDialogVisible = true;
    final shouldRetry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.face_retouching_off_rounded,
                  color: AppColors.danger,
                  size: 34,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Face registration needs attention',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Face registration is needed for attendance verification.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Later'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Try again'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    _failureDialogVisible = false;
    return shouldRetry ?? false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reminderTimer?.cancel();
    _apiService.close();
    super.dispose();
  }

  @override
  /*
   * Is function ka maqsad selected tab ke mutabiq home layout render karna hai.
   */
  Widget build(BuildContext context) {
    return Consumer<NavigationProvider>(
      builder: (context, navigation, child) {
        if (navigation.selectedIndex == 1 &&
            _historyScreenKey.currentState != null &&
            _lastHistoryRefreshGeneration != navigation.selectionGeneration) {
          _lastHistoryRefreshGeneration = navigation.selectionGeneration;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _historyScreenKey.currentState?.loadHistory();
          });
        }
        final titles = ['Dashboard', 'Attendance History', 'My Profile'];

        return Scaffold(
          backgroundColor: const Color(0xFFF5F6F8),

          appBar: AppBar(
            backgroundColor: const Color(0xFFF5F6F8),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: 22,
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/logo.png',
                    height: 42,
                    width: 42,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titles[navigation.selectedIndex],
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                      const Text(
                        'SOS Attendence',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 18),
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Notifications',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('No new notifications.'),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.notifications_none_rounded,
                      color: AppColors.primary,
                      size: 23,
                    ),
                  ),
                ),
              ),
            ],
          ),

          body: IndexedStack(
            index: navigation.selectedIndex,
            children: _homePages,
          ),

          bottomNavigationBar: const CustomBottomNavigation(),
        );
      },
    );
  }
}

/*
 * Is widget ka maqsad employee welcome aur attendance actions dikhana hai.
 */
class _DashboardContent extends StatefulWidget {
  /*
   * Is constructor ka maqsad dashboard content widget banana hai.
   */
  const _DashboardContent();

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  bool _attendanceCheckInProgress = false;

  String _greetingForNow() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  /*
   * Is function ka maqsad user ko chhota status message dikhana hai.
   */
  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAttendanceScanner(
    BuildContext context,
    String attendanceType,
  ) async {
    if (_attendanceCheckInProgress) return;
    setState(() => _attendanceCheckInProgress = true);

    final auth = context.read<AuthProvider>();
    final apiService = ApiService(bearerToken: auth.authToken);
    try {
      final normalizedType = attendanceType.toLowerCase().replaceAll(
        RegExp(r'[^a-z]'),
        '',
      );
      if (normalizedType != 'checkin' && normalizedType != 'checkout') {
        throw const ApiException(
          'The attendance type is invalid.',
          kind: ApiFailureKind.invalidResponse,
        );
      }

      final now = DateTime.now();
      String twoDigits(int value) => value.toString().padLeft(2, '0');
      final date =
          '${now.year.toString().padLeft(4, '0')}-${twoDigits(now.month)}-${twoDigits(now.day)}';
      final time =
          '${twoDigits(now.hour)}:${twoDigits(now.minute)}:${twoDigits(now.second)}';

      await apiService.checkAttendance(
        bearerToken: auth.authToken,
        payload: {
          'attendance_type': normalizedType,
          '${normalizedType}_date': date,
          '${normalizedType}_time': time,
        },
      );
      if (!mounted) return;

      final result = await Navigator.push<AttendanceSubmissionResult>(
        context,
        MaterialPageRoute(
          builder: (_) => QRScannerScreen(attendanceType: attendanceType),
        ),
      );
      if (result != null && mounted) {
        await _showAttendanceResult(context, result);
      }
    } on ApiException catch (error) {
      if (mounted) {
        await _showAttendanceResult(
          context,
          AttendanceSubmissionResult(
            isSuccess: false,
            title: 'Attendance check failed',
            message: error.message,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        await _showAttendanceResult(
          context,
          const AttendanceSubmissionResult(
            isSuccess: false,
            title: 'Attendance check failed',
            message: 'Could not check attendance. Please try again.',
          ),
        );
      }
    } finally {
      apiService.close();
      if (mounted) setState(() => _attendanceCheckInProgress = false);
    }
  }

  Future<void> _showAttendanceResult(
    BuildContext context,
    AttendanceSubmissionResult result,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AttendanceResultDialog(result: result),
    );
  }

  @override
  /*
   * Is function ka maqsad employee name aur attendance actions render karna hai.
   */
  Widget build(BuildContext context) {
    final employeeName = context.select<AuthProvider, String>(
      (auth) =>
          auth.employeeName.isNotEmpty ? auth.employeeName : auth.employeeCode,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greetingForNow(),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

            ],
          ),
          const SizedBox(height: 22),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF8F171C), Color(0xFFC62828), Color(0xFFE04742)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.24),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -18,
                  top: -26,
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                        width: 24,
                      ),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          color: const Color(0xFFFFD166),
                          size: 17,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'ATTENDANCE PORTAL',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.35,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      employeeName.isEmpty ? 'Welcome back' : employeeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 11),
                    Text(
                      'Your attendance and official visits, all in one place.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.20),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.shield_rounded, color: Colors.white, size: 15),
                          SizedBox(width: 7),
                          Text(
                            'Secure employee access',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'What would you like to do?',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Your attendance actions',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 17),

          Row(
            children: [
              Expanded(
                child: AttendanceCard(
                  title: 'Check In',
                  icon: Icons.login_rounded,
                  color: AppColors.success,
                  isLoading: _attendanceCheckInProgress,
                  onTap: () =>
                      unawaited(_openAttendanceScanner(context, 'Check In')),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: AttendanceCard(
                  title: 'Check Out',
                  icon: Icons.logout_rounded,
                  color: AppColors.danger,
                  isLoading: _attendanceCheckInProgress,
                  onTap: () =>
                      unawaited(_openAttendanceScanner(context, 'Check Out')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 14,
            mainAxisSpacing: 0,
            childAspectRatio: 1.04,
            children: [
              AttendanceCard(
                title: 'Official Visit Attendance',
                icon: Icons.business_center_outlined,
                color: AppColors.warning,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const OfficialVisitScreen()),
                  );
                },
              ),
              AttendanceCard(
                title: 'Visit Attendance History',
                icon: Icons.history_rounded,
                color: Colors.blue,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const OfficialVisitHistoryScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttendanceResultDialog extends StatefulWidget {
  const _AttendanceResultDialog({required this.result});

  final AttendanceSubmissionResult result;

  @override
  State<_AttendanceResultDialog> createState() =>
      _AttendanceResultDialogState();
}

class _AttendanceResultDialogState extends State<_AttendanceResultDialog> {
  static const _displayDuration = Duration(seconds: 1);
  Timer? _dismissTimer;

  @override
  void initState() {
    super.initState();
    _dismissTimer = Timer(_displayDuration, () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSuccess = widget.result.isSuccess;
    final accent = isSuccess ? AppColors.success : AppColors.danger;

    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      accent.withValues(alpha: 0.10),
                      accent.withValues(alpha: 0.20),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.16),
                      blurRadius: 22,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(
                  isSuccess
                      ? Icons.check_circle_rounded
                      : Icons.error_rounded,
                  color: accent,
                  size: 47,
                ),
              ),
              const SizedBox(height: 21),
              Text(
                widget.result.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                widget.result.message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 25),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1, end: 0),
                  duration: _displayDuration,
                  builder: (context, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: 4,
                    backgroundColor: accent.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
              ),
              const SizedBox(height: 11),
              const Text(
                'Returning to home',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
