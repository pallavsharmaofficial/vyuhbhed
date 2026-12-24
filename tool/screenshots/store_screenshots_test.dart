import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyuhbhed/features/coach/profile.dart';
import 'package:vyuhbhed/features/coach/tracker.dart';

import '../../test/support/harness.dart';

/// Renders the store screenshots from the real screens, with invented data.
/// Lives outside `test/` so the ordinary test run does not compare pixels.
///
///     flutter test --update-goldens tool/screenshots
///
/// Output: store/screenshots/, 1080x1920, which both stores accept.
void main() {
  setUpAll(_loadFonts);

  Future<TestApp> start(WidgetTester tester, String language) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final app = await pumpApp(tester, seed: onboardedSeed(language: language));
    final hindi = language == 'hi';
    await app.container.read(profileProvider.notifier).save(CoachProfile(
          name: hindi ? 'आशा' : 'Asha',
          currentRole: 'Flutter Developer',
          targetRole: 'Senior Flutter Developer',
          yearsExperience: 6,
          location: 'Pune',
          skills: 'Flutter, Dart, Firebase',
          noticeEnd: DateTime.now().add(const Duration(days: 34)),
          applicationsPerDay: 3,
        ));
    final apps = app.container.read(applicationsProvider.notifier);
    for (final (company, role, stage) in const [
      ('Banyan Labs', 'Senior Flutter Developer', AppStage.interview),
      ('Rivet Software', 'Mobile Lead', AppStage.screening),
      ('Tulsi Health', 'Flutter Developer', AppStage.applied),
      ('Monsoon Apps', 'Senior Mobile Engineer', AppStage.offer),
    ]) {
      final a = await apps.add(company: company, role: role);
      await apps.setStage(a.id, stage);
    }
    await tester.pumpAndSettle();
    return app;
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
      for (final e in find.byType(DecoratedBox).evaluate()) {
        final d = (e.widget as DecoratedBox).decoration;
        if (d is BoxDecoration && d.image != null) {
          await precacheImage(d.image!.image, e);
        }
      }
    });
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../../store/screenshots/$name.png'));
  }

  for (final lang in ['en', 'hi']) {
    final hindi = lang == 'hi';

    testWidgets('$lang today', (tester) async {
      await start(tester, lang);
      await shoot(tester, '$lang-1-today');
    });

    testWidgets('$lang mock interview', (tester) async {
      final app = await start(tester, lang);
      app.push('/mock');
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byType(TextField),
          hindi
              ? 'अभी मैं 6 लोगों की टीम में Flutter ऐप सँभालती हूँ। पहले मैंने Firebase से चैट बनाई, फिर क्रैश 4% से 1% किए। अब मुझे बड़ी ज़िम्मेदारी चाहिए, इसलिए यह भूमिका।'
              : 'I currently lead our Flutter app in a team of 6. First I built chat on Firebase, then I cut crashes from 4% to 1%. Now I want to own a larger product, so this role fits.');
      await tester.pumpAndSettle();
      await tapVisible(
          tester, find.text(hindi ? 'मेरा जवाब जाँचो' : 'Score my answer'));
      await shoot(tester, '$lang-2-mock');
    });

    testWidgets('$lang resume', (tester) async {
      final app = await start(tester, lang);
      app.push('/resume');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, _resume);
      await tester.enterText(find.byType(TextField).last,
          'Senior Flutter Developer. Dart, Kotlin, CI/CD, GraphQL, Unit testing.');
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text(hindi ? 'समीक्षा करो' : 'Review it'));
      await tester.drag(find.byType(ListView).last, const Offset(0, -420));
      await tester.pumpAndSettle();
      await shoot(tester, '$lang-3-resume');
    });

    testWidgets('$lang track', (tester) async {
      final app = await start(tester, lang);
      app.go('/track');
      await tester.pumpAndSettle();
      await shoot(tester, '$lang-4-track');
    });

    testWidgets('$lang coach', (tester) async {
      final app = await start(tester, lang);
      app.go('/coach');
      await tester.pumpAndSettle();
      await tester.tap(find.text(
          hindi ? 'सैलरी कैसे नेगोशिएट करूँ?' : 'How do I negotiate salary?'));
      await tester.pumpAndSettle();
      await shoot(tester, '$lang-5-coach');
    });

    testWidgets('$lang jobs', (tester) async {
      final app = await start(tester, lang);
      app.push('/jobs');
      await tester.pumpAndSettle();
      await shoot(tester, '$lang-6-jobs');
    });
  }
}

const _resume =
    'Asha Rao\nasha@example.com  98765 43210\nSkills: Flutter, Dart\n'
    '- Responsible for the mobile app of the company\n'
    '- Worked on payment gateway integration for the store\n'
    '- Built a release pipeline that cut release time by 40%\n'
    '- Helped the QA team with testing before each release\n'
    '- Wrote the design notes the team still uses for new screens\n';

Future<void> _loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}
