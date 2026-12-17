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
import 'notifications_screen.dart';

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
    ProfileScreen(
      onProfileImageUpdated: _replaceEmployeeFaceAfterProfileImageUpdate,
    ),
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

  Future<void> _enrollEmployeeFace({bool replace = false}) async {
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
        replace: replace,
      );
    } on ApiException catch (error) {
      // An existing enrollment is already ready and should not interrupt Home.
      if (!replace && error.statusCode == 400 &&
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

  Future<void> _replaceEmployeeFaceAfterProfileImageUpdate() async {
    await _enrollEmployeeFace(replace: true);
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
          backgroundColor: navigation.selectedIndex == 0
              ? const Color(0xFFF0F2FC)
              : const Color(0xFFF7F7FB),
          extendBodyBehindAppBar: navigation.selectedIndex == 0,

          appBar: navigation.selectedIndex == 0
              ? null
              : AppBar(
                  backgroundColor: const Color(0xFFF7F7FB),
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  toolbarHeight: 78,
                  titleSpacing: 18,
                  title: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.asset(
                          'assets/logo.png',
                          height: 50,
                          width: 50,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              navigation.selectedIndex == 0
                                  ? 'SOS Attendance'
                                  : titles[navigation.selectedIndex],
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                              ),
                            ),
                            const Text(
                              'Stay Connected, Stay Productive',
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
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const NotificationsScreen(),
                            ),
                          ),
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

          body: navigation.selectedIndex == 0
              ? IndexedStack(
                  index: navigation.selectedIndex,
                  children: _homePages,
                )
              : IndexedStack(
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

  Widget _buildReferenceHeader(BuildContext context, String name) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 370;

    return SizedBox(
      height: compact ? 138 : 148,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            top: -MediaQuery.paddingOf(context).top,
            left: 0,
            right: 0,
            height: MediaQuery.paddingOf(context).top,
            child: const ColoredBox(color: Color(0xFFF0F2FC)),
          ),
          Positioned.fill(
            child: CustomPaint(painter: _AbstractHeaderPainter()),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  height: compact ? 58 : 64,
                  width: compact ? 58 : 64,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .94),
                    borderRadius: BorderRadius.circular(19),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.textPrimary.withValues(alpha: .08),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Image.asset('assets/logo.png', fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(width: 10),
                Container(width: 1, height: 58, color: const Color(0xFF66758C)),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _greetingForNow(),
                        maxLines: 1,
                        style: TextStyle(
                          color: AppColors.textPrimary.withValues(alpha: .88),
                          fontSize: compact ? 13 : 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFF102746),
                          fontSize: compact ? 18 : 20,
                          height: 1.08,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.4,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        width: 58,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 3),
                Material(
                  color: Colors.white.withValues(alpha: .96),
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    ),
                    icon: const Icon(
                      Icons.notifications_none_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xFFF0F2FC),
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
            child: _buildReferenceHeader(
              context,
              employeeName.isEmpty ? 'Welcome back' : employeeName,
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF8F171C),
                        Color(0xFFC62828),
                        Color(0xFFE04742),
                      ],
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
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.verified_user_rounded,
                            color: Colors.white,
                            size: 54,
                          ),
                          const SizedBox(width: 10),
                          Container(
                            width: 1,
                            height: 58,
                            color: Colors.white.withValues(alpha: .62),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 6,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Attendance Portal',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Your attendance and official visits, all in one place.',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: .88),
                                    fontSize: 10,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: .88),
                                ),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Secure\nEmployee Access',
                                      maxLines: 2,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 3),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),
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
                        onTap: () => unawaited(
                          _openAttendanceScanner(context, 'Check In'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: AttendanceCard(
                        title: 'Check Out',
                        icon: Icons.logout_rounded,
                        color: AppColors.danger,
                        isLoading: _attendanceCheckInProgress,
                        onTap: () => unawaited(
                          _openAttendanceScanner(context, 'Check Out'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 1.04,
                  children: [
                    AttendanceCard(
                      title: 'Official Visit Attendance',
                      icon: Icons.business_center_outlined,
                      color: AppColors.warning,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const OfficialVisitScreen(),
                          ),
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
          ),
        ],
      ),
    );
  }
}

class _AbstractHeaderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF0F2FC), Color(0xFFE5E9FA), Color(0xFFFFEEF2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(bounds),
    );
    final red = Path()
      ..moveTo(0, size.height * .79)
      ..cubicTo(
        size.width * .25,
        size.height * 1.02,
        size.width * .55,
        size.height * .95,
        size.width,
        size.height * .71,
      )
      ..lineTo(size.width, size.height * .81)
      ..cubicTo(
        size.width * .56,
        size.height * 1.04,
        size.width * .22,
        size.height * 1.07,
        0,
        size.height * .88,
      )
      ..close();
    canvas.drawPath(red, Paint()..color = AppColors.primary);
    final navy = Path()
      ..moveTo(0, size.height * .87)
      ..cubicTo(
        size.width * .30,
        size.height * 1.08,
        size.width * .65,
        size.height,
        size.width,
        size.height * .79,
      )
      ..lineTo(size.width, size.height * .88)
      ..cubicTo(
        size.width * .62,
        size.height * 1.08,
        size.width * .28,
        size.height * 1.11,
        0,
        size.height * .96,
      )
      ..close();
    canvas.drawPath(navy, Paint()..color = const Color(0xFF102746));
  }

  @override
  bool shouldRepaint(covariant _AbstractHeaderPainter oldDelegate) => false;
}

class _AttendanceResultDialog extends StatefulWidget {
  const _AttendanceResultDialog({required this.result});

  final AttendanceSubmissionResult result;

  @override
  State<_AttendanceResultDialog> createState() =>
      _AttendanceResultDialogState();
}

class _AttendanceResultDialogState extends State<_AttendanceResultDialog> {
  Duration get _displayDuration => widget.result.title == 'Verification failed'
      ? const Duration(seconds: 2)
      : const Duration(seconds: 1);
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
                  isSuccess ? Icons.check_circle_rounded : Icons.error_rounded,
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
