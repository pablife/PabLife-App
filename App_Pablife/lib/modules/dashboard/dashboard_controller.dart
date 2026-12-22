import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../infra/models/user_role.dart';
import '../../infra/services/auth_service.dart';
import '../../infra/services/entry_intent.dart';
import '../../shared/utils/wide_layout.dart';
import '../professionals/booking/booking_page.dart';
import '../professionals/professionals_controller.dart';
import '../profile/pages/checkout_page.dart';
import '../profile/pages/subscription_page.dart';
import 'dashboard_page.dart';
import '../../infra/services/home_widgets_service.dart';
import '../appointment_details/widgets/patient_appointment_options_sheet.dart';
import '../women_health/diary/diary_page.dart';
import '../women_health/pages/women_health_flow_page.dart';
import '../women_health/pregnancy/my_pregnancy_page.dart';
import '../women_health/pages/mood_check_in_page.dart';
import '../../infra/repositories/activity_repository.dart';
import '../../shared/utils/app_snackbar.dart';
import '../women_health/women_health_controller.dart';
import '../women_health/women_health_data.dart';
import '../auth/entry_visual.dart';
import '../consultations/rating_prompt.dart';
import '../home/controllers/user_home_controller.dart';
import '../profile/profile_controller.dart';
import '../../shared/mixins/loader_manager.dart';
import '../professional_area/professional_area_controller.dart';

class DashboardController extends GetxController with LoaderManagerMixin {
  static DashboardController get to => Get.find();

  int currentIndex = 0;

  @override
  void onInit() {
    super.onInit();
    // Na web, quem não é profissional já entra vendo os profissionais.
    final role = AuthService.instance.currentUser?.role;
    if (kIsWeb && role != UserRole.professional) {
      currentIndex = 3;
    }
  }

  @override
  void onReady() {
    super.onReady();
    // Questionário da Saúde da Mulher (conta nova) ou o aviso único.
    EntryVisual.onDashboardReady();
    _askRating(delay: const Duration(seconds: 2));
    HomeWidgetsService.attach(openFromHomeWidget);
    _watchEntryIntent();
  }

  Timer? _entryTimer;
  bool _entryBusy = false;

