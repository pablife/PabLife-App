import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:pablife/infra/models/professional_schedule_slot.dart';
import 'package:pablife/infra/services/entry_intent.dart';
import 'package:pablife/modules/professionals/booking/booking_controller.dart';
import 'package:pablife/modules/public_professionals/public_professionals_page.dart';

final _now = DateTime(2026, 12, 22, 10);

ProfessionalScheduleSlot _slot(String id, DateTime start) =>
    ProfessionalScheduleSlot(
      id: id,
      professionalId: 'p1',
      startAt: start,
      finishAt: start.add(const Duration(hours: 1)),
      timezone: 'America/Fortaleza',
    );

const _pro = PublicProfessional(
  id: 'p1',
  fullName: 'Ana Souza',
  type: 'psychologist',
);

void main() {
  setUp(() => Get.testMode = true);
  tearDown(Get.reset);

  group('horário escolhido no link público', () {
    test('guarda e lê profissional e horário', () {
      final start = DateTime(2026, 12, 23, 14);
      final saved = EntryIntent.slot(
        professionalId: 'p1',
        professionalName: 'Ana Souza',
        timeId: 't1',
        start: start,
      );
      final read = EntryIntent.decode(saved.encode())!;
      expect(read.hasSlot, isTrue);
      expect(read.professionalId, 'p1');
      expect(read.timeId, 't1');
      expect(read.slotStart!.isAtSameMomentAs(start), isTrue);
      expect(read.slotSummary(now: _now), 'com Ana Souza (Amanhã às 14:00)');
      expect(read.isExpired(_now), isFalse);
      expect(read.isExpired(DateTime(2026, 12, 24)), isTrue);

      final list = EntryIntent.decode(EntryIntent.list.encode())!;
      expect(list.isProfessional, isFalse);
      expect(list.hasSlot, isFalse);
    });

    test('visitante: continuar guarda a escolha e não marca nada', () async {
      ProfessionalScheduleSlot? chosen;
      final c = BookingController.guest(
        _pro.asProfessionalWithUser(),
        loadSlots: () async => [_slot('t1', DateTime(2026, 12, 23, 14))],
        onChoose: (slot) async => chosen = slot,
      );
      await c.load();
      c.useFirstSlot();
      c.toConfirm();
      await c.confirm();
      expect(chosen?.id, 't1');
      expect(c.step, BookingStep.confirm); // segue para o cadastro
      expect(c.professional.user.fullName, 'Ana Souza');
      expect(c.professional.typeFormatted, isNotEmpty);
    });

    test('depois do plano: marca sozinho o horário escolhido', () async {
      final start = DateTime(2026, 12, 23, 14);
      String? booked;
      final c = BookingController(
        professional: _pro.asProfessionalWithUser(),
        loadSlots: () async => [
          _slot('t0', DateTime(2026, 12, 23, 9)),
          _slot('t1', start),
        ],
        book: (slot) async {
          booked = slot.id;
          return null;
        },
        now: () => _now,
        notify: (_) {},
        preselectTimeId: 't1',
        preselectStart: start,
        autoConfirm: true,
      );
      await c.load();
      expect(booked, 't1');
      expect(c.step, BookingStep.done);
    });

    test('horário já tomado: avisa e deixa escolher outro', () async {
      String? message;
      var bookings = 0;
      final c = BookingController(
        professional: _pro.asProfessionalWithUser(),
        loadSlots: () async => [_slot('t0', DateTime(2026, 12, 23, 9))],
        book: (_) async {
          bookings++;
          return null;
        },
        now: () => _now,
        notify: (m) => message = m,
        preselectTimeId: 't1',
        preselectStart: DateTime(2026, 12, 23, 14),
        autoConfirm: true,
      );
      await c.load();
      expect(bookings, 0);
      expect(c.step, BookingStep.pick);
      expect(message, contains('Ana Souza'));
      expect(c.hasAnySlot, isTrue);
    });
  });
}
