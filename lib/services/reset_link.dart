/// App link that opens the set-password view.
const resetPasswordScheme = 'simrs';
const resetPasswordHost = 'reset-password';

String? resetTokenFromUri(Uri uri) {
  if (uri.scheme != resetPasswordScheme || uri.host != resetPasswordHost) {
    return null;
  }
  final token = uri.queryParameters['token']?.trim() ?? '';
  if (token.isEmpty) {
    return null;
  }
  return token;
}
