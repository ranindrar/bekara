import 'package:bekara/features/notifications/domain/notification_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  late tz.Location jakarta;

  setUpAll(() {
    tzdata.initializeTimeZones();
    jakarta = tz.getLocation('Asia/Jakarta');
  });

  // Senin 1 Des 2026, 10:00 WIB.
  tz.TZDateTime now() => tz.TZDateTime(jakarta, 2026, 12, 1, 10);

  const allOn = NotificationPrefs();
  const allOff = NotificationPrefs(
    creditBills: false,
    recurringBills: false,
    dailyReminder: false,
  );

  CreditBillDue bill(
    String id,
    DateTime due, {
    String status = 'OPEN',
    num outstanding = 1250000,
    String account = 'BCA Everyday',
  }) => CreditBillDue(
    billId: id,
    accountName: account,
    dueDate: due,
    outstanding: outstanding,
    status: status,
  );

  RecurringDue occurrence(
    String id,
    DateTime due, {
    String status = 'PENDING',
    String name = 'Listrik',
    num amount = 350000,
  }) => RecurringDue(
    occurrenceId: id,
    name: name,
    dueDate: due,
    estimatedAmount: amount,
    status: status,
  );

  List<PlannedNotification> build({
    NotificationPrefs prefs = allOn,
    List<CreditBillDue> bills = const [],
    List<RecurringDue> occurrences = const [],
    bool recordedToday = false,
    tz.TZDateTime? at,
  }) => buildSchedule(
    now: at ?? now(),
    prefs: prefs,
    bills: bills,
    occurrences: occurrences,
    recordedToday: recordedToday,
  );

  group('tagihan kredit', () {
    test('H-1 jam 08:00 WIB dengan teks desain', () {
      final items = build(
        prefs: allOn.copyWith(dailyReminder: false),
        bills: [bill('b1', DateTime(2026, 12, 10))],
      );
      expect(items, hasLength(1));
      final item = items.single;
      expect(item.at, tz.TZDateTime(jakarta, 2026, 12, 9, 8));
      expect(
        item.title,
        'Tagihan BCA Everyday jatuh tempo besok · Rp 1.250.000',
      );
      expect(item.target, NotificationTarget.credit);
      expect(item.id, stableNotificationId('credit:b1'));
    });

    test('tagihan lunas, batal, atau sisa 0 tidak dijadwalkan', () {
      final items = build(
        prefs: allOn.copyWith(dailyReminder: false),
        bills: [
          bill('paid', DateTime(2026, 12, 10), status: 'PAID'),
          bill('cancel', DateTime(2026, 12, 10), status: 'CANCELLED'),
          bill('zero', DateTime(2026, 12, 10), outstanding: 0),
          bill('partial', DateTime(2026, 12, 10), status: 'PARTIALLY_PAID'),
          bill('overdue', DateTime(2026, 12, 12), status: 'OVERDUE'),
        ],
      );
      expect(items.map((i) => i.id), [
        stableNotificationId('credit:partial'),
        stableNotificationId('credit:overdue'),
      ]);
    });

    test('H-1 yang sudah lewat tidak dijadwalkan', () {
      final items = build(
        prefs: allOn.copyWith(dailyReminder: false),
        bills: [
          // H-1 = hari ini 08:00, sudah lewat (sekarang 10:00).
          bill('today', DateTime(2026, 12, 2)),
          // Jatuh tempo hari ini: H-1 kemarin.
          bill('due-today', DateTime(2026, 12, 1)),
        ],
      );
      expect(items, isEmpty);
    });

    test('H-1 hari ini sebelum jam 08:00 masih dijadwalkan', () {
      final items = build(
        at: tz.TZDateTime(jakarta, 2026, 12, 1, 7, 30),
        prefs: allOn.copyWith(dailyReminder: false),
        bills: [bill('b', DateTime(2026, 12, 2))],
      );
      expect(items.single.at, tz.TZDateTime(jakarta, 2026, 12, 1, 8));
    });

    test('di luar 30 hari ke depan tidak dijadwalkan', () {
      final items = build(
        prefs: allOn.copyWith(dailyReminder: false),
        bills: [
          bill('in', DateTime(2026, 12, 31)), // H-1 30 Des
          bill('out', DateTime(2027, 1, 2)), // H-1 1 Jan, > 31 Des 10:00
        ],
      );
      expect(items.map((i) => i.id), [stableNotificationId('credit:in')]);
    });

    test('sakelar mati tidak menjadwalkan', () {
      final items = build(
        prefs: allOn.copyWith(creditBills: false, dailyReminder: false),
        bills: [bill('b1', DateTime(2026, 12, 10))],
      );
      expect(items, isEmpty);
    });
  });

  group('tagihan rutin', () {
    test('hari-H jam 08:00, hanya PENDING', () {
      final items = build(
        prefs: allOn.copyWith(dailyReminder: false),
        occurrences: [
          occurrence('o1', DateTime(2026, 12, 5)),
          occurrence('o2', DateTime(2026, 12, 6), status: 'PAID'),
          occurrence('o3', DateTime(2026, 12, 7), status: 'SKIPPED'),
        ],
      );
      expect(items, hasLength(1));
      final item = items.single;
      expect(item.at, tz.TZDateTime(jakarta, 2026, 12, 5, 8));
      expect(item.title, 'Listrik jatuh tempo hari ini · perkiraan Rp 350.000');
      expect(item.target, NotificationTarget.cashFlow);
      expect(item.id, stableNotificationId('recurring:o1'));
    });

    test('jatuh tempo hari ini setelah 08:00 dan yang lalu dilewati', () {
      final items = build(
        prefs: allOn.copyWith(dailyReminder: false),
        occurrences: [
          occurrence('today', DateTime(2026, 12, 1)),
          occurrence('past', DateTime(2026, 11, 28)),
          occurrence('far', DateTime(2027, 1, 5)),
        ],
      );
      expect(items, isEmpty);
    });

    test('sakelar mati tidak menjadwalkan', () {
      final items = build(
        prefs: allOn.copyWith(recurringBills: false, dailyReminder: false),
        occurrences: [occurrence('o1', DateTime(2026, 12, 5))],
      );
      expect(items, isEmpty);
    });
  });

  group('pengingat harian', () {
    List<PlannedNotification> daily(List<PlannedNotification> items) => [
      for (final item in items)
        if (item.target == NotificationTarget.record) item,
    ];

    test('setiap hari pada jam pilihan selama 30 hari, mulai hari ini', () {
      final items = build();
      expect(items, hasLength(30)); // 1–30 Des; 31 Des 20:00 di luar batas
      final first = items.first;
      expect(first.id, stableNotificationId('daily:2026-12-01'));
      expect(first.at, tz.TZDateTime(jakarta, 2026, 12, 1, 20));
      expect(first.title, 'Sudah catat pengeluaran hari ini?');
      expect(first.target, NotificationTarget.record);
      expect(items.last.at, tz.TZDateTime(jakarta, 2026, 12, 30, 20));
      expect(items.map((i) => i.id).toSet(), hasLength(30));
    });

    test('mulai besok bila jamnya sudah lewat', () {
      final items = build(prefs: allOn.copyWith(dailyHour: 7, dailyMinute: 15));
      expect(items.first.at, tz.TZDateTime(jakarta, 2026, 12, 2, 7, 15));
      expect(items.last.at, tz.TZDateTime(jakarta, 2026, 12, 31, 7, 15));
    });

    test('hari ini dilewati bila sudah ada transaksi tercatat', () {
      final items = daily(build(recordedToday: true));
      expect(items.first.at, tz.TZDateTime(jakarta, 2026, 12, 2, 20));
      expect(items.first.id, stableNotificationId('daily:2026-12-02'));
    });

    test('sakelar mati tidak menjadwalkan', () {
      expect(build(prefs: allOn.copyWith(dailyReminder: false)), isEmpty);
    });
  });

  test('semua sakelar mati: tidak ada notifikasi', () {
    final items = build(
      prefs: allOff,
      bills: [bill('b1', DateTime(2026, 12, 10))],
      occurrences: [occurrence('o1', DateTime(2026, 12, 5))],
    );
    expect(items, isEmpty);
  });

  test('zona Asia/Jakarta walau now dalam UTC', () {
    // 1 Des 2026 23:30 UTC = 2 Des 06:30 WIB.
    final utcNow = tz.TZDateTime(tz.UTC, 2026, 12, 1, 23, 30);
    final items = buildSchedule(
      now: utcNow,
      location: jakarta,
      prefs: allOn,
      bills: [bill('b', DateTime(2026, 12, 3))],
      occurrences: [occurrence('o', DateTime(2026, 12, 2))],
      recordedToday: false,
    );
    expect(items.take(3).map((i) => i.at).toList(), [
      tz.TZDateTime(jakarta, 2026, 12, 2, 8), // tagihan kredit H-1
      tz.TZDateTime(jakarta, 2026, 12, 2, 8), // tagihan rutin hari-H
      tz.TZDateTime(jakarta, 2026, 12, 2, 20), // harian, hari WIB
    ]);
    expect(items[2].id, stableNotificationId('daily:2026-12-02'));
    for (final item in items) {
      expect(item.at.location, jakarta);
    }
  });

  test('urut waktu, id stabil dan unik', () {
    final input = (
      bills: [
        bill('b2', DateTime(2026, 12, 20)),
        bill('b1', DateTime(2026, 12, 10)),
      ],
      occurrences: [occurrence('o1', DateTime(2026, 12, 5))],
    );
    final first = build(bills: input.bills, occurrences: input.occurrences);
    final second = build(bills: input.bills, occurrences: input.occurrences);
    expect(first.map((i) => i.id), second.map((i) => i.id));
    expect(first.map((i) => i.id).toSet(), hasLength(first.length));
    final times = first.map((i) => i.at).toList();
    expect([...times]..sort(), times);
    expect(
      [
        for (final item in first)
          if (item.target != NotificationTarget.record) item.at,
      ],
      [
        tz.TZDateTime(jakarta, 2026, 12, 5, 8),
        tz.TZDateTime(jakarta, 2026, 12, 9, 8),
        tz.TZDateTime(jakarta, 2026, 12, 19, 8),
      ],
    );
  });

  test('id hash tidak memakai rentang id tetap', () {
    for (var i = 0; i < 2000; i++) {
      final id = stableNotificationId('credit:$i');
      expect(id, greaterThanOrEqualTo(reservedNotificationIds));
      expect(id, lessThan(1 << 31));
    }
    expect(sampleNotificationId, lessThan(reservedNotificationIds));
  });

  test('payload tujuan bolak-balik', () {
    for (final target in NotificationTarget.values) {
      expect(NotificationTarget.fromPayload(target.payload), target);
    }
    expect(NotificationTarget.fromPayload('lain'), isNull);
    expect(NotificationTarget.fromPayload(null), isNull);
  });
}
