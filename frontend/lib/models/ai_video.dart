import 'attendance.dart';

class FrameAnalysis {
  final int frameIndex;
  final double timestamp;
  final int faceCount;
  final int validEmbeddings;
  final int failedEmbeddings;
  final double detectionTime;
  final double recognitionTime;

  const FrameAnalysis({
    required this.frameIndex,
    required this.timestamp,
    required this.faceCount,
    required this.validEmbeddings,
    required this.failedEmbeddings,
    required this.detectionTime,
    required this.recognitionTime,
  });

  factory FrameAnalysis.fromJson(Map<String, dynamic> json) {
    return FrameAnalysis(
      frameIndex: (json['frame_index'] as num? ?? 0).toInt(),
      timestamp: (json['timestamp'] as num? ?? 0).toDouble(),
      faceCount: (json['face_count'] as num? ?? 0).toInt(),
      validEmbeddings: (json['valid_embeddings'] as num? ?? 0).toInt(),
      failedEmbeddings: (json['failed_embeddings'] as num? ?? 0).toInt(),
      detectionTime: (json['detection_time'] as num? ?? 0).toDouble(),
      recognitionTime: (json['recognition_time'] as num? ?? 0).toDouble(),
    );
  }
}

class VideoAnalysisReport {
  final String video;
  final double videoFps;
  final int targetFps;
  final int framesRead;
  final int framesProcessed;
  final int totalFaceDetections;
  final int validEmbeddings;
  final int failedEmbeddings;
  final double detectionTimeSeconds;
  final double recognitionTimeSeconds;
  final double totalProcessingTimeSeconds;
  final double? extractionSuccessRate;
  final List<FrameAnalysis> frames;

  const VideoAnalysisReport({
    required this.video,
    required this.videoFps,
    required this.targetFps,
    required this.framesRead,
    required this.framesProcessed,
    required this.totalFaceDetections,
    required this.validEmbeddings,
    required this.failedEmbeddings,
    required this.detectionTimeSeconds,
    required this.recognitionTimeSeconds,
    required this.totalProcessingTimeSeconds,
    this.extractionSuccessRate,
    required this.frames,
  });

  factory VideoAnalysisReport.fromJson(Map<String, dynamic> json) {
    final rawFrames = json['frames'];
    return VideoAnalysisReport(
      video: json['video'] as String? ?? '',
      videoFps: (json['video_fps'] as num? ?? 0).toDouble(),
      targetFps: (json['target_fps'] as num? ?? 0).toInt(),
      framesRead: (json['frames_read'] as num? ?? 0).toInt(),
      framesProcessed: (json['frames_processed'] as num? ?? 0).toInt(),
      totalFaceDetections: (json['total_face_detections'] as num? ?? 0).toInt(),
      validEmbeddings: (json['valid_embeddings'] as num? ?? 0).toInt(),
      failedEmbeddings: (json['failed_embeddings'] as num? ?? 0).toInt(),
      detectionTimeSeconds:
          (json['detection_time_seconds'] as num? ?? 0).toDouble(),
      recognitionTimeSeconds:
          (json['recognition_time_seconds'] as num? ?? 0).toDouble(),
      totalProcessingTimeSeconds:
          (json['total_processing_time_seconds'] as num? ?? 0).toDouble(),
      extractionSuccessRate: (json['extraction_success_rate'] as num?)?.toDouble(),
      frames: rawFrames is List
          ? rawFrames
              .map((item) => FrameAnalysis.fromJson(item as Map<String, dynamic>))
              .toList()
          : const [],
    );
  }
}

class AttendanceStudentResult {
  final int studentId;
  final String studentNumber;
  final String studentName;
  final double? similarityScore;
  final double? detectedAt;
  final int? attendanceRecordId;
  final AttendanceStatus? attendanceStatus;
  final bool alreadyRecorded;

  const AttendanceStudentResult({
    required this.studentId,
    required this.studentNumber,
    required this.studentName,
    this.similarityScore,
    this.detectedAt,
    this.attendanceRecordId,
    this.attendanceStatus,
    this.alreadyRecorded = false,
  });

