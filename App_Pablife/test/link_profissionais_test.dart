import 'package:flutter_test/flutter_test.dart';
import 'package:pablife/infra/services/entry_intent.dart';
import 'package:pablife/modules/public_professionals/public_professionals_page.dart';

void main() {
  group('link público dos profissionais', () {
    test('perfil público: área, conselho e iniciais', () {
      final p = PublicProfessional.fromMap({
        'professional_id': 'p1',
        'full_name': 'Ana Maria Souza',
        'professional_type': 'psychologist',
        'topics': ['Ansiedade', 'Autoestima'],
        'council_number': '12345',
        'council_region': '11',
        'next_slot_at': '2026-12-23T19:00:00Z',
      });
      expect(p.area, 'Psicologia');
      expect(p.council, 'CRP 11/12345');
      expect(p.initials, 'AM');
      expect(p.topics, ['Ansiedade', 'Autoestima']);
      expect(p.nextSlot, isNotNull);

      final n = PublicProfessional.fromMap({
        'professional_id': 'p2',
        'full_name': 'Bruno Lima',
        'professional_type': 'nutritionist',
        'council_number': '6/999',
      });
      expect(n.area, 'Nutrição');
      expect(n.council, 'CRN 6/999');
      expect(n.nextSlot, isNull);
    });

    test('pedido guardado: lista ou profissional escolhido', () {
      expect(EntryIntent.decode('lista')!.isProfessional, isFalse);
      final i = EntryIntent.decode(EntryIntent.professional('abc').encode())!;
      expect(i.professionalId, 'abc');
      expect(EntryIntent.decode(null), isNull);
      expect(EntryIntent.decode('outra-coisa'), isNull);
    });
  });
}
