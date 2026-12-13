import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/features/auth/data/models/auth_user_model.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';

void main() {
  test('legacy Blocked profiles deserialize as Suspended', () {
    final profile = AuthUserModel.fromJson({
      'id': 'student-1',
      'username': 'student01',
      'fullName': 'Student One',
      'role': 'Student',
      'status': 'Blocked',
      'school': 'MAU Community School',
      'mustChangePassword': false,
    });

    expect(profile.status, AccountStatus.suspended);
  });
}
