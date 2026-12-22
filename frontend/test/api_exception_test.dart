import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:are_you_here/core/network/api_exception.dart';

DioException _badResponse(int status, dynamic data) {
  final options = RequestOptions(path: '/test');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: status, data: data),
  );
}

void main() {
  group('ApiException', () {
    test('translates known backend detail', () {
      final error = ApiException.fromDio(
        _badResponse(401, {'detail': 'Invalid email or password'}),
      );
      expect(error.message, 'Email ou mot de passe incorrect.');
      expect(error.isUnauthorized, isTrue);
    });

    test('translates Pydantic validation messages', () {
      final error = ApiException.fromDio(
        _badResponse(422, {
          'detail': [
            {'msg': 'Field required'},
            {'msg': 'String should have at least 8 characters'},
          ],
        }),
      );
      expect(error.type, ApiErrorType.validation);
      expect(error.message, contains('Un champ obligatoire est manquant.'));
      expect(error.message, contains('au moins 8 caractères'));
    });

    test('keeps French detail and hides unknown English detail', () {
      final french = ApiException.fromDio(
        _badResponse(400, {'detail': 'Le cours est introuvable.'}),
      );
      expect(french.message, 'Le cours est introuvable.');

      final english = ApiException.fromDio(
        _badResponse(400, {'detail': 'Some unexpected English failure'}),
      );
      expect(english.message, 'Requête invalide.');
    });

    test('maps file size errors', () {
      final error = ApiException.fromDio(
        _badResponse(413, {'detail': 'File exceeds the maximum size of 5242880 bytes'}),
      );
      expect(error.message, 'Le fichier dépasse la taille maximale autorisée.');
    });
  });
}
