import 'package:get/get.dart';
import '../../../shared/utils/professional_whatsapp.dart';

import '../../../infra/models/professional_with_user_model.dart';
import '../../../infra/repositories/professional_repository.dart';
import '../../../infra/services/auth_service.dart';
import '../../../infra/services/subscription_service.dart';
import '../../../shared/mixins/loader_manager.dart';
import '../../../shared/utils/app_snackbar.dart';
import '../../../widgets/dialogs/premium_lock_dialog.dart';
import '../booking/booking_page.dart';
import '../widgets/cancel_appointment_dialog.dart';

class ProfessionalDetailsController extends GetxController
    with LoaderManagerMixin {
  final ProfessionalRepository _repository = ProfessionalRepository();
  final AuthService _authService = AuthService.instance;

  late ProfessionalWithUserModel professional;

  @override
  void onInit() {
    super.onInit();
    professional = Get.arguments as ProfessionalWithUserModel;
  }

  bool get canScheduleAppointment => _authService.canScheduleAppointment;
  int get remainingConsultations => _authService.remainingConsultations;
  bool get isInTrial => _authService.isInTrial;
  bool get hasActivePlan =>
      _authService.accessStatus == SubscriptionAccessStatus.active;

  Future<void> handleScheduleAction() async {
    if (professional.hasAppointment) {
      await _showCancelDialog();
    } else {
      await _showScheduleDialog();
    }
  }

  Future<void> _showCancelDialog() async {
    final confirmed = await CancelAppointmentDialog.show(
      Get.context!,
      professional,
    );

    if (confirmed == true) {
      changeLoading(true);
      final appointmentId = professional.appointmentId;
      if (appointmentId == null) {
        AppSnackbar.to.show('Nenhum agendamento ativo para cancelar.');
        changeLoading(false);
        return;
      }

      final response = await _repository.cancelAppointment(appointmentId);
      changeLoading(false);

      if (!response.success) {
        AppSnackbar.to.show(response.message);
      } else {
        AppSnackbar.to.show('Agendamento cancelado com sucesso');
        // Update local state
        professional = professional.copyWith(clearAppointment: true);
        update();
      }
    }
  }

  Future<void> _showScheduleDialog() async {
    await _authService.reloadUserAccessInfo();
    if (!canScheduleAppointment) {
      if (isInTrial) {
        Get.dialog(
          PremiumLockDialog(
            message:
                'O agendamento de consultas não está disponível durante o período de trial. '
                'Assine um plano para agendar consultas!',
            contentType: 'Consulta',
            contentTitle: professional.user.fullName,
          ),
        );
      } else if (remainingConsultations <= 0) {
        Get.dialog(
          PremiumLockDialog(
            message:
                'Você já utilizou todas as suas consultas deste mês. '
                'Aguarde a renovação ou faça upgrade do seu plano!',
            contentType: 'Consulta',
            contentTitle: professional.user.fullName,
          ),
        );
      } else {
        Get.dialog(
          PremiumLockDialog(
            message:
                'Você precisa de uma assinatura ativa para agendar consultas. '
                'Assine um plano para ter acesso!',
            contentType: 'Consulta',
            contentTitle: professional.user.fullName,
          ),
        );
      }
      return;
    }

    final result = await BookingPage.open(professional);

    // "Trocar" e a consulta já marcada voltam para a lista de profissionais.
    if (result != null) Get.back();
  }

  Future<void> openWhatsApp() => ProfessionalWhatsApp.open(
    professionalUserId: professional.user.id ?? '',
    professionalName: professional.user.fullName,
  );
}
