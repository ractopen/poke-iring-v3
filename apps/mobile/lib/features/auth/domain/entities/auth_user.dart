class AuthUser {
  final String id;
  final String email;
  final String displayName;
  final String photoUrl;
  final bool emailVerified;
  final bool isAdmin;

  const AuthUser({
    required this.id,
    required this.email,
    this.displayName = '',
    this.photoUrl = '',
    this.emailVerified = false,
    this.isAdmin = false,
  });

  bool get isEmpty => id.isEmpty;
  bool get isNotEmpty => id.isNotEmpty;

  /// Strictly preserves normal explorer permissions for personal accounts
  /// such as `ractenopen@gmail.com` inside the mobile app.
  bool get isAdminRole {
    final normalized = email.trim().toLowerCase();
    return isAdmin ||
        normalized.endsWith('@iring.ph') ||
        normalized == 'admin@pokeiring.app';
  }

  static const empty = AuthUser(id: '', email: '');
}
