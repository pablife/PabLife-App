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
}
