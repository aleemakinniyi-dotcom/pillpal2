class ErrorHelper {
  static String friendly(dynamic error) {
    final msg = error.toString().toLowerCase();

    if (msg.contains('invalid login credentials') || msg.contains('invalid_credentials')) {
      return 'Incorrect email or password. Please try again.';
    }
    if (msg.contains('email already registered') || msg.contains('user already registered')) {
      return 'An account with this email already exists.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Please verify your email before signing in.';
    }
    if (msg.contains('network') || msg.contains('socket') || msg.contains('failed host lookup')) {
      return 'No internet connection. Please check your network and try again.';
    }
    if (msg.contains('too many requests') || msg.contains('rate limit')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (msg.contains('weak password') || msg.contains('password should be')) {
      return 'Password is too weak. Use at least 8 characters with a mix of letters and numbers.';
    }
    if (msg.contains('error sending confirmation email') ||
        msg.contains('error sending recovery email') ||
        msg.contains('error sending email')) {
      return 'We could not send the email. Please try again shortly, or contact support if it keeps happening.';
    }
    if (msg.contains('timeout') || msg.contains('timed out')) {
      return 'The request timed out. Please try again.';
    }
    if (msg.contains('permission') || msg.contains('unauthorized') || msg.contains('not authorized')) {
      return 'You don\'t have permission to do that.';
    }
    if (msg.contains('not found') || msg.contains('no rows')) {
      return 'The requested data could not be found.';
    }
    if (msg.contains('already connected') ||
        msg.contains('already pending')) {
      // Our own guard messages are already user-facing
      return error.toString().replaceFirst('Exception: ', '');
    }
    if (msg.contains('user_profiles_username_key') ||
        (msg.contains('username') && msg.contains('duplicate'))) {
      return 'That username is already taken. Please choose another.';
    }
    if (msg.contains('duplicate') || msg.contains('unique') || msg.contains('already exists')) {
      return 'This record already exists.';
    }
    if (msg.contains('storage') || msg.contains('disk')) {
      return 'Storage error. Please check your device storage and try again.';
    }

    return 'Something went wrong. Please try again.';
  }
}
