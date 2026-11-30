import 'package:flutter_test/flutter_test.dart';
import 'package:pablife/infra/models/professional_appointment_model.dart';
import 'package:pablife/infra/services/home_widgets_service.dart';

ProfessionalAppointmentModel consulta(
  String id,
  DateTime start, {
  String status = 'scheduled',
  String type = 'psychologist',
}) => ProfessionalAppointmentModel.fromMap({
  'id': id,
  'professional_id': 'p',
  'status': status,
  'start_of_scheduled_window': start.toUtc().toIso8601String(),
  'end_of_scheduled_window': start
      .add(const Duration(hours: 1))
      .toUtc()
      .toIso8601String(),
  'professional': {'type': type},
});

void main() {
  final agora = DateTime(2026, 11, 29, 10);

  group('widget Próxima consulta', () {
    test('escolhe a agendada mais cedo que ainda não terminou', () {
      final lista = [
        consulta('depois', agora.add(const Duration(days: 4))),
        consulta(
          'cancelada',
          agora.add(const Duration(days: 1)),
          status: 'cancelled',
        ),
        consulta('passou', agora.subtract(const Duration(hours: 3))),
        consulta(
          'antes',
          agora.add(const Duration(days: 2)),
          type: 'nutritionist',
        ),
      ];
      final next = HomeWidgetsService.pickNext(lista, agora);
      expect(next?.id, 'antes');
      expect(HomeWidgetsService.areaOf(next!), 'Nutrição');
    });

    test('consulta em andamento (até 1 hora depois) ainda aparece', () {
      final lista = [
        consulta('agora', agora.subtract(const Duration(minutes: 30))),
      ];
      expect(HomeWidgetsService.pickNext(lista, agora)?.id, 'agora');
    });

    test('dados gravados: id, horário e área; nada quando não há consulta', () {
      final start = agora.add(const Duration(days: 4));
      final data = HomeWidgetsService.nextConsultationData([
        consulta('c1', start),
      ], agora);
      expect(data[HomeWidgetsService.kNextId], 'c1');
      expect(
        data[HomeWidgetsService.kNextStart],
        start.toUtc().millisecondsSinceEpoch.toString(),
      );
      expect(data[HomeWidgetsService.kNextArea], 'Psicologia');

      final vazio = HomeWidgetsService.nextConsultationData([], agora);
      expect(vazio.values.every((v) => v == null), isTrue);
    });
  });

  group('toque no widget', () {
    test('cada link leva para a tela certa', () {
      Uri u(String q) => Uri.parse('pablife://widget?homeWidget&$q');
      expect(
        WidgetTarget.fromUri(u('abrir=consulta&id=1')),
        WidgetTarget.consultation,
      );
      expect(WidgetTarget.fromUri(u('abrir=diario')), WidgetTarget.diary);
      expect(WidgetTarget.fromUri(u('abrir=agendar')), WidgetTarget.book);
      expect(WidgetTarget.fromUri(u('abrir=saude')), WidgetTarget.womenHealth);
      expect(WidgetTarget.fromUri(u('abrir=inicio')), isNull);
    });

    test('toque antes do app abrir fica guardado até o Dashboard', () async {
      HomeWidgetsService.resetForTest();
      HomeWidgetsService.handleForTest(
        Uri.parse('pablife://widget?abrir=diario'),
      );
      Uri? aberto;
      await HomeWidgetsService.attach((uri) async => aberto = uri);
      expect(aberto?.queryParameters['abrir'], 'diario');
      HomeWidgetsService.resetForTest();
    });
  });

  group('etapa 2: ciclo, gestação e metas', () {
    test(
      'ciclo/gestação: grava trilha, data e duração (conta é do widget)',
      () {
        final d = HomeWidgetsService.healthData(
          trail: 'cycle',
          lastPeriod: DateTime(2026, 11, 5),
          cycleLength: 30,
        );
        expect(d[HomeWidgetsService.kTrail], 'cycle');
        expect(d[HomeWidgetsService.kLastPeriod], '2026-11-05');
        expect(d[HomeWidgetsService.kCycleLength], '30');
        final vazio = HomeWidgetsService.healthData(
          trail: null,
          lastPeriod: null,
          cycleLength: 28,
        );
        expect(vazio[HomeWidgetsService.kTrail], isNull);
        expect(vazio[HomeWidgetsService.kLastPeriod], isNull);
      },
    );

    test('metas: mostra a primeira ainda não concluída e conta as abertas', () {
      final d = HomeWidgetsService.goalsData([
        (id: 'm1', title: 'Ler 10 páginas', done: 20, total: 20),
        (id: 'm2', title: 'Beber 2 litros de água', done: 12, total: 20),
        (id: 'm3', title: 'Caminhar', done: null, total: null),
      ]);
      expect(d[HomeWidgetsService.kGoalTitle], 'Beber 2 litros de água');
      expect(d[HomeWidgetsService.kGoalId], 'm2');
      expect(d[HomeWidgetsService.kGoalDone], '12');
      expect(d[HomeWidgetsService.kGoalTotal], '20');
      expect(d[HomeWidgetsService.kGoalsCount], '2');
      final nada = HomeWidgetsService.goalsData([]);
      expect(nada[HomeWidgetsService.kGoalTitle], isNull);
      expect(nada[HomeWidgetsService.kGoalsCount], '0');
    });

    test('links novos', () {
      Uri u(String q) => Uri.parse('pablife://widget?homeWidget&abrir=$q');
      expect(WidgetTarget.fromUri(u('ciclo')), WidgetTarget.cycle);
      expect(WidgetTarget.fromUri(u('gestacao')), WidgetTarget.pregnancy);
      expect(WidgetTarget.fromUri(u('metas')), WidgetTarget.goals);
      expect(WidgetTarget.fromUri(u('humor')), WidgetTarget.mood);
      expect(WidgetTarget.fromUri(u('meta_hoje')), WidgetTarget.goalToday);
    });

    test('PABI: humores do widget e nomes das figuras', () {
      expect(HomeWidgetsService.widgetMoods, [
        'Bem',
        'Cansada',
        'Sensível',
        'Triste',
      ]);
      expect(HomeWidgetsService.pabiKey('Sensível'), 'pab_pabi_sensivel');
    });
  });
}
