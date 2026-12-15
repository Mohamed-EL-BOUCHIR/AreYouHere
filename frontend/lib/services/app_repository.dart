import 'dart:async';
import 'dart:math';

import '../models/app_notification.dart';
import '../models/assignment.dart';
import '../models/complaint.dart';
import '../models/presence.dart';
import '../models/session.dart';
import '../models/student_photo.dart';
import '../models/user_model.dart';

class AppRepository {
  static final AppRepository _instance = AppRepository._internal();
  factory AppRepository() => _instance;

  AppRepository._internal() {
    _initMockData();
  }

  // --- STATE ---
  AppUser? _currentUser;
  final List<AppUser> _users = [];
  final Map<String, String> _passwords = {};
  static const String _defaultPassword = '123456';
  final List<Assignment> _assignments = [];
  final List<AttendanceSession> _sessions = [];
  final List<Presence> _presences = [];
  final List<Complaint> _complaints = [];
  final List<AppNotification> _notifications = [];
  final List<StudentPhoto> _studentPhotos = [];

  // Stream controller for reactive UI updates
  final StreamController<AppUser?> _authStreamController =
      StreamController<AppUser?>.broadcast();
  Stream<AppUser?> get authStateChanges => _authStreamController.stream;

  AppUser? get currentUser => _currentUser;

