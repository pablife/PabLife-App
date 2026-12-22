import 'package:get/get.dart';
import 'professionals_controller.dart';
import 'professionals_page.dart';
import 'details/professional_details_controller.dart';
import 'details/professional_details_page.dart';
import 'booking/booking_controller.dart';
import 'booking/booking_page.dart';
import '../../infra/models/professional_with_user_model.dart';

final professionalsRoutes = [
  GetPage(
    name: ProfessionalsPage.route,
    page: () => const ProfessionalsPage(),
    bindings: [BindingsBuilder.put(ProfessionalsController.new)],
  ),
  GetPage(
    name: ProfessionalDetailsPage.route,
    page: () => const ProfessionalDetailsPage(),
    bindings: [BindingsBuilder.put(ProfessionalDetailsController.new)],
  ),
  GetPage(
    name: BookingPage.route,
    page: () => const BookingPage(),
    bindings: [
      BindingsBuilder(() {
        final args = Get.arguments;
        if (args is BookingController) {
          // Visitante do link público: a tela já vem montada.
          Get.put(args);
          return;
        }
        Get.put(
          args is! Map
              ? BookingController.live(args as ProfessionalWithUserModel)
              : args['rescheduleId'] != null
              ? BookingController.reschedule(
                  args['professional'] as ProfessionalWithUserModel,
                  args['rescheduleId'] as String,
                )
              : BookingController.live(
                  args['professional'] as ProfessionalWithUserModel,
                  preselectTimeId: args['timeId'] as String?,
                  preselectStart: args['slotStart'] as DateTime?,
                  autoConfirm: args['autoConfirm'] == true,
                ),
        );
      }),
    ],
  ),
];
