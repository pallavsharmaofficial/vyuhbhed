import 'dart:math';

/// What Vyuhbhed can say with no AI model at all.
///
/// The engine that used to sit here returned the same score and the same
/// invented resume bullet whatever you typed. That is a demo, not a product:
/// someone practising for a real interview would have been told 5/10 for an
/// answer nobody read. Everything in this file looks at the actual text and
/// only claims what a rule can know: length, order, numbers, ownership,
/// missing sections, missing keywords. It never says an answer is correct.
///
/// Pure Dart on purpose. No Flutter import, so it is testable anywhere.
class RulesCoach {
  const RulesCoach();

  static const questionsPerMock = 6;

  // ── Mock interview ────────────────────────────────────────────────────────

  /// Six questions for [round] (`hr`, `technical`, `managerial`,
  /// `behavioural`). The first is always the round's opener; the rest are
  /// drawn from the bank so a second mock is not the same mock.
  List<RuleQuestion> questions(String round, {int? seed}) {
    final bank = _bank[round] ?? _bank['hr']!;
    final rest = bank.skip(1).toList()..shuffle(Random(seed));
    return [bank.first, ...rest.take(questionsPerMock - 1)];
  }

  static QuestionKind kindOf(String question) {
    for (final round in _bank.values) {
      for (final q in round) {
        if (q.en == question || q.hi == question) return q.kind;
      }
    }
    return QuestionKind.story;
  }

  RuleScore score({
    required String question,
    required String answer,
    String skills = '',
    bool hindi = false,
  }) {
    final kind = kindOf(question);
    final text = answer.trim();
    final lower = text.toLowerCase().replaceAll('’', "'");
    final words = _words(text);
    final n = words.length;

    final numbers = _number.allMatches(text).length;
    final owns = _ownership.hasMatch(lower);
    final sequence = _sequence.hasMatch(lower);
    final result = _result.hasMatch(lower);
    final vague = [
      for (final w in _buzzwords)
        if (lower.contains(w)) w
    ];
    final named = _namedThings(text, skills);

    final notes = <String>[];
    void note(String en, String hi) => notes.add(hindi ? hi : en);

    if (kind == QuestionKind.askThem) {
      final asked = '?'.allMatches(text).length;
      final about = _askTopics.hasMatch(lower);
      if (asked == 0) {
        note('Write the actual questions you would ask, each ending in “?”.',
            'वे सवाल लिखिए जो आप सच में पूछेंगे, हर एक “?” के साथ।');
      } else if (asked == 1) {
        note('One question is thin. Prepare two or three.',
            'एक सवाल कम है। दो-तीन तैयार रखिए।');
      }
      if (!about) {
        note('Ask about the team, how success is measured, or the next step.',
            'टीम, सफलता कैसे मापी जाती है, या अगले कदम के बारे में पूछिए।');
      }
      return RuleScore(
        structure: _clamp(1 + min<int>(asked, 3) + (asked >= 2 ? 1 : 0)),
        specificity: _clamp(
            1 + (about ? 2 : 0) + (n >= 15 ? 1 : 0) + (named > 0 ? 1 : 0)),
        feedback: _feedback(notes, hindi),
      );
    }

    if (kind == QuestionKind.salary) {
      final range = _range.hasMatch(lower);
      final basis = _basis.hasMatch(lower);
      if (numbers == 0) {
        note('Give a number. A range is easier to discuss than “as per norms”.',
            'संख्या बताइए। “नियम के अनुसार” से रेंज बेहतर है।');
      } else if (!range) {
        note('Give a range, with the lowest figure one you would accept.',
            'रेंज दीजिए, जिसकी सबसे कम संख्या आपको मंज़ूर हो।');
      }
      if (!basis) {
        note(
            'Say what the figure rests on: market rate, the role, your experience.',
            'बताइए यह संख्या किस पर टिकी है: बाज़ार, भूमिका, आपका अनुभव।');
      }
      return RuleScore(
        structure: _clamp(
            1 + (n >= 12 ? 1 : 0) + (n <= 120 ? 1 : 0) + (basis ? 2 : 0)),
        specificity: _clamp(
            1 + (numbers > 0 ? 2 : 0) + (range ? 1 : 0) + (basis ? 1 : 0)),
        feedback: _feedback(notes, hindi),
      );
    }

    // Everything else is judged as a spoken answer: long enough to land,
    // short enough to hold, with an order, a decision and an outcome.
    final minWords = kind == QuestionKind.short ? 25 : 50;
    final maxWords = kind == QuestionKind.short ? 160 : 260;
    if (n < minWords) {
      note(
          'That is $n word${n == 1 ? '' : 's'}. Aim for $minWords to $maxWords, about one to two minutes aloud.',
          'यह $n शब्द हैं। $minWords से $maxWords शब्द रखिए, बोलने में एक-दो मिनट।');
    } else if (n > maxWords) {
      note('$n words is long. Cut it to under $maxWords.',
          '$n शब्द ज़्यादा हैं। $maxWords से कम कीजिए।');
    }
    if (kind == QuestionKind.story && !result) {
      note('Say how it ended: what changed because of you.',
          'बताइए अंत क्या हुआ: आपकी वजह से क्या बदला।');
    }
    if (vague.isNotEmpty) {
      note('Replace “${vague.first}” with an example that proves it.',
          '“${vague.first}” की जगह ऐसा उदाहरण दीजिए जो इसे साबित करे।');
    }
    if (!owns) {
      note('Say what you did yourself, using “I built”, “I decided”, “I led”.',
          'बताइए आपने ख़ुद क्या किया: “मैंने बनाया”, “मैंने तय किया”।');
    }
    if (kind == QuestionKind.story && numbers == 0) {
      note('Add one number: people, days, percent, rupees or users.',
          'एक संख्या जोड़िए: लोग, दिन, प्रतिशत, रुपये या यूज़र।');
    }
    var structure = 1;
    if (n >= minWords) structure++;
    if (n >= minWords && n <= maxWords) structure++;
    if (sequence || kind == QuestionKind.short && n >= minWords) structure++;
    if (result || kind == QuestionKind.short && owns) structure++;

    var specificity = 1;
    if (numbers > 0) specificity++;
    if (numbers > 1) specificity++;
    if (named > 0) specificity++;
    if (owns) specificity++;
    if (vague.length > 1) specificity--;

    // A one-line answer cannot score well however many numbers it carries.
    if (n < 12) {
      structure = 1;
      specificity = min(specificity, 2);
    }
    return RuleScore(
      structure: _clamp(structure),
      specificity: _clamp(specificity),
      feedback: _feedback(notes, hindi),
    );
  }

