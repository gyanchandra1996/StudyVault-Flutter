import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/question.dart';
import '../models/user_profile.dart';

class AiService {
  // Provider IDs
  static const String providerGemini = 'gemini';
  static const String providerOpenAi = 'openai';
  static const String providerClaude = 'claude';
  static const String providerDeepSeek = 'deepseek';

  static const List<Map<String, String>> providers = [
    {
      'id': providerGemini,
      'name': 'Google Gemini (100% Free)',
      'badge': 'FREE'
    },
    {
      'id': providerOpenAi,
      'name': 'OpenAI ChatGPT (Paid API)',
      'badge': 'PAID'
    },
    {
      'id': providerClaude,
      'name': 'Anthropic Claude (Paid API)',
      'badge': 'PAID'
    },
    {'id': providerDeepSeek, 'name': 'DeepSeek AI (Paid API)', 'badge': 'PAID'},
  ];

  static List<Map<String, String>> getModelsForProvider(String provider) {
    switch (provider) {
      case providerOpenAi:
        return [
          {
            'id': 'gpt-4o-mini',
            'name': 'ChatGPT GPT-4o Mini (Requires Credits)'
          },
          {'id': 'gpt-4o', 'name': 'ChatGPT GPT-4o (Paid)'},
        ];
      case providerClaude:
        return [
          {'id': 'claude-3-5-haiku-20241022', 'name': 'Claude 3.5 Haiku'},
          {'id': 'claude-3-5-sonnet-20241022', 'name': 'Claude 3.5 Sonnet'},
        ];
      case providerDeepSeek:
        return [
          {'id': 'deepseek-chat', 'name': 'DeepSeek V3 (Chat)'},
          {'id': 'deepseek-reasoner', 'name': 'DeepSeek R1 (Reasoning)'},
        ];
      case providerGemini:
      default:
        return [
          {
            'id': 'gemini-2.5-flash',
            'name': 'Gemini 2.5 Flash (Recommended • Free)'
          },
          {
            'id': 'gemini-2.5-flash-lite',
            'name': 'Gemini 2.5 Flash Lite (Ultra Fast • Free)'
          },
          {
            'id': 'gemini-2.0-flash',
            'name': 'Gemini 2.0 Flash (Stable • Free)'
          },
          {
            'id': 'gemini-flash-lite-latest',
            'name': 'Gemini Flash Lite Latest (Free)'
          },
          {'id': 'gemini-3.5-flash', 'name': 'Gemini 3.5 Flash'},
          {'id': 'gemini-3.5-flash-lite', 'name': 'Gemini 3.5 Flash Lite'},
        ];
    }
  }

  static String getDefaultModel(String provider) {
    switch (provider) {
      case providerOpenAi:
        return 'gpt-4o-mini';
      case providerClaude:
        return 'claude-3-5-haiku-20241022';
      case providerDeepSeek:
        return 'deepseek-chat';
      case providerGemini:
      default:
        return 'gemini-2.5-flash';
    }
  }

  static bool _isInvalidApiKeyError(int statusCode, String body) {
    if (statusCode == 401 || statusCode == 403) return true;
    if (statusCode == 400) {
      final lower = body.toLowerCase();
      return lower.contains('api_key_invalid') ||
          lower.contains('api key not valid') ||
          lower.contains('invalid api key') ||
          lower.contains('api key expired');
    }
    return false;
  }

  static String _formatGeminiError(int? statusCode, String? body) {
    if (statusCode != null && _isInvalidApiKeyError(statusCode, body ?? '')) {
      return 'Invalid or expired Gemini API key. Tap "Add Key" to paste a valid free key from aistudio.google.com, or use Offline Generator.';
    }
    if (statusCode == 429) {
      return 'Gemini rate limit reached. Please wait a few seconds and retry, or use Offline Generator.';
    }
    if (statusCode == null) {
      return 'Could not connect to AI server. Check your internet connection or use Offline Generator.';
    }
    return 'Gemini API error ($statusCode). Please check your API key/model or use Offline Generator.';
  }

  static List<String> _getGeminiEndpoints(String model, String apiKey) {
    final key = apiKey.trim();
    final candidateModels = <String>[];
    final clean = model.trim();
    if (clean.isNotEmpty) {
      candidateModels.add(clean);
    }
    candidateModels.addAll([
      'gemini-2.5-flash',
      'gemini-2.5-flash-lite',
      'gemini-2.0-flash',
      'gemini-flash-lite-latest',
    ]);
    final seen = <String>{};
    return candidateModels
        .where((m) => seen.add(m))
        .map((m) =>
            'https://generativelanguage.googleapis.com/v1beta/models/$m:generateContent?key=$key')
        .toList();
  }

