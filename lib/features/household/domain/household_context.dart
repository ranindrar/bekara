class HouseholdContext {
  const HouseholdContext({
    required this.displayName,
    this.householdId,
    this.householdName,
    this.role,
    this.reportingStartDay,
    this.periodStartDayChangedBy,
    this.periodStartDayChangedAt,
  });

  factory HouseholdContext.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] as Map<String, dynamic>? ?? const {};
    final household = json['household'] as Map<String, dynamic>?;
    final membership = json['membership'] as Map<String, dynamic>?;
    final change = household?['periodStartDayChange'] as Map<String, dynamic>?;
    return HouseholdContext(
      displayName: profile['displayName'] as String? ?? '',
      householdId: household?['id'] as String?,
      householdName: household?['name'] as String?,
      role: membership?['role'] as String?,
      reportingStartDay: (household?['reportingStartDay'] as num?)?.toInt(),
      periodStartDayChangedBy: change?['byName'] as String?,
      periodStartDayChangedAt: DateTime.tryParse(
        change?['at'] as String? ?? '',
      ),
    );
  }

  final String displayName;
  final String? householdId;
  final String? householdName;
  final String? role;

  /// Household period start day (1–31).
  final int? reportingStartDay;

  /// Who last changed [reportingStartDay] and when; null if never changed
  /// since the household was created.
  final String? periodStartDayChangedBy;
  final DateTime? periodStartDayChangedAt;

  bool get hasHousehold => householdId != null;
  bool get isOwner => role == 'OWNER';
  String get roleLabel => isOwner ? 'Pemilik' : 'Anggota';
}