  static String _feedback(List<String> notes, bool hindi) => notes.isEmpty
      ? (hindi
          ? 'लंबाई, क्रम और विवरण ठीक हैं। अब इसे बिना पढ़े बोलकर देखिए।'
          : 'Length, order and detail all look right. Now say it aloud without reading.')
      : notes.take(3).join(' ');

  // ── Resume ────────────────────────────────────────────────────────────────

  RuleReview reviewResume({
    required String resume,
    String jobDescription = '',
    bool hindi = false,
  }) {
    final text = resume.trim();
    final lower = text.toLowerCase().replaceAll('’', "'");
    final words = _words(text).length;
    final fixes = <String>[];
    void fix(String en, String hi) => fixes.add(hindi ? hi : en);

    final work = _workLines(text);
    final withNumber = work.where(_hasImpactNumber).length;
    final weak = [
      for (final l in work)
        if (_weakOpener.hasMatch(l.toLowerCase())) l
    ];

    if (work.length >= 3 && withNumber * 2 < work.length) {
      fix('$withNumber of ${work.length} work lines have a number. Get to at least half: users, percent, time or money.',
          '${work.length} में से $withNumber काम की पंक्तियों में संख्या है। कम से कम आधी में लाइए: यूज़र, प्रतिशत, समय या पैसा।');
    }
    if (weak.isNotEmpty) {
      final sample = _shorten(weak.first);
      fix('${weak.length} line${weak.length == 1 ? '' : 's'} open weakly, for example “$sample”. Start with what you did: Built, Led, Cut, Shipped.',
          '${weak.length} पंक्तियाँ कमज़ोर शुरू होती हैं, जैसे “$sample”। शुरुआत काम से कीजिए: Built, Led, Cut, Shipped.');
    }
    if (!_email.hasMatch(text)) {
      fix('No email address found. Put it at the top.',
          'ईमेल नहीं मिला। सबसे ऊपर लिखिए।');
    }
    if (!_phone.hasMatch(text)) {
      fix('No phone number found. Recruiters in India usually call first.',
          'फ़ोन नंबर नहीं मिला। भारत में रिक्रूटर अक्सर पहले कॉल करते हैं।');
    }
    if (_personal.hasMatch(lower)) {
      fix('Remove personal details such as date of birth, marital status or father’s name. Private employers do not need them at this stage.',
          'जन्मतिथि, वैवाहिक स्थिति या पिता का नाम जैसी निजी जानकारी हटाइए। निजी कंपनियों को इस चरण में इसकी ज़रूरत नहीं।');
    }
    if (words > 900) {
      fix('About $words words is long. Two pages is the usual limit.',
          'लगभग $words शब्द ज़्यादा हैं। आम सीमा दो पेज है।');
    } else if (words < 150) {
      fix('About $words words is thin. Add what you built and what it changed.',
          'लगभग $words शब्द कम हैं। जोड़िए कि क्या बनाया और उससे क्या बदला।');
    }
    if (!_skillsHeading.hasMatch(lower)) {
      fix('No Skills section found. Many screening tools search for one.',
          'Skills अनुभाग नहीं मिला। कई स्क्रीनिंग टूल इसे खोजते हैं।');
    }
    final buzz = [
      for (final w in _buzzwords)
        if (lower.contains(w)) w
    ];
    if (buzz.isNotEmpty) {
      fix('Cut filler such as “${buzz.take(3).join('”, “')}”. Show it with a result instead.',
          '“${buzz.take(3).join('”, “')}” जैसे शब्द हटाइए। इनकी जगह नतीजा दिखाइए।');
    }
    if (_references.hasMatch(lower)) {
      fix('Drop the “references” or “declaration” lines. They use space and add nothing.',
          '“References” या “declaration” वाली पंक्तियाँ हटाइए। वे जगह लेती हैं, कुछ जोड़ती नहीं।');
    }

    final missing = missingKeywords(text, jobDescription);
    final verdict = fixes.isEmpty
        ? (hindi
            ? 'बुनियादी जाँच में कोई समस्या नहीं मिली।'
            : 'No basic problems found.')
        : (hindi
            ? '${fixes.length} चीज़ें सुधारनी हैं।'
            : fixes.length == 1
                ? 'One thing to fix.'
                : '${fixes.length} things to fix.');
    final note = hindi
        ? 'यह नियमों पर आधारित जाँच है। यह आपके अनुभव का मूल्यांकन नहीं करती।'
        : 'This is a rule-based check. It does not judge your experience.';
    return RuleReview(
      verdict: '$verdict $note',
      fixes: fixes.take(6).toList(),
      missingKeywords: missing,
    );
  }

  /// Skills named in [jobDescription] that [resume] never mentions.
  List<String> missingKeywords(String resume, String jobDescription) {
    if (jobDescription.trim().isEmpty) return const [];
    return [
      for (final k in _skills)
        if (_mentions(jobDescription, k) && !_mentions(resume, k)) k
    ].take(12).toList();
  }

  // ── Ask the coach ─────────────────────────────────────────────────────────

  /// A written answer for the subject [question] is about, or the list of
  /// subjects covered when it matches none. It never pretends to have
  /// understood something it did not.
  String ask(String question, {bool hindi = false}) {
    final q = question.toLowerCase().replaceAll('’', "'");
    for (final t in _topics) {
      if (t.match.hasMatch(q)) return hindi ? t.hi : t.en;
    }
    return hindi ? _fallbackHi : _fallbackEn;
  }

  static bool isFallback(String answer) =>
      answer == _fallbackEn || answer == _fallbackHi;