  /// Chegou pelo link público dos profissionais. Quando o Dashboard estiver
  /// na frente (depois do cadastro pode abrir antes a tela de planos):
  /// - escolheu só a lista ou um profissional: abre (uma vez só);
  /// - escolheu um horário: com plano ativo, marca a consulta nele; sem
  ///   plano, leva aos planos (uma vez) e marca quando a pessoa voltar ao
  ///   Dashboard com o plano ativo (depois do cartão ou do Pix).
  void _watchEntryIntent() {
    var tries = 0;
    String? lastRoute;
    _entryTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      if (_entryBusy) return;
      tries++;
      if (tries > 1800) return timer.cancel(); // desiste depois de ~1 hora
      final route = Get.currentRoute;
      final arrived = route == DashboardPage.route && lastRoute != route;
      lastRoute = route;
      if (route == SubscriptionPage.route || route == CheckoutPage.route) {
        EntryIntent.plansShown = true;
      }
      if (route != DashboardPage.route) return;

      _entryBusy = true;
      try {
        final intent = await EntryIntent.peek();
        if (intent == null) return timer.cancel();
        final professional =
            AuthService.instance.currentUser?.role == UserRole.professional;
        if (professional) {
          await EntryIntent.clear();
          return timer.cancel();
        }
        if (intent.hasSlot && !intent.isExpired(DateTime.now())) {
          if (arrived) await _bookFromIntent(intent, timer);
          return;
        }
        await EntryIntent.clear();
        timer.cancel();
        changeTab(3);
        final id = intent.professionalId;
        if (id == null || !Get.isRegistered<ProfessionalsController>()) return;
        await ProfessionalsController.to.openById(
          id,
          wide: Get.width >= wideLayoutBreakpoint,
        );
      } finally {
        _entryBusy = false;
      }
    });
  }

  Future<void> _bookFromIntent(EntryIntent intent, Timer timer) async {
    await AuthService.instance.reloadUserAccessInfo();
    if (!AuthService.instance.canScheduleAppointment) {
      if (EntryIntent.plansShown) return; // espera o plano ficar ativo
      EntryIntent.plansShown = true;
      Get.toNamed(SubscriptionPage.route);
      return;
    }
    await EntryIntent.clear();
    timer.cancel();
    changeTab(3);
    if (!Get.isRegistered<ProfessionalsController>()) return;
    final professionals = ProfessionalsController.to;
    final found = await professionals.findById(intent.professionalId!);
    if (found == null) {
      AppSnackbar.to.show(
        'Não encontramos mais a agenda de '
        '${intent.professionalName ?? 'este profissional'}. '
        'Escolha outro profissional.',
      );
      return;
    }
    final result = await BookingPage.openWithSlot(
      found,
      timeId: intent.timeId,
      start: intent.slotStart!,
    );
    if (result != null) await professionals.loadProfessionals();
  }

  @override
  void onClose() {
    _entryTimer?.cancel();
    HomeWidgetsService.detach();
    super.onClose();
  }

  /// Rosto da PABI tocado no widget: registra o humor de hoje (se ainda não
  /// for esse) e abre o "Como estou hoje", com a resposta da PABI.
  Future<void> _moodFromWidget(String? mood) async {
    final women = Get.isRegistered<WomenHealthController>()
        ? WomenHealthController.to
        : null;
    if (women == null || !women.isActive) {
      await WomenHealthFlowPage.open();
      return;
    }
    await women.ready;
    if (mood != null &&
        HomeWidgetsService.widgetMoods.contains(mood) &&
        women.todayCheckIn != mood) {
      await women.toggleCheckIn(mood);
    }
    await MoodCheckInPage.open();
  }

  /// "Marcar hoje" no widget de metas: marca o dia de hoje da meta.
  Future<void> _markGoalToday(String goalId) async {
    changeTab(0);
    if (goalId.isEmpty) return;
    final now = DateTime.now();
    final response = await ActivityRepository().markActivityAsCompleted(
      goalId,
      activityDate: DateTime(now.year, now.month, now.day),
    );
    if (!response.success) {
      AppSnackbar.to.show('Não foi possível marcar a meta. Tente de novo.');
      return;
    }
    await HomeWidgetsService.markGoalDoneToday(goalId);
    AppSnackbar.to.show('Meta de hoje marcada ✓');
    if (Get.isRegistered<UserHomeController>()) {
      await UserHomeController.to.refreshData();
    }
  }

  /// Toque num widget da tela do celular.
  Future<void> openFromHomeWidget(Uri uri) async {
    final professional =
        AuthService.instance.currentUser?.role == UserRole.professional;
    switch (WidgetTarget.fromUri(uri)) {
      case WidgetTarget.consultation:
        final id = uri.queryParameters['id'] ?? '';
        if (id.isEmpty || professional) {
          changeTab(0);
        } else {
          await PatientAppointmentOptionsSheet.showById(id);
        }
      case WidgetTarget.diary:
        await DiaryPage.open();
      case WidgetTarget.book:
        changeTab(professional ? 0 : 3);
      case WidgetTarget.womenHealth:
        await WomenHealthFlowPage.open();
      case WidgetTarget.cycle:
        final women = Get.isRegistered<WomenHealthController>()
            ? WomenHealthController.to
            : null;
        if (women?.isActive ?? false) {
          changeTab(0);
        } else {
          await WomenHealthFlowPage.open();
        }
      case WidgetTarget.pregnancy:
        final women = Get.isRegistered<WomenHealthController>()
            ? WomenHealthController.to
            : null;
        if (women?.trail == WomenTrail.pregnancy) {
          await MyPregnancyPage.open();
        } else {
          await WomenHealthFlowPage.open();
        }
      case WidgetTarget.goals:
        changeTab(professional ? 0 : 1);
      case WidgetTarget.mood:
        await _moodFromWidget(uri.queryParameters['valor']);
      case WidgetTarget.goalToday:
        await _markGoalToday(uri.queryParameters['id'] ?? '');
      case null:
        break;
    }
  }

  /// Paciente: sessão concluída sem nota abre "Como foi sua consulta?".
  void _askRating({Duration delay = Duration.zero}) {
    if (AuthService.instance.currentUser?.role == UserRole.professional) {
      return;
    }
    Future.delayed(delay, RatingPrompt.maybeShow);
  }

  void changeTab(int index) {
    currentIndex = index;
    update();

    if (index == 0) {
      final role = AuthService.instance.currentUser?.role;
      if (role == UserRole.professional) {
        if (Get.isRegistered<ProfessionalAreaController>()) {
          Get.find<ProfessionalAreaController>().load();
        }
      } else {
        if (Get.isRegistered<UserHomeController>()) {
          Get.find<UserHomeController>().refreshDataSilent();
        }
        _askRating();
      }
    }

    if (index == 2 &&
        AuthService.instance.currentUser?.role == UserRole.professional &&
        Get.isRegistered<ProfessionalAreaController>()) {
      Get.find<ProfessionalAreaController>().load();
    }

    if (index == 4 && Get.isRegistered<ProfileController>()) {
      Get.find<ProfileController>().reloadProfile();
    }
  }
}
