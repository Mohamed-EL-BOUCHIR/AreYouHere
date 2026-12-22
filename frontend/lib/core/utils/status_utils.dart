import 'package:flutter/material.dart';

import '../../models/attendance.dart';
import '../../models/justification.dart';
import '../../models/user.dart';

String roleLabel(Role role) {
  switch (role) {
    case Role.admin:
      return 'Administrateur';
    case Role.professor:
      return 'Professeur';
    case Role.student:
      return 'Étudiant';
  }
}

String attendanceStatusLabel(AttendanceStatus status) {
  switch (status) {
    case AttendanceStatus.present:
      return 'Présent';
    case AttendanceStatus.absent:
      return 'Absent';
    case AttendanceStatus.late:
      return 'Retard';
  }
}

String sessionStatusLabel(SessionStatus status) {
  switch (status) {
    case SessionStatus.scheduled:
      return 'Planifiée';
    case SessionStatus.active:
      return 'En cours';
    case SessionStatus.closed:
      return 'Clôturée';
    case SessionStatus.cancelled:
      return 'Annulée';
  }
}

String justificationStatusLabel(JustificationStatus status) {
  switch (status) {
    case JustificationStatus.pending:
      return 'En attente';
    case JustificationStatus.approved:
      return 'Approuvée';
    case JustificationStatus.rejected:
      return 'Rejetée';
  }
}

Color attendanceStatusColor(AttendanceStatus status) {
  switch (status) {
    case AttendanceStatus.present:
      return const Color(0xFF2E7D32);
    case AttendanceStatus.absent:
      return const Color(0xFFC62828);
    case AttendanceStatus.late:
      return const Color(0xFFEF6C00);
  }
}

Color sessionStatusColor(SessionStatus status) {
  switch (status) {
    case SessionStatus.scheduled:
      return const Color(0xFF1565C0);
    case SessionStatus.active:
      return const Color(0xFF2E7D32);
    case SessionStatus.closed:
      return const Color(0xFF546E7A);
    case SessionStatus.cancelled:
      return const Color(0xFFC62828);
  }
}

Color justificationStatusColor(JustificationStatus status) {
  switch (status) {
    case JustificationStatus.pending:
      return const Color(0xFFEF6C00);
    case JustificationStatus.approved:
      return const Color(0xFF2E7D32);
    case JustificationStatus.rejected:
      return const Color(0xFFC62828);
  }
}

Color roleColor(Role role) {
  switch (role) {
    case Role.admin:
      return const Color(0xFF7B1FA2);
    case Role.professor:
      return const Color(0xFF00695C);
    case Role.student:
      return const Color(0xFF1565C0);
  }
}

IconData notificationIcon(String type) {
  switch (type) {
    case 'ATTENDANCE_PRESENT':
      return Icons.check_circle_outline;
    case 'ATTENDANCE_ABSENT':
      return Icons.cancel_outlined;
    case 'ATTENDANCE_LATE':
      return Icons.schedule;
    case 'JUSTIFICATION_SUBMITTED':
      return Icons.description_outlined;
    case 'JUSTIFICATION_APPROVED':
      return Icons.verified_outlined;
    case 'JUSTIFICATION_REJECTED':
      return Icons.report_gmailerrorred_outlined;
    default:
      return Icons.notifications_none;
  }
}
