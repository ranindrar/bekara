import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/database/local_data_owner.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/finance/data/description_hint_store.dart';
import 'package:bekara/features/finance/data/finance_service.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedIn extends CurrentUserIdNotifier {
  @override
  String? build() => 'a';
}

class _FlakyFinance implements FinanceService {
  int fetches = 0;
  bool offline = true;

  @override
  Future<List<Map<String, dynamic>>> descriptionHints() async {
    fetches++;
    if (offline) throw Exception('offline');
    return [
      {
        'description': 'Indomaret',
        'kind': 'EXPENSE',
        'categoryId': 'c1',
        'walletId': 'w1',
        'scope': 'HOUSEHOLD',
        'privacy': 'HOUSEHOLD_VISIBLE',
        'useCount': 2,
        'lastUsed': '2026-11-20',
      },
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a failed seed is retried when finance data refreshes', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = DescriptionHintStore(database);
    final finance = _FlakyFinance();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith(_SignedIn.new),
        localDataOwnerProvider.overrideWith((ref) async {}),
        financeServiceProvider.overrideWithValue(finance),
        descriptionHintStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      descriptionHintSeedProvider,
      (_, _) {},
    );
    addTearDown(subscription.close);

    await container.read(descriptionHintSeedProvider.future);
    expect(finance.fetches, 1);
    expect(await store.forOwner('a'), isEmpty);

    finance.offline = false;
    container.read(financeRefreshProvider.notifier).state++;
    await container.read(descriptionHintSeedProvider.future);

    expect(finance.fetches, 2);
    expect(await store.forOwner('a'), hasLength(1));
  });
}
