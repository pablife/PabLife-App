import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../infra/models/professional_model.dart';
import '../../infra/models/professional_schedule_slot.dart';
import '../../infra/models/professional_with_user_model.dart';
import '../../infra/models/user_model.dart';
import '../../infra/models/user_role.dart';
import '../../infra/models/user_status.dart';
import '../../infra/services/auth_service.dart';
import '../../infra/services/entry_intent.dart';
import '../../shared/themes/pab_colors.dart';
import '../../shared/utils/next_slot_label.dart';
import '../../shared/utils/startup_guard.dart';
import '../../widgets/design_system/app_image.dart';
import '../../widgets/pab_logo.dart';
import '../auth/pages/email_input_page.dart';
import '../professionals/booking/booking_controller.dart';
import '../professionals/booking/booking_page.dart';
import '../splash/splash_page.dart';

/// Perfil público de um profissional (só o que pode aparecer na internet:
/// nada de telefone, e-mail ou CPF). Vem de public_professionals().
class PublicProfessional {
  final String id;
  final String fullName;
  final String? imageUrl;
  final String type;
  final String? description;
  final List<String> topics;
  final String? councilNumber;
  final String? councilRegion;
  final DateTime? nextSlot;

  const PublicProfessional({
    required this.id,
    required this.fullName,
    required this.type,
    this.imageUrl,
    this.description,
    this.topics = const [],
    this.councilNumber,
    this.councilRegion,
    this.nextSlot,
  });

  factory PublicProfessional.fromMap(Map<String, dynamic> m) =>
      PublicProfessional(
        id: '${m['professional_id']}',
        fullName: (m['full_name'] ?? '').toString().trim(),
        imageUrl: m['image_url']?.toString(),
        type: (m['professional_type'] ?? '').toString(),
        description: m['description']?.toString().trim(),
        topics: [for (final t in (m['topics'] as List? ?? const [])) '$t'],
        councilNumber: m['council_number']?.toString().trim(),
        councilRegion: m['council_region']?.toString().trim(),
        nextSlot: DateTime.tryParse('${m['next_slot_at']}')?.toLocal(),
      );

  String get area => switch (type) {
    'psychologist' => 'Psicologia',
    'nutritionist' => 'Nutrição',
    _ => 'Saúde',
  };

  /// "CRP 11/12345" ou "CRN 6/1234", quando cadastrado.
  String? get council {
    final number = councilNumber ?? '';
    if (number.isEmpty) return null;
    final prefix = type == 'nutritionist' ? 'CRN' : 'CRP';
    final region = councilRegion ?? '';
    if (region.isEmpty || number.contains('/')) return '$prefix $number';
    return '$prefix $region/$number';
  }

