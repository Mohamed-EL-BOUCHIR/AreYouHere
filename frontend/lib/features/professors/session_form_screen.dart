import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/formatters.dart';
import '../../models/course.dart';
import '../../services/attendance_service.dart';
import '../../services/course_service.dart';
import '../../widgets/async_view.dart';
import '../../widgets/common_widgets.dart';

class SessionFormScreen extends StatefulWidget {
  const SessionFormScreen({super.key});

  @override
  State<SessionFormScreen> createState() => _SessionFormScreenState();
}

class _SessionFormScreenState extends State<SessionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late Future<List<Course>> _coursesFuture;
  int? _courseId;
  DateTime _date = DateTime.now();
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay? _endTime;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _coursesFuture = context.read<CourseService>().myCourses();
  }

  String _apiDate(DateTime date) =>
      '${date.year}-${Formatters.twoDigits(date.month)}-${Formatters.twoDigits(date.day)}';

  String _apiTime(TimeOfDay time) =>
      '${Formatters.twoDigits(time.hour)}:${Formatters.twoDigits(time.minute)}:00';

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickStart() async {
    final picked = await showTimePicker(context: context, initialTime: _startTime);
    if (picked != null) setState(() => _startTime = picked);
  }

  Future<void> _pickEnd() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime ?? _startTime,
    );
    if (picked != null) setState(() => _endTime = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_courseId == null) {
      showAppError(context, const ApiException('Sélectionnez un cours.'));
      return;
    }
    if (_endTime != null) {
      final start = _startTime.hour * 60 + _startTime.minute;
      final end = _endTime!.hour * 60 + _endTime!.minute;
      if (end <= start) {
        showAppError(
          context,
          const ApiException('L’heure de fin doit être après l’heure de début.'),
        );
        return;
      }
    }
    setState(() => _saving = true);
    try {
      await context.read<AttendanceService>().createSession(
            courseId: _courseId!,
            sessionDate: _apiDate(_date),
            startTime: _apiTime(_startTime),
            endTime: _endTime == null ? null : _apiTime(_endTime!),
          );
      if (!mounted) return;
      showAppMessage(context, 'Séance créée.');
      context.pop(true);
    } catch (error) {
      if (mounted) showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouvelle séance')),
      body: FutureBuilder<List<Course>>(
        future: _coursesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return AppErrorView(
              message: snapshot.error.toString(),
              onRetry: () => setState(
                () => _coursesFuture = context.read<CourseService>().myCourses(),
              ),
            );
          }
          final courses = (snapshot.data ?? const <Course>[])
              .where((course) => course.isActive)
              .toList();
          if (courses.isEmpty) {
            return const AppEmptyView(
              icon: Icons.menu_book_outlined,
              title: 'Aucun cours actif',
              subtitle:
                  'Activez un cours avant de planifier une nouvelle séance.',
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 148),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      children: [
                        DropdownButtonFormField<int>(
                          initialValue: _courseId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Cours',
                            prefixIcon: Icon(Icons.menu_book_outlined),
                          ),
                          items: courses
                              .map(
                                (course) => DropdownMenuItem<int>(
                                  value: course.id,
                                  child: Text('${course.code} • ${course.name}'),
                                ),
                              )
                              .toList(),
                          onChanged: (value) => setState(() => _courseId = value),
                          validator: (value) =>
                              value == null ? 'Sélectionnez un cours.' : null,
                        ),
                        const SizedBox(height: 14),
                        InkWell(
                          onTap: _pickDate,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Date de la séance',
                              prefixIcon: Icon(Icons.calendar_today_outlined),
                            ),
                            child: Text(Formatters.date(_date)),
                          ),
                        ),
                        const SizedBox(height: 14),
                        InkWell(
                          onTap: _pickStart,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Heure de début',
                              prefixIcon: Icon(Icons.schedule),
                            ),
                            child: Text(
                              '${Formatters.twoDigits(_startTime.hour)}:'
                              '${Formatters.twoDigits(_startTime.minute)}',
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: _pickEnd,
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Heure de fin (optionnelle)',
                                    prefixIcon: Icon(Icons.schedule_outlined),
                                  ),
                                  child: Text(
                                    _endTime == null
                                        ? 'Non définie'
                                        : '${Formatters.twoDigits(_endTime!.hour)}:'
                                            '${Formatters.twoDigits(_endTime!.minute)}',
                                  ),
                                ),
                              ),
                            ),
                            if (_endTime != null)
                              IconButton(
                                tooltip: 'Effacer',
                                onPressed: () => setState(() => _endTime = null),
                                icon: const Icon(Icons.close),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Créer la séance'),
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
