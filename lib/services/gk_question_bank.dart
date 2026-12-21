import 'dart:math';
import '../models/gk_models.dart';
import 'gk_progress_service.dart';

/// Offline Bilingual GK Question Bank covering all 8 Hindi/English categories:
/// इतिहास, भूगोल, विज्ञान, भारतीय संविधान, खेल, करेंट अफेयर्स, सामान्य ज्ञान, महत्वपूर्ण दिवस.
/// Includes full Hindi translations of existing OfflineQuizGenerator GK questions.
class GkQuestionBank {
  GkQuestionBank._();

  static List<GkQuestion> get allBuiltIn => curatedQuestions;

  static Future<List<GkQuestion>> getQuestions({
    GkCategory? category,
    GkDifficulty? difficulty,
    String languageFilter = 'both', // 'both', 'hi', 'en'
    int count = 20,
  }) async {
    final imported = await GkProgressService.instance.getImportedQuestions(
      category: category,
      difficulty: difficulty,
    );

    final builtIn = curatedQuestions.where((q) {
      if (category != null && q.category != category) return false;
      return true;
    }).toList();

    final exactBuiltIn = difficulty == null
        ? builtIn
        : builtIn.where((q) => q.difficulty == difficulty).toList();
    final fallbackBuiltIn = difficulty == null
        ? const <GkQuestion>[]
        : builtIn.where((q) => q.difficulty != difficulty).toList();

    final combined = <GkQuestion>[
      ...imported.where((q) =>
          languageFilter == 'both' ||
          q.language == 'both' ||
          q.language == languageFilter),
      ...exactBuiltIn,
      ...fallbackBuiltIn,
    ];

    final seen = <String>{};
    final unique = <GkQuestion>[];
    for (final q in combined) {
      if (seen.add(q.id)) unique.add(q);
    }

    unique.shuffle(Random());
    if (unique.length <= count) return unique;
    return unique.take(count).toList();
  }