  // ── Text helpers ──────────────────────────────────────────────────────────

  static int _clamp(int v) => v.clamp(1, 5);

  static List<String> _words(String s) => [
        for (final w in s.split(RegExp(r'\s+')))
          if (w.isNotEmpty) w
      ];

  static String _shorten(String line) {
    final w = _words(line.replaceFirst(_bullet, ''));
    return w.length <= 6 ? w.join(' ') : '${w.take(6).join(' ')}…';
  }

  /// Lines that describe work, as opposed to headings, contact details and
  /// dates: bulleted, or a sentence of at least six words.
  static List<String> _workLines(String text) => [
        for (final raw in text.split('\n'))
          if (raw.trim() case final l
              when l.isNotEmpty &&
                  !_email.hasMatch(l) &&
                  !_personal.hasMatch(l.toLowerCase()) &&
                  !_references.hasMatch(l.toLowerCase()) &&
                  _words(l).length >= (_bullet.hasMatch(l) ? 3 : 6))
            l.replaceFirst(_bullet, '').trim()
      ];

  /// A figure that says something, not a year or a date range.
  static bool _hasImpactNumber(String line) {
    final stripped = line.replaceAll(RegExp(r'\b(19|20)\d{2}\b'), '');
    return RegExp(r'\d').hasMatch(stripped);
  }

  /// Tools or proper names: the candidate's own skills, any known skill, or a
  /// capitalised word that does not merely start a sentence.
  static int _namedThings(String text, String skills) {
    var n = 0;
    for (final s in skills.split(',')) {
      if (s.trim().length > 1 && _mentions(text, s.trim())) n++;
    }
    for (final s in _skills) {
      if (_mentions(text, s)) n++;
    }
    n += RegExp(r'[a-z,;]\s+(?!I\b)[A-Z][A-Za-z]{2,}').allMatches(text).length;
    return n;
  }

  /// Whole-term match, so “Go” is not found in “Google” and “Java” is not
  /// found in “JavaScript”. Short names must match case exactly: “Go”, “C”
  /// and “R” are otherwise ordinary letters and words.
  static bool _mentions(String text, String term) =>
      RegExp('(?<![A-Za-z0-9+#.])${RegExp.escape(term)}(?![A-Za-z0-9+#])',
              caseSensitive: term.length <= 3)
          .hasMatch(text);

