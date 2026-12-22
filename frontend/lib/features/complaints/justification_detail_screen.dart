import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/files/document_files.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../models/justification.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/justification_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class JustificationDetailScreen extends StatefulWidget {
  final int justificationId;

  const JustificationDetailScreen({super.key, required this.justificationId});

  @override
  State<JustificationDetailScreen> createState() =>
      _JustificationDetailScreenState();
}

class _JustificationDetailScreenState extends State<JustificationDetailScreen> {
  late Future<Justification> _future;
  bool _reviewing = false;
  bool _openingDocument = false;
  JustificationStatus _decision = JustificationStatus.approved;
  final _responseController = TextEditingController();
  String? _reviewError;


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

  Future<Justification> _load() =>
      context.read<JustificationService>().get(widget.justificationId);

  void _refresh() => setState(() => _future = _load());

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

  Future<void> _review() async {
    final response = _responseController.text.trim();
    if (_decision == JustificationStatus.rejected && response.isEmpty) {
      setState(() => _reviewError = 'Un motif de rejet est obligatoire.');
      return;
    }
    setState(() {
      _reviewing = true;
      _reviewError = null;
    });
    try {
      await context.read<JustificationService>().review(
            widget.justificationId,
            status: _decision,
            response: response,
          );
      if (!mounted) return;
      showAppMessage(
        context,
        _decision == JustificationStatus.approved
            ? 'Réclamation approuvée.'
            : 'Réclamation rejetée.',
      );
      _responseController.clear();
      _refresh();
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = context.read<AuthProvider>().user?.role;
    return Scaffold(
      appBar: AppBar(title: const Text('Réclamation')),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: AsyncView<Justification>(
          future: _future,
          onRetry: _refresh,
          loadingLabel: 'Chargement de la réclamation…',
          builder: (context, item) {
            final canCancel = role == Role.student &&
                item.status == JustificationStatus.pending;
            final canReview = role == Role.professor &&
                item.status == JustificationStatus.pending;
            return ListView(
              padding: const EdgeInsets.all(16),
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
                if (canReview) ...[
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(title: 'Examiner la réclamation'),
                        const SizedBox(height: 8),
                        SegmentedButton<JustificationStatus>(
                          segments: const [
                            ButtonSegment(
                              value: JustificationStatus.approved,
                              label: Text('Approuver'),
                              icon: Icon(Icons.check),
                            ),
                            ButtonSegment(
                              value: JustificationStatus.rejected,
                              label: Text('Rejeter'),
                              icon: Icon(Icons.close),
                            ),
                          ],
                          selected: {_decision},
                          onSelectionChanged: (selection) =>
                              setState(() => _decision = selection.first),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _responseController,
                          maxLines: 3,
                          maxLength: 5000,
                          decoration: InputDecoration(
                            labelText: _decision == JustificationStatus.rejected
                                ? 'Motif du rejet (obligatoire)'
                                : 'Réponse (optionnelle)',
                          ),
                        ),
                        if (_reviewError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              _reviewError!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        const SizedBox(height: 4),
                        FilledButton(
                          onPressed: _reviewing ? null : _review,
                          child: _reviewing
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Valider la décision'),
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