  static const List<GkQuestion> curatedQuestions = [
    // ==================== 1. इतिहास / HISTORY ====================
    GkQuestion(
      id: 'gk_hist_1',
      questionEn: 'In which year was the historic Battle of Plassey fought?',
      questionHi: 'ऐतिहासिक प्लासी का युद्ध किस वर्ष लड़ा गया था?',
      optionsEn: ['1757', '1764', '1857', '1761'],
      optionsHi: ['1757', '1764', '1857', '1761'],
      correctIndex: 0,
      explanationEn:
          'The Battle of Plassey took place on 23 June 1757 between Robert Clive and Nawab Siraj-ud-Daulah.',
      explanationHi:
          'प्लासी का युद्ध 23 जून 1757 को रॉबर्ट क्लाइव (अंग्रेज) और बंगाल के नवाब सिराजुद्दौला के बीच लड़ा गया था।',
      category: GkCategory.history,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_hist_2',
      questionEn: 'Who was the founder of the Maurya Empire in ancient India?',
      questionHi: 'प्राचीन भारत में मौर्य साम्राज्य के संस्थापक कौन थे?',
      optionsEn: [
        'Ashoka the Great',
        'Bindusara',
        'Chandragupta Maurya',
        'Samudragupta'
      ],
      optionsHi: ['सम्राट अशोक', 'बिंदुसार', 'चंद्रगुप्त मौर्य', 'समुद्रगुप्त'],
      correctIndex: 2,
      explanationEn:
          'Chandragupta Maurya founded the Maurya Empire in 322 BCE with Chanakya’s guidance.',
      explanationHi:
          'चंद्रगुप्त मौर्य ने चाणक्य (कौटिल्य) के मार्गदर्शन में 322 ईसा पूर्व में मौर्य साम्राज्य की स्थापना की थी।',
      category: GkCategory.history,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_hist_3',
      questionEn:
          'The famous "Quit India Movement" was launched in which year?',
      questionHi: 'प्रसिद्ध "भारत छोड़ो आंदोलन" किस वर्ष शुरू किया गया था?',
      optionsEn: ['1920', '1930', '1942', '1947'],
      optionsHi: ['1920', '1930', '1942', '1947'],
      correctIndex: 2,
      explanationEn:
          'Mahatma Gandhi launched the Quit India Movement on 8 August 1942 in Bombay.',
      explanationHi:
          'महात्मा गांधी ने 8 अगस्त 1942 को बंबई (मुंबई) से भारत छोड़ो आंदोलन की शुरुआत की थी।',
      category: GkCategory.history,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_hist_4',
      questionEn: 'Who founded the "Arya Samaj" in 1875?',
      questionHi: '1875 में "आर्य समाज" की स्थापना किसने की थी?',
      optionsEn: [
        'Raja Ram Mohan Roy',
        'Swami Dayanand Saraswati',
        'Swami Vivekananda',
        'Ishwar Chandra Vidyasagar'
      ],
      optionsHi: [
        'राजा राममोहन राय',
        'स्वामी दयानंद सरस्वती',
        'स्वामी विवेकानंद',
        'ईश्वर चंद्र विद्यासागर'
      ],
      correctIndex: 1,
      explanationEn:
          'Swami Dayanand Saraswati founded the Arya Samaj in Bombay in 1875.',
      explanationHi:
          'स्वामी दयानंद सरस्वती ने 1875 में बंबई में वैदिक पुनर्जागरण व समाज सुधार हेतु आर्य समाज की स्थापना की थी।',
      category: GkCategory.history,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_hist_5',
      questionEn:
          'Which was the chief port city of the Indus Valley Civilization?',
      questionHi: 'सिंधु घाटी सभ्यता का प्रमुख बंदरगाह नगर कौन सा था?',
      optionsEn: ['Harappa', 'Mohenjo-daro', 'Lothal', 'Kalibangan'],
      optionsHi: ['हड़प्पा', 'मोहनजोदड़ो', 'लोथल', 'कालीबंगा'],
      correctIndex: 2,
      explanationEn:
          'Lothal on the Bhogava River in Gujarat had the famous dockyard of the Indus Valley Civilization.',
      explanationHi:
          'गुजरात में भोगवा नदी के तट पर स्थित लोथल सिंधु घाटी सभ्यता का प्रमुख गोदीवाड़ा (बंदरगाह) था।',
      category: GkCategory.history,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_hist_6',
      questionEn:
          'In which year did the First Battle of Panipat establish Mughal rule in India?',
      questionHi:
          'भारत में मुगल साम्राज्य की नींव रखने वाला पानीपत का प्रथम युद्ध किस वर्ष हुआ था?',
      optionsEn: ['1526', '1556', '1761', '1539'],
      optionsHi: ['1526', '1556', '1761', '1539'],
      correctIndex: 0,
      explanationEn:
          'Babur defeated Ibrahim Lodi in the First Battle of Panipat on 21 April 1526.',
      explanationHi:
          '21 अप्रैल 1526 को पानीपत के प्रथम युद्ध में बाबर ने इब्राहिम लोदी को हराकर मुगल वंश की नींव रखी।',
      category: GkCategory.history,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_hist_7',
      questionEn:
          'At which place did Mahatma Gandhi launch his first Satyagraha in India in 1917?',
      questionHi:
          'महात्मा गांधी ने 1917 में भारत में अपना पहला सत्याग्रह किस स्थान पर शुरू किया था?',
      optionsEn: ['Kheda', 'Ahmedabad', 'Champaran', 'Bardoli'],
      optionsHi: ['खेड़ा', 'अहमदाबाद', 'चंपारण', 'बारदोली'],
      correctIndex: 2,
      explanationEn:
          'Champaran Satyagraha in Bihar (1917) protested the Tinkathia indigo system.',
      explanationHi:
          'बिहार का चंपारण सत्याग्रह (1917) नील किसानों की तिनकठिया प्रथा के विरुद्ध गांधीजी का पहला सत्याग्रह था।',
      category: GkCategory.history,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_hist_8',
      questionEn:
          'Who presided over the historic 1929 Lahore Session of INC that demanded Poorna Swaraj?',
      questionHi:
          '1929 के ऐतिहासिक लाहौर कांग्रेस अधिवेशन (पूर्ण स्वराज प्रस्ताव) की अध्यक्षता किसने की थी?',
      optionsEn: [
        'Mahatma Gandhi',
        'Jawaharlal Nehru',
        'Subhas Chandra Bose',
        'Sardar Patel'
      ],
      optionsHi: [
        'महात्मा गांधी',
        'जवाहरलाल नेहरू',
        'सुभाष चंद्र बोस',
        'सरदार पटेल'
      ],
      correctIndex: 1,
      explanationEn:
          'Jawaharlal Nehru presided over the December 1929 Lahore Session where Poorna Swaraj was declared.',
      explanationHi:
          'दिसंबर 1929 के लाहौर अधिवेशन की अध्यक्षता जवाहरलाल नेहरू ने की थी, जिसमें पूर्ण स्वराज का लक्ष्य घोषित हुआ।',
      category: GkCategory.history,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_hist_9',
      questionEn:
          'Which Gupta ruler is famously called the "Napoleon of India" by V.A. Smith?',
      questionHi:
          'वी.ए. स्मिथ द्वारा किस गुप्त शासक को "भारत का नेपोलियन" कहा गया है?',
      optionsEn: [
        'Chandragupta I',
        'Samudragupta',
        'Chandragupta II',
        'Skandagupta'
      ],
      optionsHi: [
        'चंद्रगुप्त प्रथम',
        'समुद्रगुप्त',
        'चंद्रगुप्त द्वितीय',
        'स्कंदगुप्त'
      ],
      correctIndex: 1,
      explanationEn:
          'Samudragupta is called the Napoleon of India due to his undefeated military conquests recorded on the Prayag Prashasti.',
      explanationHi:
          'प्रयाग प्रशस्ति में वर्णित अजेय विजयों के कारण समुद्रगुप्त को "भारत का नेपोलियन" कहा जाता है।',
      category: GkCategory.history,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_hist_10',
      questionEn:
          'The Treaty of Purandar (1665) was signed between Chhatrapati Shivaji Maharaj and whom?',
      questionHi:
          'पुरंदर की संधि (1665) छत्रपति शिवाजी महाराज और किसके बीच हुई थी?',
      optionsEn: [
        'Shaista Khan',
        'Mirza Raja Jai Singh I',
        'Afzal Khan',
        'Aurangzeb'
      ],
      optionsHi: [
        'शाइस्ता खान',
        'मिर्जा राजा जयसिंह प्रथम',
        'अफजल खान',
        'औरंगजेब'
      ],
      correctIndex: 1,
      explanationEn:
          'The Treaty of Purandar was signed on 11 June 1665 between Jai Singh I (Mughal commander) and Shivaji Maharaj.',
      explanationHi:
          '11 जून 1665 को पुरंदर की संधि मुगल सेनापति मिर्जा राजा जयसिंह प्रथम और शिवाजी महाराज के बीच हुई थी।',
      category: GkCategory.history,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_hist_11',
      questionEn:
          'Who translated the Bhagavad Gita into English for the first time in 1785?',
      questionHi:
          '1785 में भगवद्गीता का पहली बार अंग्रेजी में अनुवाद किसने किया था?',
      optionsEn: [
        'William Jones',
        'Charles Wilkins',
        'Max Muller',
        'James Prinsep'
      ],
      optionsHi: [
        'विलियम जोन्स',
        'चार्ल्स विल्किंस',
        'मैक्स मूलर',
        'जेम्स प्रिंसेप'
      ],
      correctIndex: 1,
      explanationEn:
          'Charles Wilkins published the first English translation of the Bhagavad Gita in 1785.',
      explanationHi:
          'चार्ल्स विल्किंस ने 1785 में श्रीमद्भगवद्गीता का पहला अंग्रेजी अनुवाद प्रकाशित किया था।',
      category: GkCategory.history,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_hist_12',
      questionEn:
          'Which Ashokan Rock Edict mentions the Kalinga War and Ashoka’s remorse?',
      questionHi:
          'सम्राट अशोक के किस शिलालेख में कलिंग युद्ध और उनके पश्चाताप का वर्णन है?',
      optionsEn: [
        'Major Rock Edict II',
        'Major Rock Edict VII',
        'Major Rock Edict XIII',
        'Pillar Edict I'
      ],
      optionsHi: [
        'द्वितीय शिलालेख',
        'सप्तम शिलालेख',
        'तेरहवां शिलालेख (XIII)',
        'प्रथम स्तंभ लेख'
      ],
      correctIndex: 2,
      explanationEn:
          'Major Rock Edict XIII vividly describes the Kalinga War (261 BCE) and Ashoka’s embrace of Dhamma.',
      explanationHi:
          'तेरहवें वृहद शिलालेख (Major Rock Edict XIII) में कलिंग युद्ध और धम्म विजय का वर्णन मिलता है।',
      category: GkCategory.history,
      difficulty: GkDifficulty.hard,
    ),

    // ==================== 2. भूगोल / GEOGRAPHY ====================
    GkQuestion(
      id: 'gk_geo_1',
      questionEn: 'Which river is famously known as the "Sorrow of Bihar"?',
      questionHi: 'किस नदी को "बिहार का शोक" कहा जाता है?',
      optionsEn: ['Damodar River', 'Kosi River', 'Son River', 'Gandak River'],
      optionsHi: ['दामोदर नदी', 'कोसी नदी', 'सोन नदी', 'गंडक नदी'],
      correctIndex: 1,
      explanationEn:
          'The Kosi river frequently shifts its course and causes devastating annual floods in Bihar.',
      explanationHi:
          'कोसी नदी अपने मार्ग बदलने और भीषण बाढ़ के कारण "बिहार का शोक" कहलाती है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_geo_2',
      questionEn: 'What is the highest mountain peak located within India?',
      questionHi: 'भारत में स्थित सबसे ऊँची पर्वत चोटी कौन सी है?',
      optionsEn: ['K2 (Godwin Austen)', 'Kangchenjunga', 'Nanda Devi', 'Kamet'],
      optionsHi: ['के-2 (गॉडविन ऑस्टिन)', 'कंचनजंगा', 'नंदा देवी', 'कामेत'],
      correctIndex: 1,
      explanationEn:
          'Kangchenjunga (8,586 m) in Sikkim is the highest mountain peak in undisputed Indian territory.',
      explanationHi:
          'सिक्किम में स्थित कंचनजंगा (8,586 मीटर) भारत की निर्विवाद सीमा में सबसे ऊँची पर्वत चोटी है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_geo_3',
      questionEn: 'Which state in India has the longest mainland coastline?',
      questionHi: 'भारत के किस राज्य की मुख्य भूमि की तटरेखा सबसे लंबी है?',
      optionsEn: ['Maharashtra', 'Tamil Nadu', 'Andhra Pradesh', 'Gujarat'],
      optionsHi: ['महाराष्ट्र', 'तमिलनाडु', 'आंध्र प्रदेश', 'गुजरात'],
      correctIndex: 3,
      explanationEn:
          'Gujarat has the longest coastline in India (approx. 1,600 km).',
      explanationHi:
          'गुजरात की तटरेखा भारत में सबसे लंबी (लगभग 1,600 किमी) है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_geo_4',
      questionEn: 'Which strait separates India and Sri Lanka?',
      questionHi: 'कौन सी जलसंधि भारत और श्रीलंका को अलग करती है?',
      optionsEn: [
        'Malacca Strait',
        'Palk Strait',
        'Sunda Strait',
        'Hormuz Strait'
      ],
      optionsHi: [
        'मलक्का जलसंधि',
        'पाक जलडमरूमध्य',
        'सुंडा जलसंधि',
        'होर्मुज जलसंधि'
      ],
      correctIndex: 1,
      explanationEn:
          'The Palk Strait connects the Bay of Bengal with Palk Bay between Tamil Nadu and Sri Lanka.',
      explanationHi:
          'पाक जलडमरूमध्य (Palk Strait) तमिलनाडु और श्रीलंका को अलग करता है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_geo_5',
      questionEn:
          'Which place in India receives the highest average annual rainfall?',
      questionHi:
          'भारत में सर्वाधिक औसत वार्षिक वर्षा किस स्थान पर दर्ज की जाती है?',
      optionsEn: ['Cherrapunji', 'Mawsynram', 'Leh', 'Shillong'],
      optionsHi: ['चेरापूंजी', 'मौसिनराम', 'लेह', 'शिलांग'],
      correctIndex: 1,
      explanationEn:
          'Mawsynram in Meghalaya receives the highest average annual rainfall in the world.',
      explanationHi:
          'मेघालय का मौसिनराम विश्व में सर्वाधिक औसत वार्षिक वर्षा प्राप्त करने वाला स्थान है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_geo_6',
      questionEn:
          'Which is the longest river in Peninsular India, also called "Dakshin Ganga"?',
      questionHi:
          'प्रायद्वीपीय भारत की सबसे लंबी नदी कौन सी है, जिसे "दक्षिण गंगा" कहा जाता है?',
      optionsEn: ['Krishna', 'Godavari', 'Cauvery', 'Mahanadi'],
      optionsHi: ['कृष्णा', 'गोदावरी', 'कावेरी', 'महानदी'],
      correctIndex: 1,
      explanationEn:
          'Godavari (1,465 km) originates from Trimbakeshwar (Maharashtra) and is India’s longest peninsular river.',
      explanationHi:
          'त्र्यंबकेश्वर (महाराष्ट्र) से निकलने वाली गोदावरी (1,465 किमी) प्रायद्वीपीय भारत की सबसे लंबी नदी है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_geo_7',
      questionEn:
          'Through how many Indian states does the Tropic of Cancer (23.5° N) pass?',
      questionHi:
          'कर्क रेखा (23.5° उत्तरी अक्षांश) भारत के कितने राज्यों से होकर गुजरती है?',
      optionsEn: ['6 states', '7 states', '8 states', '9 states'],
      optionsHi: ['6 राज्य', '7 राज्य', '8 राज्य', '9 राज्य'],
      correctIndex: 2,
      explanationEn:
          'It passes through 8 states: Gujarat, Rajasthan, MP, Chhattisgarh, Jharkhand, West Bengal, Tripura, and Mizoram.',
      explanationHi:
          'कर्क रेखा 8 राज्यों से गुजरती है: गुजरात, राजस्थान, मध्य प्रदेश, छत्तीसगढ़, झारखंड, प. बंगाल, त्रिपुरा और मिजोरम।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_geo_8',
      questionEn: 'Which plateau is known as the "Mineral Heartland of India"?',
      questionHi:
          'भारत के किस पठार को "खनिजों का हृदय स्थल" (रूर क्षेत्र) कहा जाता है?',
      optionsEn: [
        'Deccan Plateau',
        'Chota Nagpur Plateau',
        'Malwa Plateau',
        'Meghalaya Plateau'
      ],
      optionsHi: [
        'दक्कन का पठार',
        'छोटा नागपुर पठार',
        'मालवा का पठार',
        'मेघालय का पठार'
      ],
      correctIndex: 1,
      explanationEn:
          'Chota Nagpur Plateau (Jharkhand & surrounding areas) holds rich reserves of coal, iron ore, and mica.',
      explanationHi:
          'छोटा नागपुर पठार कोयला, लौह अयस्क और अभ्रक जैसे खनिज संसाधनों के कारण भारत का रूर कहलाता है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_geo_9',
      questionEn: 'Which mountain pass connects Srinagar with Leh in Ladakh?',
      questionHi: 'कौन सा दर्रा श्रीनगर को लद्दाख के लेह से जोड़ता है?',
      optionsEn: ['Shipki La', 'Nathu La', 'Zoji La', 'Rohtang Pass'],
      optionsHi: ['शिपकी ला', 'नाथू ला', 'जोजिला दर्रा', 'रोहतांग दर्रा'],
      correctIndex: 2,
      explanationEn:
          'Zoji La pass on NH-1 links Kashmir Valley (Srinagar) with Ladakh (Leh).',
      explanationHi:
          'जोजिला दर्रा राष्ट्रीय राजमार्ग-1 पर कश्मीर घाटी (श्रीनगर) को लद्दाख (लेह) से जोड़ता है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_geo_10',
      questionEn: 'Which lake is the largest brackish water lagoon in India?',
      questionHi: 'भारत की सबसे बड़ी खारे पानी की लैगून झील कौन सी है?',
      optionsEn: [
        'Pulicat Lake',
        'Chilika Lake',
        'Wular Lake',
        'Vembanad Lake'
      ],
      optionsHi: ['पुलिकट झील', 'चिल्का झील', 'वुलर झील', 'वेम्बनाड झील'],
      correctIndex: 1,
      explanationEn:
          'Chilika Lake in Odisha is the largest coastal brackish water lagoon in India.',
      explanationHi:
          'ओडिशा में स्थित चिल्का झील भारत की सबसे बड़ी खारे पानी की तटीय लैगून झील है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_geo_11',
      questionEn:
          'Indian Standard Time (IST, 82°30′ E) passes near which city?',
      questionHi:
          'भारतीय मानक समय रेखा (82°30′ पूर्वी देशांतर) किस शहर के निकट से गुजरती है?',
      optionsEn: ['Varanasi', 'Mirzapur (Prayagraj)', 'Bhopal', 'Ranchi'],
      optionsHi: ['वाराणसी', 'मिर्जापुर (प्रयागराज)', 'भोपाल', 'रांची'],
      correctIndex: 1,
      explanationEn:
          'The IST meridian (82°30′ E) passes near Mirzapur/Prayagraj in Uttar Pradesh and is UTC+5:30.',
      explanationHi:
          '82°30′ पूर्वी देशांतर उत्तर प्रदेश के मिर्जापुर (प्रयागराज) के पास से गुजरती है और ग्रीनविच से 5 घंटे 30 मिनट आगे है।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_geo_12',
      questionEn: 'In which ocean is the "Ring of Fire" located?',
      questionHi: '"अग्नि वलय" (Ring of Fire) किस महासागर में स्थित है?',
      optionsEn: [
        'Atlantic Ocean',
        'Indian Ocean',
        'Pacific Ocean',
        'Arctic Ocean'
      ],
      optionsHi: [
        'अटलांटिक महासागर',
        'हिंद महासागर',
        'प्रशांत महासागर',
        'आर्कटिक महासागर'
      ],
      correctIndex: 2,
      explanationEn:
          'The Pacific Ring of Fire borders the Pacific Ocean and hosts over 75% of Earth’s active volcanoes.',
      explanationHi:
          'प्रशांत महासागर के चारों ओर स्थित "रिंग ऑफ फायर" में विश्व के अधिकांश सक्रिय ज्वालामुखी व भूकंप क्षेत्र आते हैं।',
      category: GkCategory.geography,
      difficulty: GkDifficulty.hard,
    ),

    // ==================== 3. विज्ञान / SCIENCE ====================
    GkQuestion(
      id: 'gk_sci_1',
      questionEn: 'Which organelle is known as the "powerhouse of the cell"?',
      questionHi: 'कोशिका का "पावरहाउस" (ऊर्जा गृह) किसे कहा जाता है?',
      optionsEn: [
        'Nucleus',
        'Ribosome',
        'Mitochondria',
        'Endoplasmic Reticulum'
      ],
      optionsHi: [
        'केंद्रक (Nucleus)',
        'राइबोसोम',
        'माइटोकॉन्ड्रिया',
        'अंतर्द्रव्यी जालिका'
      ],
      correctIndex: 2,
      explanationEn:
          'Mitochondria produce ATP energy molecules via cellular respiration.',
      explanationHi:
          'माइटोकॉन्ड्रिया कोशिकीय श्वसन द्वारा ATP के रूप में ऊर्जा उत्पन्न करता है, इसलिए इसे कोशिका का पावरहाउस कहते हैं।',
      category: GkCategory.science,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_sci_2',
      questionEn: 'What is the chemical formula of common table salt?',
      questionHi: 'साधारण नमक का रासायनिक सूत्र क्या है?',
      optionsEn: ['NaHCO3', 'NaCl', 'KCl', 'Na2CO3'],
      optionsHi: ['NaHCO3', 'NaCl', 'KCl', 'Na2CO3'],
      correctIndex: 1,
      explanationEn:
          'Common salt is Sodium Chloride with the chemical formula NaCl.',
      explanationHi:
          'साधारण नमक का रासायनिक नाम सोडियम क्लोराइड और सूत्र NaCl होता है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_sci_3',
      questionEn:
          'Which vitamin is synthesized in human skin with the help of sunlight?',
      questionHi:
          'सूर्य के प्रकाश की सहायता से मानव शरीर में किस विटामिन का निर्माण होता है?',
      optionsEn: ['Vitamin A', 'Vitamin B12', 'Vitamin C', 'Vitamin D'],
      optionsHi: ['विटामिन A', 'विटामिन B12', 'विटामिन C', 'विटामिन D'],
      correctIndex: 3,
      explanationEn:
          'Vitamin D is synthesized in skin upon exposure to UVB rays from sunlight.',
      explanationHi:
          'सूर्य की पराबैंगनी (UVB) किरणों की मदद से त्वचा में विटामिन D का संश्लेषण होता है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_sci_4',
      questionEn: 'What is the SI unit of electric current?',
      questionHi: 'विद्युत धारा (Electric Current) का SI मात्रक क्या है?',
      optionsEn: ['Volt', 'Ohm', 'Ampere', 'Watt'],
      optionsHi: ['वोल्ट', 'ओम', 'एम्पीयर', 'वाट'],
      correctIndex: 2,
      explanationEn: 'The Ampere (A) is the SI unit of electric current.',
      explanationHi: 'विद्युत धारा का SI मात्रक एम्पीयर (A) है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_sci_5',
      questionEn: 'In which medium does sound travel the fastest?',
      questionHi: 'ध्वनि की चाल किस माध्यम में सबसे अधिक होती है?',
      optionsEn: ['Vacuum', 'Air', 'Water', 'Solid (Steel)'],
      optionsHi: [
        'निर्वात (Vacuum)',
        'वायु (Air)',
        'जल (Water)',
        'ठोस / इस्पात (Steel)'
      ],
      correctIndex: 3,
      explanationEn:
          'Particles are closest in solids (like steel, ~5000 m/s), so sound travels fastest in solids and cannot travel in vacuum.',
      explanationHi:
          'ठोस पदार्थों के अणु अत्यंत सघन होते हैं, इसलिए ध्वनि की चाल ठोस (इस्पात) में सर्वाधिक (~5000 m/s) होती है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_sci_6',
      questionEn: 'Deficiency of Vitamin C causes which disease?',
      questionHi: 'विटामिन C की कमी से कौन सा रोग होता है?',
      optionsEn: ['Beriberi', 'Rickets', 'Night blindness', 'Scurvy'],
      optionsHi: ['बेरी-बेरी', 'रिकेट्स', 'रतौंधी', 'स्कर्वी'],
      correctIndex: 3,
      explanationEn:
          'Deficiency of Vitamin C (ascorbic acid) causes Scurvy (bleeding gums).',
      explanationHi:
          'विटामिन C (एस्कॉर्बिक अम्ल) की कमी से स्कर्वी रोग (मसूड़ों से खून आना) होता है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_sci_7',
      questionEn: 'Which human blood group is known as the Universal Donor?',
      questionHi:
          'मानव शरीर का कौन सा रक्त समूह "सर्वदाता" (Universal Donor) कहलाता है?',
      optionsEn: ['AB Positive', 'O Negative', 'O Positive', 'A Negative'],
      optionsHi: [
        'AB पॉजिटिव (AB+)',
        'O नेगेटिव (O-)',
        'O पॉजिटिव (O+)',
        'A नेगेटिव (A-)'
      ],
      correctIndex: 1,
      explanationEn:
          'O negative RBCs lack A, B, and Rh antigens, making O- safe for any recipient in emergencies.',
      explanationHi:
          'O नेगेटिव रक्त में A, B या Rh एंटीजन नहीं होते, इसलिए यह किसी भी व्यक्ति को दिया जा सकता है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_sci_8',
      questionEn: 'What is the SI unit of the power of a lens?',
      questionHi: 'लेंस की क्षमता (Power of Lens) का मात्रक क्या है?',
      optionsEn: ['Watt', 'Joule', 'Diopter', 'Candela'],
      optionsHi: ['वाट', 'जूल', 'डायोप्टर (Diopter)', 'कैंडेला'],
      correctIndex: 2,
      explanationEn:
          'Lens power P = 1 / focal length (in meters) is measured in Diopters (D).',
      explanationHi:
          'लेंस की क्षमता P = 1/f (मीटर में) होती है और इसका मात्रक डायोप्टर (D) है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_sci_9',
      questionEn: 'What is the approximate pH value of pure water at 25°C?',
      questionHi: '25°C पर शुद्ध जल का pH मान लगभग कितना होता है?',
      optionsEn: ['5', '7', '9', '0'],
      optionsHi: ['5', '7', '9', '0'],
      correctIndex: 1,
      explanationEn: 'Pure water is neutral with a pH value of 7 at 25°C.',
      explanationHi: 'शुद्ध जल उदासीन होता है, इसलिए इसका pH मान 7 होता है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_sci_10',
      questionEn: 'Which metal remains liquid at normal room temperature?',
      questionHi:
          'कौन सी धातु सामान्य कमरे के तापमान पर द्रव अवस्था में पाई जाती है?',
      optionsEn: ['Sodium', 'Mercury', 'Aluminium', 'Gallium'],
      optionsHi: ['सोडियम', 'पारा (Mercury)', 'एल्युमीनियम', 'लोहा'],
      correctIndex: 1,
      explanationEn:
          'Mercury (Hg) is the only metal that is liquid at standard room temperature (~25°C).',
      explanationHi:
          'पारा (Hg) एकमात्र ऐसी धातु है जो सामान्य कमरे के तापमान पर द्रव अवस्था में रहती है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_sci_11',
      questionEn:
          'Which mirror is used as a rear-view mirror in vehicles to see traffic behind?',
      questionHi:
          'वाहनों में पीछे का यातायात देखने के लिए किस दर्पण का उपयोग किया जाता है?',
      optionsEn: [
        'Concave mirror',
        'Convex mirror',
        'Plane mirror',
        'Cylindrical mirror'
      ],
      optionsHi: [
        'अवतल दर्पण',
        'उत्तल दर्पण (Convex)',
        'समतल दर्पण',
        'बेलनाकार दर्पण'
      ],
      correctIndex: 1,
      explanationEn:
          'Convex mirrors form erect, diminished images with a wider field of view.',
      explanationHi:
          'उत्तल दर्पण सीधा, छोटा और विस्तृत क्षेत्र का प्रतिबिंब बनाता है, इसलिए इसका उपयोग पश्च-दृश्य दर्पण में होता है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_sci_12',
      questionEn:
          'Which gas is chiefly responsible for the greenhouse effect and global warming?',
      questionHi:
          'हरितगृह प्रभाव (Greenhouse Effect) के लिए मुख्य रूप से कौन सी गैस उत्तरदायी है?',
      optionsEn: ['Nitrogen', 'Oxygen', 'Carbon Dioxide', 'Argon'],
      optionsHi: ['नाइट्रोजन', 'ऑक्सीजन', 'कार्बन डाइऑक्साइड (CO2)', 'आर्गन'],
      correctIndex: 2,
      explanationEn:
          'Carbon dioxide (CO2) traps infrared heat in Earth’s atmosphere, driving global warming.',
      explanationHi:
          'कार्बन डाइऑक्साइड (CO2) पृथ्वी की ऊष्मा को रोककर हरितगृह प्रभाव बढ़ाती है।',
      category: GkCategory.science,
      difficulty: GkDifficulty.hard,
    ),

    // ==================== 4. भारतीय संविधान / INDIAN CONSTITUTION ====================
    GkQuestion(
      id: 'gk_pol_1',
      questionEn:
          'Which Article is called the "Heart and Soul of the Indian Constitution" by Dr. B.R. Ambedkar?',
      questionHi:
          'डॉ. भीमराव अंबेडकर ने किस अनुच्छेद को "संविधान की आत्मा और हृदय" कहा है?',
      optionsEn: ['Article 14', 'Article 19', 'Article 21', 'Article 32'],
      optionsHi: ['अनुच्छेद 14', 'अनुच्छेद 19', 'अनुच्छेद 21', 'अनुच्छेद 32'],
      correctIndex: 3,
      explanationEn:
          'Article 32 grants the Right to Constitutional Remedies, letting citizens move the Supreme Court directly.',
      explanationHi:
          'अनुच्छेद 32 (संवैधानिक उपचारों का अधिकार) को डॉ. अंबेडकर ने संविधान की आत्मा और हृदय कहा है।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_pol_2',
      questionEn:
          'Under which Schedule are the 22 official languages recognized by India listed?',
      questionHi:
          'भारतीय संविधान की किस अनुसूची में 22 आधिकारिक भाषाओं का उल्लेख है?',
      optionsEn: [
        'Seventh Schedule',
        'Eighth Schedule',
        'Ninth Schedule',
        'Tenth Schedule'
      ],
      optionsHi: [
        'सातवीं अनुसूची',
        'आठवीं अनुसूची',
        'नौवीं अनुसूची',
        'दसवीं अनुसूची'
      ],
      correctIndex: 1,
      explanationEn:
          'The Eighth Schedule of the Indian Constitution recognizes 22 official languages.',
      explanationHi:
          'संविधान की आठवीं अनुसूची में वर्तमान में 22 मान्यता प्राप्त भाषाएँ शामिल हैं।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_pol_3',
      questionEn: 'Who acts as the ex-officio Chairman of the Rajya Sabha?',
      questionHi: 'राज्यसभा का पदेन सभापति कौन होता है?',
      optionsEn: [
        'The President',
        'The Vice-President',
        'The Prime Minister',
        'Speaker of Lok Sabha'
      ],
      optionsHi: [
        'राष्ट्रपति',
        'उपराष्ट्रपति',
        'प्रधानमंत्री',
        'लोकसभा अध्यक्ष'
      ],
      correctIndex: 1,
      explanationEn:
          'Under Article 64, the Vice-President of India is the ex-officio Chairman of Rajya Sabha.',
      explanationHi:
          'अनुच्छेद 64 के अनुसार भारत के उपराष्ट्रपति राज्यसभा के पदेन सभापति होते हैं।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_pol_4',
      questionEn:
          'What is the minimum age required to become a member of the Lok Sabha?',
      questionHi: 'लोकसभा का सदस्य बनने के लिए न्यूनतम आयु कितनी होनी चाहिए?',
      optionsEn: ['18 years', '21 years', '25 years', '30 years'],
      optionsHi: ['18 वर्ष', '21 वर्ष', '25 वर्ष', '30 वर्ष'],
      correctIndex: 2,
      explanationEn:
          'Article 84(b) requires 25 years for Lok Sabha and 30 years for Rajya Sabha.',
      explanationHi:
          'अनुच्छेद 84(b) के तहत लोकसभा सदस्य हेतु न्यूनतम आयु 25 वर्ष (और राज्यसभा हेतु 30 वर्ष) निर्धारित है।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_pol_5',
      questionEn:
          'Which Amendment added "Socialist", "Secular", and "Integrity" to the Preamble?',
      questionHi:
          'भारतीय संविधान की प्रस्तावना में "धर्मनिरपेक्ष" और "समाजवादी" शब्द किस संशोधन द्वारा जोड़े गए?',
      optionsEn: [
        '42nd Amendment (1976)',
        '44th Amendment (1978)',
        '52nd Amendment (1985)',
        '73rd Amendment (1992)'
      ],
      optionsHi: [
        '42वां संशोधन (1976)',
        '44वां संशोधन (1978)',
        '52वां संशोधन (1985)',
        '73वां संशोधन (1992)'
      ],
      correctIndex: 0,
      explanationEn:
          'The 42nd Constitutional Amendment Act, 1976 inserted Socialist, Secular, and Integrity into the Preamble.',
      explanationHi:
          '42वें संविधान संशोधन अधिनियम 1976 द्वारा प्रस्तावना में समाजवादी, धर्मनिरपेक्ष और अखंडता शब्द जोड़े गए।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_pol_6',
      questionEn:
          'From which country were "Fundamental Duties" borrowed in the Indian Constitution?',
      questionHi:
          'भारतीय संविधान में "मौलिक कर्तव्य" (Fundamental Duties) किस देश के संविधान से लिए गए हैं?',
      optionsEn: ['USA', 'USSR (Russia)', 'United Kingdom', 'Ireland'],
      optionsHi: [
        'अमेरिका (USA)',
        'सोवियत संघ / रूस (USSR)',
        'ब्रिटेन (UK)',
        'आयरलैंड'
      ],
      correctIndex: 1,
      explanationEn:
          'Fundamental Duties (Article 51A) were added via the 42nd Amendment, inspired by the USSR.',
      explanationHi:
          'मौलिक कर्तव्य (अनुच्छेद 51A) 42वें संशोधन द्वारा पूर्व सोवियत संघ (रूस) के संविधान से प्रेरित होकर जोड़े गए।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_pol_7',
      questionEn:
          'Under which Article does the President constitute the Finance Commission every 5 years?',
      questionHi:
          'राष्ट्रपति किस अनुच्छेद के तहत प्रत्येक 5 वर्ष में वित्त आयोग का गठन करते हैं?',
      optionsEn: ['Article 268', 'Article 280', 'Article 312', 'Article 324'],
      optionsHi: [
        'अनुच्छेद 268',
        'अनुच्छेद 280',
        'अनुच्छेद 312',
        'अनुच्छेद 324'
      ],
      correctIndex: 1,
      explanationEn:
          'Article 280 provides for a Finance Commission every 5 years to recommend tax distribution.',
      explanationHi:
          'अनुच्छेद 280 के अंतर्गत राष्ट्रपति केंद्र और राज्यों के मध्य वित्तीय बंटवारे हेतु वित्त आयोग का गठन करते हैं।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_pol_8',
      questionEn:
          'Who certifies whether a Bill introduced in Parliament is a Money Bill?',
      questionHi:
          'संसद में कोई विधेयक "धन विधेयक" (Money Bill) है या नहीं, इसका अंतिम निर्णय कौन करता है?',
      optionsEn: [
        'The President',
        'The Prime Minister',
        'Speaker of Lok Sabha',
        'Finance Minister'
      ],
      optionsHi: [
        'राष्ट्रपति',
        'प्रधानमंत्री',
        'लोकसभा अध्यक्ष',
        'वित्त मंत्री'
      ],
      correctIndex: 2,
      explanationEn:
          'Under Article 110(3), the Lok Sabha Speaker’s decision on a Money Bill is final.',
      explanationHi:
          'अनुच्छेद 110(3) के अनुसार धन विधेयक पर लोकसभा अध्यक्ष का प्रमाण-पत्र व निर्णय अंतिम होता है।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_pol_9',
      questionEn:
          'Which Amendment made Free & Compulsory Education a Fundamental Right (Article 21A)?',
      questionHi:
          'किस संविधान संशोधन ने प्राथमिक शिक्षा को मौलिक अधिकार (अनुच्छेद 21A) बनाया?',
      optionsEn: [
        '42nd Amendment',
        '44th Amendment',
        '73rd Amendment',
        '86th Amendment'
      ],
      optionsHi: [
        '42वां संशोधन',
        '44वां संशोधन',
        '73वां संशोधन',
        '86वां संशोधन'
      ],
      correctIndex: 3,
      explanationEn:
          'The 86th Amendment Act (2002) inserted Article 21A for children aged 6–14 years.',
      explanationHi:
          '86वें संविधान संशोधन अधिनियम (2002) द्वारा 6 से 14 वर्ष के बच्चों हेतु शिक्षा को अनुच्छेद 21A में मौलिक अधिकार बनाया गया।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_pol_10',
      questionEn:
          'Which Article empowers the Election Commission of India to conduct elections?',
      questionHi:
          'भारत के निर्वाचन आयोग का उल्लेख संविधान के किस अनुच्छेद में किया गया है?',
      optionsEn: ['Article 315', 'Article 324', 'Article 352', 'Article 368'],
      optionsHi: [
        'अनुच्छेद 315',
        'अनुच्छेद 324',
        'अनुच्छेद 352',
        'अनुच्छेद 368'
      ],
      correctIndex: 1,
      explanationEn:
          'Article 324 vests superintendence, direction, and control of elections in the Election Commission.',
      explanationHi:
          'अनुच्छेद 324 में भारत के स्वतंत्र निर्वाचन आयोग की शक्तियों व कार्यों का प्रावधान है।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_pol_11',
      questionEn:
          'The 73rd Constitutional Amendment Act (1992) is related to what system?',
      questionHi:
          '73वां संविधान संशोधन अधिनियम (1992) किस व्यवस्था से संबंधित है?',
      optionsEn: [
        'Anti-Defection Law',
        'Panchayati Raj System',
        'Municipalities',
        'Goods & Services Tax'
      ],
      optionsHi: [
        'दलबदल कानून',
        'पंचायती राज व्यवस्था',
        'नगर पालिकाएँ',
        'वस्तु एवं सेवा कर (GST)'
      ],
      correctIndex: 1,
      explanationEn:
          'The 73rd Amendment gave constitutional status to Panchayati Raj Institutions (11th Schedule).',
      explanationHi:
          '73वें संशोधन द्वारा ग्राम पंचायतों को संवैधानिक दर्जा दिया गया और संविधान में 11वीं अनुसूची जोड़ी गई।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_pol_12',
      questionEn:
          'Which Part of the Constitution deals with Directive Principles of State Policy (DPSP)?',
      questionHi:
          'राज्य के नीति निदेशक तत्व (DPSP) संविधान के किस भाग में वर्णित हैं?',
      optionsEn: ['Part II', 'Part III', 'Part IV', 'Part V'],
      optionsHi: ['भाग II', 'भाग III', 'भाग IV', 'भाग V'],
      correctIndex: 2,
      explanationEn:
          'Part IV (Articles 36–51) covers Directive Principles of State Policy, inspired by Ireland.',
      explanationHi:
          'संविधान के भाग IV (अनुच्छेद 36–51) में नीति निदेशक तत्वों का वर्णन है, जो आयरलैंड से लिए गए हैं।',
      category: GkCategory.constitution,
      difficulty: GkDifficulty.hard,
    ),

    // ==================== 5. खेल / SPORTS ====================
    GkQuestion(
      id: 'gk_spt_1',
      questionEn:
          'Who was the first Indian athlete to win an individual Olympic Gold Medal?',
      questionHi:
          'व्यक्तिगत ओलंपिक स्वर्ण पदक जीतने वाले पहले भारतीय खिलाड़ी कौन थे?',
      optionsEn: [
        'Neeraj Chopra',
        'Abhinav Bindra',
        'Milkha Singh',
        'Vijender Singh'
      ],
      optionsHi: [
        'नीरज चोपड़ा',
        'अभिनव बिंद्रा',
        'मिल्खा सिंह',
        'विजेंदर सिंह'
      ],
      correctIndex: 1,
      explanationEn:
          'Abhinav Bindra won India’s first individual Olympic gold in 10m Air Rifle at Beijing 2008.',
      explanationHi:
          'अभिनव बिंद्रा ने 2008 बीजिंग ओलंपिक में 10 मीटर एयर राइफल निशानेबाजी में भारत का पहला व्यक्तिगत स्वर्ण पदक जीता था।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_spt_2',
      questionEn:
          'How many players are on the field per team in a Hockey match?',
      questionHi:
          'हॉकी के खेल में प्रत्येक टीम से मैदान में कितने खिलाड़ी होते हैं?',
      optionsEn: ['9', '10', '11', '12'],
      optionsHi: ['9', '10', '11', '12'],
      correctIndex: 2,
      explanationEn:
          'Each field hockey team fields 11 players at a time, including a goalkeeper.',
      explanationHi:
          'क्रिकेट और फुटबॉल की तरह हॉकी में भी प्रत्येक टीम में 11 खिलाड़ी खेलते हैं।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_spt_3',
      questionEn:
          'The prestigious "Durand Cup" is associated with which sport?',
      questionHi: 'प्रतिष्ठित "डूरंड कप" किस खेल से संबंधित है?',
      optionsEn: ['Cricket', 'Football', 'Hockey', 'Badminton'],
      optionsHi: ['क्रिकेट', 'फुटबॉल', 'हॉकी', 'बैडमिंटन'],
      correctIndex: 1,
      explanationEn:
          'Founded in 1888, the Durand Cup is Asia’s oldest football tournament.',
      explanationHi:
          '1888 में शुरू हुआ डूरंड कप एशिया का सबसे पुराना और भारत का प्रमुख फुटबॉल टूर्नामेंट है।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_spt_4',
      questionEn:
          'Neeraj Chopra is associated with which track and field discipline?',
      questionHi: 'नीरज चोपड़ा का संबंध किस एथलेटिक्स स्पर्धा से है?',
      optionsEn: ['Discus Throw', 'Shot Put', 'Javelin Throw', 'High Jump'],
      optionsHi: [
        'डिस्कस थ्रो',
        'शॉट पुट',
        'भाला फेंक (Javelin Throw)',
        'ऊँची कूद'
      ],
      correctIndex: 2,
      explanationEn:
          'Neeraj Chopra won Olympic Gold in Javelin Throw at Tokyo 2020.',
      explanationHi:
          'नीरज चोपड़ा ने टोक्यो ओलंपिक 2020 में भाला फेंक (Javelin Throw) में ऐतिहासिक स्वर्ण पदक जीता था।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_spt_5',
      questionEn:
          'Major Dhyan Chand’s birthday (August 29) is celebrated in India as what day?',
      questionHi:
          'मेजर ध्यानचंद के जन्मदिवस (29 अगस्त) को भारत में किस रूप में मनाया जाता है?',
      optionsEn: [
        'Youth Day',
        'National Sports Day',
        'Army Day',
        'Fitness Day'
      ],
      optionsHi: [
        'युवा दिवस',
        'राष्ट्रीय खेल दिवस',
        'थल सेना दिवस',
        'फिटनेस दिवस'
      ],
      correctIndex: 1,
      explanationEn:
          'August 29 is celebrated annually as National Sports Day in honour of hockey wizard Major Dhyan Chand.',
      explanationHi:
          'हॉकी के जादूगर मेजर ध्यानचंद की स्मृति में 29 अगस्त को प्रतिवर्ष "राष्ट्रीय खेल दिवस" मनाया जाता है।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_spt_6',
      questionEn:
          'The "Thomas Cup" is an international team championship in which sport?',
      questionHi: '"थॉमस कप" किस खेल की विश्व पुरुष टीम चैंपियनशिप है?',
      optionsEn: ['Tennis', 'Table Tennis', 'Badminton', 'Squash'],
      optionsHi: ['टेनिस', 'टेबल टेनिस', 'बैडमिंटन', 'स्क्वैश'],
      correctIndex: 2,
      explanationEn:
          'Thomas Cup is the men’s world team badminton championship; India won its maiden title in 2022.',
      explanationHi:
          'थॉमस कप पुरुषों की विश्व बैडमिंटन चैंपियनशिप है, जिसे भारत ने पहली बार 2022 में जीता था।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_spt_7',
      questionEn: 'What does the term "Checkmate" strictly belong to?',
      questionHi: '"चेकमेट" (Checkmate) शब्द किस खेल से संबंधित है?',
      optionsEn: ['Boxing', 'Chess', 'Billiards', 'Fencing'],
      optionsHi: ['मुक्केबाजी', 'शतरंज (Chess)', 'बिलियर्ड्स', 'तलवारबाजी'],
      correctIndex: 1,
      explanationEn:
          'Checkmate is a game-ending condition in Chess where the King is in check with no legal escape.',
      explanationHi:
          '"चेकमेट" या शह और मात शतरंज (Chess) के खेल का निर्णायक पद है।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_spt_8',
      questionEn:
          'Where is the headquarters of the International Cricket Council (ICC) located?',
      questionHi:
          'अंतर्राष्ट्रीय क्रिकेट परिषद (ICC) का मुख्यालय कहाँ स्थित है?',
      optionsEn: ['London', 'Mumbai', 'Dubai', 'Melbourne'],
      optionsHi: ['लंदन', 'मुंबई', 'दुबई', 'मेलबर्न'],
      correctIndex: 2,
      explanationEn:
          'The ICC headquarters moved from London to Dubai (UAE) in 2005.',
      explanationHi:
          'ICC का मुख्यालय 2005 से दुबई (संयुक्त अरब अमीरात) में स्थित है।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_spt_9',
      questionEn:
          'Who became the youngest World Chess Champion in history in December 2024?',
      questionHi:
          'दिसंबर 2024 में इतिहास के सबसे कम उम्र के विश्व शतरंज चैंपियन कौन बने?',
      optionsEn: [
        'R. Praggnanandhaa',
        'D. Gukesh',
        'Viswanathan Anand',
        'Arjun Erigaisi'
      ],
      optionsHi: [
        'आर. प्रज्ञानानंद',
        'डी. गुकेश',
        'विश्वनाथन आनंद',
        'अर्जुन एरिगैसी'
      ],
      correctIndex: 1,
      explanationEn:
          'India’s D. Gukesh (18 years) defeated Ding Liren in Singapore in December 2024.',
      explanationHi:
          'भारत के 18 वर्षीय डी. गुकेश ने दिसंबर 2024 में विश्व शतरंज चैंपियनशिप जीतकर यह इतिहास रचा।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_spt_10',
      questionEn:
          'In the Olympic flag, the five interlocking rings represent what?',
      questionHi: 'ओलंपिक ध्वज में आपस में जुड़े पांच छल्ले किसका प्रतीक हैं?',
      optionsEn: [
        'Five Sports',
        'Five Continents',
        'Five Values',
        'Five Founding Nations'
      ],
      optionsHi: [
        'पांच प्रमुख खेल',
        'पांच महाद्वीपों की एकता',
        'पांच पदक',
        'पांच मौसम'
      ],
      correctIndex: 1,
      explanationEn:
          'The five rings (blue, yellow, black, green, red) represent the five inhabited continents united by Olympism.',
      explanationHi:
          'ओलंपिक ध्वज के पांच रंगीन छल्ले विश्व के पांच प्रमुख महाद्वीपों की एकता के प्रतीक हैं।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_spt_11',
      questionEn:
          'Which prestigious trophy is awarded annually to the winner of India’s premier domestic cricket championship?',
      questionHi:
          'भारत की प्रमुख घरेलू प्रथम श्रेणी क्रिकेट प्रतियोगिता की ट्रॉफी कौन सी है?',
      optionsEn: [
        'Santosh Trophy',
        'Ranji Trophy',
        'Deodhar Trophy',
        'Irani Cup'
      ],
      optionsHi: ['संतोष ट्रॉफी', 'रणजी ट्रॉफी', 'देवधर ट्रॉफी', 'सुब्रतो कप'],
      correctIndex: 1,
      explanationEn:
          'The Ranji Trophy, named after Ranjitsinhji, is India’s premier domestic first-class cricket tournament.',
      explanationHi:
          'रणजी ट्रॉफी भारत की सबसे बड़ी घरेलू प्रथम श्रेणी क्रिकेट चैंपियनशिप है।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_spt_12',
      questionEn:
          'What is the regulation distance of a standard Olympic Marathon race?',
      questionHi: 'मानक ओलंपिक मैराथन दौड़ की कुल दूरी कितनी होती है?',
      optionsEn: ['36.5 km', '40.0 km', '42.195 km', '45.25 km'],
      optionsHi: ['36.5 किमी', '40.0 किमी', '42.195 किमी', '45.25 किमी'],
      correctIndex: 2,
      explanationEn:
          'A standard marathon distance is exactly 42.195 kilometers (26 miles 385 yards).',
      explanationHi:
          'ओलंपिक मानक मैराथन दौड़ की आधिकारिक दूरी 42.195 किलोमीटर (26 मील 385 गज) होती है।',
      category: GkCategory.sports,
      difficulty: GkDifficulty.hard,
    ),

    // ==================== 6. करेंट अफेयर्स / CURRENT AFFAIRS ====================
    GkQuestion(
      id: 'gk_ca_1',
      questionEn:
          'What was the name of the landing site of Chandrayaan-3 Vikram Lander on the Moon’s South Pole?',
      questionHi:
          'चंद्रयान-3 के विक्रम लैंडर के चंद्रमा के दक्षिणी ध्रुव पर उतरने वाले स्थान को क्या नाम दिया गया?',
      optionsEn: [
        'Tiranga Point',
        'Shiv Shakti Point',
        'Jawahar Point',
        'Aryabhata Point'
      ],
      optionsHi: [
        'तिरंगा पॉइंट',
        'शिव शक्ति पॉइंट',
        'जवाहर पॉइंट',
        'आर्यभट्ट पॉइंट'
      ],
      correctIndex: 1,
      explanationEn:
          'The landing spot of Chandrayaan-3 (23 Aug 2023) was officially named "Shiv Shakti Point".',
      explanationHi:
          '23 अगस्त 2023 को चंद्रयान-3 की सफल लैंडिंग स्थल को "शिव शक्ति पॉइंट" नाम दिया गया।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_ca_2',
      questionEn:
          'What is the name of India’s first solar space observatory mission launched by ISRO?',
      questionHi:
          'ISRO द्वारा प्रक्षेपित भारत के पहले सूर्य अध्ययन मिशन का नाम क्या है?',
      optionsEn: ['Surya-1', 'Aditya-L1', 'Bhaskar-L2', 'Gaganyaan'],
      optionsHi: ['सूर्य-1', 'आदित्य-L1', 'भास्कर-L2', 'गगनयान'],
      correctIndex: 1,
      explanationEn:
          'Aditya-L1 studies the Sun from the Sun-Earth Lagrange Point L1.',
      explanationHi:
          'आदित्य-L1 भारत का पहला अंतरिक्ष-आधारित सौर मिशन है जो L1 बिंदु से सूर्य का अध्ययन करता है।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_ca_3',
      questionEn:
          'What is the theme of India’s G20 Presidency ("Vasudhaiva Kutumbakam")?',
      questionHi:
          'भारत की G20 अध्यक्षता ("वसुधैव कुटुम्बकम") का मुख्य विषय (Theme) क्या था?',
      optionsEn: [
        'One World, One Currency',
        'One Earth, One Family, One Future',
        'Global Peace & Trade',
        'Digital India, Green World',
      ],
      optionsHi: [
        'एक विश्व, एक मुद्रा',
        'एक पृथ्वी, एक परिवार, एक भविष्य',
        'वैश्विक शांति व व्यापार',
        'डिजिटल भारत, हरित विश्व',
      ],
      correctIndex: 1,
      explanationEn:
          'India’s G20 motto was "Vasudhaiva Kutumbakam — One Earth, One Family, One Future".',
      explanationHi:
          'भारत की G20 अध्यक्षता की थीम "वसुधैव कुटुम्बकम — एक पृथ्वी, एक परिवार, एक भविष्य" थी।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_ca_4',
      questionEn:
          'Where is India’s new Parliament House (Samvidhan Sadan sits beside it) located?',
      questionHi:
          'भारत का नया संसद भवन किस परियोजना के अंतर्गत नई दिल्ली में निर्मित किया गया है?',
      optionsEn: [
        'Bharatmala',
        'Central Vista Redevelopment',
        'Sagarmala',
        'Smart Mission'
      ],
      optionsHi: [
        'भारतमाला परियोजना',
        'सेंट्रल विस्टा पुनर्विकास परियोजना',
        'सागरमाला परियोजना',
        'उड़ान मिशन'
      ],
      correctIndex: 1,
      explanationEn:
          'The new triangular Parliament building was built under the Central Vista Redevelopment Project.',
      explanationHi:
          'नया संसद भवन सेंट्रल विस्टा पुनर्विकास परियोजना के तहत नई दिल्ली में निर्मित किया गया है।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_ca_5',
      questionEn:
          'Which institution replaced the Planning Commission of India on 1 January 2015?',
      questionHi:
          '1 जनवरी 2015 को योजना आयोग के स्थान पर किस संस्था का गठन किया गया?',
      optionsEn: [
        'Finance Commission',
        'NITI Aayog',
        'SEBI',
        'National Development Bank'
      ],
      optionsHi: [
        'वित्त आयोग',
        'नीति आयोग (NITI Aayog)',
        'सेबी (SEBI)',
        'राष्ट्रीय विकास बैंक'
      ],
      correctIndex: 1,
      explanationEn:
          'NITI (National Institution for Transforming India) Aayog serves as the policy think tank of India.',
      explanationHi:
          'नीति (NITI) आयोग ने योजना आयोग का स्थान लिया, जिसके पदेन अध्यक्ष प्रधानमंत्री होते हैं।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_ca_6',
      questionEn:
          'Which Constitutional Amendment Act reserved one-third seats for women in Lok Sabha & State Assemblies?',
      questionHi:
          'नारी शक्ति वंदन अधिनियम (लोकसभा व विधानसभाओं में 33% महिला आरक्षण) कौन सा संविधान संशोधन है?',
      optionsEn: [
        '101st Amendment',
        '104th Amendment',
        '105th Amendment',
        '106th Amendment'
      ],
      optionsHi: [
        '101वां संशोधन',
        '104वां संशोधन',
        '105वां संशोधन',
        '106वां संविधान संशोधन'
      ],
      correctIndex: 3,
      explanationEn:
          'The 106th Constitutional Amendment Act (Nari Shakti Vandan Adhiniyam, 2023) provides 33% reservation.',
      explanationHi:
          '106वां संविधान संशोधन अधिनियम, 2023 (नारी शक्ति वंदन अधिनियम) संसद व विधानसभाओं में 33% महिला आरक्षण प्रदान करता है।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_ca_7',
      questionEn:
          'What is the name of India’s digital real-time inter-bank payment system developed by NPCI?',
      questionHi:
          'NPCI द्वारा विकसित भारत की त्वरित डिजिटल भुगतान प्रणाली का नाम क्या है?',
      optionsEn: ['SWIFT', 'UPI', 'NEFT-Global', 'MIBOR'],
      optionsHi: ['SWIFT', 'यूपीआई (UPI)', 'रियलपे', 'चेकबैंक'],
      correctIndex: 1,
      explanationEn:
          'Unified Payments Interface (UPI) is operated by NPCI and widely adopted across India and partner nations.',
      explanationHi:
          'यूनिफाइड पेमेंट्स इंटरफेस (UPI) NPCI द्वारा संचालित भारत की विश्व-प्रसिद्ध त्वरित डिजिटल भुगतान प्रणाली है।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_ca_8',
      questionEn:
          'Under the New Education Policy (NEP 2020), the old 10+2 school structure is replaced by which model?',
      questionHi:
          'राष्ट्रीय शिक्षा नीति (NEP 2020) में पुरानी 10+2 प्रणाली के स्थान पर कौन सा नया ढाँचा अपनाया गया है?',
      optionsEn: ['6+3+3', '5+3+3+4', '4+4+4', '5+4+3'],
      optionsHi: ['6+3+3', '5+3+3+4', '4+4+4', '5+4+3'],
      correctIndex: 1,
      explanationEn:
          'NEP 2020 introduced the 5+3+3+4 foundational-preparatory-middle-secondary school structure.',
      explanationHi:
          'NEP 2020 में बुनियादी से माध्यमिक स्तर तक 5+3+3+4 की नई शैक्षणिक संरचना लागू की गई है।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_ca_9',
      questionEn:
          'Who became the Chairman of ISRO leading India’s upcoming Gaganyaan & Chandrayaan missions in 2025?',
      questionHi:
          'जनवरी 2025 में ISRO के नए अध्यक्ष (Chairman) के रूप में किसे नियुक्त किया गया?',
      optionsEn: [
        'K. Sivan',
        'S. Somanath',
        'V. Narayanan',
        'A.S. Kiran Kumar'
      ],
      optionsHi: ['के. सिवन', 'एस. सोमनाथ', 'वी. नारायणन', 'ए.एस. किरण कुमार'],
      correctIndex: 2,
      explanationEn:
          'Dr. V. Narayanan assumed charge as Chairman of ISRO and Secretary of the Department of Space in Jan 2025.',
      explanationHi:
          'जनवरी 2025 में क्रायोजेनिक विशेषज्ञ डॉ. वी. नारायणन ने ISRO के अध्यक्ष का पदभार संभाला।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_ca_10',
      questionEn:
          'What new criminal procedure law replaced the Indian Penal Code (IPC) in 2024?',
      questionHi:
          '2024 में भारतीय दंड संहिता (IPC) के स्थान पर कौन सा नया कानून लागू किया गया?',
      optionsEn: [
        'Bharatiya Nyaya Sanhita (BNS)',
        'Bharatiya Sakshya Adhiniyam',
        'Civil Justice Code',
        'Naya Vidhi Samhita'
      ],
      optionsHi: [
        'भारतीय न्याय संहिता (BNS)',
        'भारतीय साक्ष्य अधिनियम',
        'सिविल न्याय संहिता',
        'राष्ट्रीय दंड कोड'
      ],
      correctIndex: 0,
      explanationEn:
          'Bharatiya Nyaya Sanhita (BNS) replaced IPC; BNSS replaced CrPC; BSA replaced the Evidence Act.',
      explanationHi:
          'भारतीय न्याय संहिता (BNS) ने IPC, BNSS ने CrPC और BSA ने भारतीय साक्ष्य अधिनियम का स्थान लिया।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_ca_11',
      questionEn:
          'At which summit was the African Union admitted as a permanent member of G20?',
      questionHi:
          'किस शिखर सम्मेलन में अफ्रीकी संघ (African Union) को G20 का स्थायी सदस्य बनाया गया?',
      optionsEn: [
        'Bali Summit',
        'New Delhi G20 Summit',
        'Rio de Janeiro Summit',
        'Rome Summit'
      ],
      optionsHi: [
        'बाली सम्मेलन',
        'नई दिल्ली G20 सम्मेलन',
        'रियो डी जनेरियो सम्मेलन',
        'रोम सम्मेलन'
      ],
      correctIndex: 1,
      explanationEn:
          'During India’s 2023 New Delhi G20 Summit, the African Union became a permanent member.',
      explanationHi:
          '2023 के नई दिल्ली G20 शिखर सम्मेलन के दौरान भारत की पहल पर अफ्रीकी संघ स्थायी सदस्य बना।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_ca_12',
      questionEn:
          'PM-Surya Ghar: Muft Bijli Yojana aims to install rooftop solar panels on how many households?',
      questionHi:
          '"पीएम-सूर्य घर: मुफ्त बिजली योजना" के तहत कितने करोड़ घरों पर सोलर पैनल लगाने का लक्ष्य है?',
      optionsEn: ['50 Lakh', '1 Crore', '2 Crore', '5 Crore'],
      optionsHi: ['50 लाख घर', '1 करोड़ घर', '2 करोड़ घर', '5 करोड़ घर'],
      correctIndex: 1,
      explanationEn:
          'PM-Surya Ghar aims to provide up to 300 units free electricity monthly via rooftop solar for 1 crore households.',
      explanationHi:
          'इस योजना के अंतर्गत 1 करोड़ घरों की छत पर सोलर पैनल लगवाकर प्रति माह 300 यूनिट तक मुफ्त बिजली का लक्ष्य है।',
      category: GkCategory.currentAffairs,
      difficulty: GkDifficulty.hard,
    ),

    // ==================== 7. सामान्य ज्ञान / GENERAL KNOWLEDGE ====================
    GkQuestion(
      id: 'gk_gen_1',
      questionEn: 'Who wrote India’s National Anthem "Jana Gana Mana"?',
      questionHi: 'भारत के राष्ट्रगान "जन गण मन" के रचयिता कौन हैं?',
      optionsEn: [
        'Bankim Chandra Chatterjee',
        'Rabindranath Tagore',
        'Sarojini Naidu',
        'Subramania Bharati'
      ],
      optionsHi: [
        'बंकिम चंद्र चटर्जी',
        'रवींद्रनाथ टैगोर',
        'सरोजिनी नायडू',
        'सुब्रमण्यम भारती'
      ],
      correctIndex: 1,
      explanationEn:
          'Nobel laureate Rabindranath Tagore composed "Jana Gana Mana" in Bengali; it was adopted on 24 Jan 1950.',
      explanationHi:
          'गुरुदेव रवींद्रनाथ टैगोर ने राष्ट्रगान "जन गण मन" की रचना की थी, जिसे 24 जनवरी 1950 को अपनाया गया।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_gen_2',
      questionEn:
          'Which is the highest civilian honour of the Republic of India?',
      questionHi: 'भारत गणराज्य का सर्वोच्च नागरिक सम्मान कौन सा है?',
      optionsEn: [
        'Padma Vibhushan',
        'Param Vir Chakra',
        'Bharat Ratna',
        'Dadasaheb Phalke'
      ],
      optionsHi: [
        'पद्म विभूषण',
        'परमवीर चक्र',
        'भारत रत्न',
        'दादा साहब फाल्के'
      ],
      correctIndex: 2,
      explanationEn:
          'Bharat Ratna (instituted in 1954) is India’s highest civilian award.',
      explanationHi:
          '1954 में स्थापित "भारत रत्न" देश का सर्वोच्च नागरिक सम्मान है।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_gen_3',
      questionEn:
          'Which classical dance form originates from Kerala and means "Story-Play"?',
      questionHi: 'केरल राज्य का कौन सा शास्त्रीय नृत्य प्रसिद्ध है?',
      optionsEn: ['Bharatanatyam', 'Kathakali', 'Kuchipudi', 'Manipuri'],
      optionsHi: ['भरतनाट्यम', 'कथकली', 'कुचिपुड़ी', 'मणिपुरी'],
      correctIndex: 1,
      explanationEn:
          'Kathakali (literally story-play) and Mohiniyattam are classical dance forms of Kerala.',
      explanationHi:
          'कथकली और मोहिनीअट्टम केरल राज्य के प्रमुख शास्त्रीय नृत्य हैं।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_gen_4',
      questionEn:
          '1 Gigabyte (GB) is equal to how many Megabytes (MB) in binary storage?',
      questionHi:
          'बाइनरी कंप्यूटर स्टोरेज में 1 गीगाबाइट (GB) कितने मेगाबाइट (MB) के बराबर होता है?',
      optionsEn: ['1000 MB', '1024 MB', '1048 MB', '512 MB'],
      optionsHi: ['1000 MB', '1024 MB', '1048 MB', '512 MB'],
      correctIndex: 1,
      explanationEn: 'In binary units, 1 GB = 2^10 MB = 1024 MB.',
      explanationHi:
          'कंप्यूटर की बाइनरी मेमोरी में 1 GB = 1024 MB (2^10 MB) होता है।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_gen_5',
      questionEn:
          'Who was the first Indian woman to win the Booker Prize for "The God of Small Things"?',
      questionHi:
          '"द गॉड ऑफ स्मॉल थिंग्स" के लिए बुकर पुरस्कार जीतने वाली पहली भारतीय महिला कौन हैं?',
      optionsEn: [
        'Anita Desai',
        'Kiran Desai',
        'Arundhati Roy',
        'Jhumpa Lahiri'
      ],
      optionsHi: ['अनीता देसाई', 'किरण देसाई', 'अरुंधती रॉय', 'झुम्पा लाहिड़ी'],
      correctIndex: 2,
      explanationEn:
          'Arundhati Roy won the Booker Prize in 1997 for "The God of Small Things".',
      explanationHi:
          'अरुंधती रॉय ने 1997 में अपने उपन्यास "द गॉड ऑफ स्मॉल थिंग्स" के लिए मैन बुकर पुरस्कार जीता था।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_gen_6',
      questionEn: 'Where is the headquarters of UNESCO situated?',
      questionHi:
          'संयुक्त राष्ट्र की संस्था यूनेस्को (UNESCO) का मुख्यालय कहाँ स्थित है?',
      optionsEn: ['Geneva', 'Paris', 'New York', 'Vienna'],
      optionsHi: ['जिनेवा', 'पेरिस (फ्रांस)', 'न्यूयॉर्क', 'वियना'],
      correctIndex: 1,
      explanationEn: 'UNESCO is headquartered in Paris, France.',
      explanationHi:
          'यूनेस्को (UNESCO) का मुख्यालय पेरिस (फ्रांस) में स्थित है।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_gen_7',
      questionEn:
          'Which Indian scientist won the Nobel Prize in Physics in 1930 for Light Scattering?',
      questionHi:
          'प्रकाश के प्रकीर्णन (रमन प्रभाव) के लिए 1930 में भौतिकी का नोबेल पुरस्कार किस भारतीय ने जीता?',
      optionsEn: [
        'Homi J. Bhabha',
        'C.V. Raman',
        'S. Chandrasekhar',
        'Satyendra Nath Bose'
      ],
      optionsHi: [
        'होमी जहांगीर भाभा',
        'सी.वी. रमन',
        'एस. चंद्रशेखर',
        'सत्येंद्रनाथ बोस'
      ],
      correctIndex: 1,
      explanationEn:
          'Sir C.V. Raman discovered the Raman Effect on 28 Feb 1928 and won the 1930 Nobel Prize.',
      explanationHi:
          'सर सी.वी. रमन ने "रमन प्रभाव" की खोज के लिए 1930 में भौतिकी का नोबेल पुरस्कार प्राप्त किया था।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_gen_8',
      questionEn: 'Which currency is the official currency of Japan?',
      questionHi: 'जापान की आधिकारिक मुद्रा (Currency) क्या है?',
      optionsEn: ['Yuan', 'Won', 'Yen', 'Baht'],
      optionsHi: ['युआन', 'वॉन', 'येन (Yen)', 'बात'],
      correctIndex: 2,
      explanationEn: 'The Japanese Yen (¥) is the official currency of Japan.',
      explanationHi: 'जापान की आधिकारिक मुद्रा का नाम "येन" (Yen) है।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_gen_9',
      questionEn:
          'Which site was declared India’s 40th UNESCO World Heritage Site (Harappan City)?',
      questionHi:
          'गुजरात का कौन सा हड़प्पा स्थल भारत का 40वां यूनेस्को विश्व धरोहर स्थल घोषित किया गया?',
      optionsEn: ['Dholavira', 'Rakhigarhi', 'Lothal', 'Surkotada'],
      optionsHi: ['धोलावीरा', 'राखीगढ़ी', 'लोथल', 'सुरकोटदा'],
      correctIndex: 0,
      explanationEn:
          'Dholavira in Rann of Kutch, Gujarat was inscribed in 2021 as India’s 40th UNESCO World Heritage Site.',
      explanationHi:
          'कच्छ (गुजरात) स्थित धोलावीरा 2021 में भारत का 40वां यूनेस्को विश्व धरोहर स्थल बना।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_gen_10',
      questionEn:
          'Which Indian state is the first in India to achieve 100% organic farming status?',
      questionHi:
          '100% जैविक खेती (Organic Farming) अपनाने वाला भारत का पहला राज्य कौन सा है?',
      optionsEn: ['Himachal Pradesh', 'Uttarakhand', 'Sikkim', 'Kerala'],
      optionsHi: ['हिमाचल प्रदेश', 'उत्तराखंड', 'सिक्किम', 'केरल'],
      correctIndex: 2,
      explanationEn:
          'Sikkim became the world’s first fully organic state in January 2016.',
      explanationHi:
          'सिक्किम जनवरी 2016 में भारत और विश्व का पहला पूर्ण जैविक कृषि वाला राज्य बना।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_gen_11',
      questionEn:
          'Who wrote the classical Sanskrit play "Abhijnanasakuntalam"?',
      questionHi:
          'प्रसिद्ध संस्कृत नाटक "अभिज्ञानशाकुंतलम्" के रचनाकार कौन हैं?',
      optionsEn: ['Banabhatta', 'Kalidasa', 'Vishakhadatta', 'Bhasa'],
      optionsHi: ['बाणभट्ट', 'महाकवि कालिदास', 'विशाखदत्त', 'भास'],
      correctIndex: 1,
      explanationEn:
          'Mahakavi Kalidasa authored Abhijnanasakuntalam, Meghaduta, and Raghuvamsa.',
      explanationHi:
          'महाकवि कालिदास ने अभिज्ञानशाकुंतलम्, मेघदूतम् और रघुवंशम् जैसे कालजयी ग्रंथ रचे।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_gen_12',
      questionEn:
          'Which organization publishes the annual "Global Hunger Index" & "Human Development Index (UNDP)"? Which agency releases HDI?',
      questionHi:
          '"मानव विकास सूचकांक" (Human Development Index - HDI) किस संस्था द्वारा जारी किया जाता है?',
      optionsEn: ['World Bank', 'IMF', 'UNDP', 'WHO'],
      optionsHi: [
        'विश्व बैंक',
        'IMF',
        'यूएनडीपी (UNDP)',
        'विश्व स्वास्थ्य संगठन'
      ],
      correctIndex: 2,
      explanationEn:
          'The United Nations Development Programme (UNDP) publishes the Human Development Index annually.',
      explanationHi:
          'मानव विकास सूचकांक (HDI) प्रतिवर्ष संयुक्त राष्ट्र विकास कार्यक्रम (UNDP) द्वारा जारी किया जाता है।',
      category: GkCategory.generalKnowledge,
      difficulty: GkDifficulty.hard,
    ),

    // ==================== 8. महत्वपूर्ण दिवस / IMPORTANT DAYS ====================
    GkQuestion(
      id: 'gk_day_1',
      questionEn:
          'When is National Science Day celebrated in India every year?',
      questionHi:
          'भारत में प्रतिवर्ष "राष्ट्रीय विज्ञान दिवस" कब मनाया जाता है?',
      optionsEn: ['January 28', 'February 28', 'March 8', 'April 22'],
      optionsHi: ['28 जनवरी', '28 फरवरी', '8 मार्च', '22 अप्रैल'],
      correctIndex: 1,
      explanationEn:
          'February 28 marks Sir C.V. Raman’s discovery of the Raman Effect in 1928.',
      explanationHi:
          '28 फरवरी 1928 को सर सी.वी. रमन द्वारा रमन प्रभाव की खोज की याद में यह दिवस मनाया जाता है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_day_2',
      questionEn: 'On which date is World Environment Day observed globally?',
      questionHi:
          'विश्व भर में "विश्व पर्यावरण दिवस" किस तिथि को मनाया जाता है?',
      optionsEn: ['May 1', 'June 5', 'July 11', 'October 2'],
      optionsHi: ['1 मई', '5 जून', '11 जुलाई', '2 अक्टूबर'],
      correctIndex: 1,
      explanationEn:
          'World Environment Day is celebrated every June 5 since the 1972 Stockholm Conference.',
      explanationHi:
          'संयुक्त राष्ट्र द्वारा 5 जून को प्रतिवर्ष विश्व पर्यावरण दिवस मनाया जाता है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_day_3',
      questionEn:
          'International Yoga Day is celebrated globally on which date?',
      questionHi: '"अंतर्राष्ट्रीय योग दिवस" प्रतिवर्ष किस दिन मनाया जाता है?',
      optionsEn: ['June 5', 'June 21', 'July 29', 'August 15'],
      optionsHi: ['5 जून', '21 जून', '29 जुलाई', '15 अगस्त'],
      correctIndex: 1,
      explanationEn:
          '21 June (Summer Solstice) was adopted by the UN General Assembly in December 2014 as International Yoga Day.',
      explanationHi:
          'संयुक्त राष्ट्र ने 21 जून को प्रतिवर्ष अंतर्राष्ट्रीय योग दिवस के रूप में घोषित किया है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_day_4',
      questionEn: 'When is Hindi Diwas celebrated across India every year?',
      questionHi: 'भारत में प्रतिवर्ष "हिंदी दिवस" कब मनाया जाता है?',
      optionsEn: ['January 10', 'September 5', 'September 14', 'November 14'],
      optionsHi: ['10 जनवरी', '5 सितंबर', '14 सितंबर', '14 नवंबर'],
      correctIndex: 2,
      explanationEn:
          'On 14 September 1949, the Constituent Assembly adopted Hindi in Devanagari script as the official language.',
      explanationHi:
          '14 सितंबर 1949 को संविधान सभा ने देवनागरी लिपि में हिंदी को राजभाषा के रूप में स्वीकार किया था।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.easy,
    ),
    GkQuestion(
      id: 'gk_day_5',
      questionEn:
          'Constitution Day (Samvidhan Diwas) is observed in India on which date?',
      questionHi:
          'भारत में "संविधान दिवस" (Samvidhan Diwas) किस तारीख को मनाया जाता है?',
      optionsEn: ['January 26', 'August 15', 'November 26', 'December 10'],
      optionsHi: ['26 जनवरी', '15 अगस्त', '26 नवंबर', '10 दिसंबर'],
      correctIndex: 2,
      explanationEn:
          'The Constitution of India was adopted by the Constituent Assembly on 26 November 1949.',
      explanationHi:
          '26 नवंबर 1949 को भारतीय संविधान को अंगीकृत किया गया था, इसलिए 26 नवंबर को संविधान दिवस मनाया जाता है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_day_6',
      questionEn:
          'National Voters’ Day (honouring Election Commission foundation) is observed on which date?',
      questionHi: 'भारत में "राष्ट्रीय मतदाता दिवस" कब मनाया जाता है?',
      optionsEn: ['January 12', 'January 25', 'February 13', 'May 11'],
      optionsHi: ['12 जनवरी', '25 जनवरी', '13 फरवरी', '11 मई'],
      correctIndex: 1,
      explanationEn:
          'January 25 marks the foundation day of the Election Commission of India in 1950.',
      explanationHi:
          '25 जनवरी 1950 को भारत निर्वाचन आयोग की स्थापना हुई थी, इसी कारण 25 जनवरी को राष्ट्रीय मतदाता दिवस मनाते हैं।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_day_7',
      questionEn:
          'When is National Space Day observed in India to mark Chandrayaan-3’s Moon landing?',
      questionHi:
          'चंद्रयान-3 की सफल लैंडिंग के उपलक्ष्य में भारत में "राष्ट्रीय अंतरिक्ष दिवस" कब मनाया जाता है?',
      optionsEn: ['July 14', 'August 15', 'August 23', 'September 2'],
      optionsHi: ['14 जुलाई', '15 अगस्त', '23 अगस्त', '2 सितंबर'],
      correctIndex: 2,
      explanationEn:
          'August 23 marks the historic soft landing of Chandrayaan-3 near the Lunar South Pole in 2023.',
      explanationHi:
          '23 अगस्त 2023 को चंद्रयान-3 के चंद्रमा पर उतरने की ऐतिहासिक उपलब्धि पर "राष्ट्रीय अंतरिक्ष दिवस" मनाया जाता है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_day_8',
      questionEn: 'World Ozone Day is observed annually on which date?',
      questionHi: 'प्रतिवर्ष "विश्व ओजोन परत संरक्षण दिवस" कब मनाया जाता है?',
      optionsEn: ['March 22', 'April 22', 'September 16', 'December 1'],
      optionsHi: ['22 मार्च', '22 अप्रैल', '16 सितंबर', '1 दिसंबर'],
      correctIndex: 2,
      explanationEn:
          'September 16 commemorates the signing of the Montreal Protocol in 1987 to protect the ozone layer.',
      explanationHi:
          '1987 में मॉन्ट्रियल प्रोटोकॉल पर हस्ताक्षर की स्मृति में 16 सितंबर को विश्व ओजोन दिवस मनाया जाता है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.medium,
    ),
    GkQuestion(
      id: 'gk_day_9',
      questionEn:
          'Pravasi Bharatiya Divas (NRI Day) is observed on January 9 to mark whose return from South Africa?',
      questionHi:
          '9 जनवरी को "प्रवासी भारतीय दिवस" किस महापुरुष के दक्षिण अफ्रीका से लौटने की याद में मनाया जाता है?',
      optionsEn: [
        'Subhas Chandra Bose',
        'Mahatma Gandhi',
        'Dadabhai Naoroji',
        'Gopal Krishna Gokhale'
      ],
      optionsHi: [
        'सुभाष चंद्र बोस',
        'महात्मा गांधी',
        'दादाभाई नौरोजी',
        'गोपाल कृष्ण गोखले'
      ],
      correctIndex: 1,
      explanationEn:
          'Mahatma Gandhi returned from South Africa to Bombay on 9 January 1915.',
      explanationHi:
          '9 जनवरी 1915 को महात्मा गांधी दक्षिण अफ्रीका से भारत लौटे थे, जिसकी स्मृति में यह दिवस मनाया जाता है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_day_10',
      questionEn:
          'Kisan Diwas (National Farmers’ Day) in India on December 23 commemorates which leader?',
      questionHi:
          '23 दिसंबर को "राष्ट्रीय किसान दिवस" किस पूर्व प्रधानमंत्री की जयंती पर मनाया जाता है?',
      optionsEn: [
        'Lal Bahadur Shastri',
        'Chaudhary Charan Singh',
        'Morarji Desai',
        'Atal Bihari Vajpayee'
      ],
      optionsHi: [
        'लाल बहादुर शास्त्री',
        'चौधरी चरण सिंह',
        'मोरारजी देसाई',
        'अटल बिहारी वाजपेयी'
      ],
      correctIndex: 1,
      explanationEn:
          'December 23 marks the birth anniversary of India’s 5th Prime Minister and farmer leader Chaudhary Charan Singh.',
      explanationHi:
          'भारत के पाँचवें प्रधानमंत्री एवं किसान नेता चौधरी चरण सिंह की जयंती पर 23 दिसंबर को किसान दिवस मनाया जाता है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_day_11',
      questionEn:
          'World Water Day is celebrated globally every year on which date?',
      questionHi:
          'संयुक्त राष्ट्र द्वारा प्रतिवर्ष "विश्व जल दिवस" कब मनाया जाता है?',
      optionsEn: ['February 2', 'March 21', 'March 22', 'April 7'],
      optionsHi: ['2 फरवरी', '21 मार्च', '22 मार्च', '7 अप्रैल'],
      correctIndex: 2,
      explanationEn:
          'March 22 has been celebrated by the UN as World Water Day since 1993.',
      explanationHi:
          'विश्व स्तर पर स्वच्छ जल संरक्षण के प्रति जागरूकता हेतु 22 मार्च को विश्व जल दिवस मनाया जाता है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.hard,
    ),
    GkQuestion(
      id: 'gk_day_12',
      questionEn:
          'Good Governance Day (Sushasan Diwas) is observed on December 25 in honour of which Prime Minister?',
      questionHi:
          '25 दिसंबर को "सुशासन दिवस" (Good Governance Day) किस पूर्व प्रधानमंत्री के सम्मान में मनाया जाता है?',
      optionsEn: [
        'P.V. Narasimha Rao',
        'Atal Bihari Vajpayee',
        'Indira Gandhi',
        'Rajiv Gandhi'
      ],
      optionsHi: [
        'पी.वी. नरसिम्हा राव',
        'अटल बिहारी वाजपेयी',
        'इंदिरा गांधी',
        'राजीव गांधी'
      ],
      correctIndex: 1,
      explanationEn:
          'December 25 marks the birth anniversary of Bharat Ratna Atal Bihari Vajpayee.',
      explanationHi:
          'भारत रत्न पूर्व प्रधानमंत्री अटल बिहारी वाजपेयी की जयंती पर 25 दिसंबर को सुशासन दिवस मनाया जाता है।',
      category: GkCategory.importantDays,
      difficulty: GkDifficulty.hard,
    ),
  ];
}
