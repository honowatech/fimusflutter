import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitrack/l10n/app_localizations.dart';
import 'package:monitrack/models/contact.dart';
import 'package:monitrack/providers/contact_provider.dart';
import 'package:monitrack/widgets/add_contact_bottom_sheet.dart';
import 'package:provider/provider.dart';

class _Contacts extends ContactProvider {
  _Contacts({this.erreur});
  final String? erreur;
  int appels = 0;

  @override
  Future<Contact> addContact(String code, {String? alias}) async {
    appels++;
    if (erreur != null) throw Exception(erreur);
    return Contact(id: 1, name: 'Awa', email: '', userCode: code);
  }
}

/// Feuille d'ajout de contact (anomalie M5).
void main() {
  Future<List<dynamic>> ouvrir(WidgetTester tester, _Contacts contacts,
      {String langue = 'fr', bool allowLabel = true}) async {
    final resultats = <dynamic>[];
    await tester.pumpWidget(ChangeNotifierProvider<ContactProvider>.value(
      value: contacts,
      child: MaterialApp(
        locale: Locale(langue),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => resultats.add(
                  await AddContactBottomSheet.show(context,
                      allowLabel: allowLabel)),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    return resultats;
  }

  final feuille = find.byType(AddContactBottomSheet);

  testWidgets('l’erreur du serveur s’affiche dans la feuille', (tester) async {
    await ouvrir(tester, _Contacts(erreur: 'Aucun utilisateur trouvé'));
    await tester.enterText(find.byType(TextFormField).first, 'inconnu');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();

    expect(
        find.descendant(
            of: feuille, matching: find.text('Aucun utilisateur trouvé')),
        findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('succès : message traduit en anglais', (tester) async {
    final resultats = await ouvrir(tester, _Contacts(), langue: 'en');
    await tester.enterText(find.byType(TextFormField).first, 'awa');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();

    expect(find.text('Contact added'), findsOneWidget);
    expect(feuille, findsNothing);
    expect(resultats.single['mode'], 'fimus');
  });

  testWidgets('libellé : rendu sans appel au serveur', (tester) async {
    final contacts = _Contacts();
    final resultats = await ouvrir(tester, contacts);
    await tester.tap(find.text('Simple libellé'));
    await tester.pumpAndSettle();
    expect(find.text('Nom du libellé'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Coloc');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();

    expect(contacts.appels, 0);
    expect(resultats.single, {'mode': 'label', 'value': 'Coloc'});
  });

  testWidgets('allowLabel: false masque le mode libellé', (tester) async {
    await ouvrir(tester, _Contacts(), allowLabel: false);
    expect(find.text('Simple libellé'), findsNothing);
  });
}
