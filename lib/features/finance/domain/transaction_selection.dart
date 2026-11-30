class TransactionSelection {
  const TransactionSelection._();

  static List<Map<String, dynamic>> transactionWallets(
    List<Map<String, dynamic>> wallets,
    String userId,
  ) => wallets
      .where(
        (wallet) =>
            wallet['active'] == true &&
            (wallet['ownerId'] == userId || wallet['isShared'] == true),
      )
      .toList();

  static List<Map<String, dynamic>> transferSources(
    List<Map<String, dynamic>> wallets,
    String userId,
  ) => wallets
      .where(
        (wallet) => wallet['active'] == true && wallet['ownerId'] == userId,
      )
      .toList();

  /// Tujuan transfer: semua dompet aktif household selain sumber, termasuk
  /// dompet pribadi pasangan. Dompet kredit tidak ada di `list_wallets`.
  static List<Map<String, dynamic>> transferDestinations(
    List<Map<String, dynamic>> wallets,
    String userId,
    String? sourceWalletId,
  ) => wallets
      .where(
        (wallet) => wallet['active'] == true && wallet['id'] != sourceWalletId,
      )
      .toList();

  /// Tujuan transfer dikelompokkan: "Dompetku" (milik sendiri atau dipakai
  /// berdua) dan "Dompet pasangan" (dompet pribadi anggota lain).
  static ({List<Map<String, dynamic>> mine, List<Map<String, dynamic>> partner})
  transferDestinationGroups(
    List<Map<String, dynamic>> wallets,
    String userId,
    String? sourceWalletId,
  ) {
    final all = transferDestinations(wallets, userId, sourceWalletId);
    bool isPartner(Map<String, dynamic> wallet) =>
        wallet['ownerId'] != userId && wallet['isShared'] != true;
    return (
      mine: all.where((wallet) => !isPartner(wallet)).toList(),
      partner: all.where(isPartner).toList(),
    );
  }

  static List<Map<String, dynamic>> categories(
    List<Map<String, dynamic>> categories,
    String kind,
    String scope,
  ) => categories
      .where(
        (category) =>
            category['active'] == true &&
            category['direction'] == kind &&
            (scope == 'PRIVATE' || category['scope'] == 'HOUSEHOLD'),
      )
      .toList();

  static String? firstId(List<Map<String, dynamic>> items) =>
      items.isEmpty ? null : items.first['id'] as String;
}