  static final _bullet = RegExp(r'^\s*(?:[•●▪◦‣*·–—-]|\d{1,2}[.)])\s+');
  static final _number = RegExp(r'\d+(?:[.,]\d+)*');
  static final _range = RegExp(
      r'\d+(?:\.\d+)?\s*(?:l|lpa|lakhs?|k|लाख)?\s*(?:-|–|to|and|से)\s*(?:₹|rs\.?|inr)?\s*\d+');
  static final _email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.]+');
  static final _phone =
      RegExp(r'(?:\+?91[\s-]?)?[6-9]\d{2}[\s-]?\d{2,3}[\s-]?\d{4,5}');
  static final _ownership = RegExp(
      r'\bi\s+(?:\w+ly\s+)?(?:led|built|made|wrote|designed|decided|shipped|fixed|ran|owned|created|moved|reduced|increased|improved|managed|handled|proposed|started|changed|cut|set|took|found|worked|mentored|hired|negotiated|automated|launched|delivered|solved|introduced|learned|learnt|asked|spoke|split|rewrote|migrated|am|have|want)\b|\bmy\s+(?:role|decision|part|job|team)\b|मैंने|मेरी|मेरा|मैं ');
  static final _sequence = RegExp(
      r'\b(?:first|then|after|before|when|while|because|so|next|finally|at that time|currently|previously|later|once)\b|पहले|फिर|उसके बाद|जब|क्योंकि|इसलिए|अंत में|अभी');
  static final _result = RegExp(
      r'\b(?:result|resulted|reduced|increased|improved|saved|cut|grew|dropped|led to|which meant|as a result|in the end|finally|shipped|launched|delivered|closed|won|learned|learnt|from \d)\b|नतीजा|नतीजे|परिणाम|कम हुआ|कम हुई|बढ़ा|बढ़ी|बचा|बचे|पूरा हुआ|सीखा');
  static final _basis = RegExp(
      r'\b(?:market|range|role|experience|skills?|research|industry|offers?|responsibilit\w+|based on|similar)\b|बाज़ार|बाजार|अनुभव|भूमिका|ज़िम्मेदारी|ऑफ़र');
  static final _askTopics = RegExp(
      r'\b(?:team|success|measure\w*|next step|expect\w*|first \d+|90 days|roadmap|challenge\w*|culture|grow\w*|manager|process|stack|priorit\w+)\b|टीम|सफलता|अगला कदम|अपेक्षा|चुनौती|प्रक्रिया|मैनेजर');
  static final _weakOpener = RegExp(
      r'^(?:was |were |i was )?(?:responsible for|worked on|working on|helped|helping|involved in|assisted|participated in|part of|tasked with|handled|handling|duties included|in charge of)\b');
  static final _personal = RegExp(
      r"\b(?:date of birth|d\.?o\.?b\.?\s*[:\-]|marital status|father'?s? name|mother'?s? name|religion\s*[:\-]|passport no|nationality\s*[:\-]|gender\s*[:\-])");
  static final _skillsHeading =
      RegExp(r'\b(?:skills?|technologies|tech stack|tools|expertise)\b|कौशल');
  static final _references = RegExp(
      r'references (?:available|on request|upon request)|i hereby declare|declaration\s*[:\-]?');

  static const _buzzwords = [
    'hardworking',
    'hard working',
    'hard-working',
    'team player',
    'passionate',
    'go-getter',
    'self-motivated',
    'self motivated',
    'quick learner',
    'fast learner',
    'detail-oriented',
    'detail oriented',
    'result-oriented',
    'results-driven',
    'think outside the box',
    'dynamic individual',
    'excellent communication skills',
    'good communication skills',
    'मेहनती',
    'टीम प्लेयर',
  ];

  /// Terms worth looking for in a job description. Spelled the way postings
  /// spell them, because that is what a screening tool searches for.
  static const _skills = [
    'Flutter', 'Dart', 'Kotlin', 'Swift', 'SwiftUI', 'Jetpack Compose', //
    'React Native', 'React', 'Angular', 'Vue', 'Next.js', 'Node.js',
    'JavaScript', 'TypeScript', 'HTML', 'CSS', 'Java', 'Spring Boot',
    'Python', 'Django', 'FastAPI', 'Flask', 'Go', 'Rust', 'C++', 'C#', '.NET',
    'PHP', 'Laravel', 'Ruby on Rails', 'SQL', 'PostgreSQL', 'MySQL', 'MongoDB',
    'Redis', 'Kafka', 'RabbitMQ', 'GraphQL', 'REST', 'gRPC', 'Microservices',
    'Firebase', 'AWS', 'Azure', 'GCP', 'Docker', 'Kubernetes', 'Terraform',
    'Jenkins', 'CI/CD', 'Git', 'Linux', 'Android', 'iOS', 'BLE', 'Riverpod',
    'BLoC', 'Selenium', 'Appium', 'Cypress', 'Playwright', 'JIRA', 'Agile',
    'Scrum', 'System design', 'Data structures', 'Unit testing',
    'Test automation', 'Machine learning', 'Deep learning', 'TensorFlow',
    'PyTorch', 'NLP', 'LLM', 'Pandas', 'NumPy', 'Spark', 'Airflow', 'Hadoop',
    'Snowflake', 'ETL', 'Tableau', 'Power BI', 'Excel', 'Figma', 'Photoshop',
    'Illustrator', 'Wireframing', 'User research', 'SEO', 'SEM', 'Google Ads',
    'Meta Ads', 'Google Analytics', 'Content marketing', 'Email marketing',
    'Copywriting', 'Salesforce', 'HubSpot', 'CRM', 'SAP', 'Tally', 'GST',
    'TDS', 'Accounts payable', 'Accounts receivable', 'Financial modelling',
    'Forecasting', 'Budgeting', 'Stakeholder management',
    'Project management', 'Product management', 'Roadmap', 'Lead generation',
    'Business development', 'Key account management', 'Cold calling',
    'Customer success', 'Recruitment', 'Payroll', 'Onboarding', 'Compliance',
    'Supply chain', 'Procurement', 'Inventory management', 'Six Sigma',
    'AutoCAD', 'SolidWorks', 'Quality assurance',
  ];

  // ── Question bank ─────────────────────────────────────────────────────────

  static const _bank = <String, List<RuleQuestion>>{
    'hr': [
      RuleQuestion(
          'Tell me about yourself, and why this role?',
          'अपने बारे में बताइए और यह भूमिका क्यों?',
          'Present, past, why here. Two minutes at most.',
          'वर्तमान, पिछला, यहाँ क्यों। ज़्यादा से ज़्यादा दो मिनट।',
          QuestionKind.short),
      RuleQuestion(
          'Why are you leaving your current job?',
          'आप मौजूदा नौकरी क्यों छोड़ रहे हैं?',
          'What you are moving towards, with no complaints about the employer.',
          'आप किस ओर जा रहे हैं, कंपनी की शिकायत के बिना।',
          QuestionKind.short),
      RuleQuestion(
          'What are your salary expectations?',
          'आपकी अपेक्षित सैलरी क्या है?',
          'A range tied to the market and the role, not only your current CTC.',
          'बाज़ार और भूमिका से जुड़ी रेंज, सिर्फ़ मौजूदा CTC नहीं।',
          QuestionKind.salary),
      RuleQuestion(
          'What is your notice period, and can it be shortened?',
          'आपका नोटिस पीरियड कितना है, और क्या कम हो सकता है?',
          'Your real last working day, and only what your employer has agreed to.',
          'असली आख़िरी कार्यदिवस, और सिर्फ़ वही जो कंपनी मान चुकी है।',
          QuestionKind.short),
      RuleQuestion(
          'What do you know about our company?',
          'हमारी कंपनी के बारे में आप क्या जानते हैं?',
          'What they sell, who buys it, and one recent thing you noticed.',
          'वे क्या बेचते हैं, कौन ख़रीदता है, और एक नई बात जो आपने देखी।',
          QuestionKind.short),
      RuleQuestion(
          'Are you interviewing elsewhere? Do you hold any offers?',
          'क्या आप कहीं और इंटरव्यू दे रहे हैं? कोई ऑफ़र है?',
          'Honest and brief, then back to why this role interests you.',
          'ईमानदार और छोटा जवाब, फिर यह भूमिका क्यों पसंद है।',
          QuestionKind.short),
      RuleQuestion(
          'Where do you want to be in three years?',
          'तीन साल में आप कहाँ होना चाहते हैं?',
          'A direction this role can actually lead to.',
          'ऐसी दिशा जहाँ यह भूमिका सच में ले जा सकती है।',
          QuestionKind.short),
      RuleQuestion(
          'Do you have any questions for us?',
          'क्या आपके हमारे लिए कोई सवाल हैं?',
          'The team, how success is measured, and the next step.',
          'टीम, सफलता कैसे मापी जाती है, और अगला कदम।',
          QuestionKind.askThem),
    ],
    'technical': [
      RuleQuestion(
          'Walk me through a project you know best.',
          'वह प्रोजेक्ट समझाइए जिसे आप सबसे अच्छी तरह जानते हैं।',
          'The problem, your part, the key decision, the outcome.',
          'समस्या, आपका हिस्सा, मुख्य फ़ैसला, नतीजा।',
          QuestionKind.story),
      RuleQuestion(
          'Describe the hardest problem you solved recently.',
          'हाल की सबसे मुश्किल समस्या बताइए जो आपने हल की।',
          'What you tried, what failed, what worked, with a number.',
          'क्या आज़माया, क्या नहीं चला, क्या चला, संख्या के साथ।',
          QuestionKind.story),
      RuleQuestion(
          'Tell me about something you built that failed in real use.',
          'ऐसी चीज़ बताइए जो आपने बनाई और असल इस्तेमाल में नाकाम रही।',
          'The cause, how you found it, and what you changed so it stays fixed.',
          'कारण, कैसे पता चला, और क्या बदला ताकि दोबारा न हो।',
          QuestionKind.story),
      RuleQuestion(
          'Which decision would you make differently now?',
          'कौन-सा फ़ैसला अब आप अलग तरह से लेंगे?',
          'The trade-off as you saw it then, and what you know now.',
          'उस समय का संतुलन, और अब आप क्या जानते हैं।',
          QuestionKind.story),
      RuleQuestion(
          'How do you check that your work is correct before it goes out?',
          'काम बाहर जाने से पहले आप कैसे जाँचते हैं कि वह सही है?',
          'The checks you really use, with one time they caught a problem.',
          'जो जाँच आप सच में करते हैं, और एक बार जब उसने ग़लती पकड़ी।',
          QuestionKind.story),
      RuleQuestion(
          'How would you make something you own twice as fast?',
          'जो चीज़ आप सँभालते हैं, उसे दोगुना तेज़ कैसे करेंगे?',
          'Measure first, name the bottleneck, then the change.',
          'पहले मापना, फिर रुकावट बताना, फिर बदलाव।',
          QuestionKind.story),
      RuleQuestion(
          'Explain a tool you use daily to someone outside your field.',
          'रोज़ इस्तेमाल होने वाला कोई टूल किसी बाहरी व्यक्ति को समझाइए।',
          'Plain words, one comparison, what it is bad at.',
          'सरल शब्द, एक तुलना, और उसकी कमी।',
          QuestionKind.short),
      RuleQuestion(
          'How do you learn something new under a deadline?',
          'समय कम हो तो नई चीज़ कैसे सीखते हैं?',
          'A recent example with days, sources and what you delivered.',
          'हाल का उदाहरण: कितने दिन, कहाँ से सीखा, क्या बनाया।',
          QuestionKind.story),
    ],
    'managerial': [
      RuleQuestion(
          'Tell me about a piece of work you owned from start to finish.',
          'ऐसा काम बताइए जो आपने शुरू से अंत तक सँभाला।',
          'The goal, the people, what you decided, the result.',
          'लक्ष्य, लोग, आपके फ़ैसले, नतीजा।',
          QuestionKind.story),
      RuleQuestion(
          'Everything is urgent. How do you choose what comes first?',
          'सब कुछ ज़रूरी है। पहले क्या करेंगे, कैसे तय करते हैं?',
          'Your rule for choosing, who you told, and what you dropped.',
          'चुनने का नियम, किसे बताया, और क्या छोड़ा।',
          QuestionKind.story),
      RuleQuestion(
          'Describe a deadline you were going to miss.',
          'ऐसी समय-सीमा बताइए जो छूटने वाली थी।',
          'When you raised it, what you offered instead, what happened.',
          'कब बताया, बदले में क्या सुझाया, क्या हुआ।',
          QuestionKind.story),
      RuleQuestion(
          'Tell me about a disagreement with your manager.',
          'मैनेजर से किसी असहमति के बारे में बताइए।',
          'Both views stated fairly, how it was settled, what you did next.',
          'दोनों पक्ष निष्पक्ष रूप से, कैसे सुलझा, फिर आपने क्या किया।',
          QuestionKind.story),
      RuleQuestion(
          'How have you helped someone on your team get better?',
          'टीम में किसी को बेहतर बनने में कैसे मदद की?',
          'One person, what you did each week, what they can do now.',
          'एक व्यक्ति, हर हफ़्ते क्या किया, अब वे क्या कर सकते हैं।',
          QuestionKind.story),
      RuleQuestion(
          'How do you say no to a stakeholder?',
          'किसी स्टेकहोल्डर को मना कैसे करते हैं?',
          'A real case: the reason you gave and the option you offered.',
          'असली मामला: क्या कारण दिया और क्या विकल्प सुझाया।',
          QuestionKind.story),
      RuleQuestion(
          'What would you do in your first 90 days here?',
          'यहाँ पहले 90 दिनों में क्या करेंगे?',
          'Listen and learn, one early win, then a plan you agree together.',
          'सुनना और सीखना, एक जल्दी जीत, फिर मिलकर तय योजना।',
          QuestionKind.short),
      RuleQuestion(
          'Do you have any questions for us?',
          'क्या आपके हमारे लिए कोई सवाल हैं?',
          'The team, how success is measured, and the next step.',
          'टीम, सफलता कैसे मापी जाती है, और अगला कदम।',
          QuestionKind.askThem),
    ],
    'behavioural': [
      RuleQuestion(
          'Tell me about a time you failed.',
          'ऐसा समय बताइए जब आप असफल रहे।',
          'A real failure you own, and what you do differently now.',
          'असली असफलता जिसकी ज़िम्मेदारी आपकी है, और अब क्या अलग करते हैं।',
          QuestionKind.story),
      RuleQuestion(
          'Tell me about working under heavy pressure.',
          'भारी दबाव में काम करने का अनुभव बताइए।',
          'What was at stake, how you ordered the work, how it ended.',
          'क्या दाँव पर था, काम का क्रम कैसे बनाया, अंत क्या हुआ।',
          QuestionKind.story),
      RuleQuestion(
          'Describe a conflict with a colleague.',
          'किसी सहकर्मी से हुए टकराव के बारे में बताइए।',
          'Their side stated fairly, what you did, how you work together now.',
          'उनका पक्ष निष्पक्ष रूप से, आपने क्या किया, अब साथ कैसे काम करते हैं।',
          QuestionKind.story),
      RuleQuestion(
          'Tell me about criticism that was hard to hear.',
          'ऐसी आलोचना बताइए जिसे सुनना मुश्किल था।',
          'The exact feedback, your first reaction, what changed.',
          'सटीक बात, पहली प्रतिक्रिया, क्या बदला।',
          QuestionKind.story),
      RuleQuestion(
          'When did you do more than your role asked?',
          'कब आपने अपनी भूमिका से ज़्यादा किया?',
          'Why it mattered, what you did, what it changed.',
          'वह क्यों ज़रूरी था, आपने क्या किया, क्या बदला।',
          QuestionKind.story),
      RuleQuestion(
          'Tell me about a decision you made without enough information.',
          'अधूरी जानकारी में लिया कोई फ़ैसला बताइए।',
          'What you knew, the risk you accepted, how you checked later.',
          'क्या पता था, कौन-सा जोखिम लिया, बाद में कैसे जाँचा।',
          QuestionKind.story),
      RuleQuestion(
          'Describe a time you changed someone’s mind.',
          'ऐसा समय बताइए जब आपने किसी की राय बदली।',
          'What they believed, the evidence you brought, the outcome.',
          'वे क्या मानते थे, आप क्या सबूत लाए, नतीजा।',
          QuestionKind.story),
      RuleQuestion(
          'What are you proudest of at work?',
          'काम में आपको सबसे ज़्यादा गर्व किस पर है?',
          'One thing, your part in it, and proof that it mattered.',
          'एक चीज़, उसमें आपका हिस्सा, और उसका असर।',
          QuestionKind.story),
    ],
  };

  // ── Written answers ───────────────────────────────────────────────────────

  static const _fallbackEn =
      'I do not have a written answer for that. The built-in coach covers: rejections, no calls, salary, buyout, counter-offers, choosing between offers, joining dates, relieving letters, background checks, career gaps, interview nerves and resumes. For anything else, add a Gemini key in Settings or ask someone who knows your field.';
  static const _fallbackHi =
      'इसका लिखा हुआ जवाब मेरे पास नहीं है। बिल्ट-इन कोच इन पर बात करता है: रिजेक्शन, कॉल न आना, सैलरी, बायआउट, काउंटर-ऑफ़र, दो ऑफ़र में चुनाव, जॉइनिंग तारीख़, रिलीविंग लेटर, बैकग्राउंड चेक, करियर गैप, इंटरव्यू की घबराहट और रिज़्यूमे। बाक़ी के लिए सेटिंग्स में Gemini key डालें या अपने क्षेत्र के किसी जानकार से पूछें।';

  static final _topics = <_Topic>[
    _Topic(
      RegExp(
          r'counter[\s-]?offer|काउंटर|retention (?:offer|bonus)|asked me to stay'),
      'Write down why you started looking. If the counter-offer fixes only the money and money was not the reason, the reason is still there.\n\nBefore you decide, ask for the new terms in writing: salary, role, and when each takes effect. Then compare it with the other offer on work, manager and growth as well as pay.\n\nToday: write your three reasons for leaving and mark which ones this offer really solves.',
      'लिखिए कि आपने नौकरी ढूँढना क्यों शुरू किया था। अगर काउंटर-ऑफ़र सिर्फ़ पैसा ठीक करता है और वजह पैसा नहीं थी, तो वजह अब भी वहीं है।\n\nतय करने से पहले नई शर्तें लिखित में माँगिए: सैलरी, भूमिका, और हर चीज़ कब से लागू होगी। फिर दूसरे ऑफ़र से तुलना काम, मैनेजर और आगे बढ़ने के मौक़े पर भी कीजिए।\n\nआज: छोड़ने की तीन वजहें लिखिए और देखिए यह ऑफ़र सच में कौन-सी सुलझाता है।',
    ),
    _Topic(
      RegExp(
          r'buy[\s-]?out|बायआउट|(?:early|earlier) (?:release|relieving)|(?:shorten|reduce|serve).{0,20}notice|notice.{0,20}(?:shorten|reduce|less|waive)|नोटिस.{0,20}कम'),
      'Your appointment letter decides this. Look for the notice clause: whether buyout is allowed, whether the company must agree, and whether it is worked out on basic or gross pay.\n\nThen ask your manager for a release date, offering a written handover plan. Ask the new employer whether they reimburse buyout; some do, usually against a receipt.\n\nGet the agreed last working day by email before you promise a joining date to anyone.',
      'यह आपके अपॉइंटमेंट लेटर से तय होता है। नोटिस वाली शर्त देखिए: बायआउट की इजाज़त है या नहीं, कंपनी की मंज़ूरी ज़रूरी है या नहीं, और हिसाब बेसिक पर है या ग्रॉस पर।\n\nफिर लिखित हैंडओवर योजना के साथ मैनेजर से रिलीज़ की तारीख़ माँगिए। नई कंपनी से पूछिए कि क्या वे बायआउट का पैसा लौटाते हैं; कुछ लौटाती हैं, अक्सर रसीद पर।\n\nकिसी को जॉइनिंग तारीख़ देने से पहले आख़िरी कार्यदिवस ईमेल पर पक्का कराइए।',
    ),
    _Topic(
      RegExp(
          r'(?:two|2|multiple|both|several) offers|(?:choose|compare|pick|decide).{0,25}offer|which offer|दो ऑफ़र|कौन-?सा ऑफ़र'),
      'Compare fixed pay first, because variable pay and joining bonus are not certain. Check the clawback period on any bonus.\n\nThen score each offer from 1 to 5 on the work itself, the manager, what you will learn, stability and commute. If the totals are close, the manager and the work usually matter longest.\n\nToday: ask each company for the full salary break-up in writing.',
      'पहले फ़िक्स्ड सैलरी की तुलना कीजिए, क्योंकि वेरिएबल और जॉइनिंग बोनस पक्के नहीं होते। बोनस वापस करने की शर्त भी देखिए।\n\nफिर हर ऑफ़र को काम, मैनेजर, सीखने, स्थिरता और आने-जाने पर 1 से 5 अंक दीजिए। अंक बराबर हों तो मैनेजर और काम का असर सबसे लंबा रहता है।\n\nआज: हर कंपनी से सैलरी का पूरा ब्योरा लिखित में माँगिए।',
    ),
    _Topic(
      RegExp(
          r'joining date|date of joining|\bdoj\b|(?:extend|delay|postpone).{0,20}join|जॉइनिंग'),
      'Give a date only after your last working day is confirmed in writing, and add a few days for handover slips.\n\nIf you need to move the date, tell the recruiter early, give one clear reason and one new date. A single honest change is usually easier than several small ones.\n\nToday: email your current HR to confirm your last working day.',
      'तारीख़ तभी दीजिए जब आख़िरी कार्यदिवस लिखित में पक्का हो, और हैंडओवर के लिए कुछ दिन जोड़िए।\n\nतारीख़ बदलनी हो तो रिक्रूटर को जल्दी बताइए, एक साफ़ वजह और एक नई तारीख़ के साथ। बार-बार के छोटे बदलावों से एक ईमानदार बदलाव आसान होता है।\n\nआज: मौजूदा HR को ईमेल करके आख़िरी कार्यदिवस पक्का कीजिए।',
    ),
    _Topic(
      RegExp(
          r'salary|\bctc\b|\blpa\b|negotiat|hike|compensation|सैलरी|वेतन|नेगोशिएट|पैकेज'),
      'Decide three numbers before the call: the one you would be happy with, the one you expect, and the one below which you walk away.\n\nWhen asked, give a range based on market rate and the role, and start above your target. If they offer less, say: “I am keen on this role. Based on the scope and the market, I was expecting ₹__. Is there room to get closer?” Then stop talking.\n\nTreat fixed pay, variable pay and bonus as separate items. Accept only once it is in writing.',
      'कॉल से पहले तीन संख्याएँ तय कीजिए: जिससे आप ख़ुश होंगे, जिसकी आपको उम्मीद है, और जिससे कम पर आप मना कर देंगे।\n\nपूछे जाने पर बाज़ार और भूमिका के आधार पर रेंज दीजिए, और अपने लक्ष्य से ऊपर शुरू कीजिए। कम मिले तो कहिए: “मुझे यह भूमिका पसंद है। काम और बाज़ार को देखते हुए मुझे ₹__ की उम्मीद थी। क्या इसके क़रीब आ सकते हैं?” फिर चुप रहिए।\n\nफ़िक्स्ड, वेरिएबल और बोनस को अलग-अलग देखिए। हाँ तभी कहिए जब लिखित में मिले।',
    ),
    _Topic(
      RegExp(
          r'reliev|experience letter|full and final|\bfnf\b|\bf&f\b|रिलीविंग|अनुभव पत्र'),
      'Ask for these before your last day, by email: resignation acceptance, last working day, relieving letter, experience letter, final salary slips and full-and-final settlement.\n\nKeep a copy of your handover and any asset return receipt. If the relieving letter is late, tell the new employer now and share your resignation acceptance while you wait.\n\nIf the company refuses in writing or stops replying, speak to a labour lawyer about your options.',
      'आख़िरी दिन से पहले ईमेल पर ये माँगिए: इस्तीफ़े की मंज़ूरी, आख़िरी कार्यदिवस, रिलीविंग लेटर, अनुभव पत्र, आख़िरी सैलरी स्लिप और फ़ुल-एंड-फ़ाइनल।\n\nहैंडओवर और सामान लौटाने की रसीद की कॉपी रखिए। रिलीविंग लेटर में देर हो तो नई कंपनी को अभी बताइए और तब तक इस्तीफ़े की मंज़ूरी दिखाइए।\n\nकंपनी लिखित में मना करे या जवाब देना बंद कर दे, तो श्रम मामलों के वकील से सलाह लीजिए।',
    ),
    _Topic(
      RegExp(r'background|\bbgv\b|verification|वेरिफ़िकेशन|बैकग्राउंड'),
      'Checks usually compare your dates, titles, salary slips and education with what you declared. So make your resume, form and documents agree exactly, including months.\n\nIf something does not match, such as a short job you left out, tell HR before the check finds it. An explained gap is far easier than a surprise.\n\nToday: line up your offer letters, relieving letters and payslips, and correct any date that differs.',
      'जाँच में अक्सर तारीख़ें, पद, सैलरी स्लिप और पढ़ाई आपकी दी जानकारी से मिलाई जाती है। इसलिए रिज़्यूमे, फ़ॉर्म और काग़ज़ों में सब बिल्कुल एक जैसा रखिए, महीने भी।\n\nकुछ न मिले, जैसे छोड़ी हुई कोई छोटी नौकरी, तो जाँच से पहले HR को बता दीजिए। समझाई हुई बात अचानक निकली बात से कहीं आसान है।\n\nआज: ऑफ़र लेटर, रिलीविंग लेटर और स्लिप साथ रखिए और जो तारीख़ अलग हो उसे ठीक कीजिए।',
    ),
    _Topic(
      RegExp(
          r'(?:career|employment|job) (?:gap|break)|gap (?:in|year)|करियर गैप|गैप'),
      'Name the gap in one plain line, say what you did in it, and move on to why you are ready now. For example: “I took eight months off for family. I kept up with X, and I have been interviewing since May.”\n\nShow the dates honestly on the resume. If you studied, freelanced or built something, list it as its own entry.\n\nToday: write that one line and say it aloud five times.',
      'गैप को एक सीधी पंक्ति में बताइए, उसमें क्या किया कहिए, और फिर बताइए कि अब आप तैयार क्यों हैं। जैसे: “मैंने परिवार के लिए आठ महीने लिए। इस बीच X सीखता रहा, और मई से इंटरव्यू दे रहा हूँ।”\n\nरिज़्यूमे में तारीख़ें ईमानदारी से लिखिए। पढ़ाई, फ़्रीलांस या कोई प्रोजेक्ट हो तो उसे अलग से लिखिए।\n\nआज: वह एक पंक्ति लिखिए और पाँच बार बोलिए।',
    ),
    _Topic(
      RegExp(
          r'no (?:calls?|repl|response|interview)|not getting|ghosted|silence|haven.t heard|कॉल नहीं|जवाब नहीं'),
      'No calls usually points to the resume or the match, not to you. Change one thing at a time so you can see what works.\n\n1. Run Resume review with a real job description and add the keywords you honestly have.\n2. Update your job-site profile today, since many recruiters sort by recent activity.\n3. Ask two people you have worked with for a referral, naming the exact role.\n\nIf 20 matched applications still bring no calls, aim at a nearby title or level.',
      'कॉल न आना अक्सर रिज़्यूमे या मेल की बात होती है, आपकी नहीं। एक बार में एक चीज़ बदलिए ताकि असर दिखे।\n\n1. असली नौकरी विवरण के साथ रिज़्यूमे समीक्षा चलाइए और जो कीवर्ड सच में आपके हैं उन्हें जोड़िए।\n2. जॉब साइट की प्रोफ़ाइल आज अपडेट कीजिए, क्योंकि कई रिक्रूटर हाल की गतिविधि देखते हैं।\n3. साथ काम कर चुके दो लोगों से सही भूमिका बताकर रेफ़रल माँगिए।\n\n20 सही आवेदनों के बाद भी कॉल न आए तो पास के पद या स्तर पर कोशिश कीजिए।',
    ),
    _Topic(
      RegExp(r'reject|turned (?:me )?down|didn.t get|रिजेक्ट|अस्वीकार'),
      'That one hurts, and it is also one company on one day.\n\nIn the next ten minutes, write down the question that went worst and a better answer to it. Then reply to the recruiter: “Thank you for the time. If there is one thing I could improve, I would value hearing it.” Many will not answer, but some do.\n\nThen move it to Rejected in Track, and send one more application today.',
      'यह चुभता है, और यह एक कंपनी का एक दिन का फ़ैसला भी है।\n\nअगले दस मिनट में वह सवाल लिखिए जो सबसे ख़राब गया, और उसका बेहतर जवाब। फिर रिक्रूटर को लिखिए: “समय के लिए धन्यवाद। अगर एक चीज़ हो जो मैं बेहतर कर सकूँ, तो जानना चाहूँगा।” कई जवाब नहीं देंगे, कुछ देंगे।\n\nफिर Track में इसे अस्वीकृत कीजिए और आज एक और आवेदन भेजिए।',
    ),
    _Topic(
      RegExp(
          r'panic|anxi|nervous|scared|stress|overwhelm|afraid|fear|घबरा|डर|तनाव|चिंता'),
      'Put the phone down for two minutes and breathe out slowly, longer than you breathe in.\n\nThen make it smaller. You do not have to fix the job hunt today. Choose one thing you can finish in 20 minutes: one application, one answer practised aloud, or one message to someone who could refer you. Stop after that if you need to.\n\nTell one person how today is going. If the worry stays most days or it affects your sleep, Tele-MANAS on 14416 is free and open all day and night.',
      'फ़ोन दो मिनट नीचे रखिए और धीरे साँस छोड़िए, जितनी देर में लेते हैं उससे ज़्यादा देर में।\n\nफिर इसे छोटा कीजिए। आज पूरी नौकरी की तलाश नहीं सुलझानी। 20 मिनट का एक काम चुनिए: एक आवेदन, एक जवाब बोलकर अभ्यास, या रेफ़रल के लिए एक संदेश। उसके बाद रुकना हो तो रुक जाइए।\n\nकिसी एक व्यक्ति को बताइए कि आज कैसा है। चिंता ज़्यादातर दिन रहे या नींद पर असर हो, तो टेली-मानस 14416 मुफ़्त है और दिन-रात चलता है।',
    ),
    _Topic(
      RegExp(r'resume|\bcv\b|cover letter|रिज़्यूमे|बायोडाटा'),
      'Open Today, then Fix my resume, and paste your resume with one real job description. It checks for missing numbers, weak openings and keywords the posting asks for.\n\nThe quickest win: rewrite your top three lines as verb, what you did, and what changed, with a number in each.',
      'आज वाली स्क्रीन पर रिज़्यूमे सुधारें खोलिए, और अपना रिज़्यूमे एक असली नौकरी विवरण के साथ चिपकाइए। यह संख्याओं की कमी, कमज़ोर शुरुआत और छूटे कीवर्ड देखता है।\n\nसबसे तेज़ सुधार: ऊपर की तीन पंक्तियाँ ऐसे लिखिए: क्रिया, आपने क्या किया, क्या बदला, और हर एक में एक संख्या।',
    ),
    _Topic(
      RegExp(r'interview|prepare|preparation|इंटरव्यू|तैयारी'),
      'Prepare five stories, not fifty answers: a project you owned, a hard problem, a failure, a conflict and something you improved. Most questions fit one of them.\n\nFor each, write the situation in one line, what you did in three, and the result with a number. Say them aloud, because reading silently hides the gaps.\n\nToday: do one round in Practice and rewrite your lowest-scoring answer.',
      'पचास जवाब नहीं, पाँच कहानियाँ तैयार कीजिए: अपना एक प्रोजेक्ट, एक मुश्किल समस्या, एक असफलता, एक टकराव, और एक चीज़ जो आपने बेहतर की। ज़्यादातर सवाल इनमें से किसी में बैठ जाते हैं।\n\nहर कहानी में एक पंक्ति स्थिति, तीन पंक्ति आपका काम, और संख्या के साथ नतीजा लिखिए। बोलकर अभ्यास कीजिए, क्योंकि चुपचाप पढ़ने से कमियाँ छिप जाती हैं।\n\nआज: अभ्यास में एक राउंड कीजिए और सबसे कम अंक वाला जवाब दोबारा लिखिए।',
    ),
  ];
}

/// How an answer should be judged. A question for the interviewer has no
/// “result”, and a salary answer has no “story”.
enum QuestionKind { story, short, salary, askThem }

class RuleQuestion {
  const RuleQuestion(this.en, this.hi, this.lookEn, this.lookHi, this.kind);
  final String en;
  final String hi;
  final String lookEn;
  final String lookHi;
  final QuestionKind kind;

  String text(bool hindi) => hindi ? hi : en;
  String lookingFor(bool hindi) => hindi ? lookHi : lookEn;
}

class RuleScore {
  const RuleScore({
    required this.structure,
    required this.specificity,
    required this.feedback,
  });
  final int structure;
  final int specificity;
  final String feedback;
}

class RuleReview {
  const RuleReview({
    required this.verdict,
    required this.fixes,
    required this.missingKeywords,
  });
  final String verdict;
  final List<String> fixes;
  final List<String> missingKeywords;
}

class _Topic {
  const _Topic(this.match, this.en, this.hi);
  final RegExp match;
  final String en;
  final String hi;
}
