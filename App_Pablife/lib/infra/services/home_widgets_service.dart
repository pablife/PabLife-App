import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../models/professional_appointment_model.dart';

/// Widgets da PabLife na tela do celular (iPhone e Android).
///
/// O app grava aqui o mínimo para o widget se desenhar sozinho: a próxima
/// consulta (id, horário e área) e se o modo discreto está ligado. Os textos
/// ("Qui, 3 dez · 15h", "faltam 4 dias") são montados pelo próprio widget,
/// para não ficarem velhos. Nada sai do celular. Ao sair da conta, tudo é
/// apagado.
abstract final class HomeWidgetsService {
  static const appGroupId = 'group.com.pablife.pablifeapp';

  // Nomes dos widgets (iPhone: "kind" do WidgetKit; Android: classe).
  static const iosNextConsultation = 'PabLifeProximaConsulta';
  static const iosShortcuts = 'PabLifeAtalhos';
  static const androidNextConsultation =
      'com.pablife.app.widgets.NextConsultationWidget';
  static const androidShortcuts = 'com.pablife.app.widgets.ShortcutsWidget';

  // Chaves gravadas para os widgets.
  static const kLogged = 'pab_logged';
  static const kDiscreet = 'pab_discreet';
  static const kNextId = 'pab_next_id';
  static const kNextStart = 'pab_next_start_ms';
  static const kNextArea = 'pab_next_area';

  /// Desligado na web e nos testes.
  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  static bool _started = false;
  static Uri? _pending;
  static StreamSubscription<Uri?>? _clicks;

  /// Quem trata um toque no widget (o Dashboard, quando já está aberto).
  static Future<void> Function(Uri uri)? onOpen;

  static Future<void> init() async {
    if (!_supported || _started) return;
    _started = true;
    try {
      await HomeWidget.setAppGroupId(appGroupId);
      _clicks = HomeWidget.widgetClicked.listen(_handle);
      final initial = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (initial != null) _handle(initial);
    } catch (e) {
      debugPrint('[Widgets] init: $e');
    }
  }

  static void _handle(Uri? uri) {
    if (uri == null || WidgetTarget.fromUri(uri) == null) return;
    final open = onOpen;
    if (open == null) {
      _pending =
          uri; // o app ainda está abrindo: trata quando o Dashboard abrir
    } else {
      open(uri);
    }
  }

  /// Chamado pelo Dashboard quando fica pronto.
  static Future<void> attach(Future<void> Function(Uri uri) handler) async {
    onOpen = handler;
    final uri = _pending;
    _pending = null;
    if (uri != null) await handler(uri);
  }

  static void detach() => onOpen = null;

  /// Próxima consulta (só agendada e ainda não terminada), ou null.
  @visibleForTesting
  static ProfessionalAppointmentModel? pickNext(
    List<ProfessionalAppointmentModel> appointments,
    DateTime now,
  ) {
    final upcoming =
        appointments
            .where(
              (a) =>
                  a.status == AppointmentStatus.scheduled &&
                  (a.finishAt ?? a.startAt.add(const Duration(hours: 1)))
                      .isAfter(now),
            )
            .toList()
          ..sort((a, b) => a.startAt.compareTo(b.startAt));
    return upcoming.isEmpty ? null : upcoming.first;
  }

  /// Área mostrada no widget.
  @visibleForTesting
  static String areaOf(ProfessionalAppointmentModel a) {
    final type =
        (a.professionalData?['type'] ?? a.professionalType)?.toString() ?? '';
    return switch (type) {
      'psychologist' => 'Psicologia',
      'nutritionist' => 'Nutrição',
      _ => 'Consulta',
    };
  }

  /// Dados gravados para o widget "Próxima consulta".
  @visibleForTesting
  static Map<String, Object?> nextConsultationData(
    List<ProfessionalAppointmentModel> appointments,
    DateTime now,
  ) {
    final next = pickNext(appointments, now);
    return {
      kNextId: next?.id,
      kNextStart: next?.startAt.toUtc().millisecondsSinceEpoch.toString(),
      kNextArea: next == null ? null : areaOf(next),
    };
  }

  /// Atualiza o widget com as consultas do paciente.
  static Future<void> updateNextConsultation(
    List<ProfessionalAppointmentModel> appointments,
  ) async {
    if (!_supported) return;
    try {
      await HomeWidget.saveWidgetData<String>(kLogged, '1');
      final data = nextConsultationData(appointments, DateTime.now());
      for (final entry in data.entries) {
        await HomeWidget.saveWidgetData<String>(
          entry.key,
          entry.value as String?,
        );
      }
      await _refresh();
    } catch (e) {
      debugPrint('[Widgets] consulta: $e');
    }
  }

  static Future<bool> isDiscreet() async {
    if (!_supported) return false;
    try {
      return (await HomeWidget.getWidgetData<String>(kDiscreet)) == '1';
    } catch (_) {
      return false;
    }
  }

  static Future<void> setDiscreet(bool value) async {
    if (!_supported) return;
    try {
      await HomeWidget.saveWidgetData<String>(kDiscreet, value ? '1' : null);
      await _refresh();
    } catch (e) {
      debugPrint('[Widgets] discreto: $e');
    }
  }

  /// Ao sair da conta: os widgets voltam a "Entre no PabLife".
  static Future<void> clear() async {
    if (!_supported) return;
    try {
      for (final key in [kLogged, kNextId, kNextStart, kNextArea]) {
        await HomeWidget.saveWidgetData<String>(key, null);
      }
      await _refresh();
    } catch (e) {
      debugPrint('[Widgets] limpar: $e');
    }
  }

  static Future<void> _refresh() async {
    await HomeWidget.updateWidget(
      iOSName: iosNextConsultation,
      qualifiedAndroidName: androidNextConsultation,
    );
    await HomeWidget.updateWidget(
      iOSName: iosShortcuts,
      qualifiedAndroidName: androidShortcuts,
    );
  }

  @visibleForTesting
  static void resetForTest() {
    _clicks?.cancel();
    _clicks = null;
    _started = false;
    _pending = null;
    onOpen = null;
  }

  @visibleForTesting
  static void handleForTest(Uri uri) => _handle(uri);
}

/// Para onde o toque no widget leva.
enum WidgetTarget {
  consultation,
  diary,
  book,
  womenHealth;

  /// Links: pablife://widget?homeWidget&abrir=consulta&id=...
  static WidgetTarget? fromUri(Uri uri) =>
      switch (uri.queryParameters['abrir']) {
        'consulta' => WidgetTarget.consultation,
        'diario' => WidgetTarget.diary,
        'agendar' => WidgetTarget.book,
        'saude' => WidgetTarget.womenHealth,
        _ => null,
      };
}
