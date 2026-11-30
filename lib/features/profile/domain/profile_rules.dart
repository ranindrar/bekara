const minDisplayNameLength = 2;
const maxDisplayNameLength = 80;

/// Same bounds as the `update_my_profile` RPC (after trimming).
String? validateDisplayName(String name) {
  final length = name.trim().length;
  if (length < minDisplayNameLength) {
    return 'Nama minimal $minDisplayNameLength karakter';
  }
  if (length > maxDisplayNameLength) {
    return 'Nama maksimal $maxDisplayNameLength karakter';
  }
  return null;
}

/// Up to two initials from the first two words; '?' for an empty name.
String initialsOf(String name) {
  final initials = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word[0])
      .join()
      .toUpperCase();
  return initials.isEmpty ? '?' : initials;
}
