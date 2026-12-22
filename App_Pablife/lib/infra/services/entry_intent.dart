import 'package:shared_preferences/shared_preferences.dart';

/// O que a pessoa queria quando chegou pelo link público dos profissionais
/// (app.pablife.com.br/profissionais): ver a lista ou agendar com alguém.
/// Fica guardado no aparelho durante o cadastro/login e é usado uma vez,
/// quando o Dashboard abre.
class EntryIntent {
  final String? professionalId;

  const EntryIntent._(this.professionalId);

  /// Só abrir a lista de profissionais.
  static const list = EntryIntent._(null);

  static const _key = 'entry_intent';

  bool get isProfessional => professionalId != null;

  String encode() => isProfessional ? 'profissional:$professionalId' : 'lista';

  static EntryIntent? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (raw == 'lista') return list;
    if (raw.startsWith('profissional:')) {
      final id = raw.substring('profissional:'.length).trim();
      return id.isEmpty ? list : EntryIntent._(id);
    }
    return null;
  }

  static EntryIntent professional(String id) => EntryIntent._(id);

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
