const minPasswordLength = 8;

/// Checks a new password before it is sent; same 8-character rule as signup.
/// Returns an Indonesian message, or null when the input is fine.
String? validateNewPassword(
  String password,
  String repeat, {
  String? current,
}) {
  if (password.length < minPasswordLength) {
    return 'Kata sandi minimal $minPasswordLength karakter';
  }
  if (password != repeat) return 'Ulangi kata sandi baru belum sama';
  if (current != null && password == current) {
    return 'Kata sandi baru harus berbeda';
  }
  return null;
}