  // --- INIT MOCK DATA ---
  void _initMockData() {
    // 1. Initial Users
    final admin = AppUser(
      uid: 'admin-001',
      nom: 'EL BOUCHIR',
      prenom: 'Mohamed (Admin)',
      email: 'admin@uca.ac.ma',
      role: UserRole.ADMIN,
    );

    final prof1 = AppUser(
      uid: 'prof-001',
      nom: 'ALAMI',
      prenom: 'Ahmed',
      email: 'prof.alami@uca.ac.ma',
      role: UserRole.PROF,
    );

    final prof2 = AppUser(
      uid: 'prof-002',
      nom: 'BERRADA',
      prenom: 'Karim',
      email: 'prof.berrada@uca.ac.ma',
      role: UserRole.PROF,
    );

    final stud1 = AppUser(
      uid: 'stud-001',
      nom: 'EL BOUCHIR',
      prenom: 'Mohamed',
      email: 'etudiant.bouchir@uca.ac.ma',
      role: UserRole.ETUDIANT,
    );

    final stud2 = AppUser(
      uid: 'stud-002',
      nom: 'SOUABNI',
      prenom: 'Mohamed',
      email: 'etudiant.souabni@uca.ac.ma',
      role: UserRole.ETUDIANT,
    );

    final stud3 = AppUser(
      uid: 'stud-003',
      nom: 'ZARMOUNI',
      prenom: 'Mohamed',
      email: 'etudiant.zarmouni@uca.ac.ma',
      role: UserRole.ETUDIANT,
    );

    final stud4 = AppUser(
      uid: 'stud-004',
      nom: 'JABRANE',
      prenom: 'Amine',
      email: 'etudiant.jabrane@uca.ac.ma',
      role: UserRole.ETUDIANT,
    );

    final stud5 = AppUser(
      uid: 'stud-005',
      nom: 'TOUMI',
      prenom: 'Sarah',
      email: 'etudiant.toumi@uca.ac.ma',
      role: UserRole.ETUDIANT,
    );

    _users.addAll([admin, prof1, prof2, stud1, stud2, stud3, stud4, stud5]);

    // 2. Initial Assignments (Prof 1 has all students, Prof 2 has stud1, stud2)
    _assignments.addAll([
      Assignment(idAffectation: 'aff-01', uidProf: 'prof-001', uidEtudiant: 'stud-001'),
      Assignment(idAffectation: 'aff-02', uidProf: 'prof-001', uidEtudiant: 'stud-002'),
      Assignment(idAffectation: 'aff-03', uidProf: 'prof-001', uidEtudiant: 'stud-003'),
      Assignment(idAffectation: 'aff-04', uidProf: 'prof-001', uidEtudiant: 'stud-004'),
      Assignment(idAffectation: 'aff-05', uidProf: 'prof-001', uidEtudiant: 'stud-005'),
      Assignment(idAffectation: 'aff-06', uidProf: 'prof-002', uidEtudiant: 'stud-001'),
      Assignment(idAffectation: 'aff-07', uidProf: 'prof-002', uidEtudiant: 'stud-002'),
    ]);

    // 3. Initial Past Session & Presences
    final now = DateTime.now();
    final pastSession = AttendanceSession(
      idSeance: 'seance-001',
      uidProf: 'prof-001',
      profNom: 'Pr. Ahmed ALAMI',
      dateHeureClient: now.subtract(const Duration(days: 2, hours: 3)),
      dateHeureServeur: now.subtract(const Duration(days: 2, hours: 3)),
      statut: SessionStatus.TERMINEE,
      title: 'Programmation Mobile - TP 1',
    );
    _sessions.add(pastSession);

    _presences.addAll([
      Presence(
        idPresence: 'pres-001',
        idSeance: 'seance-001',
        uidEtudiant: 'stud-001',
        etudiantNom: 'EL BOUCHIR',
        etudiantPrenom: 'Mohamed',
        statut: PresenceStatus.PRESENT,
        methode: PresenceMethod.AUTO,
        scoreConfiance: 0.94,
      ),
      Presence(
        idPresence: 'pres-002',
        idSeance: 'seance-001',
        uidEtudiant: 'stud-002',
        etudiantNom: 'SOUABNI',
        etudiantPrenom: 'Mohamed',
        statut: PresenceStatus.PRESENT,
        methode: PresenceMethod.AUTO,
        scoreConfiance: 0.91,
      ),
      Presence(
        idPresence: 'pres-003',
        idSeance: 'seance-001',
        uidEtudiant: 'stud-003',
        etudiantNom: 'ZARMOUNI',
        etudiantPrenom: 'Mohamed',
        statut: PresenceStatus.ABSENT,
        methode: PresenceMethod.AUTO,
        scoreConfiance: 0.0,
      ),
      Presence(
        idPresence: 'pres-004',
        idSeance: 'seance-001',
        uidEtudiant: 'stud-004',
        etudiantNom: 'JABRANE',
        etudiantPrenom: 'Amine',
        statut: PresenceStatus.PRESENT,
        methode: PresenceMethod.MANUEL,
        scoreConfiance: 0.88,
      ),
      Presence(
        idPresence: 'pres-005',
        idSeance: 'seance-001',
        uidEtudiant: 'stud-005',
        etudiantNom: 'TOUMI',
        etudiantPrenom: 'Sarah',
        statut: PresenceStatus.ABSENT,
        methode: PresenceMethod.AUTO,
        scoreConfiance: 0.0,
      ),
    ]);

    // 4. Initial Complaint & Notifications
    _complaints.add(Complaint(
      idReclamation: 'rec-001',
      idPresence: 'pres-003',
      idSeance: 'seance-001',
      uidEtudiant: 'stud-003',
      etudiantNom: 'Mohamed ZARMOUNI',
      profNom: 'Pr. Ahmed ALAMI',
      seanceDate: now.subtract(const Duration(days: 2, hours: 3)),
      motif: "J'étais présent au 2ème rang mais la caméra n'a pas capté mon visage à cause de la luminosité.",
      statut: ComplaintStatus.EN_ATTENTE,
      dateCreation: now.subtract(const Duration(days: 1, hours: 5)),
    ));

    _notifications.addAll([
      AppNotification(
        idNotification: 'notif-001',
        uidUtilisateur: 'stud-003',
        message: 'Vous avez été marqué ABSENT lors de la séance Programmation Mobile - TP 1 (Pr. ALAMI).',
        lue: false,
        dateCreation: now.subtract(const Duration(days: 2, hours: 3)),
        type: 'ABSENCE',
      ),
      AppNotification(
        idNotification: 'notif-002',
        uidUtilisateur: 'stud-005',
        message: 'Vous avez été marqué ABSENT lors de la séance Programmation Mobile - TP 1 (Pr. ALAMI).',
        lue: true,
        dateCreation: now.subtract(const Duration(days: 2, hours: 3)),
        type: 'ABSENCE',
      ),
    ]);

    // Default student photos (mock enrollment)
    for (int i = 1; i <= 5; i++) {
      _studentPhotos.add(StudentPhoto(
        idPhoto: 'photo-001-$i',
        uidEtudiant: 'stud-001',
        storagePath: 'gs://app-bucket/photos/stud-001/face_$i.jpg',
        embedding: List.generate(128, (idx) => (idx + 1) * 0.005),
        createdAt: now.subtract(const Duration(days: 10)),
      ));
    }
  }

