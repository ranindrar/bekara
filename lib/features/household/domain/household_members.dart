/// Who is in the household, who is still invited, and whether the signed-in
/// user may leave it (`list_household_members`).
class HouseholdMembers {
  const HouseholdMembers({
    required this.members,
    required this.invitations,
    required this.canLeave,
  });

  factory HouseholdMembers.fromJson(Map<String, dynamic> json) =>
      HouseholdMembers(
        members: [
          for (final row in json['members'] as List? ?? const [])
            HouseholdMember.fromJson(Map<String, dynamic>.from(row as Map)),
        ],
        invitations: [
          for (final row in json['invitations'] as List? ?? const [])
            PendingInvitation.fromJson(Map<String, dynamic>.from(row as Map)),
        ],
        canLeave: json['canLeave'] as bool? ?? false,
      );

  final List<HouseholdMember> members;
  final List<PendingInvitation> invitations;

  /// True when the household has no transactions yet and leaving would not
  /// strand a partner (the server enforces the same rule).
  final bool canLeave;
}

class HouseholdMember {
  const HouseholdMember({
    required this.userId,
    required this.displayName,
    required this.email,
    required this.role,
    required this.joinedAt,
    required this.isMe,
  });

  factory HouseholdMember.fromJson(Map<String, dynamic> json) =>
      HouseholdMember(
        userId: json['userId'] as String,
        displayName: json['displayName'] as String? ?? '',
        email: json['email'] as String? ?? '',
        role: json['role'] as String? ?? 'MEMBER',
        joinedAt: DateTime.tryParse(json['joinedAt'] as String? ?? ''),
        isMe: json['isMe'] as bool? ?? false,
      );

  final String userId;
  final String displayName;
  final String email;
  final String role;
  final DateTime? joinedAt;
  final bool isMe;

  bool get isOwner => role == 'OWNER';
  String get roleLabel => isOwner ? 'Pemilik' : 'Anggota';
}

class PendingInvitation {
  const PendingInvitation({required this.email, required this.expiresAt});

  factory PendingInvitation.fromJson(Map<String, dynamic> json) =>
      PendingInvitation(
        email: json['email'] as String? ?? '',
        expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? ''),
      );

  final String email;
  final DateTime? expiresAt;
}
