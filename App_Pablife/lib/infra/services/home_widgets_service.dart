import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:home_widget/home_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  static const iosCycle = 'PabLifeCiclo';
  static const iosPregnancy = 'PabLifeGestacao';
  static const iosGoals = 'PabLifeMetas';
  static const androidCycle = 'com.pablife.app.widgets.CycleWidget';
  static const androidCycleLarge = 'com.pablife.app.widgets.CycleLargeWidget';
  static const androidPregnancy = 'com.pablife.app.widgets.PregnancyWidget';
  static const androidGoals = 'com.pablife.app.widgets.GoalsWidget';
  static const iosMood = 'PabLifeHumor';
  static const androidMood = 'com.pablife.app.widgets.MoodWidget';

  // Chaves gravadas para os widgets.
  static const kLogged = 'pab_logged';
  static const kDiscreet = 'pab_discreet';
  static const kNextId = 'pab_next_id';
  static const kNextStart = 'pab_next_start_ms';
  static const kNextArea = 'pab_next_area';

  /// Ciclo e gestação só aparecem se ela ligar no Perfil (dado de saúde).
  static const kHealthVisible = 'pab_health_visible';
  static const kTrail = 'pab_trail';
  static const kLastPeriod = 'pab_last_period';
  static const kCycleLength = 'pab_cycle_len';
  static const kGoalTitle = 'pab_goal_title';
  static const kGoalDone = 'pab_goal_done';
  static const kGoalTotal = 'pab_goal_total';
  static const kGoalsCount = 'pab_goals_count';
  static const kGoalId = 'pab_goal_id';

  /// "idDaMeta|2026-11-30": meta marcada hoje pelo widget.
  static const kGoalDoneDay = 'pab_goal_done_day';

  /// "2026-11-30|Bem": humor registrado hoje.
  static const kMoodToday = 'pab_mood_today';

  /// Humores do widget da PABI (os mesmos do "Como estou hoje").
  static const widgetMoods = ['Bem', 'Cansada', 'Sensível', 'Triste'];

  /// Figura da PABI de cada humor, guardada para o widget.
  static String pabiKey(String mood) => 'pab_pabi_${_ascii(mood)}';

  static String _ascii(String s) => s
      .toLowerCase()
      .replaceAll('í', 'i')
      .replaceAll('á', 'a')
      .replaceAll('ã', 'a')
      .replaceAll('é', 'e');

  /// Ilustração do bebê por semana de referência (8, 12, ..., 40).
  static String babyKey(int refWeek) => 'pab_baby_$refWeek';

  /// Desligado na web e nos testes.
  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  /// Só grava com alguém logado (depois de sair, nada volta ao widget).
  static bool get _loggedIn {
    try {
      return Supabase.instance.client.auth.currentUser != null;
    } catch (_) {
      return false;
    }
  }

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
    if (!_supported || !_loggedIn) return;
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

  // ------------------------------------------------ ciclo e gestação

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Dados gravados para os widgets "Meu ciclo" e "Minha gestação". O dia do
  /// ciclo e a semana são calculados pelo widget, a partir daqui.
  @visibleForTesting
  static Map<String, String?> healthData({
    required String? trail,
    required DateTime? lastPeriod,
    required int cycleLength,
    String? todayMood,
  }) => {
    kTrail: trail,
    kMoodToday: todayMood == null ? null : '${_day(DateTime.now())}|$todayMood',
    kLastPeriod: lastPeriod == null ? null : _day(lastPeriod),
    kCycleLength: '$cycleLength',
  };

  static Map<String, String?>? _lastHealth;

  /// Chamado quando a Saúde da Mulher muda (trilha, última menstruação).
  static Future<void> syncHealth({
    required String? trail,
    required DateTime? lastPeriod,
    required int cycleLength,
    String? todayMood,
  }) async {
    if (!_supported || !_loggedIn) return;
    final data = healthData(
      trail: trail,
      lastPeriod: lastPeriod,
      cycleLength: cycleLength,
      todayMood: todayMood,
    );
    unawaited(_savePabiImages());
    if (mapEquals(data, _lastHealth)) return;
    _lastHealth = data;
    try {
      for (final e in data.entries) {
        await HomeWidget.saveWidgetData<String>(e.key, e.value);
      }
      await _refresh();
    } catch (e) {
      debugPrint('[Widgets] saúde: $e');
    }
  }

  static final Set<String> _babySaved = {};

  /// Guarda as ilustrações do bebê (pequenas) para o widget trocar sozinho
  /// a cada semana, mesmo sem abrir o app.
  static Future<void> syncBabyImages(Map<int, String> urlByRefWeek) async {
    if (!_supported || !_loggedIn) return;
    var changed = false;
    for (final e in urlByRefWeek.entries) {
      final id = '${e.key}|${e.value}';
      if (_babySaved.contains(id)) continue;
      try {
        final saved = await HomeWidget.getWidgetData<String>(
          '${babyKey(e.key)}_url',
        );
        if (saved != e.value) {
          await HomeWidget.saveImage(
            babyKey(e.key),
            ResizeImage(NetworkImage(e.value), width: 220),
          );
          await HomeWidget.saveWidgetData<String>(
            '${babyKey(e.key)}_url',
            e.value,
          );
          changed = true;
        }
        _babySaved.add(id);
      } catch (e) {
        debugPrint('[Widgets] bebê: $e');
      }
    }
    if (!changed) return;
    try {
      await _refresh();
    } catch (e) {
      debugPrint('[Widgets] bebê: $e');
    }
  }

  static bool _pabiSaved = false;

  /// Figuras da PABI (pequenas) para o widget "Como estou hoje".
  static Future<void> _savePabiImages() async {
    if (_pabiSaved) return;
    _pabiSaved = true;
    for (final mood in ['Feliz', ...widgetMoods]) {
      try {
        await HomeWidget.saveImage(
          pabiKey(mood),
          ResizeImage(
            AssetImage('assets/images/pabi/${_ascii(mood)}.png'),
            width: 200,
          ),
        );
      } catch (e) {
        debugPrint('[Widgets] PABI: $e');
      }
    }
  }

  /// Depois de marcar pelo widget: mostra "Feito hoje" na meta.
  static Future<void> markGoalDoneToday(String goalId) async {
    if (!_supported) return;
    try {
      await HomeWidget.saveWidgetData<String>(
        kGoalDoneDay,
        '$goalId|${_day(DateTime.now())}',
      );
      await _refresh();
    } catch (e) {
      debugPrint('[Widgets] meta hoje: $e');
    }
  }

  static Future<bool> isHealthVisible() async {
    if (!_supported) return false;
    try {
      return (await HomeWidget.getWidgetData<String>(kHealthVisible)) == '1';
    } catch (_) {
      return false;
    }
  }

  static Future<void> setHealthVisible(bool value) async {
    if (!_supported) return;
    try {
      await HomeWidget.saveWidgetData<String>(
        kHealthVisible,
        value ? '1' : null,
      );
      await _refresh();
    } catch (e) {
      debugPrint('[Widgets] saúde visível: $e');
    }
  }

  // ---------------------------------------------------------------- metas

  /// Meta em andamento (a primeira ainda não concluída) e quantas há.
  @visibleForTesting
  static Map<String, String?> goalsData(
    List<({String? id, String title, int? done, int? total})> goals,
  ) {
    final open = goals
        .where((g) => g.total == null || (g.done ?? 0) < g.total!)
        .toList();
    final first = open.isEmpty ? null : open.first;
    return {
      kGoalId: first?.id,
      kGoalTitle: first?.title,
      kGoalDone: first?.done?.toString(),
      kGoalTotal: first?.total?.toString(),
      kGoalsCount: '${open.length}',
    };
  }

  static Map<String, String?>? _lastGoals;

  static Future<void> syncGoals(
    List<({String? id, String title, int? done, int? total})> goals,
  ) async {
    if (!_supported || !_loggedIn) return;
    final data = goalsData(goals);
    if (mapEquals(data, _lastGoals)) return;
    _lastGoals = data;
    try {
      for (final e in data.entries) {
        await HomeWidget.saveWidgetData<String>(e.key, e.value);
      }
      await _refresh();
    } catch (e) {
      debugPrint('[Widgets] metas: $e');
    }
  }

  /// Ao sair da conta: os widgets voltam a "Entre no PabLife".
  static Future<void> clear() async {
    if (!_supported) return;
    _lastHealth = null;
    _lastGoals = null;
    try {
      for (final key in [
        kLogged,
        kNextId,
        kNextStart,
        kNextArea,
        kTrail,
        kLastPeriod,
        kCycleLength,
        kGoalTitle,
        kGoalDone,
        kGoalTotal,
        kGoalsCount,
        kGoalId,
        kGoalDoneDay,
        kMoodToday,
      ]) {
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
    for (final (ios, android) in [
      (iosCycle, androidCycle),
      (iosCycle, androidCycleLarge),
      (iosPregnancy, androidPregnancy),
      (iosGoals, androidGoals),
      (iosMood, androidMood),
    ]) {
      await HomeWidget.updateWidget(
        iOSName: ios,
        qualifiedAndroidName: android,
      );
    }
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
  womenHealth,
  cycle,
  pregnancy,
  goals,
  mood,
  goalToday;

  /// Links: pablife://widget?homeWidget&abrir=consulta&id=...
  static WidgetTarget? fromUri(Uri uri) =>
      switch (uri.queryParameters['abrir']) {
        'consulta' => WidgetTarget.consultation,
        'diario' => WidgetTarget.diary,
        'agendar' => WidgetTarget.book,
        'saude' => WidgetTarget.womenHealth,
        'ciclo' => WidgetTarget.cycle,
        'gestacao' => WidgetTarget.pregnancy,
        'metas' => WidgetTarget.goals,
        'humor' => WidgetTarget.mood,
        'meta_hoje' => WidgetTarget.goalToday,
        _ => null,
      };
}
