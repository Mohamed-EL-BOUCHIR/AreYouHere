import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:are_you_here/core/files/video_files.dart';
import 'package:are_you_here/core/files/video_upload.dart';
import 'package:are_you_here/core/network/api_exception.dart';
import 'package:are_you_here/models/ai_video.dart';
import 'package:are_you_here/models/attendance.dart';

void main() {
  group('AI video validation', () {
    test('accepts a small MP4 file', () async {
      final file = XFile.fromData(
        Uint8List.fromList([1, 2, 3, 4]),
        path: 'class.mp4',
        name: 'class.mp4',
        mimeType: 'video/mp4',
      );
      await expectLater(validateAiVideo(file), completes);
    });

    test('rejects a non-MP4 video', () async {
      final file = XFile.fromData(
        Uint8List.fromList([1, 2, 3]),
        path: 'class.mov',
        name: 'class.mov',
        mimeType: 'video/quicktime',
      );
      await expectLater(
        validateAiVideo(file),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Seules les vidéos au format MP4 sont acceptées.',
          ),
        ),
      );
    });

    test('rejects an empty video', () async {
      final file = XFile.fromData(
        Uint8List(0),
        path: 'class.mp4',
        name: 'class.mp4',
      );
      await expectLater(validateAiVideo(file), throwsA(isA<ApiException>()));
    });
  });

  test('normalizes QuickTime camera videos to MP4 before upload', () async {
    final directory = await Directory.systemTemp.createTemp('ai_video_test_');
    addTearDown(() => directory.delete(recursive: true));
    final source = File('${directory.path}/camera.mov');
    await source.writeAsBytes([1, 2, 3, 4]);
    final normalized = await normalizeVideoUpload(
      XFile(source.path, mimeType: 'video/quicktime'),
    );
    expect(normalized.name, 'video.mp4');
    expect(await normalized.length(), 4);
  });

  test('parses video analysis response with attendance results', () {
    final response = VideoAnalysisResponse.fromJson({
      'status': 'success',
      'analysis': {
        'video': 'video.mp4',
        'video_fps': 10.0,
        'target_fps': 2,
        'frames_read': 10,
        'frames_processed': 5,
        'total_face_detections': 4,
        'valid_embeddings': 4,
        'failed_embeddings': 0,
        'detection_time_seconds': 0.2,
        'recognition_time_seconds': 0.3,
        'total_processing_time_seconds': 1.2,
        'extraction_success_rate': 100.0,
        'frames': [
          {
            'frame_index': 0,
            'timestamp': 0.0,
            'face_count': 1,
            'valid_embeddings': 1,
            'failed_embeddings': 0,
            'detection_time': 0.01,
            'recognition_time': 0.02,
          }
        ],
      },
      'attendance': {
        'session_id': 12,
        'course_id': 3,
        'course_code': 'CS101',
        'present': [
          {
            'student_id': 1,
            'student_number': 'S001',
            'student_name': 'Ada Lovelace',
            'similarity_score': 0.9123,
            'detected_at': 1.5,
            'attendance_record_id': 44,
            'attendance_status': 'PRESENT',
            'already_recorded': false,
          }
        ],
        'absent': [
          {
            'student_id': 2,
            'student_number': 'S002',
            'student_name': 'Alan Turing',
            'similarity_score': null,
            'detected_at': null,
            'attendance_record_id': 45,
            'attendance_status': 'ABSENT',
            'already_recorded': true,
          }
        ],
        'unknown_faces': [
          {
            'frame_index': 8,
            'timestamp': 2.5,
            'best_similarity_score': 0.12,
          }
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

    expect(response.status, 'success');
    expect(response.analysis.extractionSuccessRate, 100.0);
    final attendance = response.attendance;
    expect(attendance, isNotNull);
    expect(attendance!.sessionId, 12);
    expect(attendance.courseCode, 'CS101');
    expect(attendance.present.single.similarityScore, 0.9123);
    expect(attendance.present.single.detectedAt, 1.5);
    expect(attendance.present.single.attendanceStatus, AttendanceStatus.present);
    expect(attendance.absent.single.alreadyRecorded, isTrue);
    expect(attendance.unknownFaces.single.bestSimilarityScore, 0.12);
    expect(attendance.manualVerification.single.reason, 'ambiguous_match');
    expect(attendance.manualVerification.single.similarityScore, 0.8);
  });

  test('parses stats-only response without attendance', () {
    final response = VideoAnalysisResponse.fromJson({
      'status': 'success',
      'analysis': {
        'video': 'video.mp4',
        'video_fps': 10.0,
        'target_fps': 2,
        'frames_read': 0,
        'frames_processed': 1,
        'total_face_detections': 0,
        'valid_embeddings': 0,
        'failed_embeddings': 0,
        'detection_time_seconds': 0.0,
        'recognition_time_seconds': 0.0,
        'total_processing_time_seconds': 0.1,
        'frames': [],
      },
    });
    expect(response.attendance, isNull);
    expect(response.analysis.frames, isEmpty);
  });
}
