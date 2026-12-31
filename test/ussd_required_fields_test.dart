import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/models/ussd_operation.dart';

/// Un seul champ par information demandée (anomalie M7).
void main() {
  UssdOperation depuisBase(String gabarit, String champs) =>
      UssdOperation.fromDbMap({
        'id': 'mtn_transfert',
        'name': 'Transfert',
        'provider': 'mtn',
        'category': 'Transfert',
        'defaultTemplate': gabarit,
        'requiredFields': champs,
      });

  test('contact enregistré + phone au gabarit : un seul destinataire', () {
    expect(
      depuisBase('*126*1*1*{phone}*{amount}#', '["contact","amount"]')
          .requiredFields,
      ['phone', 'amount'],
    );
  });

  test('gabarit personnalisé : ses champs remplacent ceux d’origine', () {
    final op = UssdOperation(
      id: 'x',
      name: 'Transfert',
      provider: 'mtn',
      defaultTemplate: '*126*{contact}*{amount}#',
      customTemplate: '*126*{phone}*{amount}#',
      requiredFields: ['contact', 'amount'],
    );
    expect(op.requiredFields, ['phone', 'amount']);
  });

  test('sans gabarit, les champs enregistrés sont conservés', () {
    expect(depuisBase('', '["contact"]').requiredFields, ['contact']);
  });
}
