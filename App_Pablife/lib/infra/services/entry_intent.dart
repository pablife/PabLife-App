import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/utils/next_slot_label.dart';

/// O que a pessoa queria quando chegou pelo link público dos profissionais
/// (app.pablife.com.br/profissionais): ver a lista, ver um profissional ou
/// marcar um horário. Fica guardado no aparelho durante o cadastro, o login
/// e o pagamento do plano, e é usado quando o Dashboard abre.
class EntryIntent {
  final String? professionalId;
  final String? professionalName;

  /// Horário escolhido (só quando a pessoa escolheu um).
  final String? timeId;
  final DateTime? slotStart;

  const EntryIntent._({
    this.professionalId,
    this.professionalName,
    this.timeId,
    this.slotStart,
  });

  /// Só abrir a lista de profissionais.
  static const list = EntryIntent._();

  static EntryIntent professional(String id) =>
      EntryIntent._(professionalId: id);

  static EntryIntent slot({
    required String professionalId,
    required String professionalName,
    required String timeId,
    required DateTime start,
  }) => EntryIntent._(
    professionalId: professionalId,
    professionalName: professionalName,
    timeId: timeId,
    slotStart: start,
  );

  static const _key = 'entry_intent';

  /// Já mandamos a pessoa para os planos nesta abertura do app (não insistir
  /// toda vez que ela voltar ao Dashboard sem assinar).
  static bool plansShown = false;

  bool get isProfessional => professionalId != null;
  bool get hasSlot => isProfessional && timeId != null && slotStart != null;

  /// "com Ana Souza (Ter, 23/12 às 14:00)", para os avisos do cadastro.
  String? slotSummary({DateTime? now}) {
    if (!hasSlot) return null;
    final when = nextSlotLabel(slotStart!, now: now);
    final name = professionalName;
    return name == null ? '($when)' : 'com $name ($when)';
  }

  /// O horário já passou: vale só como "ver o profissional".
  bool isExpired(DateTime now) => hasSlot && !slotStart!.isAfter(now);

  String encode() => jsonEncode({
    if (professionalId != null) 'professional_id': professionalId,
    if (professionalName != null) 'professional_name': professionalName,
    if (timeId != null) 'time_id': timeId,
    if (slotStart != null) 'slot_start': slotStart!.toUtc().toIso8601String(),
  });

  static EntryIntent? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (raw == 'lista') return list;
    if (raw.startsWith('profissional:')) {
      final id = raw.substring('profissional:'.length).trim();
      return id.isEmpty ? list : professional(id);
    }
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      String? text(String key) {
        final value = map[key]?.toString().trim();
        return value == null || value.isEmpty ? null : value;
      }

      return EntryIntent._(
        professionalId: text('professional_id'),
        professionalName: text('professional_name'),
        timeId: text('time_id'),
        slotStart: DateTime.tryParse(text('slot_start') ?? '')?.toLocal(),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(EntryIntent intent) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, intent.encode());
  }

  static Future<EntryIntent?> peek() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(_key));
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
