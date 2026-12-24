import 'package:flutter_test/flutter_test.dart';
import 'package:vyuhbhed/core/app_state.dart';
import 'package:vyuhbhed/features/coach/coach_engine.dart';
import 'package:vyuhbhed/features/coach/coach_strings.dart';
import 'package:vyuhbhed/features/coach/rules_coach.dart';

void main() {
  const coach = RulesCoach();
  const hard = 'Describe the hardest problem you solved recently.';

  group('questions', () {
    test('every round has its own bank, in both languages', () {
      final openers = <String>{};
      for (final r in InterviewRound.values) {
        final qs = coach.questions(r.id, seed: 3);
        expect(qs, hasLength(RulesCoach.questionsPerMock));
        expect({for (final q in qs) q.en}, hasLength(qs.length));
        openers.add(qs.first.en);
        for (final q in qs) {
          expect(q.text(true), matches(RegExp(r'[ऀ-ॿ]')));
          expect(q.lookingFor(false), isNotEmpty);
          expect(q.lookingFor(true), matches(RegExp(r'[ऀ-ॿ]')));
        }
      }
      expect(openers, hasLength(InterviewRound.values.length));
    });
  });

  group('scoring reads the answer', () {
    test('a strong story beats filler, and filler beats nothing', () {
      final strong = coach.score(
          question: hard,
          answer:
              'When our app crashed for users on Android 10, I first pulled the logs and saw that 38% of crashes came from one Bluetooth callback. I decided to move it off the main thread, then wrote a test that replayed the logs. Before that we lost about 200 sessions a day. As a result crashes dropped to 2% in one release.');
      final filler = coach.score(
          question: hard,
          answer:
              'I am a hardworking team player and passionate about work and I always give my best in every situation that comes to me.');
      final nothing = coach.score(question: hard, answer: 'ok');
      expect(strong.structure + strong.specificity, greaterThanOrEqualTo(9));
      expect(filler.structure + filler.specificity, lessThanOrEqualTo(4));
      expect(nothing.structure, 1);
      expect(filler.feedback, contains('hardworking'));
    });

    test('numbers alone cannot rescue a one-line answer', () {
      final s = coach.score(question: hard, answer: '40% 200 users 3 days');
      expect(s.structure + s.specificity, lessThanOrEqualTo(3));
    });

    test('salary and "questions for us" are not judged as stories', () {
      final salary = coach.score(
          question: 'What are your salary expectations?',
          answer:
              'Based on the market for this role and my nine years of experience I am looking at 38 to 44 LPA fixed.');
      expect(salary.structure + salary.specificity, greaterThanOrEqualTo(8));
      final ask = coach.score(
          question: 'Do you have any questions for us?',
          answer:
              'How does the team measure success in the first 90 days? What is the next step?');
      expect(ask.structure + ask.specificity, greaterThanOrEqualTo(7));
    });

    test('a Hindi answer is scored, with Hindi feedback', () {
      final s = coach.score(
          question: 'ऐसा समय बताइए जब आप असफल रहे।',
          answer: 'मैंने काम किया',
          hindi: true);
      expect(s.feedback, matches(RegExp(r'[ऀ-ॿ]')));
      expect(s.feedback, isNot(contains('Aim for')));
    });
  });

  group('resume', () {
    const resume = 'Asha Rao\nasha@example.com 98765 43210\n'
        'Date of Birth: 1 Jan 1995\n'
        '- Responsible for the mobile app of the company\n'
        '- Worked on payment gateway integration\n'
        '- Built CI that cut release time 40%\n'
        '- Helped the QA team in testing\n';

    test('names real problems and quotes the real line', () {
      final r = coach.reviewResume(resume: resume);
      final all = r.fixes.join('\n');
      expect(all, contains('1 of 4 work lines have a number'));
      expect(all, contains('Responsible for the mobile app'));
      expect(all, contains('date of birth'));
      expect(all, isNot(contains('No email')));
      expect(all, isNot(contains('No phone')));
    });

    test('lists only skills the posting has and the resume lacks', () {
      expect(
          coach.missingKeywords('Built apps in Flutter and JavaScript',
              'We need Flutter, Java and Go. Google Ads is a plus.'),
          unorderedEquals(['Java', 'Go', 'Google Ads']));
      expect(coach.missingKeywords('Flutter', ''), isEmpty);
      expect(coach.missingKeywords('x', 'Ready to go the extra mile'), isEmpty);
    });
  });

  group('ask', () {
    test('every quick prompt on the screen has a written answer', () {
      for (final l in AppLanguage.values) {
        final t = T.forLanguage(l);
        for (final p in [
          t.promptRejected,
          t.promptStuck,
          t.promptSalary,
          t.promptBuyout,
          t.promptCounter,
          t.promptPanic
        ]) {
          final a = coach.ask(p, hindi: l == AppLanguage.hi);
          expect(RulesCoach.isFallback(a), isFalse, reason: p);
        }
      }
    });

    test('says so when it has no answer', () {
      final a = coach.ask('What is the capital of France?');
      expect(RulesCoach.isFallback(a), isTrue);
      expect(a, startsWith('I do not have a written answer'));
    });
  });
}
