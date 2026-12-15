import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../models/complaint.dart';
import '../../models/user_model.dart';
import '../../services/app_repository.dart';
import '../../widgets/app_video_player.dart';

class ProfComplaintsScreen extends StatefulWidget {
  final AppUser profUser;
  final bool isEmbedded;
  final VoidCallback? onRefresh;
  final VoidCallback? onProfileTap;

  const ProfComplaintsScreen({
    super.key,
    required this.profUser,
    this.isEmbedded = false,
    this.onRefresh,
    this.onProfileTap,
  });

  @override
  State<ProfComplaintsScreen> createState() => _ProfComplaintsScreenState();
}

class _ProfComplaintsScreenState extends State<ProfComplaintsScreen> {
  final AppRepository _repo = AppRepository();
  List<Complaint> _complaints = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadComplaints();
  }

  void _loadComplaints() {
    setState(() {
      _complaints = _repo.getComplaintsForProf(widget.profUser.uid);
    });
  }

  String _getInitials(String name) {
    if (name.isEmpty) return 'ST';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  Future<void> _handleResolution(Complaint complaint, bool accept) async {
    setState(() => _isLoading = true);
    try {
      await _repo.resolveComplaint(
        idReclamation: complaint.idReclamation,
        accept: accept,
        reponseProf: accept ? 'Réclamation acceptée par l\'enseignant.' : 'Absence confirmée.',
      );
      _loadComplaints();
      if (widget.onRefresh != null) widget.onRefresh!();
    } catch (e) {
      // Ignored
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showVideoModal(Complaint complaint, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.82,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F6F8),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Review video',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            Text(
              '${complaint.etudiantNom ?? "Mobile development"}, 14 Dec',
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),

            // Session video recorded by the professor.
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 220,
                child: AppVideoPlayer(
                  createController: () => VideoPlayerController.asset('assets/demo/example_vid.mp4'),
                  autoPlay: true,
                  looping: true,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Quote Note Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE6E8EC)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    complaint.etudiantNom ?? 'Student',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '“${complaint.motif}”',
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? const Color(0xFFCBD0D8) : const Color(0xFF334155),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),

            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
                        side: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFDDE0E6)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _handleResolution(complaint, false);
                      },
                      child: const Text('Mark absent', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
                        foregroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _handleResolution(complaint, true);
                      },
                      child: const Text('Mark present', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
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
    final buttonBg = isDark ? Colors.white : const Color(0xFF0F172A);
    final buttonFg = isDark ? const Color(0xFF0F172A) : Colors.white;

    final pendingComplaints = _complaints.where((c) => c.statut == ComplaintStatus.EN_ATTENTE).toList();

    final bodyContent = Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header from Mockup
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Complaints',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${pendingComplaints.length} waiting for your answer',
                    style: TextStyle(fontSize: 14, color: textMuted),
                  ),
                ],
              ),
              Tooltip(
                message: 'Profile',
                child: GestureDetector(
                  onTap: widget.onProfileTap,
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
          const SizedBox(height: 16),

          // Complaints List Cards from Mockup
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : pendingComplaints.isEmpty
                    ? Center(
                        child: Text(
                          'No pending complaints.',
                          style: TextStyle(color: textMuted, fontSize: 14),
                        ),
                      )
                    : ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: pendingComplaints.length,
                        itemBuilder: (ctx, idx) {
                          final complaint = pendingComplaints[idx];

                          return Container(
                            key: ValueKey(complaint.idReclamation),
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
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
                                          _getInitials(complaint.etudiantNom ?? 'Student'),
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
                                            complaint.etudiantNom ?? 'Student',
                                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: textPrimary),
                                          ),
                                          Text(
                                            'Mobile dev, 14 Dec',
                                            style: TextStyle(fontSize: 13, color: textMuted),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),

                                // Quote text from Mockup
                                Text(
                                  '“${complaint.motif}”',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: isDark ? const Color(0xFFCBD0D8) : const Color(0xFF334155),
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // Watch session video button
                                SizedBox(
                                  height: 44,
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: textPrimary,
                                      side: BorderSide(color: borderColor),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                    onPressed: () => _showVideoModal(complaint, isDark),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: const [
                                        Icon(Icons.play_arrow, size: 16),
                                        SizedBox(width: 6),
                                        Text('Watch session video', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),

                                // Decision buttons row
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 44,
                                        child: OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: textPrimary,
                                            side: BorderSide(color: borderColor),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                          ),
                                          onPressed: () => _handleResolution(complaint, false),
                                          child: const Text('Reject', style: TextStyle(fontWeight: FontWeight.w600)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: SizedBox(
                                        height: 44,
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: buttonBg,
                                            foregroundColor: buttonFg,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                          ),
                                          onPressed: () => _handleResolution(complaint, true),
                                          child: const Text('Mark present', style: TextStyle(fontWeight: FontWeight.w600)),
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
        ],
      ),
    );

    if (widget.isEmbedded) {
      return bodyContent;
    }

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(child: bodyContent),
    );
  }
}
