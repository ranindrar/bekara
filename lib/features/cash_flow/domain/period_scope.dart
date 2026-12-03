/// Cakupan periode: keluarga (bersama) atau pribadi.
enum PeriodScope {
  household,
  personal;

  String get label => this == household ? 'Keluarga' : 'Pribadi';

  /// Nilai `type` periode di server.
  String get type => this == household ? 'HOUSEHOLD' : 'PERSONAL';
}
