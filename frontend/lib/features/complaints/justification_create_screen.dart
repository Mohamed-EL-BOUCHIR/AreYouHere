import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cross_file/cross_file.dart';
import 'package:provider/provider.dart';

import '../../core/files/document_files.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/page_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_utils.dart';
import '../../core/utils/validators.dart';
import '../../models/attendance.dart';
import '../../services/attendance_service.dart';
import '../../services/justification_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class JustificationCreateScreen extends StatefulWidget {
  final AttendanceRecord? initialRecord;

  const JustificationCreateScreen({super.key, this.initialRecord});

  @override
  State<JustificationCreateScreen> createState() =>
      _JustificationCreateScreenState();
}

class _JustificationCreateScreenState extends State<JustificationCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  late Future<List<AttendanceRecord>> _recordsFuture;
  AttendanceRecord? _selectedRecord;
  XFile? _document;
  String? _documentName;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedRecord = widget.initialRecord;
    _recordsFuture = _loadEligibleRecordsWithSelection();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<List<AttendanceRecord>> _loadEligibleRecordsWithSelection() async {
    final records = await _loadEligibleRecords();
    if (_selectedRecord == null && records.isNotEmpty) {
      _selectedRecord = records.first;
    }
    return records;
  }

  Future<List<AttendanceRecord>> _loadEligibleRecords() async {
    if (widget.initialRecord != null) return [widget.initialRecord!];
    final attendance = context.read<AttendanceService>();
    final justifications = context.read<JustificationService>();
    final absences = await fetchAllPages(
      (page) => attendance.myAbsences(page: page, size: 100),
    );
    final lates = await fetchAllPages(
      (page) => attendance.myLates(page: page, size: 100),
    );
    final existingItems = await fetchAllPages(
      (page) => justifications.listMine(page: page, size: 100),
    );
    final existing = existingItems.map((j) => j.attendanceRecordId).toSet();
    final combined = [...absences, ...lates]
        .where((record) => !existing.contains(record.id))
        .toList();
    combined.sort((a, b) => (b.sessionDate ?? DateTime(0))
        .compareTo(a.sessionDate ?? DateTime(0)));
    return combined;
  }

  Future<void> _pickDocument() async {
    try {
      final picked = await pickJustificationDocument();
      if (picked == null || !mounted) return;
      setState(() {
        _document = picked;
        _documentName = picked.name;
      });
    } catch (error) {
      if (mounted) showAppError(context, error);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRecord == null) {
      showAppError(context, const ApiException('Sélectionnez une absence ou un retard.'));
      return;
    }
    setState(() => _submitting = true);
    try {
      await context.read<JustificationService>().submit(
            attendanceRecordId: _selectedRecord!.id,
            description: _descriptionController.text,
            document: _document,
          );
      if (!mounted) return;
      showAppMessage(context, 'Réclamation soumise.');
      context.pop(true);
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouvelle réclamation')),
      body: AsyncView<List<AttendanceRecord>>(
        future: _recordsFuture,
        onRetry: () => setState(
          () => _recordsFuture = _loadEligibleRecordsWithSelection(),
        ),
        loadingLabel: 'Chargement des absences…',
        builder: (context, records) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(title: 'Absence concernée'),
                        if (widget.initialRecord != null)
                          _RecordTile(record: widget.initialRecord!)
                        else if (records.isEmpty)
                          const AppEmptyView(
                            icon: Icons.check_circle_outline,
                            title: 'Aucune absence à réclamer',
                            subtitle:
                                'Seules les absences ou retards sans réclamation peuvent être justifiés.',
                          )
                        else
                          DropdownButtonFormField<AttendanceRecord>(
                            initialValue: _selectedRecord,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Sélectionner une absence',
                            ),
                            items: records
                                .map(
                                  (record) => DropdownMenuItem(
                                    value: record,
                                    child: Text(
                                      '${record.courseCode} • '
                                      '${Formatters.date(record.sessionDate)} • '
                                      '${attendanceStatusLabel(record.status)}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) =>
                                setState(() => _selectedRecord = value),
                            validator: (value) => value == null
                                ? 'Sélectionnez une absence ou un retard.'
                                : null,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(title: 'Motif de la réclamation'),
                        TextFormField(
                          controller: _descriptionController,
                          minLines: 4,
                          maxLines: 8,
                          maxLength: 5000,
                          decoration: const InputDecoration(
                            hintText:
                                'Expliquez brièvement la raison de votre absence (10 caractères minimum)…',
                          ),
                          validator: (value) =>
                              Validators.minLength(value, 10, field: 'La description'),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: _submitting ? null : _pickDocument,
                              icon: const Icon(Icons.attach_file),
                              label: Text(
                                _documentName == null
                                    ? 'Joindre un document'
                                    : 'Changer le document',
                              ),
                            ),
                            if (_document != null)
                              IconButton(
                                tooltip: 'Retirer',
                                onPressed: () => setState(() {
                                  _document = null;
                                  _documentName = null;
                                }),
                                icon: const Icon(Icons.close),
                              ),
                          ],
                        ),
                        if (_documentName != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _documentName!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _submitting || records.isEmpty ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Soumettre la réclamation'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  final AttendanceRecord record;

  const _RecordTile({required this.record});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        Icons.event_busy_outlined,
        color: attendanceStatusColor(record.status),
      ),
      title: Text(
        '${record.courseCode} • ${record.courseName}',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${Formatters.date(record.sessionDate)} • '
        '${attendanceStatusLabel(record.status)}',
      ),
    );
  }
}