  factory AttendanceStudentResult.fromJson(Map<String, dynamic> json) {
    final status = json['attendance_status'];
    return AttendanceStudentResult(
      studentId: (json['student_id'] as num? ?? 0).toInt(),
      studentNumber: json['student_number'] as String? ?? '',
      studentName: json['student_name'] as String? ?? '',
      similarityScore: (json['similarity_score'] as num?)?.toDouble(),
      detectedAt: (json['detected_at'] as num?)?.toDouble(),
      attendanceRecordId: (json['attendance_record_id'] as num?)?.toInt(),
      attendanceStatus:
          status is String ? AttendanceStatus.fromJson(status) : null,
      alreadyRecorded: json['already_recorded'] as bool? ?? false,
    );
  }
}

class UnknownFaceResult {
  final int frameIndex;
  final double timestamp;
  final double? bestSimilarityScore;

  const UnknownFaceResult({
    required this.frameIndex,
    required this.timestamp,
    this.bestSimilarityScore,
  });

  factory UnknownFaceResult.fromJson(Map<String, dynamic> json) {
    return UnknownFaceResult(
      frameIndex: (json['frame_index'] as num? ?? 0).toInt(),
      timestamp: (json['timestamp'] as num? ?? 0).toDouble(),
      bestSimilarityScore: (json['best_similarity_score'] as num?)?.toDouble(),
    );
  }
}

class ManualVerificationResult {
  final int studentId;
  final String studentNumber;
  final String studentName;
  final double? similarityScore;
  final double? detectedAt;
  final String reason;

  const ManualVerificationResult({
    required this.studentId,
    required this.studentNumber,
    required this.studentName,
    this.similarityScore,
    this.detectedAt,
    required this.reason,
  });

  factory ManualVerificationResult.fromJson(Map<String, dynamic> json) {
    return ManualVerificationResult(
      studentId: (json['student_id'] as num? ?? 0).toInt(),
      studentNumber: json['student_number'] as String? ?? '',
      studentName: json['student_name'] as String? ?? '',
      similarityScore: (json['similarity_score'] as num?)?.toDouble(),
      detectedAt: (json['detected_at'] as num?)?.toDouble(),
      reason: json['reason'] as String? ?? '',
    );
  }
}

class AttendanceAnalysisResult {
  final int sessionId;
  final int courseId;
  final String courseCode;
  final List<AttendanceStudentResult> present;
  final List<AttendanceStudentResult> absent;
  final List<UnknownFaceResult> unknownFaces;
  final List<ManualVerificationResult> manualVerification;

  const AttendanceAnalysisResult({
    required this.sessionId,
    required this.courseId,
    required this.courseCode,
    required this.present,
    required this.absent,
    required this.unknownFaces,
    required this.manualVerification,
  });

  factory AttendanceAnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawPresent = json['present'];
    final rawAbsent = json['absent'];
    final rawUnknown = json['unknown_faces'];
    final rawManual = json['manual_verification'];
    return AttendanceAnalysisResult(
      sessionId: (json['session_id'] as num? ?? 0).toInt(),
      courseId: (json['course_id'] as num? ?? 0).toInt(),
      courseCode: json['course_code'] as String? ?? '',
      present: rawPresent is List
          ? rawPresent
              .map((item) =>
                  AttendanceStudentResult.fromJson(item as Map<String, dynamic>))
              .toList()
          : const [],
      absent: rawAbsent is List
          ? rawAbsent
              .map((item) =>
                  AttendanceStudentResult.fromJson(item as Map<String, dynamic>))
              .toList()
          : const [],
      unknownFaces: rawUnknown is List
          ? rawUnknown
              .map((item) => UnknownFaceResult.fromJson(item as Map<String, dynamic>))
              .toList()
          : const [],
      manualVerification: rawManual is List
          ? rawManual
              .map((item) =>
                  ManualVerificationResult.fromJson(item as Map<String, dynamic>))
              .toList()
          : const [],
    );
  }
}

class VideoAnalysisResponse {
  final String status;
  final VideoAnalysisReport analysis;
  final AttendanceAnalysisResult? attendance;

  const VideoAnalysisResponse({
    required this.status,
    required this.analysis,
    this.attendance,
  });

  factory VideoAnalysisResponse.fromJson(Map<String, dynamic> json) {
    final rawAttendance = json['attendance'];
    return VideoAnalysisResponse(
      status: json['status'] as String? ?? '',
      analysis: VideoAnalysisReport.fromJson(
        json['analysis'] as Map<String, dynamic>,
      ),
      attendance: rawAttendance is Map<String, dynamic>
          ? AttendanceAnalysisResult.fromJson(rawAttendance)
          : null,
    );
  }
}
