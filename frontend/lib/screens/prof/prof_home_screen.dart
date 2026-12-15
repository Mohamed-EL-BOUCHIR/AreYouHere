import 'package:flutter/material.dart';
import '../../models/complaint.dart';
import '../../models/presence.dart';
import '../../models/session.dart';
import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../theme/one_dark_theme.dart';
import 'prof_camera_attendance_screen.dart';
import 'prof_complaints_screen.dart';
import 'prof_profile_screen.dart';

class ProfHomeScreen extends StatefulWidget {
  final AppUser profUser;
  final VoidCallback onLogout;

  const ProfHomeScreen({
    super.key,
    required this.profUser,
    required this.onLogout,
  });

  @override
  State<ProfHomeScreen> createState() => _ProfHomeScreenState();
}

class _ProfHomeScreenState extends State<ProfHomeScreen> {
  final AppRepository _repo = AppRepository();
  int _currentIndex = 0;
  int _selectedClassIndex = 0;
  bool _isStartingSession = false;

  void _refresh() {
    setState(() {});
  }

  Future<void> _openProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfProfileScreen(profUser: widget.profUser),
      ),
    );
  }

  String _getInitials(String name) {
    if (name.isEmpty) return 'KA';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  Future<void> _startNewSessionWithClass(int classIndex) async {
    setState(() => _isStartingSession = true);
    try {
      final session = await _repo.startSession(widget.profUser.uid);
      if (mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProfCameraAttendanceScreen(session: session, initialRecording: true),
          ),
        );
        _refresh();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isStartingSession = false);
    }
  }

  void _showQuickClassSelectDialog() {
    final classes = [
      {'title': 'Mobile development', 'sub': 'CS2-A · room 12 · 25 students', 'initials': 'Md'},
      {'title': 'Networks', 'sub': 'CS2-B · room 4 · 24 students', 'initials': 'N'},
      {'title': 'Linux systems', 'sub': 'CS2-A · room 12 · 25 students', 'initials': 'Ls'},
    ];

    int tempSelectedIndex = _selectedClassIndex;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE6E8EC);
    final primaryAccent = const Color(0xFF4F46E5);

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Select Class to Start Session',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose the class you are teaching now',
                    style: TextStyle(fontSize: 13, color: textMuted),
                  ),
                  const SizedBox(height: 16),
                  ...List.generate(classes.length, (idx) {
                    final isSelected = tempSelectedIndex == idx;
                    return GestureDetector(
                      onTap: () {
                        setModalState(() => tempSelectedIndex = idx);
                        setState(() => _selectedClassIndex = idx);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected ? primaryAccent.withValues(alpha: 0.08) : cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? primaryAccent : borderColor,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Center(
                                child: Text(
                                  classes[idx]['initials']!,
                                  style: const TextStyle(color: Color(0xFF4F46E5), fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(classes[idx]['title']!, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: textPrimary)),
                                  Text(classes[idx]['sub']!, style: TextStyle(fontSize: 12, color: textMuted)),
                                ],
                              ),
                            ),
                            if (isSelected)
                              const Icon(Icons.check_circle, color: Color(0xFF4F46E5), size: 20),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _startNewSessionWithClass(tempSelectedIndex);
                      },
                      icon: const Icon(Icons.circle, color: Color(0xFFE5484D), size: 10),
                      label: const Text('Start Video Recording', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
                        foregroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showResumeSessionPrompt(AttendanceSession session) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Reprendre l\'appel'),
        content: Text('Voulez-vous reprendre l\'enregistrement vidéo ou consulter les présences pour "${session.title ?? "Séance en cours"}" ?'),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfCameraAttendanceScreen(session: session, initialRecording: false),
                ),
              );
              _refresh();
            },
            child: const Text('Voir résultats'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfCameraAttendanceScreen(session: session, initialRecording: true),
                ),
              );
              _refresh();
            },
            icon: const Icon(Icons.videocam, size: 16),
            label: const Text('Prendre une vidéo'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE6E8EC);
    final primaryAccent = const Color(0xFF4F46E5);

    final complaints = _repo.getComplaintsForProf(widget.profUser.uid);
    final pendingComplaints = complaints.where((c) => c.statut == ComplaintStatus.EN_ATTENTE).toList();

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: IndexedStack(
          index: _currentIndex,
          children: [
            _buildDashboardTab(isDark, bgColor, cardBg, textPrimary, textMuted, borderColor, primaryAccent, pendingComplaints.length),
            ProfComplaintsScreen(
              profUser: widget.profUser,
              isEmbedded: true,
              onRefresh: _refresh,
              onProfileTap: _openProfile,
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        onPressed: _showQuickClassSelectDialog,
        backgroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
        foregroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
        elevation: 4,
        shape: const CircleBorder(),
        child: const Icon(Icons.videocam_rounded, size: 26),
      ),
      bottomNavigationBar: BottomAppBar(
        color: cardBg,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        elevation: 8,
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              // Dashboard Tab (Left)
              Expanded(
                child: _buildNavItem(
                  index: 0,
                  icon: Icons.grid_view_rounded,
                  label: 'Dashboard',
                  primaryAccent: primaryAccent,
                  textMuted: textMuted,
                ),
              ),
              const SizedBox(width: 48), // Space for center floating action button
              // Complaints Tab (Right)
              Expanded(
                child: _buildNavItem(
                  index: 1,
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Complaints',
                  primaryAccent: primaryAccent,
                  textMuted: textMuted,
                  badgeCount: pendingComplaints.length,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
    required Color primaryAccent,
    required Color textMuted,
    int badgeCount = 0,
  }) {
    final isSelected = _currentIndex == index;
    final color = isSelected ? primaryAccent : textMuted;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _currentIndex = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(icon, color: color, size: 22),
              if (badgeCount > 0)
                Positioned(
                  right: -6,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE5484D),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$badgeCount',
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // --- TAB 0: DASHBOARD ---
  Widget _buildDashboardTab(
    bool isDark,
    Color bgColor,
    Color cardBg,
    Color textPrimary,
    Color textMuted,
    Color borderColor,
    Color primaryAccent,
    int pendingComplaintsCount,
  ) {
    final pastSessions = _repo.getSessionsForProf(widget.profUser.uid);
    final activeSession = _repo.getActiveSessionForProf(widget.profUser.uid);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dashboard',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Prof. ${widget.profUser.fullName}, this semester',
                    style: TextStyle(fontSize: 14, color: textMuted),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    icon: Icon(
                      isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                      color: textMuted,
                      size: 20,
                    ),
                    onPressed: () => themeNotifier.toggleTheme(),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout, color: Color(0xFFE5484D), size: 20),
                    onPressed: widget.onLogout,
                  ),
                  const SizedBox(width: 4),
                  Tooltip(
                    message: 'Profile',
                    child: InkWell(
                      onTap: _openProfile,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            _getInitials(widget.profUser.fullName),
                            style: TextStyle(
                              color: isDark ? const Color(0xFF0F172A) : Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ACTIVE SESSION BANNER (Reprendre l'appel prompt)
          if (activeSession != null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primaryAccent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: primaryAccent, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF16A34A),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'SESSION EN COURS',
                        style: TextStyle(
                          color: primaryAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    activeSession.title ?? 'Séance active',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: textPrimary),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _showResumeSessionPrompt(activeSession),
                      icon: const Icon(Icons.videocam, size: 18),
                      label: const Text('Reprendre l\'appel (Vidéo)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 2x2 Stats Grid
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  title: 'Sessions',
                  value: '${pastSessions.length}',
                  subtext: '+3 this month',
                  subtextColor: const Color(0xFF16A34A),
                  cardBg: cardBg,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatCard(
                  title: 'Avg attendance',
                  value: '92%',
                  subtext: '+2% vs last month',
                  subtextColor: const Color(0xFF16A34A),
                  cardBg: cardBg,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  title: 'Open complaints',
                  value: '$pendingComplaintsCount',
                  subtext: 'Need an answer',
                  subtextColor: const Color(0xFFB45309),
                  cardBg: cardBg,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatCard(
                  title: 'At risk',
                  value: '4',
                  subtext: 'Below 75%',
                  subtextColor: const Color(0xFFE5484D),
                  cardBg: cardBg,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Attendance Chart Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mobile development, last 5 sessions',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 110,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _buildBarItem('96%', 0.96, 'Nov 16', primaryAccent, textPrimary, textMuted),
                      _buildBarItem('88%', 0.88, 'Nov 23', primaryAccent, textPrimary, textMuted),
                      _buildBarItem('92%', 0.92, 'Nov 30', primaryAccent, textPrimary, textMuted),
                      _buildBarItem('92%', 0.92, 'Dec 7', primaryAccent, textPrimary, textMuted),
                      _buildBarItem('88%', 0.88, 'Today', isDark ? Colors.white : const Color(0xFF0F172A), textPrimary, textMuted),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Lowest Attendance List Section
          Text(
            'Lowest attendance',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                _buildStudentRow(
                  initials: 'OB',
                  name: 'Omar Bennani',
                  sub: 'CS2-A',
                  badgeText: '67%',
                  badgeBg: const Color(0xFFFEE2E2),
                  badgeFg: const Color(0xFFB91C1C),
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  isFirst: true,
                ),
                Divider(height: 1, color: borderColor),
                _buildStudentRow(
                  initials: 'YA',
                  name: 'Yassine Amrani',
                  sub: 'CS2-A',
                  badgeText: '84%',
                  badgeBg: const Color(0xFFFEF3C7),
                  badgeFg: const Color(0xFFB45309),
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  isFirst: false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required String subtext,
    required Color subtextColor,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 12, color: textMuted, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtext,
            style: TextStyle(fontSize: 12, color: subtextColor, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildBarItem(
    String percentage,
    double heightFraction,
    String dateLabel,
    Color barColor,
    Color textPrimary,
    Color textMuted,
  ) {
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            percentage,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textPrimary),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            height: 70 * heightFraction,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            dateLabel,
            style: TextStyle(fontSize: 12, color: textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentRow({
    required String initials,
    required String name,
    required String sub,
    required String badgeText,
    required Color badgeBg,
    required Color badgeFg,
    required Color textPrimary,
    required Color textMuted,
    required bool isFirst,
  }) {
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
                initials,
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
                  name,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: textPrimary),
                ),
                Text(
                  sub,
                  style: TextStyle(fontSize: 13, color: textMuted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                color: badgeFg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