  /// No formato das telas do app (só com os dados públicos).
  ProfessionalWithUserModel asProfessionalWithUser() {
    final now = DateTime.now();
    return ProfessionalWithUserModel(
      professional: ProfessionalModel(
        id: id,
        userId: '',
        type: type,
        description: description,
        validationDocumentUrl: '',
        validationStatus: 'approved',
        createdAt: now,
        updatedAt: now,
      ),
      user: UserModel(
        fullName: fullName,
        email: '',
        phone: '',
        cpfDocument: '',
        imageUrl: imageUrl,
        termsAccepted: true,
        role: UserRole.professional,
        status: UserStatus.active,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  String get initials => fullName
      .split(RegExp(r'\s+'))
      .where((p) => p.length > 2)
      .take(2)
      .map((p) => p[0].toUpperCase())
      .join();
}

/// Página aberta, sem login: app.pablife.com.br/profissionais.
/// "Ver horários" mostra os horários livres; ao escolher um, a pessoa vai ao
/// cadastro (ou login) e o app lembra a escolha: depois do plano ativo, marca
/// a consulta sozinho.
class PublicProfessionalsPage extends StatefulWidget {
  const PublicProfessionalsPage({super.key});

  static const route = '/profissionais';

  @override
  State<PublicProfessionalsPage> createState() =>
      _PublicProfessionalsPageState();
}

class _PublicProfessionalsPageState extends State<PublicProfessionalsPage> {
  List<PublicProfessional>? _items;
  bool _error = false;
  String _area = 'todos';

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    // Quem já tem conta vai direto para os profissionais do app.
    await AuthService.instance.initialize();
    if (AuthService.instance.isAuthenticated) {
      await EntryIntent.save(EntryIntent.list);
      Get.offAllNamed(SplashPage.route);
      return;
    }
    // Daqui o cadastro e o login seguem sem voltar à apresentação.
    StartupGuard.passedSplash = true;
    await _load();
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final rows = await Supabase.instance.client.rpc('public_professionals');
      final items = [
        for (final r in (rows as List))
          PublicProfessional.fromMap(r as Map<String, dynamic>),
      ];
      if (mounted) setState(() => _items = items);
    } catch (e) {
      debugPrint('Profissionais públicos: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  /// Sem profissional: só entrar/criar conta e depois ver a lista.
  Future<void> _book(PublicProfessional? p) async {
    if (p != null) return _pickTime(p);
    await EntryIntent.save(EntryIntent.list);
    Get.toNamed(EmailInputPage.route);
  }

  /// Escolher o horário na mesma tela de agendamento do app. Ao continuar,
  /// guarda profissional e horário e segue para o cadastro/login; depois do
  /// plano ativo, o app marca a consulta.
  Future<void> _pickTime(PublicProfessional p) async {
    final controller = BookingController.guest(
      p.asProfessionalWithUser(),
      loadSlots: () async {
        final rows = await Supabase.instance.client.rpc(
          'public_professional_slots',
          params: {'p_professional_id': p.id},
        );
        return [
          for (final r in (rows as List))
            ProfessionalScheduleSlot.fromViewMap(r as Map<String, dynamic>),
        ];
      },
      onChoose: (slot) async {
        await EntryIntent.save(
          EntryIntent.slot(
            professionalId: p.id,
            professionalName: p.fullName,
            timeId: slot.id,
            start: slot.startAt,
          ),
        );
        Get.toNamed(EmailInputPage.route);
      },
    );
    await BookingPage.openForGuest(controller);
  }

  List<PublicProfessional> get _visible => [
    for (final p in _items ?? const <PublicProfessional>[])
      if (_area == 'todos' || p.type == _area) p,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PabColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _header()),
                if (_items == null && !_error)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: TextButton(
                        onPressed: _load,
                        child: const Text(
                          'Não foi possível carregar. Tentar de novo',
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    sliver: SliverList.separated(
                      itemCount: _visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => _PublicProfessionalCard(
                        professional: _visible[i],
                        onBook: () => _book(_visible[i]),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(child: _footer()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    Widget chip(String value, String label) {
      final on = _area == value;
      return ChoiceChip(
        label: Text(label),
        selected: on,
        onSelected: (_) => setState(() => _area = value),
        selectedColor: PabColors.ink,
        labelStyle: TextStyle(
          color: on ? PabColors.onInk : PabColors.ink,
          fontWeight: FontWeight.w700,
        ),
        backgroundColor: PabColors.card,
        side: const BorderSide(color: PabColors.line),
        showCheckmark: false,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const PabLogo(size: 28),
              const Spacer(),
              TextButton(
                onPressed: () => _book(null),
                child: const Text(
                  'Entrar',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: PabColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Conheça nossos profissionais',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: PabColors.ink,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Psicólogos e nutricionistas para cuidar de você, online. '
            'Escolha com quem quer conversar e crie sua conta em poucos passos.',
            style: TextStyle(fontSize: 15, color: PabColors.muted, height: 1.4),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              chip('todos', 'Todos'),
              chip('psychologist', 'Psicologia'),
              chip('nutritionist', 'Nutrição'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _footer() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
    child: Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => _book(null),
            style: FilledButton.styleFrom(
              backgroundColor: PabColors.ink,
              minimumSize: const Size(0, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Criar minha conta',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Para agendar é preciso ter conta e um plano ativo.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: PabColors.muted),
        ),
      ],
    ),
  );
}

class _PublicProfessionalCard extends StatelessWidget {
  final PublicProfessional professional;
  final VoidCallback onBook;

  const _PublicProfessionalCard({
    required this.professional,
    required this.onBook,
  });

  @override
  Widget build(BuildContext context) {
    final p = professional;
    final subtitle = [p.area, if (p.council != null) p.council!].join(' · ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PabColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PabColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: AppImage(
                  imageUrl: p.imageUrl,
                  width: 60,
                  height: 60,
                  errorWidget: Container(
                    width: 60,
                    height: 60,
                    color: PabColors.lilac,
                    alignment: Alignment.center,
                    child: Text(
                      p.initials,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: PabColors.lilacText,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.fullName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: PabColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: PabColors.muted,
                      ),
                    ),
                    if (p.nextSlot != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Próximo horário: ${nextSlotLabel(p.nextSlot!)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PabColors.accentText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (p.topics.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in p.topics.take(5))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: PabColors.soft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      t,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PabColors.softText,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if ((p.description ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              p.description!,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                color: PabColors.ink,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onBook,
              style: FilledButton.styleFrom(
                backgroundColor: PabColors.accent,
                foregroundColor: PabColors.ink,
                minimumSize: const Size(0, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Ver horários',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
