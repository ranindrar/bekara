import 'package:bekara/features/household/domain/household_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('context without membership requires onboarding', () {
    final context = HouseholdContext.fromJson({
      'profile': {'displayName': 'Rani'},
      'membership': null,
      'household': null,
    });

    expect(context.displayName, 'Rani');
    expect(context.hasHousehold, isFalse);
    expect(context.isOwner, isFalse);
  });

  test('owner household context is parsed', () {
    final context = HouseholdContext.fromJson({
      'profile': {'displayName': 'Rani'},
      'membership': {'role': 'OWNER'},
      'household': {'id': 'household-1', 'name': 'Keluarga Rani'},
    });

    expect(context.householdName, 'Keluarga Rani');
    expect(context.hasHousehold, isTrue);
    expect(context.isOwner, isTrue);
  });

  test('parses reportingStartDay and change info', () {
    final context = HouseholdContext.fromJson({
      'profile': {'displayName': 'Asqa'},
      'membership': {'role': 'MEMBER'},
      'household': {
        'id': 'household-1',
        'name': 'Keluarga Zayyan',
        'reportingStartDay': 25,
        'periodStartDayChange': {
          'byName': 'Randy',
          'at': '2026-12-01T03:04:05.123456+00:00',
        },
      },
    });

    expect(context.reportingStartDay, 25);
    expect(context.periodStartDayChangedBy, 'Randy');
    expect(
      context.periodStartDayChangedAt,
      DateTime.parse('2026-12-01T03:04:05.123456+00:00'),
    );
    expect(context.roleLabel, 'Anggota');
  });

  test('missing change info is null', () {
    final context = HouseholdContext.fromJson({
      'profile': {'displayName': 'Randy'},
      'membership': {'role': 'OWNER'},
      'household': {
        'id': 'household-1',
        'reportingStartDay': 1,
        'periodStartDayChange': null,
      },
    });
    expect(context.periodStartDayChangedBy, isNull);
    expect(context.periodStartDayChangedAt, isNull);
    expect(context.roleLabel, 'Pemilik');
  });
}
