import 'package:dio/dio.dart';

enum ApiErrorType { network, timeout, server, unauthorized, forbidden, validation, unknown }

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final ApiErrorType type;

  const ApiException(this.message, {this.statusCode, this.type = ApiErrorType.unknown});

  bool get isUnauthorized => statusCode == 401 || type == ApiErrorType.unauthorized;
  bool get isForbidden => statusCode == 403 || type == ApiErrorType.forbidden;

  factory ApiException.fromDio(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
          'Le serveur met trop de temps à répondre. Vérifiez votre connexion.',
          type: ApiErrorType.timeout,
        );
      case DioExceptionType.connectionError:
      case DioExceptionType.badCertificate:
        return const ApiException(
          'Impossible de joindre le serveur. Vérifiez l’adresse du backend et le réseau.',
          type: ApiErrorType.network,
        );
      case DioExceptionType.cancel:
        return const ApiException('Requête annulée.', type: ApiErrorType.unknown);
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        final detail = _extractDetail(error.response?.data);
        if (status == 401) {
          return ApiException(
            detail ?? 'Session expirée. Veuillez vous reconnecter.',
            statusCode: status,
            type: ApiErrorType.unauthorized,
          );
        }
        if (status == 403) {
          return ApiException(
            detail ?? 'Accès refusé pour votre rôle.',
            statusCode: status,
            type: ApiErrorType.forbidden,
          );
        }
        if (status == 422) {
          return ApiException(
            detail ?? 'Les données envoyées sont invalides.',
            statusCode: status,
            type: ApiErrorType.validation,
          );
        }
        if (status != null && status >= 500) {
          return ApiException(
            detail ?? 'Erreur interne du serveur.',
            statusCode: status,
            type: ApiErrorType.server,
          );
        }
        return ApiException(
          detail ?? _defaultMessageForStatus(status),
          statusCode: status,
          type: ApiErrorType.server,
        );
      default:
        return ApiException(
          error.message ?? 'Une erreur inattendue est survenue.',
          type: ApiErrorType.unknown,
        );
    }
  }

  static String? _extractDetail(dynamic data) {
    if (data is String && data.trim().isNotEmpty) {
      return _translateDetail(data) ?? _keepIfFrench(data);
    }
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return _translateDetail(detail) ?? _keepIfFrench(detail);
      }
      if (detail is List) {
        final messages = detail
            .map((item) {
              if (item is Map) {
                final msg = item['msg'];
                if (msg is String) {
                  return _translateDetail(msg) ?? 'Donnée invalide.';
                }
              }
              final text = item.toString();
              return _translateDetail(text) ?? _keepIfFrench(text);
            })
            .whereType<String>()
            .where((text) => text.isNotEmpty)
            .toList();
        if (messages.isNotEmpty) return messages.join('\n');
      }
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        return _translateDetail(message) ?? _keepIfFrench(message);
      }
    }
    return null;
  }

  static String? _keepIfFrench(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    final hasAccent = RegExp(r'[àâäçéèêëîïôöùûüÿœ]', caseSensitive: false)
        .hasMatch(text);
    final hasFrenchWord = RegExp(
      r'(^|\s)(le|la|les|un|une|des|du|de|est|pas|vous|votre|vos|ce|cette|ces|aucun|aucune|impossible|requis|requise|introuvable|refusé|refusée|invalide|déjà|doit|être|pour|dans|sur|avec)(\s|$)',
      caseSensitive: false,
    ).hasMatch(text);
    return hasAccent || hasFrenchWord ? text : null;
  }

  static String? _translateDetail(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    final exact = _details[text];
    if (exact != null) return exact;
    if (text.startsWith('Field required')) {
      return 'Un champ obligatoire est manquant.';
    }
    if (text.startsWith('Input should be a valid email address')) {
      return 'Adresse email invalide.';
    }
    if (text.startsWith('Input should be a valid integer')) {
      return 'Une valeur entière est attendue.';
    }
    if (text.startsWith('Input should be a valid number')) {
      return 'Une valeur numérique est attendue.';
    }
    if (text.startsWith('Input should be a valid boolean')) {
      return 'Une valeur vrai/faux est attendue.';
    }
    final atLeast = RegExp(r'String should have at least (\d+) characters')
        .firstMatch(text);
    if (atLeast != null) {
      return 'Ce champ doit contenir au moins ${atLeast.group(1)} caractères.';
    }
    final atMost = RegExp(r'String should have at most (\d+) characters')
        .firstMatch(text);
    if (atMost != null) {
      return 'Ce champ doit contenir au plus ${atMost.group(1)} caractères.';
    }
    final exceeds = RegExp(r'File exceeds the maximum size of (\d+) bytes')
        .firstMatch(text);
    if (exceeds != null) {
      return 'Le fichier dépasse la taille maximale autorisée.';
    }
    final photoExceeds = RegExp(r'Photo exceeds the maximum size of (\d+) bytes')
        .firstMatch(text);
    if (photoExceeds != null) {
      return 'La photo dépasse la taille maximale autorisée.';
    }
    if (text.startsWith('Video exceeds the maximum allowed size')) {
      return 'La vidéo dépasse la taille maximale autorisée.';
    }
    if (text == 'Face detection is only allowed for active attendance sessions') {
      return 'La présence intelligente nécessite une séance en cours.';
    }
    return null;
  }

  static const Map<String, String> _details = {
    'Invalid email or password': 'Email ou mot de passe incorrect.',
    'Account is inactive': 'Ce compte est désactivé. Contactez un administrateur.',
    'Invalid token type': 'Jeton invalide. Veuillez vous reconnecter.',
    'Refresh token has been revoked': 'Votre session a expiré. Veuillez vous reconnecter.',
    'Invalid token subject': 'Votre session a expiré. Veuillez vous reconnecter.',
    'Invalid refresh token': 'Votre session a expiré. Veuillez vous reconnecter.',
    'Token has expired': 'Votre session a expiré. Veuillez vous reconnecter.',
    'Invalid token': 'Jeton invalide. Veuillez vous reconnecter.',
    'Token has been revoked': 'Votre session a été révoquée. Veuillez vous reconnecter.',
    'Not authenticated': 'Authentification requise.',
    'Current password is incorrect': 'Le mot de passe actuel est incorrect.',
    'New password must be different from current password':
        'Le nouveau mot de passe doit être différent de l’ancien.',
    'You are not assigned to this course': 'Vous n’êtes pas assigné à ce module.',
    'You can only access your own data':
        'Vous ne pouvez accéder qu’à vos propres données.',
    'Insufficient role permissions': 'Votre rôle ne permet pas cette action.',
    'You are not enrolled in this course': 'Vous n’êtes pas inscrit à ce module.',
    'Only administrators can assign a professor':
        'Seul un administrateur peut assigner un professeur.',
    'Only administrators can create modules':
        'Seul un administrateur peut créer un module.',
    'Only administrators can modify modules':
        'Seul un administrateur peut modifier un module.',
    'Course not found': 'Module introuvable.',
    'Student not found': 'Étudiant introuvable.',
    'Professor not found': 'Professeur introuvable.',
    'Professor profile not found': 'Profil du professeur introuvable.',
    'User not found': 'Utilisateur introuvable.',
    'Academic group not found': 'Filière introuvable.',
    'Attendance session not found': 'Séance introuvable.',
    'Attendance record not found': 'Enregistrement de présence introuvable.',
    'Justification not found': 'Réclamation introuvable.',
    'Notification not found': 'Notification introuvable.',
    'Enrollment not found': 'Inscription introuvable.',
    'An account with this email already exists': 'Un compte avec cet email existe déjà.',
    'A student with this student number already exists':
        'Un étudiant avec ce numéro existe déjà.',
    'A professor with this employee number already exists':
        'Un professeur avec ce numéro employé existe déjà.',
    'A course with this code already exists': 'Un module avec ce code existe déjà.',
    'An academic group with this name already exists':
        'Une filière avec ce nom existe déjà.',
    'Cannot assign an inactive professor': 'Impossible d’assigner un professeur inactif.',
    'Cannot enroll an inactive student': 'Impossible d’inscrire un étudiant inactif.',
    'Student is already enrolled in this course':
        'Cet étudiant est déjà inscrit à ce module.',
    'All students in a course must belong to the same major/academic group':
        'Tous les étudiants d’un module doivent appartenir à la même filière.',
    'A profile photo is required for students':
        'Une photo de profil est obligatoire pour un étudiant.',
    'A student number is required': 'Le numéro étudiant est requis.',
    'An employee number is required': 'Le numéro employé est requis.',
    'You cannot deactivate your own account':
        'Vous ne pouvez pas désactiver votre propre compte.',
    'You cannot delete your own account':
        'Vous ne pouvez pas supprimer votre propre compte.',
    'A student profile must keep a profile photo':
        'Un profil étudiant doit conserver une photo.',
    'This student has academic history. Deactivate the account instead.':
        'Cet étudiant a un historique académique. Désactivez le compte à la place.',
    'This professor has academic history. Deactivate the account instead.':
        'Ce professeur a un historique académique. Désactivez le compte à la place.',
    'Cannot create a session for an inactive course':
        'Impossible de créer une séance pour un cours inactif.',
    'This session can no longer be started': 'Cette séance ne peut plus être démarrée.',
    'This session has been cancelled': 'Cette séance a été annulée.',
    'Attendance can only be marked in an active session':
        'Les présences ne peuvent être marquées que dans une séance en cours.',
    'Student is not enrolled in this course': 'Cet étudiant n’est pas inscrit à ce cours.',
    'Only records in active sessions can be updated':
        'Seuls les enregistrements d’une séance en cours peuvent être modifiés.',
    'You are not authorized to manage this session':
        'Vous n’êtes pas autorisé à gérer cette séance.',
    'You are not authorized to modify this record':
        'Vous n’êtes pas autorisé à modifier cet enregistrement.',
    'You are not authorized to review this justification':
        'Vous n’êtes pas autorisé à examiner cette réclamation.',
    'This justification has already been reviewed':
        'Cette réclamation a déjà été traitée.',
    'This justification has no document': 'Aucun document n’est joint à cette réclamation.',
    'Document file not found': 'Le document est introuvable sur le serveur.',
    'Only PDF, JPEG and PNG files are allowed':
        'Seuls les fichiers PDF, JPEG et PNG sont autorisés.',
    'This file type is not allowed': 'Ce type de fichier n’est pas autorisé.',
    'Uploaded file is empty': 'Le fichier envoyé est vide.',
    'Uploaded photo is empty': 'La photo envoyée est vide.',
    'Only JPEG, JPG and PNG images are allowed':
        'Seules les images JPEG, JPG et PNG sont autorisées.',
    'AI integration is disabled': 'L’analyse IA est désactivée sur ce serveur.',
    'AI models are not available': 'Les modèles IA ne sont pas disponibles.',
    'Unable to process this video': 'Impossible de traiter cette vidéo.',
    'No usable frames found in the video': 'Aucune image exploitable dans cette vidéo.',
    'Only MP4 videos are accepted': 'Seules les vidéos MP4 sont acceptées.',
    'Video file is empty': 'Le fichier vidéo est vide.',
    'Face detection is not allowed for this session':
        'La présence intelligente n’est pas autorisée pour cette séance.',
    'This session must be active': 'Cette séance doit être en cours.',
    'An attendance record already exists for this student in this session':
        'Un enregistrement de présence existe déjà pour cet étudiant dans cette séance.',
    'Only student and professor accounts can be created':
        'Seuls les comptes étudiant et professeur peuvent être créés.',
    'You are not authorized to access this resource': 'Accès refusé.',
    'Permission denied': 'Accès refusé.',
    'Not found': 'Ressource introuvable.',
    'Internal Server Error': 'Erreur interne du serveur.',
  };

  static String _defaultMessageForStatus(int? status) {
    switch (status) {
      case 400:
        return 'Requête invalide.';
      case 404:
        return 'Ressource introuvable.';
      case 409:
        return 'Conflit de données.';
      case 413:
        return 'Fichier trop volumineux.';
      case 415:
        return 'Type de fichier non supporté.';
      case 503:
        return 'Service indisponible.';
      default:
        return 'Une erreur est survenue.';
    }
  }

  @override
  String toString() => message;
}