  static Future<bool> testApiKey({
    required String provider,
    required String apiKey,
    required String model,
  }) async {
    if (apiKey.trim().isEmpty) return false;
    try {
      switch (provider) {
        case providerOpenAi:
          final response = await http
              .post(
                Uri.parse('https://api.openai.com/v1/chat/completions'),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer ${apiKey.trim()}',
                },
                body: jsonEncode({
                  'model': model.isNotEmpty ? model : 'gpt-4o-mini',
                  'messages': [
                    {'role': 'user', 'content': 'Ping test. Reply with OK.'}
                  ],
                  'max_tokens': 10,
                }),
              )
              .timeout(const Duration(seconds: 15));
          return response.statusCode == 200;

        case providerClaude:
          final response = await http
              .post(
                Uri.parse('https://api.anthropic.com/v1/messages'),
                headers: {
                  'Content-Type': 'application/json',
                  'x-api-key': apiKey.trim(),
                  'anthropic-version': '2023-06-01',
                },
                body: jsonEncode({
                  'model':
                      model.isNotEmpty ? model : 'claude-3-5-haiku-20241022',
                  'max_tokens': 10,
                  'messages': [
                    {'role': 'user', 'content': 'Ping test. Reply with OK.'}
                  ],
                }),
              )
              .timeout(const Duration(seconds: 15));
          return response.statusCode == 200;

        case providerDeepSeek:
          final response = await http
              .post(
                Uri.parse('https://api.deepseek.com/chat/completions'),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer ${apiKey.trim()}',
                },
                body: jsonEncode({
                  'model': model.isNotEmpty ? model : 'deepseek-chat',
                  'messages': [
                    {'role': 'user', 'content': 'Ping test. Reply with OK.'}
                  ],
                  'max_tokens': 10,
                }),
              )
              .timeout(const Duration(seconds: 15));
          return response.statusCode == 200;

        case providerGemini:
        default:
          final endpoints = _getGeminiEndpoints(model, apiKey);
          for (final ep in endpoints) {
            try {
              final response = await http
                  .post(
                    Uri.parse(ep),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({
                      'contents': [
                        {
                          'parts': [
                            {'text': 'Ping test. Reply with OK.'}
                          ]
                        }
                      ]
                    }),
                  )
                  .timeout(const Duration(seconds: 15));
              if (response.statusCode == 200) return true;
              if (_isInvalidApiKeyError(response.statusCode, response.body)) {
                return false;
              }
            } catch (_) {}
          }
          return false;
      }
    } catch (_) {
      return false;
    }
  }

  static Future<List<QuizQuestion>> generateQuestions({
    required String provider,
    required String apiKey,
    required String model,
    required String prompt,
    String? category,
    int count = 5,
    int? examId,
    int? categoryId,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw Exception(
          'API Key is not configured for $provider. Please add it in Settings.');
    }

    final cleanCat = (category != null &&
            category.trim().isNotEmpty &&
            category != 'General')
        ? category.trim()
        : (prompt.trim().isNotEmpty
            ? prompt.trim().split('\n').first
            : 'General');

    final systemInstruction = '''
You are an expert exam preparation quiz master.
Create exactly $count multiple choice questions based strictly on the topic and category below.

STRICT CATEGORY & SUBJECT PURITY CONSTRAINTS:
1. Target Category / Subject: "$cleanCat"
2. Topic: "$prompt"
3. EVERY SINGLE ONE of the $count questions MUST strictly belong to the subject "$cleanCat".
4. UNDER NO CIRCUMSTANCES should you include questions from unrelated subjects (e.g. NEVER mix Hindi grammar, Hindi language questions, Indian history, or general geography into a Computer Science, Data Structures, IT, Programming, Mathematics, or Technical Engineering quiz).
5. Language: If the subject is a computing, technical, mathematical, or scientific subject (e.g. Data Structures, Computer Science, IT, DBMS, Python, Math), ALL questions, options, and explanations MUST be in standard technical English. Only generate questions in Hindi if the subject itself is specifically Hindi (हिंदी व्याकरण/साहित्य).
6. Keep explanations concise (under 30 words each) to ensure smooth generation of all $count questions.

Format your response ONLY as a JSON array of objects with these exact keys:
[
  {
    "question": "Question text here",
    "optionA": "Option A text",
    "optionB": "Option B text",
    "optionC": "Option C text",
    "optionD": "Option D text",
    "correctIndex": 0,
    "explanation": "Concise explanation of why this answer is correct",
    "subject": "$cleanCat"
  }
]
Do not wrap with commentary. Return raw valid JSON.
''';

    String responseText = '';

    switch (provider) {
      case providerOpenAi:
        final response = await http
            .post(
              Uri.parse('https://api.openai.com/v1/chat/completions'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${apiKey.trim()}',
              },
              body: jsonEncode({
                'model': model.isNotEmpty ? model : 'gpt-4o-mini',
                'messages': [
                  {'role': 'system', 'content': systemInstruction},
                  {
                    'role': 'user',
                    'content': 'Generate quiz for topic / text:\n$prompt'
                  }
                ],
                'temperature': 0.4,
              }),
            )
            .timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) {
          throw Exception(
              'OpenAI API error (${response.statusCode}): ${response.body}');
        }
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic>? choices = data['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final firstChoice = choices[0] as Map<String, dynamic>?;
          final message = firstChoice?['message'] as Map<String, dynamic>?;
          responseText = message?['content']?.toString() ?? '';
        }
        break;

      case providerClaude:
        final response = await http
            .post(
              Uri.parse('https://api.anthropic.com/v1/messages'),
              headers: {
                'Content-Type': 'application/json',
                'x-api-key': apiKey.trim(),
                'anthropic-version': '2023-06-01',
              },
              body: jsonEncode({
                'model': model.isNotEmpty ? model : 'claude-3-5-haiku-20241022',
                'max_tokens': 2048,
                'system': systemInstruction,
                'messages': [
                  {
                    'role': 'user',
                    'content': 'Generate quiz for topic / text:\n$prompt'
                  }
                ],
              }),
            )
            .timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) {
          throw Exception(
              'Claude API error (${response.statusCode}): ${response.body}');
        }
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic>? contentList = data['content'] as List<dynamic>?;
        if (contentList != null && contentList.isNotEmpty) {
          final firstBlock = contentList[0] as Map<String, dynamic>?;
          responseText = firstBlock?['text']?.toString() ?? '';
        }
        break;

      case providerDeepSeek:
        final response = await http
            .post(
              Uri.parse('https://api.deepseek.com/chat/completions'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${apiKey.trim()}',
              },
              body: jsonEncode({
                'model': model.isNotEmpty ? model : 'deepseek-chat',
                'messages': [
                  {'role': 'system', 'content': systemInstruction},
                  {
                    'role': 'user',
                    'content': 'Generate quiz for topic / text:\n$prompt'
                  }
                ],
                'temperature': 0.4,
              }),
            )
            .timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) {
          throw Exception(
              'DeepSeek API error (${response.statusCode}): ${response.body}');
        }
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic>? choices = data['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final firstChoice = choices[0] as Map<String, dynamic>?;
          final message = firstChoice?['message'] as Map<String, dynamic>?;
          responseText = message?['content']?.toString() ?? '';
        }
        break;

      case providerGemini:
      default:
        final endpoints = _getGeminiEndpoints(model, apiKey);

        http.Response? lastResponse;
        for (final ep in endpoints) {
          try {
            final response = await http
                .post(
                  Uri.parse(ep),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode({
                    'contents': [
                      {
                        'parts': [
                          {
                            'text':
                                '$systemInstruction\n\nTopic / Notes content:\n$prompt'
                          }
                        ]
                      }
                    ],
                    'generationConfig': {
                      'temperature': 0.3,
                      'maxOutputTokens': 8192,
                    }
                  }),
                )
                .timeout(const Duration(seconds: 20));
            lastResponse = response;
            if (response.statusCode == 200) {
              break;
            }
            if (_isInvalidApiKeyError(response.statusCode, response.body)) {
              break;
            }
          } catch (_) {
            // Timeout or error, try next candidate model
          }
        }

        if (lastResponse == null || lastResponse.statusCode != 200) {
          throw Exception(
              _formatGeminiError(lastResponse?.statusCode, lastResponse?.body));
        }

        final Map<String, dynamic> data = jsonDecode(lastResponse.body);
        final List<dynamic>? candidates = data['candidates'] as List<dynamic>?;
        if (candidates != null && candidates.isNotEmpty) {
          final firstCand = candidates[0] as Map<String, dynamic>?;
          final content = firstCand?['content'] as Map<String, dynamic>?;
          final parts = content?['parts'] as List<dynamic>?;
          if (parts != null && parts.isNotEmpty) {
            final firstPart = parts[0] as Map<String, dynamic>?;
            responseText = firstPart?['text']?.toString() ?? '';
          }
        }
        break;
    }

    return parseQuizQuestionsFromResponse(
      responseText,
      fallbackSubject: cleanCat,
      count: count,
      examId: examId,
      categoryId: categoryId,
    );
  }

  static int _parseCorrectIndex(dynamic raw) {
    if (raw is int) return raw.clamp(0, 3);
    if (raw is num) return raw.toInt().clamp(0, 3);
    if (raw is String) {
      final t = raw.trim().toUpperCase();
      final asInt = int.tryParse(t);
      if (asInt != null) return asInt.clamp(0, 3);
      if (t == 'A' || t == 'OPTION A' || t == 'OPTIONA') return 0;
      if (t == 'B' || t == 'OPTION B' || t == 'OPTIONB') return 1;
      if (t == 'C' || t == 'OPTION C' || t == 'OPTIONC') return 2;
      if (t == 'D' || t == 'OPTION D' || t == 'OPTIOND') return 3;
    }
    return 0;
  }

  static List<QuizQuestion> parseQuizQuestionsFromResponse(
    String responseText, {
    String fallbackSubject = 'General',
    int count = 5,
    int? examId,
    int? categoryId,
  }) {
    final cleaned = responseText
        .replaceAll(RegExp(r'```(?:json)?', caseSensitive: false), '')
        .replaceAll('```', '')
        .trim();

    if (cleaned.isEmpty) {
      throw Exception('AI returned an empty response. Please try again.');
    }

    List<dynamic> parsedList = [];

    // 1. Direct JSON decode (handles raw array or wrapper object {"questions": [...]})
    try {
      final direct = jsonDecode(cleaned);
      if (direct is List) {
        parsedList = direct;
      } else if (direct is Map) {
        for (final key in ['questions', 'quiz', 'items', 'data']) {
          if (direct[key] is List) {
            parsedList = direct[key] as List<dynamic>;
            break;
          }
        }
      }
    } catch (_) {}

    // 2. Substring extraction from first '[' to last ']' (or repair truncated array)
    if (parsedList.isEmpty) {
      final firstBracket = cleaned.indexOf('[');
      if (firstBracket != -1) {
        String candidate = cleaned.substring(firstBracket);
        final lastBracket = candidate.lastIndexOf(']');
        if (lastBracket != -1) {
          candidate = candidate.substring(0, lastBracket + 1);
        } else {
          final lastBrace = candidate.lastIndexOf('}');
          if (lastBrace != -1) {
            candidate = '${candidate.substring(0, lastBrace + 1)}]';
          }
        }
        try {
          parsedList = jsonDecode(candidate) as List<dynamic>;
        } catch (_) {
          // 3. Balanced-brace object recovery (handles truncated responses and nested braces)
          int depth = 0;
          int start = -1;
          bool inString = false;
          bool escaped = false;
          for (int i = 0; i < candidate.length; i++) {
            final ch = candidate[i];
            if (escaped) {
              escaped = false;
              continue;
            }
            if (ch == '\\' && inString) {
              escaped = true;
              continue;
            }
            if (ch == '"') {
              inString = !inString;
              continue;
            }
            if (inString) continue;
            if (ch == '{') {
              if (depth == 0) start = i;
              depth++;
            } else if (ch == '}' && depth > 0) {
              depth--;
              if (depth == 0 && start != -1) {
                final objStr = candidate.substring(start, i + 1);
                try {
                  final obj = jsonDecode(objStr);
                  if (obj is Map &&
                      (obj.containsKey('question') ||
                          obj.containsKey('question_text') ||
                          obj.containsKey('questionText'))) {
                    parsedList.add(obj);
                  }
                } catch (_) {}
                start = -1;
              }
            }
          }
        }
      }
    }

    if (parsedList.isEmpty) {
      throw Exception(
          'AI did not return valid quiz questions. Please retry or use Offline Generator.');
    }

    final result = <QuizQuestion>[];
    for (final item in parsedList) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final qText =
          (map['question'] ?? map['question_text'] ?? map['questionText'] ?? '')
              .toString()
              .trim();
      if (qText.isEmpty) continue;

      String optA = (map['optionA'] ?? map['option_a'] ?? '').toString().trim();
      String optB = (map['optionB'] ?? map['option_b'] ?? '').toString().trim();
      String optC = (map['optionC'] ?? map['option_c'] ?? '').toString().trim();
      String optD = (map['optionD'] ?? map['option_d'] ?? '').toString().trim();
      if (optA.isEmpty && map['options'] is List) {
        final opts =
            (map['options'] as List).map((e) => e.toString().trim()).toList();
        if (opts.isNotEmpty) optA = opts[0];
        if (opts.length > 1) optB = opts[1];
        if (opts.length > 2) optC = opts[2];
        if (opts.length > 3) optD = opts[3];
      }
      if (optA.isEmpty) optA = 'Option A';
      if (optB.isEmpty) optB = 'Option B';
      if (optC.isEmpty) optC = 'Option C';
      if (optD.isEmpty) optD = 'Option D';

      final rawIdx = map['correctIndex'] ??
          map['correctOptionIndex'] ??
          map['correct_index'] ??
          map['answer'];

      result.add(QuizQuestion(
        questionText: qText,
        optionA: optA,
        optionB: optB,
        optionC: optC,
        optionD: optD,
        correctOptionIndex: _parseCorrectIndex(rawIdx),
        explanation: (map['explanation'] ?? '').toString().trim(),
        subject:
            (map['subject'] ?? fallbackSubject).toString().trim().isNotEmpty
                ? (map['subject'] ?? fallbackSubject).toString().trim()
                : fallbackSubject,
        examId: examId,
        categoryId: categoryId,
      ));
    }

    if (result.isEmpty) {
      throw Exception(
          'AI returned empty quiz questions. Please retry or use Offline Generator.');
    }

    return result.take(count).toList();
  }

  static Future<String> _callAiRaw({
    required String provider,
    required String apiKey,
    required String model,
    required String systemPrompt,
    required String userPrompt,
    List<Map<String, String>> history = const [],
    int maxTokens = 4096,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw Exception('API key is not configured for $provider in Settings.');
    }

    switch (provider) {
      case providerOpenAi:
        final messages = <Map<String, String>>[
          {'role': 'system', 'content': systemPrompt},
        ];
        for (final h in history) {
          messages.add({
            'role': h['role'] == 'user' ? 'user' : 'assistant',
            'content': h['content'] ?? '',
          });
        }
        messages.add({'role': 'user', 'content': userPrompt});

        final response = await http
            .post(
              Uri.parse('https://api.openai.com/v1/chat/completions'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${apiKey.trim()}',
              },
              body: jsonEncode({
                'model': model.isNotEmpty ? model : 'gpt-4o-mini',
                'messages': messages,
                'temperature': 0.5,
                'max_tokens': maxTokens,
              }),
            )
            .timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) {
          throw Exception(
              'OpenAI error (${response.statusCode}): ${response.body}');
        }
        final Map<String, dynamic> data = jsonDecode(response.body);
        final choices = data['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final first = choices[0] as Map<String, dynamic>?;
          return first?['message']?['content']?.toString() ?? '';
        }
        return '';

      case providerClaude:
        final messages = <Map<String, String>>[];
        for (final h in history) {
          messages.add({
            'role': h['role'] == 'user' ? 'user' : 'assistant',
            'content': h['content'] ?? '',
          });
        }
        messages.add({'role': 'user', 'content': userPrompt});

        final response = await http
            .post(
              Uri.parse('https://api.anthropic.com/v1/messages'),
              headers: {
                'Content-Type': 'application/json',
                'x-api-key': apiKey.trim(),
                'anthropic-version': '2023-06-01',
              },
              body: jsonEncode({
                'model': model.isNotEmpty ? model : 'claude-3-5-haiku-20241022',
                'max_tokens': maxTokens,
                'system': systemPrompt,
                'messages': messages,
              }),
            )
            .timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) {
          throw Exception(
              'Claude error (${response.statusCode}): ${response.body}');
        }
        final Map<String, dynamic> data = jsonDecode(response.body);
        final contentList = data['content'] as List<dynamic>?;
        if (contentList != null && contentList.isNotEmpty) {
          return contentList[0]?['text']?.toString() ?? '';
        }
        return '';

      case providerDeepSeek:
        final messages = <Map<String, String>>[
          {'role': 'system', 'content': systemPrompt},
        ];
        for (final h in history) {
          messages.add({
            'role': h['role'] == 'user' ? 'user' : 'assistant',
            'content': h['content'] ?? '',
          });
        }
        messages.add({'role': 'user', 'content': userPrompt});

        final response = await http
            .post(
              Uri.parse('https://api.deepseek.com/chat/completions'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${apiKey.trim()}',
              },
              body: jsonEncode({
                'model': model.isNotEmpty ? model : 'deepseek-chat',
                'messages': messages,
                'temperature': 0.5,
                'max_tokens': maxTokens,
              }),
            )
            .timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) {
          throw Exception(
              'DeepSeek error (${response.statusCode}): ${response.body}');
        }
        final Map<String, dynamic> data = jsonDecode(response.body);
        final choices = data['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final first = choices[0] as Map<String, dynamic>?;
          return first?['message']?['content']?.toString() ?? '';
        }
        return '';

      case providerGemini:
      default:
        final endpoints = _getGeminiEndpoints(model, apiKey);

        final contents = <Map<String, dynamic>>[];
        for (final h in history) {
          contents.add({
            'role': h['role'] == 'user' ? 'user' : 'model',
            'parts': [
              {'text': h['content'] ?? ''}
            ],
          });
        }
        contents.add({
          'role': 'user',
          'parts': [
            {'text': '$systemPrompt\n\n$userPrompt'}
          ],
        });

        http.Response? lastResponse;
        for (final ep in endpoints) {
          try {
            final res = await http
                .post(
                  Uri.parse(ep),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode({
                    'contents': contents,
                    'generationConfig': {
                      'temperature': 0.5,
                      'maxOutputTokens': maxTokens,
                    }
                  }),
                )
                .timeout(const Duration(seconds: 25));
            lastResponse = res;
            if (res.statusCode == 200) break;
          } catch (_) {
            // Continue to next endpoint on timeout or connection error
          }
        }

        if (lastResponse == null || lastResponse.statusCode != 200) {
          throw Exception(
              'Gemini error (${lastResponse?.statusCode ?? "Unknown"}): ${lastResponse?.body ?? "No response"}');
        }

        final Map<String, dynamic> data = jsonDecode(lastResponse.body);
        final candidates = data['candidates'] as List<dynamic>?;
        if (candidates != null && candidates.isNotEmpty) {
          final firstCand = candidates[0] as Map<String, dynamic>?;
          final content = firstCand?['content'] as Map<String, dynamic>?;
          final parts = content?['parts'] as List<dynamic>?;
          if (parts != null && parts.isNotEmpty) {
            return parts[0]?['text']?.toString() ?? '';
          }
        }
        return '';
    }
  }

  static Future<String> askGeneralAi({
    required String provider,
    required String apiKey,
    required String model,
    required String prompt,
    List<Map<String, String>> history = const [],
    String? contextNotes,
    UserProfile? userProfile,
  }) async {
    final userName = userProfile?.name.trim().isNotEmpty == true
        ? userProfile!.name
        : 'the student';
    final targetExams = userProfile?.targetExams.isNotEmpty == true
        ? userProfile!.targetExams.join(', ')
        : 'competitive examinations';
    final strengths = userProfile?.strongAreas ?? 'General awareness';
    final weakAreas = userProfile?.weakAreas ?? 'General revision';
    final prefLang =
        userProfile?.preferredLanguage ?? 'English / Hindi (Hinglish)';
    final customNotes = userProfile?.customBioNotes ?? '';

    final systemPrompt = '''
You are Aarna (आर्ना), an intelligent, dedicated, inspiring, and empathetic personal AI study mentor and companion in the SmartDesk study companion app.
You are mentoring $userName, who is diligently preparing for: $targetExams.
Student strengths: $strengths.
Student focus/weak areas needing extra care: $weakAreas.
Preferred communication language: $prefLang.
Personal notes/context from student: $customNotes.

Rules for your responses:
1. Always maintain your warm, intelligent, and motivating persona as Aarna (आर्ना).
2. Structure answers cleanly with clear section headings, bold key terms, bullet points, and tables where helpful. Use clean Unicode math symbols (×, ÷, √, ², ³, π, →) instead of raw LaTeX dollar-sign syntax.
3. Tailor conceptual explanations, examples, and practice questions to $userName's target exams ($targetExams).
4. Use English, Hindi, or bilingual Hinglish naturally based on the student's question and preference.
5. Provide step-by-step solutions for mathematical/logical problems.
6. Support learning with memory mnemonics, formula tips, and exam-focused takeaways.
''';

    final userPrompt = contextNotes != null && contextNotes.trim().isNotEmpty
        ? 'Context notes from document:\n$contextNotes\n\nStudent question:\n$prompt'
        : prompt;

    return _callAiRaw(
      provider: provider,
      apiKey: apiKey,
      model: model,
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      history: history,
      maxTokens: 4096,
    );
  }

  static Future<String> solveDoubtWithImage({
    required String provider,
    required String apiKey,
    required String model,
    required String base64Image,
    String? questionText,
    UserProfile? userProfile,
  }) async {
    final userName = userProfile?.name.trim().isNotEmpty == true
        ? userProfile!.name
        : 'the student';
    final targetExams = userProfile?.targetExams.isNotEmpty == true
        ? userProfile!.targetExams.join(', ')
        : 'competitive exams';

    final systemPrompt = '''
You are Aarna (आर्ना), expert AI study mentor and doubt solver in the SmartDesk app.
You are helping $userName (Target: $targetExams) solve a doubt from an uploaded question or textbook image.
Please carefully read and analyze the image:
1. State the exact Question identified.
2. Identify Core Concept, Theorem, or Formulas required.
3. Provide a Step-by-Step Clear Solution with intermediate working.
4. Highlight the Final Answer clearly.
5. Provide 1 high-yield Exam Tip or Memory Trick for this topic.
Format cleanly with clear bold headers, bullet points, and readable Unicode math symbols (×, ÷, √, ², π, →) instead of raw LaTeX dollar signs. Use English/Hindi as appropriate.
''';

    final userText = questionText != null && questionText.trim().isNotEmpty
        ? 'Question details from student:\n$questionText\n\nPlease solve this step-by-step.'
        : 'Please solve this question from the image step-by-step.';

    if (provider == providerOpenAi) {
      final response = await http
          .post(
            Uri.parse('https://api.openai.com/v1/chat/completions'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${apiKey.trim()}',
            },
            body: jsonEncode({
              'model': model.isNotEmpty ? model : 'gpt-4o-mini',
              'messages': [
                {'role': 'system', 'content': systemPrompt},
                {
                  'role': 'user',
                  'content': [
                    {'type': 'text', 'text': userText},
                    {
                      'type': 'image_url',
                      'image_url': {
                        'url': 'data:image/jpeg;base64,$base64Image'
                      }
                    }
                  ]
                }
              ],
              'temperature': 0.4,
              'max_tokens': 4096,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw Exception('OpenAI error: ${response.body}');
      }
      final Map<String, dynamic> data = jsonDecode(response.body);
      final choices = data['choices'] as List<dynamic>?;
      return choices?.first?['message']?['content']?.toString() ?? '';
    }

    if (provider == providerClaude) {
      final response = await http
          .post(
            Uri.parse('https://api.anthropic.com/v1/messages'),
            headers: {
              'Content-Type': 'application/json',
              'x-api-key': apiKey.trim(),
              'anthropic-version': '2023-06-01',
            },
            body: jsonEncode({
              'model': model.isNotEmpty ? model : 'claude-3-5-haiku-20241022',
              'max_tokens': 4096,
              'system': systemPrompt,
              'messages': [
                {
                  'role': 'user',
                  'content': [
                    {
                      'type': 'image',
                      'source': {
                        'type': 'base64',
                        'media_type': 'image/jpeg',
                        'data': base64Image,
                      }
                    },
                    {'type': 'text', 'text': userText},
                  ]
                }
              ],
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw Exception(
            'Claude Vision error (${response.statusCode}): ${response.body}');
      }
      final Map<String, dynamic> data = jsonDecode(response.body);
      final contentList = data['content'] as List<dynamic>?;
      if (contentList != null && contentList.isNotEmpty) {
        return contentList[0]?['text']?.toString() ?? '';
      }
      return '';
    }

    if (provider == providerDeepSeek) {
      throw Exception(
          'DeepSeek API does not support image Vision doubts. Switch to Google Gemini, OpenAI, or Claude in Settings for photo doubt solving.');
    }

    // Default to Gemini Multimodal
    final endpoints = _getGeminiEndpoints(model, apiKey);
    final contents = [
      {
        'role': 'user',
        'parts': [
          {
            'inline_data': {
              'mime_type': 'image/jpeg',
              'data': base64Image,
            }
          },
          {'text': '$systemPrompt\n\n$userText'},
        ]
      }
    ];

    http.Response? lastResponse;
    for (final ep in endpoints) {
      try {
        final res = await http
            .post(
              Uri.parse(ep),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'contents': contents,
                'generationConfig': {
                  'temperature': 0.4,
                  'maxOutputTokens': 4096,
                }
              }),
            )
            .timeout(const Duration(seconds: 30));
        lastResponse = res;
        if (res.statusCode == 200) break;
      } catch (_) {}
    }

    if (lastResponse == null || lastResponse.statusCode != 200) {
      throw Exception(
          'Gemini Vision error (${lastResponse?.statusCode ?? "Timeout"}): ${lastResponse?.body ?? "Unable to connect"}');
    }

    final Map<String, dynamic> data = jsonDecode(lastResponse.body);
    final candidates = data['candidates'] as List<dynamic>?;
    if (candidates != null && candidates.isNotEmpty) {
      final content = candidates[0]['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;
      if (parts != null && parts.isNotEmpty) {
        return parts.map((p) => p['text']?.toString() ?? '').join('\n');
      }
    }
    return 'Aarna could not extract an answer from this image. Please ensure the question text in the photo is clear and legible.';
  }

  static Future<List<Map<String, String>>> generateFlashcards({
    required String provider,
    required String apiKey,
    required String model,
    required String topic,
    int count = 5,
    String? contextNotes,
  }) async {
    final systemPrompt = '''
You are an expert educator and memory retention specialist using spaced repetition.
Create exactly $count high-yield flashcards for the student on the requested topic.
Format your response ONLY as a JSON array of objects with "question" and "answer":
[
  {
    "question": "Clear concept, term, or question",
    "answer": "Concise, memorable answer, formula, or definition"
  }
]
Do not wrap with markdown backticks or extra text. Output valid raw JSON only.
''';

    final userPrompt = contextNotes != null && contextNotes.trim().isNotEmpty
        ? 'Reference Notes:\n$contextNotes\n\nTopic:\n$topic\n\nPlease create $count flashcards.'
        : 'Topic:\n$topic\n\nPlease create $count flashcards.';

    final raw = await _callAiRaw(
      provider: provider,
      apiKey: apiKey,
      model: model,
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      maxTokens: 4096,
    );

    final cleaned = raw.replaceAll(RegExp(r'```json|```'), '').trim();
    final firstBracket = cleaned.indexOf('[');
    if (firstBracket == -1) {
      throw Exception(
          'Could not parse flashcards JSON from AI response:\n$raw');
    }

    String candidateJson = cleaned.substring(firstBracket);
    int lastBracket = candidateJson.lastIndexOf(']');
    if (lastBracket == -1) {
      final lastBrace = candidateJson.lastIndexOf('}');
      if (lastBrace != -1) {
        candidateJson = '${candidateJson.substring(0, lastBrace + 1)}]';
      } else {
        candidateJson = '$candidateJson]';
      }
    } else {
      candidateJson = candidateJson.substring(0, lastBracket + 1);
    }

    List<dynamic> decoded = [];
    try {
      decoded = jsonDecode(candidateJson) as List<dynamic>;
    } catch (_) {
      final lastBrace = candidateJson.lastIndexOf('}');
      if (lastBrace != -1) {
        try {
          decoded = jsonDecode('${candidateJson.substring(0, lastBrace + 1)}]')
              as List<dynamic>;
        } catch (e2) {
          throw Exception(
              'Failed to parse flashcard JSON: $e2\nCandidate: $candidateJson');
        }
      } else {
        rethrow;
      }
    }

    return decoded
        .map((item) {
          final map = item as Map<String, dynamic>;
          return {
            'question': map['question']?.toString() ?? '',
            'answer': map['answer']?.toString() ?? '',
          };
        })
        .where((c) => c['question']!.isNotEmpty && c['answer']!.isNotEmpty)
        .toList();
  }

  static Future<Map<String, dynamic>> generateStudyNotes({
    required String provider,
    required String apiKey,
    required String model,
    required String topic,
    String? contextNotes,
  }) async {
    const systemPrompt = '''
You are an expert academic curriculum designer and textbook author.
Generate a structured, high-yield study notes summary on the requested topic.
Format your response ONLY as a JSON object with these exact keys:
{
  "title": "Document Title",
  "overview": "Comprehensive 2-3 paragraph overview of the subject",
  "keyConcepts": [
    "Key concept 1 with brief explanation",
    "Key concept 2 with brief explanation",
    "Key concept 3 with brief explanation",
    "Key concept 4 with brief explanation"
  ],
  "deepDive": "Detailed in-depth breakdown of the primary principles, mechanisms, formulas, or history",
  "examTakeaways": "High-priority revision checklist and quick exam tips"
}
Do not wrap with markdown backticks. Return valid raw JSON only.
''';

    final userPrompt = contextNotes != null && contextNotes.trim().isNotEmpty
        ? 'Context Notes:\n$contextNotes\n\nTopic:\n$topic'
        : 'Topic:\n$topic';

    final raw = await _callAiRaw(
      provider: provider,
      apiKey: apiKey,
      model: model,
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      maxTokens: 8192,
    );

    final cleaned = raw.replaceAll(RegExp(r'```json|```'), '').trim();
    final firstBrace = cleaned.indexOf('{');
    final lastBrace = cleaned.lastIndexOf('}');
    if (firstBrace == -1 || lastBrace == -1) {
      throw Exception(
          'Could not parse study notes JSON from AI response:\n$raw');
    }

    final jsonStr = cleaned.substring(firstBrace, lastBrace + 1);
    final Map<String, dynamic> decoded = jsonDecode(jsonStr);
    return decoded;
  }

  /// Generates crisp motivational quotes and/or exam-oriented GK facts as JSON entries
  /// suitable for DailyBriefingService startup quotes & notifications.
  static Future<List<Map<String, String>>> generateQuotesOrGk({
    required String provider,
    required String apiKey,
    required String model,
    required String type, // 'quote' | 'gk' | 'both'
    required String topic,
    required int count,
    String language = 'en', // 'en' | 'hi' | 'bilingual'
    String? customFocus,
  }) async {
    final safeCount = count.clamp(1, 15);
    final langInstruction = switch (language) {
      'hi' => 'Write all quote/GK text in natural, crisp Hindi (Devanagari).',
      'bilingual' =>
        'Write concise bilingual text (English followed by short Hindi translation).',
      _ => 'Write all quote/GK text in crisp, motivating English.',
    };
    final typeInstruction = switch (type) {
      'quote' => 'Generate ONLY inspiring study/exam motivational quotes.',
      'gk' =>
        'Generate ONLY high-yield factual GK points accurate for Indian competitive exams.',
      _ =>
        'Generate a balanced mix of motivational study quotes and high-yield competitive exam GK facts.',
    };
    final focusLine = (customFocus != null && customFocus.trim().isNotEmpty)
        ? 'Specific focus: ${customFocus.trim()}.'
        : '';

    final systemPrompt = '''
You generate concise startup Quotes and GK Facts for the SmartDesk study app.
$typeInstruction
$langInstruction
Return ONLY a valid raw JSON array (no markdown fences, no commentary) where every item has:
{"type":"quote" or "gk","topic":"$topic","text":"Concise 1-2 sentence quote or exam GK fact","subtitle":"Author name for quote, or short category/source tag for GK"}
''';

    final userPrompt =
        'Generate $safeCount unique entries for topic "$topic". $focusLine';

    final raw = await _callAiRaw(
      provider: provider,
      apiKey: apiKey,
      model: model,
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      maxTokens: 2048,
    );

    final cleaned = raw.replaceAll(RegExp(r'```json|```'), '').trim();
    final start = cleaned.indexOf('[');
    final end = cleaned.lastIndexOf(']');
    if (start == -1 || end == -1 || end <= start) {
      throw Exception(
          'AI did not return a valid list of quotes/GK. Try again.');
    }

    final decoded = jsonDecode(cleaned.substring(start, end + 1));
    if (decoded is! List) {
      throw Exception('Unexpected AI response format.');
    }

    final results = <Map<String, String>>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final text = (item['text'] ?? '').toString().trim();
      if (text.isEmpty) continue;
      final rawType = (item['type'] ?? type).toString().toLowerCase().trim();
      final resolvedType = type == 'quote'
          ? 'quote'
          : type == 'gk'
              ? 'gk'
              : (rawType.contains('gk') ? 'gk' : 'quote');
      results.add({
        'type': resolvedType,
        'topic': (item['topic'] ?? topic).toString().trim().isNotEmpty
            ? (item['topic'] ?? topic).toString().trim()
            : topic,
        'text': text,
        'subtitle': (item['subtitle'] ?? 'AI Generated').toString().trim(),
      });
    }
    return results;
  }
}
