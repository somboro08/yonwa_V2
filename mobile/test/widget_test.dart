import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:experiences_app/core/constants/app_colors.dart';
import 'package:experiences_app/models/experience.dart';
import 'package:experiences_app/widgets/category_frames.dart';
import 'package:experiences_app/widgets/experience_masonry_card.dart';
import 'package:experiences_app/widgets/glass_header.dart';
import 'package:experiences_app/screens/menu_screen.dart';

void main() {
  testWidgets('header: Chat, recherche et Griot déclenchent leurs actions', (tester) async {
    await tester.view.setPhysicalSize(const Size(390, 844));
    await tester.view.setDevicePixelRatio(1);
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

    await tester.tap(find.text('Chat'));
    await tester.pump();
    expect(chat, 1);

    await tester.tap(find.text('Rechercher...'));
    await tester.pump();
    expect(search, 1);

    await tester.tap(find.text('Griot'));
    await tester.pump();
    expect(griot, 1);

    await tester.view.resetPhysicalSize();
    await tester.view.resetDevicePixelRatio();
  });

  testWidgets('menu: chaque carte déclenche la bonne action', (tester) async {
    var explore = 0, bookings = 0, assistant = 0, voice = 0, favorites = 0, journal = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MenuScreen(
          onExplore: () => explore++,
          onBookings: () => bookings++,
          onAssistant: () => assistant++,
          onVoice: () => voice++,
          onFavorites: () => favorites++,
          onJournal: () => journal++,
        ),
      ),
    ));

    Future<void> tapTile(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pump();
    }

    await tapTile('Explorer');
    await tapTile('Réservations');
    await tapTile('Favoris');
    await tapTile('Carnet de voyage');
    await tapTile('Assistant Griot');
    await tapTile('Assistant vocal');

    expect(explore, 1);
    expect(bookings, 1);
    expect(favorites, 1);
    expect(journal, 1);
    expect(assistant, 1);
    expect(voice, 1);
  });

  testWidgets('les cartes de catégories répondent au toucher', (tester) async {
    String? selected;
    await tester.view.setPhysicalSize(const Size(390, 844));
    await tester.view.setDevicePixelRatio(1);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HomeCategoryFrames(onCategoryTap: (value) => selected = value)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Culture'));
    await tester.pump();
    expect(selected, 'culture');
    await tester.view.resetPhysicalSize();
    await tester.view.resetDevicePixelRatio();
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
