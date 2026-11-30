import 'package:flutter_test/flutter_test.dart';
import 'package:pablife/shared/utils/professional_whatsapp.dart';

void main() {
  late List<String> fetched;
  late List<Uri> launched;
  late List<bool> locked;

  setUp(() {
    fetched = [];
    launched = [];
    locked = [];
    ProfessionalWhatsApp.fetchOverride = (id) async {
      fetched.add(id);
      return '(85) 99999-0000';
    };
    ProfessionalWhatsApp.launchOverride = (uri) async {
      launched.add(uri);
      return true;
    };
    ProfessionalWhatsApp.onLockedOverride = (isTrial, _) => locked.add(isTrial);
  });

  tearDown(() {
    ProfessionalWhatsApp.fetchOverride = null;
    ProfessionalWhatsApp.launchOverride = null;
    ProfessionalWhatsApp.onLockedOverride = null;
  });

  test('sem plano: mostra o aviso e nem pede o número ao banco', () async {
    await ProfessionalWhatsApp.open(
      professionalUserId: 'pro',
      hasPlan: false,
      isTrial: false,
    );
    expect(locked, [false]);
    expect(fetched, isEmpty);
    expect(launched, isEmpty);
  });

  test('no trial: aviso de trial', () async {
    await ProfessionalWhatsApp.open(
      professionalUserId: 'pro',
      hasPlan: false,
      isTrial: true,
    );
    expect(locked, [true]);
    expect(launched, isEmpty);
  });

  test('com plano: pega o número no banco e abre o WhatsApp', () async {
    await ProfessionalWhatsApp.open(professionalUserId: 'pro', hasPlan: true);
    expect(fetched, ['pro']);
    expect(launched.single.toString(), 'https://wa.me/5585999990000');
    expect(locked, isEmpty);
  });

  test('link: põe o 55 só quando falta', () {
    expect(
      ProfessionalWhatsApp.link('5585999990000').toString(),
      'https://wa.me/5585999990000',
    );
    expect(ProfessionalWhatsApp.link(''), isNull);
    expect(ProfessionalWhatsApp.link(null), isNull);
  });
}
