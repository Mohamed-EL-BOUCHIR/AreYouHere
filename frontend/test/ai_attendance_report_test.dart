import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:are_you_here/features/ai/ai_attendance_report.dart';
import 'package:are_you_here/models/ai_video.dart';
import 'package:are_you_here/models/attendance.dart';

VideoAnalysisResponse _result() {
  return VideoAnalysisResponse.fromJson({
    'status': 'success',
    'analysis': {
      'video': 'lesson.mp4',
      'video_fps': 10.0,
      'target_fps': 2,
      'frames_read': 1,
      'frames_processed': 1,
      'total_face_detections': 3,
      'valid_embeddings': 3,
      'failed_embeddings': 0,
      'detection_time_seconds': 0.1,
      'recognition_time_seconds': 0.2,
      'total_processing_time_seconds': 0.5,
      'extraction_success_rate': 100.0,
      'frames': [],
    },
    'attendance': {
      'session_id': 4,
      'course_id': 2,
      'course_code': 'CS101',
      'present': [
        {
          'student_id': 1,
          'student_number': 'S001',
          'student_name': 'Ada Lovelace',
          'similarity_score': 0.9123,
          'detected_at': 1.5,
          'attendance_record_id': 10,
          'attendance_status': 'PRESENT',
          'already_recorded': false,
        }
      ],
      'absent': [
        {
          'student_id': 2,
          'student_number': 'S002',
          'student_name': 'Alan Turing',
          'attendance_record_id': 11,
          'attendance_status': 'ABSENT',
          'already_recorded': false,
        }
      ],
      'unknown_faces': [
        {'frame_index': 8, 'timestamp': 2.5, 'best_similarity_score': 0.12}
      ],
      'manual_verification': [
        {
          'student_id': 3,
          'student_number': 'S003',
          'student_name': 'Grace Hopper',
          'similarity_score': 0.8,
          'detected_at': 0.75,
          'reason': 'ambiguous_match',
        }
      ],
    },
  });
}

void main() {
  testWidgets(
      'attendance report renders absents first and presents below with quick toggles',
      (tester) async {
    final corrected = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AiAttendanceReport(
              result: _result(),
              recordIds: const {},
              statusOverrides: const {},
              correcting: false,
              onCorrect: ({
                required int studentId,
                required String studentName,
                required int? recordId,
                required AttendanceStatus? currentStatus,
              }) {
                corrected.add(studentId);
              },
              onFinish: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Résultat · CS101'), findsOneWidget);
    expect(find.text('Terminer'), findsOneWidget);
    expect(find.text('Voir séance'), findsNothing);
    expect(find.text('Absents (2)'), findsOneWidget);
    expect(find.text('Présents (1)'), findsOneWidget);
    expect(find.text('Alan Turing'), findsOneWidget);
    expect(find.text('Grace Hopper'), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsOneWidget);

    final alanY = tester.getTopLeft(find.text('Alan Turing')).dy;
    final adaY = tester.getTopLeft(find.text('Ada Lovelace')).dy;
    expect(alanY, lessThan(adaY));

    await tester.tap(find.text('Présent').first);
    expect(corrected, [2]);
  });
}
