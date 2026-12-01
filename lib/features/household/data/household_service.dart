import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/household_context.dart';
import '../domain/household_members.dart';

class HouseholdService {
  HouseholdService(this.client);

  final SupabaseClient client;

  Future<HouseholdContext> getMyContext() async {
    final result = await client.rpc('get_my_context');
    return HouseholdContext.fromJson(Map<String, dynamic>.from(result as Map));
  }

  Future<void> createHousehold(String name, int reportingStartDay) async {
    await client.rpc(
      'create_household',
      params: {
        'payload': {
          'name': name.trim(),
          'reportingStartDay': reportingStartDay,
        },
      },
    );
  }

  Future<void> acceptInvitation(String token) async {
    await client.rpc(
      'accept_invitation',
      params: {'invitation_token': token.trim()},
    );
  }

  Future<Map<String, dynamic>> createInvitation(String email) async {
    final result = await client.rpc(
      'create_invitation',
      params: {'invitee_email': email.trim()},
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> updateMyProfile(String displayName) async {
    await client.rpc(
      'update_my_profile',
      params: {'display_name': displayName.trim()},
    );
  }

  Future<HouseholdMembers> listMembers() async {
    final result = await client.rpc('list_household_members');
    return HouseholdMembers.fromJson(Map<String, dynamic>.from(result as Map));
  }

  /// Leaves a household that has no transactions yet. The server refuses
  /// with `VALIDATION_ERROR: household not empty` otherwise.
  Future<void> leaveHousehold() async {
    await client.rpc('leave_household');
  }

  /// Any active member may change it; applies from the next period.
  Future<void> setHouseholdPeriodStartDay(int day) async {
    await client.rpc(
      'set_household_period_start_day',
      params: {'requested_day': day},
    );
  }
}
