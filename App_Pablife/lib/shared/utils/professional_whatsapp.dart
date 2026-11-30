import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../infra/services/auth_service.dart';
import '../../infra/services/subscription_service.dart';
import '../../widgets/dialogs/premium_lock_dialog.dart';
import 'app_snackbar.dart';

/// WhatsApp do profissional, só para quem tem plano.
///
/// O número vem do banco (get_professional_whatsapp), que só o devolve a
/// quem tem assinatura no período, sócio ou profissional aprovado. Sem
/// plano, aparece o aviso "Assine um plano".
abstract final class ProfessionalWhatsApp {
  /// Para testes: troca a busca do número no banco.
  static Future<String?> Function(String professionalUserId)? fetchOverride;

  /// Para testes: troca o que acontece sem plano / ao abrir o link.
  static void Function(bool isTrial, String? name)? onLockedOverride;
  static Future<bool> Function(Uri uri)? launchOverride;

  static Future<String?> _fetch(String professionalUserId) async {
    final override = fetchOverride;
    if (override != null) return override(professionalUserId);
    try {
      final result = await Supabase.instance.client.rpc(
        'get_professional_whatsapp',
        params: {'p_professional_user_id': professionalUserId},
      );
      final phone = result?.toString().trim() ?? '';
      return phone.isEmpty ? null : phone;
    } catch (_) {
      return null;
    }
  }

  /// Link do WhatsApp (com 55 do Brasil) ou null se não houver número.
  static Uri? link(String? phone) {
    final digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return null;
    final full = digits.startsWith('55') ? digits : '55$digits';
    return Uri.parse('https://wa.me/$full');
  }

  static void _showLocked(bool isTrial, String? name) {
    final override = onLockedOverride;
    if (override != null) return override(isTrial, name);
    Get.dialog(
      PremiumLockDialog(
        message: isTrial
            ? 'O contato com profissionais não está disponível durante o período de trial. '
                  'Assine um plano para entrar em contato!'
            : 'Você precisa de uma assinatura ativa para entrar em contato com os profissionais. '
                  'Assine um plano para ter acesso!',
        contentType: 'Contato',
        contentTitle: name,
      ),
    );
  }

  /// Abre a conversa com o profissional (id dele em tb_users).
  static Future<void> open({
    required String professionalUserId,
    String? professionalName,
    bool? hasPlan,
    bool? isTrial,
  }) async {
    var planOk = hasPlan;
    var trial = isTrial;
    if (planOk == null) {
      final auth = AuthService.instance;
      await auth.reloadUserAccessInfo();
      planOk = auth.accessStatus == SubscriptionAccessStatus.active;
      trial = auth.isInTrial;
    }
    if (!planOk) {
      _showLocked(trial ?? false, professionalName);
      return;
    }

    final uri = professionalUserId.isEmpty
        ? null
        : link(await _fetch(professionalUserId));
    if (uri == null) {
      // O banco não devolveu o número: sem plano válido lá, ou sem telefone.
      AppSnackbar.to.show(
        'Não foi possível pegar o WhatsApp do profissional. '
        'Confira se o seu plano está ativo.',
      );
      return;
    }

    final launch = launchOverride;
    try {
      final ok = launch != null
          ? await launch(uri)
          : await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) AppSnackbar.to.show('Não foi possível abrir o WhatsApp.');
    } catch (_) {
      AppSnackbar.to.show('Não foi possível abrir o WhatsApp.');
    }
  }
}
