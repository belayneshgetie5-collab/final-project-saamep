import '../../domain/entities/auth_user_entity.dart';

extension UserRolePresentation on UserRole {
  String get label => switch (this) {
        UserRole.student => 'Student',
        UserRole.teacher => 'Teacher',
        UserRole.parent => 'Parent',
        UserRole.admin => 'System Admin',
      };

  String get routeName => switch (this) {
        UserRole.student => '/dashboard/student',
        UserRole.teacher => '/dashboard/teacher',
        UserRole.parent => '/dashboard/parent',
        UserRole.admin => '/dashboard/admin',
      };
}
