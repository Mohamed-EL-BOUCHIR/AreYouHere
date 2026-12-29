import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/files/document_files.dart';
import '../../core/files/video_controller.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/justification.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_sync_provider.dart';
import '../../services/attendance_service.dart';
import '../../services/justification_service.dart';
import '../../widgets/app_video_player.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class JustificationDetailScreen extends StatefulWidget {
  final int justificationId;

  const JustificationDetailScreen({super.key, required this.justificationId});

  @override
  State<JustificationDetailScreen> createState() =>
      _JustificationDetailScreenState();
}

class _JustificationDetailScreenState extends State<JustificationDetailScreen>
    with AutoRefreshMixin {
  late Future<Justification> _future;
  Justification? _overrideItem;
  JustificationStatus? _submittingStatus;
  bool _openingDocument = false;
  final _responseController = TextEditingController();

  @override
  void onDataSync() => _refresh();


  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _responseController.dispose();
    super.dispose();
  }

  Future<Justification> _load() async {
    final loaded =
        await context.read<JustificationService>().get(widget.justificationId);
    if (mounted && _overrideItem != null) {
      setState(() => _overrideItem = loaded);
    }
    return loaded;
  }

  void _refresh() => setState(() {
        _future = _load();
      });

  Future<void> _openDocument(Justification item) async {
    setState(() => _openingDocument = true);
    try {
      final bytes = await context
          .read<JustificationService>()
          .downloadDocument(item.id);
      if (!mounted) return;
      await shareEvidenceDocument(
        bytes: bytes,
        filename: item.documentFilename ?? 'justificatif',
        mimeType: mimeTypeForDocument(item.documentFilename),
      );
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _openingDocument = false);
    }
  }

  Future<void> _cancel() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Annuler la réclamation',
      message: 'La réclamation et son document éventuel seront supprimés.',
      confirmLabel: 'Annuler la réclamation',
    );
    if (!confirmed || !mounted) return;
    try {
      await context
          .read<JustificationService>()
          .cancel(widget.justificationId);
      if (mounted) {
        showAppMessage(context, 'Réclamation annulée.');
        context.pop(true);
      }
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _submitDecision(JustificationStatus status) async {
    if (_submittingStatus != null) return;
    final typed = _responseController.text.trim();
    final response = status == JustificationStatus.rejected && typed.isEmpty
        ? 'Réclamation rejetée.'
        : typed;
    setState(() => _submittingStatus = status);
    try {
      final updated = await context.read<JustificationService>().review(
            widget.justificationId,
            status: status,
            response: response,
            markPresent: status == JustificationStatus.approved,
          );
      if (!mounted) return;
      _responseController.clear();
      setState(() {
        _overrideItem = updated;
        _future = Future<Justification>.value(updated);
        _submittingStatus = null;
      });
      DataSyncProvider.instance.cacheJustification(updated);
      showAppMessage(
        context,
        status == JustificationStatus.approved
            ? 'Réclamation approuvée : étudiant marqué présent.'
            : 'Réclamation rejetée.',
      );
    } catch (error) {
      if (mounted) {
        setState(() => _submittingStatus = null);
        showAppError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AuthProvider>().user?.role;
    return Scaffold(
      appBar: AppBar(title: const Text('Réclamation')),
      body: RefreshIndicator(
        onRefresh: () async {
          _refresh();
          await _future;
        },
        child: AsyncView<Justification>(
          future: _future,
          onRetry: _refresh,
          loadingLabel: 'Chargement de la réclamation…',
          builder: (context, fetchedItem) {
            final item = _overrideItem ??
                DataSyncProvider.instance.cachedJustification(fetchedItem.id) ??
                fetchedItem;
            final canCancel = role == Role.student &&
                item.status == JustificationStatus.pending;
            final canReview = role == Role.professor &&
                item.status == JustificationStatus.pending;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 156),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.attendanceRecord.courseCode} • ${item.attendanceRecord.courseName}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge(
                            label: justificationStatusLabel(item.status),
                            color: justificationStatusColor(item.status),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      InfoRow(
                        label: 'Étudiant',
                        value: '${item.studentName} (${item.studentNumber})',
                      ),
                      InfoRow(
                        label: 'Séance',
                        value: Formatters.date(item.attendanceRecord.sessionDate),
                      ),
                      InfoRow(
                        label: 'Statut de présence',
                        value: attendanceStatusLabel(item.attendanceRecord.status),
                      ),
                      if (item.attendanceRecord.note != null)
                        InfoRow(
                          label: 'Note de séance',
                          value: item.attendanceRecord.note!,
                        ),
                      InfoRow(
                        label: 'Soumise le',
                        value: Formatters.dateTime(item.submittedAt),
                      ),
                      if (item.reviewedAt != null)
                        InfoRow(
                          label: 'Traitée le',
                          value: Formatters.dateTime(item.reviewedAt),
                        ),
                      if (item.reviewerName != null)
                        InfoRow(label: 'Examinée par', value: item.reviewerName!),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(title: 'Motif de l’étudiant'),
                      Text(item.description),
                      if (item.documentAvailable) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(Icons.attach_file, size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.documentFilename ?? 'Document joint',
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed:
                                  _openingDocument ? null : () => _openDocument(item),
                              icon: _openingDocument
                                  ? const SizedBox(
                                      height: 16,
                                      width: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.open_in_new),
                              label: const Text('Ouvrir'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (role == Role.professor) ...[
                  const SizedBox(height: 12),
                  _SessionVideoSection(
                    sessionId: item.attendanceRecord.sessionId,
                    hasVideo: item.attendanceRecord.sessionHasVideo,
                  ),
                ],
                if (item.response != null && item.response!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(title: 'Réponse'),
                        Text(item.response!),
                      ],
                    ),
                  ),
                ],
                if (canCancel) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _cancel,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Annuler la réclamation'),
                  ),
                ],
                if (role == Role.admin) ...[
                  const SizedBox(height: 12),
                  AppCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.visibility_outlined,
                          size: 20,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Consultation uniquement. Seul le professeur du module peut approuver ou rejeter une réclamation.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (canReview) ...[
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(title: 'Décision'),
                        TextField(
                          controller: _responseController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Commentaire (optionnel)',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Builder(
                          builder: (context) {
                            final isDark = Theme.of(context).brightness ==
                                Brightness.dark;
                            final approveColor = isDark
                                ? const Color(0xFF4ADE80)
                                : const Color(0xFF15803D);
                            final rejectColor = isDark
                                ? const Color(0xFFF87171)
                                : const Color(0xFFB91C1C);
                            return Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _submittingStatus != null
                                        ? null
                                        : () => _submitDecision(
                                              JustificationStatus.rejected,
                                            ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      foregroundColor: rejectColor,
                                      side: BorderSide(color: rejectColor),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 13,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    icon: _submittingStatus ==
                                            JustificationStatus.rejected
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: rejectColor,
                                            ),
                                          )
                                        : const Icon(Icons.close, size: 17),
                                    label: const Text(
                                      'Rejeter',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _submittingStatus != null
                                        ? null
                                        : () => _submitDecision(
                                              JustificationStatus.approved,
                                            ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      foregroundColor: approveColor,
                                      side: BorderSide(color: approveColor),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 13,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    icon: _submittingStatus ==
                                            JustificationStatus.approved
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: approveColor,
                                            ),
                                          )
                                        : const Icon(Icons.check, size: 17),
                                    label: const Text(
                                      'Approuver',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SessionVideoSection extends StatefulWidget {
  final int sessionId;
  final bool hasVideo;

  const _SessionVideoSection({
    required this.sessionId,
    required this.hasVideo,
  });

  @override
  State<_SessionVideoSection> createState() => _SessionVideoSectionState();
}

class _SessionVideoSectionState extends State<_SessionVideoSection> {
  String? _videoSource;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.hasVideo) {
      _loadVideo();
    }
  }

  @override
  void didUpdateWidget(covariant _SessionVideoSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionId != widget.sessionId ||
        oldWidget.hasVideo != widget.hasVideo) {
      releaseVideoSource(_videoSource);
      _videoSource = null;
      _error = null;
      if (widget.hasVideo) {
        _loadVideo();
      }
    }
  }

  @override
  void dispose() {
    releaseVideoSource(_videoSource);
    super.dispose();
  }

  Future<void> _loadVideo() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bytes = await context
          .read<AttendanceService>()
          .downloadSessionVideo(widget.sessionId);
      final source = await prepareVideoSourceFromBytes(
        bytes,
        cacheKey: 'session_${widget.sessionId}',
      );
      if (!mounted) {
        releaseVideoSource(source);
        return;
      }
      setState(() {
        _videoSource = source;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Impossible de charger la vidéo.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Vidéo de la séance'),
          if (!widget.hasVideo)
            Row(
              children: [
                Icon(
                  Icons.videocam_off_outlined,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Aucune vidéo enregistrée pour cette séance.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ],
            )
          else if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _error!,
                  style: TextStyle(color: scheme.error, fontSize: 13),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _loadVideo,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Réessayer'),
                ),
              ],
            )
          else if (_videoSource != null)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AppVideoPlayer(
                  key: ValueKey(_videoSource),
                  createController: () =>
                      createLocalVideoController(_videoSource!),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