  // --- AUTHENTICATION ---
  String _passwordFor(String uid) => _passwords[uid] ?? _defaultPassword;

  Future<AppUser> login(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 400)); // Simulate async auth
    final cleanEmail = email.trim().toLowerCase();
    var isFallbackLogin = false;
    final found = _users.firstWhere(
      (u) => u.email.toLowerCase() == cleanEmail,
      orElse: () {
        // Simple demo quick fallback login by prefix if exact email not typed
        isFallbackLogin = true;
        if (cleanEmail.contains('admin')) return _users[0];
        if (cleanEmail.contains('prof')) return _users[1];
        if (cleanEmail.contains('etudiant') || cleanEmail.contains('stud')) return _users[3];
        throw Exception('Identifiants incorrects. Utilisateur non trouvé.');
      },
    );

    // The demo prefix shortcut stays forgiving, but a real account must use
    // the password that may have been changed from the profile screen.
    if (!isFallbackLogin && password != _passwordFor(found.uid)) {
      throw Exception('Mot de passe incorrect.');
    }

    _currentUser = found;
    _authStreamController.add(_currentUser);
    return found;
  }

  Future<void> changePassword({
    required String uid,
    required String currentPassword,
    required String newPassword,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));

    final user = getUserById(uid);
    if (user == null) {
      throw Exception('Utilisateur introuvable.');
    }
    if (currentPassword != _passwordFor(uid)) {
      throw Exception('Le mot de passe actuel est incorrect.');
    }
    if (newPassword.length < 6) {
      throw Exception('Le nouveau mot de passe doit contenir au moins 6 caractères.');
    }
    if (newPassword == currentPassword) {
      throw Exception('Le nouveau mot de passe doit être différent de l\'ancien.');
    }

    _passwords[uid] = newPassword;
  }

  Future<void> logout() async {
    _currentUser = null;
    _authStreamController.add(null);
  }

  // --- ADMIN API ---
  List<AppUser> getUsers({UserRole? roleFilter, String? searchQuery}) {
    return _users.where((user) {
      if (roleFilter != null && user.role != roleFilter) return false;
      if (searchQuery != null && searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        final matchName = user.nom.toLowerCase().contains(q);
        final matchPrenom = user.prenom.toLowerCase().contains(q);
        final matchEmail = user.email.toLowerCase().contains(q);
        if (!matchName && !matchPrenom && !matchEmail) return false;
      }
      return true;
    }).toList();
  }

  AppUser? getUserById(String uid) {
    try {
      return _users.firstWhere((u) => u.uid == uid);
    } catch (_) {
      return null;
    }
  }

  Future<AppUser> createUser({
    required String nom,
    required String prenom,
    required String email,
    required UserRole role,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final newUid = '${role == UserRole.PROF ? "prof" : role == UserRole.ETUDIANT ? "stud" : "admin"}-${DateTime.now().millisecondsSinceEpoch}';
    final newUser = AppUser(
      uid: newUid,
      nom: nom.toUpperCase(),
      prenom: prenom,
      email: email.trim().toLowerCase(),
      role: role,
    );
    _users.add(newUser);
    return newUser;
  }

  Future<AppUser> updateUser(AppUser updatedUser) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final index = _users.indexWhere((u) => u.uid == updatedUser.uid);
    if (index != -1) {
      _users[index] = updatedUser;
    }
    return updatedUser;
  }

  Future<void> deleteUser(String uid) async {
    await Future.delayed(const Duration(milliseconds: 300));
    _users.removeWhere((u) => u.uid == uid);
    _assignments.removeWhere((a) => a.uidProf == uid || a.uidEtudiant == uid);
    _studentPhotos.removeWhere((p) => p.uidEtudiant == uid);
  }

  // Facial Enrollment
  Future<void> saveStudentEnrollment({
    required String uidEtudiant,
    required List<String> photoPaths,
    required bool consentGiven,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!consentGiven) {
      throw Exception("Le consentement de l'étudiant est requis conformément à la loi 09-08.");
    }
    if (photoPaths.length < 5 || photoPaths.length > 10) {
      throw Exception("Veuillez fournir entre 5 et 10 photographies pour l'enrôlement.");
    }

    // Remove old photos for re-enrollment
    _studentPhotos.removeWhere((p) => p.uidEtudiant == uidEtudiant);

    final rng = Random();
    for (int i = 0; i < photoPaths.length; i++) {
      final photoId = 'photo-${DateTime.now().millisecondsSinceEpoch}-$i';
      // Generate synthetic 128-dimensional embedding vector (FaceNet simulation)
      final dummyEmbedding = List.generate(128, (_) => rng.nextDouble());
      _studentPhotos.add(StudentPhoto(
        idPhoto: photoId,
        uidEtudiant: uidEtudiant,
        storagePath: photoPaths[i],
        embedding: dummyEmbedding,
        createdAt: DateTime.now(),
      ));
    }
  }

  List<StudentPhoto> getStudentPhotos(String uidEtudiant) {
    return _studentPhotos.where((p) => p.uidEtudiant == uidEtudiant).toList();
  }

  // Assignments Management
  List<Assignment> getAssignments() => List.unmodifiable(_assignments);

  List<AppUser> getAssignedStudentsForProf(String uidProf) {
    final assignedStudentUids = _assignments
        .where((a) => a.uidProf == uidProf)
        .map((a) => a.uidEtudiant)
        .toSet();
    return _users
        .where((u) => u.role == UserRole.ETUDIANT && assignedStudentUids.contains(u.uid))
        .toList();
  }

  Future<void> updateProfAssignments(String uidProf, List<String> selectedStudentUids) async {
    await Future.delayed(const Duration(milliseconds: 400));
    _assignments.removeWhere((a) => a.uidProf == uidProf);
    for (final uidEtudiant in selectedStudentUids) {
      _assignments.add(Assignment(
        idAffectation: 'aff-${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(1000)}',
        uidProf: uidProf,
        uidEtudiant: uidEtudiant,
      ));
    }
  }

  // --- PROFESSOR API ---

  /// Start session using local device clock & initialize ALL assigned students as ABSENT
  Future<AttendanceSession> startSession(String uidProf, {String? title}) async {
    await Future.delayed(const Duration(milliseconds: 400));

    // Check if there's already an active session
    final existingActiveIndex = _sessions.indexWhere((s) => s.uidProf == uidProf && s.statut == SessionStatus.EN_COURS);
    if (existingActiveIndex != -1) {
      return _sessions[existingActiveIndex];
    }

    final profUser = getUserById(uidProf);
    final profName = profUser != null ? 'Pr. ${profUser.prenom} ${profUser.nom}' : 'Professeur';
    final now = DateTime.now();

    final newSession = AttendanceSession(
      idSeance: 'seance-${now.millisecondsSinceEpoch}',
      uidProf: uidProf,
      profNom: profName,
      dateHeureClient: now,
      dateHeureServeur: now,
      statut: SessionStatus.EN_COURS,
      title: title ?? 'Séance du ${now.day}/${now.month}/${now.year} à ${now.hour}h${now.minute.toString().padLeft(2, '0')}',
    );

    _sessions.insert(0, newSession);

    // Initialize presences for ALL assigned students to ABSENT
    final assignedStudents = getAssignedStudentsForProf(uidProf);
    for (final student in assignedStudents) {
      _presences.add(Presence(
        idPresence: 'pres-${now.millisecondsSinceEpoch}-${student.uid}',
        idSeance: newSession.idSeance,
        uidEtudiant: student.uid,
        etudiantNom: student.nom,
        etudiantPrenom: student.prenom,
        statut: PresenceStatus.ABSENT,
        methode: PresenceMethod.AUTO,
        scoreConfiance: 0.0,
      ));
    }

    return newSession;
  }

  AttendanceSession? getActiveSessionForProf(String uidProf) {
    try {
      return _sessions.firstWhere((s) => s.uidProf == uidProf && s.statut == SessionStatus.EN_COURS);
    } catch (_) {
      return null;
    }
  }

  List<AttendanceSession> getSessionsForProf(String uidProf) {
    return _sessions.where((s) => s.uidProf == uidProf).toList();
  }

  List<Presence> getPresencesForSession(String idSeance) {
    return _presences.where((p) => p.idSeance == idSeance).toList();
  }

  /// Process simulated face recognition scan for camera feed
  Future<List<Presence>> processCameraScan(String idSeance) async {
    await Future.delayed(const Duration(milliseconds: 800));

    final sessionPresences = _presences.where((p) => p.idSeance == idSeance).toList();
    final rng = Random();

    // Randomly select 1 to 3 students from the session to detect
    final absentsOrPending = sessionPresences.where((p) => p.statut != PresenceStatus.PRESENT).toList();
    if (absentsOrPending.isNotEmpty) {
      absentsOrPending.shuffle();
      final toRecognizeCount = min(absentsOrPending.length, rng.nextInt(2) + 1);

      for (int i = 0; i < toRecognizeCount; i++) {
        final item = absentsOrPending[i];
        final index = _presences.indexWhere((p) => p.idPresence == item.idPresence);
        if (index != -1) {
          final isAmbiguous = rng.nextBool() && i == 0;
          final confidenceScore = isAmbiguous ? (0.55 + rng.nextDouble() * 0.15) : (0.85 + rng.nextDouble() * 0.14);

          _presences[index] = _presences[index].copyWith(
            statut: isAmbiguous ? PresenceStatus.A_VERIFIER : PresenceStatus.PRESENT,
            methode: PresenceMethod.AUTO,
            scoreConfiance: double.parse(confidenceScore.toStringAsFixed(2)),
          );
        }
      }
    }

    return getPresencesForSession(idSeance);
  }

  /// Saisie manuelle override by Professor
  Future<Presence> updatePresenceStatus(String idPresence, PresenceStatus newStatus) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final index = _presences.indexWhere((p) => p.idPresence == idPresence);
    if (index == -1) throw Exception("Présence introuvable.");

    final updated = _presences[index].copyWith(
      statut: newStatus,
      methode: PresenceMethod.MANUEL,
      scoreConfiance: 1.0,
    );
    _presences[index] = updated;
    return updated;
  }

  /// Close session & trigger automated FCM notifications for ABSENT students
  Future<AttendanceSession> closeSession(String idSeance) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final index = _sessions.indexWhere((s) => s.idSeance == idSeance);
    if (index == -1) throw Exception("Séance introuvable.");

    final closedSession = _sessions[index].copyWith(statut: SessionStatus.TERMINEE);
    _sessions[index] = closedSession;

    // Send notifications to all students remaining ABSENT
    final sessionPresences = _presences.where((p) => p.idSeance == idSeance && p.statut == PresenceStatus.ABSENT).toList();
    for (final p in sessionPresences) {
      final notifId = 'notif-${DateTime.now().millisecondsSinceEpoch}-${p.uidEtudiant}';
      _notifications.insert(
        0,
        AppNotification(
          idNotification: notifId,
          uidUtilisateur: p.uidEtudiant,
          message: 'Vous avez été marqué ABSENT lors de la séance "${closedSession.title}" de ${closedSession.profNom}.',
          lue: false,
          dateCreation: DateTime.now(),
          type: 'ABSENCE',
        ),
      );
    }

    return closedSession;
  }

  // Complaints Processing for Professor
  List<Complaint> getComplaintsForProf(String uidProf) {
    final profSessionIds = _sessions.where((s) => s.uidProf == uidProf).map((s) => s.idSeance).toSet();
    return _complaints.where((c) => profSessionIds.contains(c.idSeance)).toList();
  }

  Future<Complaint> resolveComplaint({
    required String idReclamation,
    required bool accept,
    String? reponseProf,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final index = _complaints.indexWhere((c) => c.idReclamation == idReclamation);
    if (index == -1) throw Exception("Réclamation non trouvée.");

    final oldComplaint = _complaints[index];
    final newStatus = accept ? ComplaintStatus.ACCEPTEE : ComplaintStatus.REFUSEE;

    final updatedComplaint = oldComplaint.copyWith(
      statut: newStatus,
      reponseProf: reponseProf,
    );
    _complaints[index] = updatedComplaint;

    // If accepted, set presence status to PRESENT with method MANUEL
    if (accept) {
      final pIndex = _presences.indexWhere((p) => p.idPresence == oldComplaint.idPresence);
      if (pIndex != -1) {
        _presences[pIndex] = _presences[pIndex].copyWith(
          statut: PresenceStatus.PRESENT,
          methode: PresenceMethod.MANUEL,
          scoreConfiance: 1.0,
        );
      }
    }

    // Send notification to student
    final message = accept
        ? 'Votre réclamation pour la séance a été ACCEPTÉE par l\'enseignant. Votre présence a été mise à jour.'
        : 'Votre réclamation pour la séance a été REFUSÉE par l\'enseignant.${reponseProf != null && reponseProf.isNotEmpty ? " Motif: $reponseProf" : ""}';

    _notifications.insert(
      0,
      AppNotification(
        idNotification: 'notif-${DateTime.now().millisecondsSinceEpoch}',
        uidUtilisateur: oldComplaint.uidEtudiant,
        message: message,
        lue: false,
        dateCreation: DateTime.now(),
        type: accept ? 'RECLAMATION_ACCEPTED' : 'RECLAMATION_REFUSED',
      ),
    );

    return updatedComplaint;
  }

  // --- STUDENT API ---
  List<Presence> getStudentAbsences(String uidEtudiant) {
    return _presences
        .where((p) => p.uidEtudiant == uidEtudiant && p.statut == PresenceStatus.ABSENT)
        .toList();
  }

  List<Map<String, dynamic>> getStudentPresencesWithSession(String uidEtudiant, {String? uidProfFilter}) {
    final list = <Map<String, dynamic>>[];
    final studentPresences = _presences.where((p) => p.uidEtudiant == uidEtudiant);

    for (final p in studentPresences) {
      final session = _sessions.firstWhere(
        (s) => s.idSeance == p.idSeance,
        orElse: () => AttendanceSession(
          idSeance: p.idSeance,
          uidProf: '',
          dateHeureClient: DateTime.now(),
          dateHeureServeur: DateTime.now(),
          statut: SessionStatus.TERMINEE,
        ),
      );

      if (uidProfFilter != null && uidProfFilter.isNotEmpty && session.uidProf != uidProfFilter) {
        continue;
      }

      // Check if complaint exists
      Complaint? complaint;
      try {
        complaint = _complaints.firstWhere((c) => c.idPresence == p.idPresence);
      } catch (_) {
        complaint = null;
      }

      list.add({
        'presence': p,
        'session': session,
        'complaint': complaint,
      });
    }

    // Sort by latest session date
    list.sort((a, b) {
      final sA = a['session'] as AttendanceSession;
      final sB = b['session'] as AttendanceSession;
      return sB.dateHeureClient.compareTo(sA.dateHeureClient);
    });

    return list;
  }

  Future<Complaint> submitComplaint({
    required String idPresence,
    required String motif,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));

    final presence = _presences.firstWhere(
      (p) => p.idPresence == idPresence,
      orElse: () => throw Exception("Fiche de présence non trouvée."),
    );

    // Rule 2.3.3: Une seule réclamation "en attente" est possible par absence.
    final existingPending = _complaints.any((c) => c.idPresence == idPresence && c.statut == ComplaintStatus.EN_ATTENTE);
    if (existingPending) {
      throw Exception("Une réclamation est déjà en attente pour cette absence.");
    }

    final session = _sessions.firstWhere((s) => s.idSeance == presence.idSeance);
    final etudiant = getUserById(presence.uidEtudiant);

    final newComplaint = Complaint(
      idReclamation: 'rec-${DateTime.now().millisecondsSinceEpoch}',
      idPresence: idPresence,
      idSeance: presence.idSeance,
      uidEtudiant: presence.uidEtudiant,
      etudiantNom: etudiant != null ? etudiant.fullName : presence.studentFullName,
      profNom: session.profNom ?? 'Enseignant',
      seanceDate: session.dateHeureClient,
      motif: motif.trim(),
      statut: ComplaintStatus.EN_ATTENTE,
      dateCreation: DateTime.now(),
    );

    _complaints.insert(0, newComplaint);
    return newComplaint;
  }

  List<AppNotification> getNotificationsForUser(String uidUtilisateur) {
    return _notifications.where((n) => n.uidUtilisateur == uidUtilisateur).toList();
  }

  Future<void> markNotificationAsRead(String idNotification) async {
    final index = _notifications.indexWhere((n) => n.idNotification == idNotification);
    if (index != -1) {
      _notifications[index] = _notifications[index].copyWith(lue: true);
    }
  }

  Future<void> markAllNotificationsAsRead(String uidUtilisateur) async {
    for (int i = 0; i < _notifications.length; i++) {
      if (_notifications[i].uidUtilisateur == uidUtilisateur) {
        _notifications[i] = _notifications[i].copyWith(lue: true);
      }
    }
  }
}
