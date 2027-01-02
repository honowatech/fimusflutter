import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:monitrack/models/account.dart';
import 'package:monitrack/providers/account_provider.dart';
import 'package:monitrack/providers/contact_provider.dart';
import 'package:monitrack/providers/expense_provider.dart';
import 'package:monitrack/widgets/share_account_dialog.dart';
import 'package:provider/provider.dart';

class _Comptes extends AccountProvider {
  _Comptes({this.enPanne = false});
  final bool enPanne;
  final actions = <String>[];
  var membres = [
    {'id': 2, 'name': 'Awa', 'email': ''},
    {'id': 3, 'name': 'Paul', 'email': ''},
  ];

  @override
  Future<void> loadData() async {}

  @override
  Future<List<Map<String, dynamic>>> getAccountMembers(String id) async =>
      membres;

  @override
  Future<void> removeMember(String accountId, int memberId) async {
    actions.add('retirer $memberId');
    if (enPanne) throw Exception('hors ligne');
    membres = membres.where((m) => m['id'] != memberId).toList();
  }

  @override
  Future<void> leaveAccount(String accountId, int userId) async {
    actions.add('quitter $userId');
    if (enPanne) throw Exception('hors ligne');
  }
}

class _Operations extends ExpenseProvider {
  int synchros = 0;

  @override
  String? get currentUserId => '2';

  @override
  Future<void> loadData() async {}

  @override
  Future<void> syncAndReloadAll({required AccountProvider accountProvider}) async =>
      synchros++;
}

/// Retirer un membre (propriétaire) et quitter un compte (membre).
void main() {
  final compte = Account(id: 'c1', name: 'Maison', isShared: true, ownerId: 1);

  Future<({List<bool> retours, _Operations operations})> ouvrir(
      WidgetTester tester, _Comptes comptes,
      {required bool proprietaire}) async {
    final retours = <bool>[];
    final operations = _Operations();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AccountProvider>.value(value: comptes),
        ChangeNotifierProvider<ContactProvider>(create: (_) => ContactProvider()),
        ChangeNotifierProvider<ExpenseProvider>.value(value: operations),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => retours.add(
                  await showShareAccountDialog(context, compte, proprietaire)),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    return (retours: retours, operations: operations);
  }

  testWidgets('le propriétaire retire un membre après confirmation',
      (tester) async {
    final comptes = _Comptes();
    await ouvrir(tester, comptes, proprietaire: true);
    expect(find.text('Quitter le compte'), findsNothing);

    await tester.tap(find.byTooltip('Retirer').first);
    await tester.pumpAndSettle();
    expect(find.text('Retirer Awa de ce compte ?'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(comptes.actions, isEmpty);

    await tester.tap(find.byTooltip('Retirer').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Retirer'));
    await tester.pumpAndSettle();
    expect(comptes.actions, ['retirer 2']);
    expect(find.text('Awa'), findsNothing);
    expect(find.text('Paul'), findsOneWidget);
  });

  testWidgets('un membre quitte le compte, sans pouvoir retirer les autres',
      (tester) async {
    final comptes = _Comptes();
    final vue = await ouvrir(tester, comptes, proprietaire: false);
    expect(find.byTooltip('Retirer'), findsNothing);

    await tester.tap(find.text('Quitter le compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Quitter le compte'));
    await tester.pumpAndSettle();

    expect(comptes.actions, ['quitter 2']);
    expect(vue.operations.synchros, 1);
    expect(vue.retours, [true]);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('hors ligne : message, et le compte reste', (tester) async {
    final vue =
        await ouvrir(tester, _Comptes(enPanne: true), proprietaire: false);
    await tester.tap(find.text('Quitter le compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Quitter le compte'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Modification impossible'), findsOneWidget);
    expect(vue.operations.synchros, 0);
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(vue.retours, [false]);
  });
}
