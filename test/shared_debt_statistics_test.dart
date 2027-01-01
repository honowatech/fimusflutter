import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/providers/expense_provider.dart';
import 'package:monitrack/services/sync_service.dart';
import 'package:monitrack/utils/api_client.dart';
import 'package:monitrack/utils/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'balance_test_helpers.dart';
import 'sync_fake_dio.dart';

/// Décision de la recette de janvier 2027 : le mouvement de caisse du
/// créancier compte aussi dans les statistiques du débiteur, à condition
/// d'être effectué sur la dette partagée.
///
/// Le tri se fait au serveur, qui n'envoie que ces lignes
/// (`SyncPullExpenseAccountTest`) ; ici, ce qu'en fait l'application.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initialiserSqfliteFfi);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      ApiConfig.env.scoped('auth_active_user_id'): '2',
      ApiConfig.env.scoped('auth_sessions'): jsonEncode([
        {'id': 2, 'name': 'Awa'},
      ]),
    });
    FlutterSecureStorage.setMockInitialValues({});
    await preparerBase();
  });

  tearDown(ApiClient.debugReset);

  /// Ligne du `sync/pull` d'Awa (2) ; Boutique (1) est le créancier.
  Map<String, dynamic> ligne(
    String id,
    double montant, {
    String type = 'expense',
    String titre = 'Prêt',
    int createur = 1,
    bool caisse = true,
    bool prevue = false,
  }) =>
      {
        'uuid': id,
        'title': titre,
        'amount': '$montant',
        'type': type,
        'category': 'Dette',
        'date': '2027-01-01T10:00:00',
        'account_id': createur == 1 ? 'caisse-boutique' : null,
        'creator_id': '$createur',
        'creator_name': createur == 1 ? 'Boutique' : 'Awa',
        'debtor_user_id': createur == 1 ? 2 : null,
        'debt_tag': createur == 1 ? 'Boutique' : null,
        'is_linked_to_cash_flow': caisse,
        'is_planned': prevue,
      };

  test('seuls les mouvements de la dette comptent, vus du débiteur', () async {
    ApiClient.debugOverride(dioFeint((options) => reponseJson(options, {
          'accounts': [],
          'expenses': [
            ligne('pret', 10000),
            ligne('remboursement', 4000,
                type: 'income', titre: 'Remboursement perçu'),
            // Sur la dette, mais sans argent sorti de la caisse.
            ligne('hors-caisse', 700, caisse: false),
            ligne('echeance', 900, caisse: false, prevue: true),
            // Dépense personnelle d'Awa.
            ligne('perso', 1500, titre: 'Course', createur: 2),
          ],
        })));
    expect((await (SyncService()..resetPushLock()).pull()).success, isTrue);

    final depenses = ExpenseProvider();
    await depenses.loadData();
    final debut = DateTime(2026, 12, 31);
    final fin = DateTime(2027, 1, 2);

    // Le prêt du créancier est une entrée pour Awa, son remboursement une
    // sortie ; les lignes hors caisse ne comptent pas.
    expect(
      depenses.getFilteredExpenses(debut, fin).map((e) => e.id),
      unorderedEquals(['pret', 'remboursement', 'perso']),
    );
    expect(depenses.getTotalIncomes(debut, fin), 10000);
    expect(depenses.getTotalExpenses(debut, fin), 4000 + 1500);

    // Le solde de la dette, lui, porte toutes ses lignes non prévues.
    expect(depenses.getDebtBalance('Boutique'), -(10000 - 4000 + 700));
  });
}
