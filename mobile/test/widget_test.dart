import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:experiences_app/models/experience.dart';
import 'package:experiences_app/widgets/category_frames.dart';
import 'package:experiences_app/widgets/experience_masonry_card.dart';
import 'package:experiences_app/widgets/glass_header.dart';
import 'package:experiences_app/screens/menu_screen.dart';

void main() {
  testWidgets('header: Chat, recherche et Griot déclenchent leurs actions', (tester) async {
    var search = 0;
    var chat = 0;
    var griot = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        appBar: GlassHeader(
          isAuthenticated: false,
          onSearchTap: () => search++,
          onMessagesTap: () => chat++,
          onAuthTap: () {},
          onAssistantTap: () => griot++,
        ),
        body: const SizedBox.expand(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chat'));
    await tester.pump();
    expect(chat, 1);

    await tester.tap(find.text('Rechercher...'));
    await tester.pump();
    expect(search, 1);

    await tester.tap(find.text('Griot'));
    await tester.pump();
    expect(griot, 1);
  });

  testWidgets('menu: affiche Réservation et Discussion avec Réservation sélectionné par défaut', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: MenuScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Réservation'), findsOneWidget);
    expect(find.text('Discussion'), findsOneWidget);
    final tabBar = tester.widget<TabBar>(find.byType(TabBar).first);
    expect(tabBar.tabs.length, 2);
    expect(DefaultTabController.of(tester.element(find.byType(TabBar).first)).index, 0);
  });

  testWidgets('les cartes de catégories répondent au toucher', (tester) async {
    String? selected;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HomeCategoryFrames(onCategoryTap: (value) => selected = value)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Culture'));
    await tester.pump();
    expect(selected, 'culture');
  });

  testWidgets('le bouton Réserver déclenche le callback de réservation', (tester) async {
    var reserved = 0;
    const experience = Experience(
      id: 'test-1',
      title: 'Visite culturelle',
      tagline: 'Découverte du patrimoine',
      description: 'Une expérience de découverte.',
      city: 'Ouidah',
      category: 'culture',
      guideName: 'Guide',
      guideId: 'guide-1',
      images: [],
      rating: 4.8,
      duration: '2 h',
      groupSize: '1–8',
      priceFcfa: 5000,
      latitude: 6.36,
      longitude: 2.08,
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 180,
            child: ExperienceMasonryCard(experience: experience, onTap: () => reserved++),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Réserver'));
    await tester.pump();
    expect(reserved, 1);
  });
}
