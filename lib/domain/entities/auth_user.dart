/// Authentication user roles within a household.
///
/// [owner]  — Created the household; has full administrative access.
/// [member] — Invited member with restricted privileges.
enum UserRole { owner, member }

/// Immutable authenticated user identity returned by [AuthRepository].
///
/// This entity carries only authentication and display information. It has
/// no coupling to [Household], [Worker], or any SQLite record. Auth state
/// is a pure overlay — signing in or out never mutates local financial data.
class AuthUser {
  /// The unique identifier assigned by the authentication provider (e.g.,
  /// Firebase Auth UID). Guaranteed non-empty.
  final String uid;

  /// The authenticated email address, if known.
  final String? email;

  /// A human-readable display name from the provider, if available.
  final String? displayName;

  /// The role of this user within the household.
  final UserRole role;

  const AuthUser({
    required this.uid,
    this.email,
    this.displayName,
    required this.role,
  });

  AuthUser copyWith({
    String? uid,
    String? email,
    String? displayName,
    UserRole? role,
  }) {
    return AuthUser(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AuthUser &&
          other.uid == uid &&
          other.email == email &&
          other.displayName == displayName &&
          other.role == role);

  @override
  int get hashCode => Object.hash(uid, email, displayName, role);

  @override
  String toString() =>
      'AuthUser(uid: $uid, email: $email, displayName: $displayName, role: $role)';
}
