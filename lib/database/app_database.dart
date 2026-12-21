import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;
  static Completer<Database>? _initCompleter;
  static String _activeProfileId = 'default';
  static String _activeDbFileName = 'study_vault_v2.db';
  static bool _isTestDatabase = false;

  AppDatabase._init();

  static String get activeProfileId => _activeProfileId;
  static bool get isDefaultProfile =>
      _activeProfileId.isEmpty || _activeProfileId == 'default';

  static String dbFileNameForProfile(String profileId) {
    final clean = profileId.trim();
    if (clean.isEmpty || clean == 'default') {
      return 'study_vault_v2.db';
    }
    final safe = clean.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return 'study_vault_profile_$safe.db';
  }

  static String profileScopedKey(String baseKey) {
    if (isDefaultProfile) return baseKey;
    final safe = _activeProfileId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return '${baseKey}__profile_$safe';
  }

  Future<void> switchForProfile(String profileId) async {
    final normalized = profileId.trim().isEmpty ? 'default' : profileId.trim();
    final nextFile = dbFileNameForProfile(normalized);
    if (_activeProfileId == normalized && _activeDbFileName == nextFile) {
      return;
    }
    _activeProfileId = normalized;
    _activeDbFileName = nextFile;
    if (_isTestDatabase) return;
    if (_initCompleter != null) {
      try {
        await _initCompleter!.future;
      } catch (_) {}
    }
    await close();
  }

  @visibleForTesting
  static void setTestDatabase(Database? db) {
    _database = db;
    _isTestDatabase = db != null;
  }

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    if (_initCompleter != null) return _initCompleter!.future;
    final completer = Completer<Database>();
    _initCompleter = completer;
    try {
      _database = await _initDB(_activeDbFileName);
      completer.complete(_database!);
    } catch (e, st) {
      completer.completeError(e, st);
      rethrow;
    } finally {
      _initCompleter = null;
    }
    return completer.future;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    final db = await openDatabase(
      path,
      version: 12,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
    await _ensureLatestSchema(db);
    return db;
  }

  Future<void> _ensureLatestSchema(Database db) async {
    await _upgradeToV3(db);
    await _upgradeToV4(db);
    await _upgradeToV5(db);
    await _upgradeToV6(db);
    await _upgradeToV7(db);
    await _upgradeToV8(db);
    await _upgradeToV9(db);
    await _upgradeToV10(db);
    await _upgradeToV11(db);
    await _upgradeToV12(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createReadingLogsTable(db);
    }
    if (oldVersion < 3) {
      await _upgradeToV3(db);
    }
    if (oldVersion < 4) {
      await _upgradeToV4(db);
    }
    if (oldVersion < 5) {
      await _upgradeToV5(db);
    }
    if (oldVersion < 6) {
      await _upgradeToV6(db);
    }
    if (oldVersion < 7) {
      await _upgradeToV7(db);
    }
    if (oldVersion < 8) {
      await _upgradeToV8(db);
    }
    if (oldVersion < 9) {
      await _upgradeToV9(db);
    }
    if (oldVersion < 10) {
      await _upgradeToV10(db);
    }
    if (oldVersion < 11) {
      await _upgradeToV11(db);
    }
    if (oldVersion < 12) {
      await _upgradeToV12(db);
    }
  }

  Future<void> _upgradeToV12(Database db) async {
    try {
      // 1. Ebooks reading timestamp & position
      final ebookCols = await db.rawQuery('PRAGMA table_info(ebooks)');
      final ebookNames = ebookCols.map((c) => c['name'] as String).toSet();
      if (!ebookNames.contains('last_opened_at')) {
        await db.execute(
            'ALTER TABLE ebooks ADD COLUMN last_opened_at INTEGER DEFAULT 0');
      }
      if (!ebookNames.contains('last_position')) {
        await db.execute(
            "ALTER TABLE ebooks ADD COLUMN last_position TEXT DEFAULT ''");
      }

      // 2. Bilingual & visual columns on reasoning_questions
      final rqCols =
          await db.rawQuery('PRAGMA table_info(reasoning_questions)');
      final rqNames = rqCols.map((c) => c['name'] as String).toSet();
      const rqNewCols = {
        'question_hi': "TEXT DEFAULT ''",
        'option_a_hi': "TEXT DEFAULT ''",
        'option_b_hi': "TEXT DEFAULT ''",
        'option_c_hi': "TEXT DEFAULT ''",
        'option_d_hi': "TEXT DEFAULT ''",
        'explanation_hi': "TEXT DEFAULT ''",
        'hint_hi': "TEXT DEFAULT ''",
        'trick': "TEXT DEFAULT ''",
        'trick_hi': "TEXT DEFAULT ''",
        'language': "TEXT DEFAULT 'both'",
        'visual_type': 'TEXT',
        'visual_data': 'TEXT',
      };
      for (final entry in rqNewCols.entries) {
        if (!rqNames.contains(entry.key)) {
          await db.execute(
              'ALTER TABLE reasoning_questions ADD COLUMN ${entry.key} ${entry.value}');
        }
      }

      // 3. Structured Task Reminders + History
      await db.execute('''
        CREATE TABLE IF NOT EXISTS task_reminders (
          id TEXT PRIMARY KEY,
          notif_id INTEGER NOT NULL,
          title TEXT NOT NULL,
          note TEXT DEFAULT '',
          scheduled_at TEXT NOT NULL,
          is_alarm_enabled INTEGER DEFAULT 1,
          is_completed INTEGER DEFAULT 0,
          is_missed INTEGER DEFAULT 0,
          repeat_daily INTEGER DEFAULT 0,
          recurrence_type TEXT DEFAULT 'none',
          recurrence_days_json TEXT DEFAULT '[]',
          category TEXT DEFAULT 'Study',
          custom_category TEXT DEFAULT '',
          sound_key TEXT DEFAULT 'default',
          snooze_minutes INTEGER DEFAULT 5,
          snoozed_until TEXT,
          completed_at TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_task_reminders_sched ON task_reminders (scheduled_at)');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS reminder_history (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          reminder_id TEXT NOT NULL,
          title TEXT NOT NULL,
          category TEXT DEFAULT 'Study',
          action TEXT NOT NULL,
          occurred_at TEXT NOT NULL,
          details TEXT DEFAULT ''
        )
      ''');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_reminder_history_time ON reminder_history (occurred_at)');

      // 4. Dedicated Multi-Alarm Table
      await db.execute('''
        CREATE TABLE IF NOT EXISTS alarms (
          id TEXT PRIMARY KEY,
          notif_id INTEGER NOT NULL,
          label TEXT DEFAULT 'Study Alarm',
          hour INTEGER NOT NULL,
          minute INTEGER NOT NULL,
          is_enabled INTEGER DEFAULT 1,
          repeat_days_json TEXT DEFAULT '[]',
          ringtone_uri TEXT DEFAULT 'default',
          ringtone_title TEXT DEFAULT 'Default Alarm',
          volume REAL DEFAULT 0.85,
          vibrate INTEGER DEFAULT 1,
          snooze_minutes INTEGER DEFAULT 5,
          snooze_count INTEGER DEFAULT 0,
          snoozed_until TEXT,
          next_trigger_at TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');

      // 5. Recent Files & Continue Reading Unified Progress Table
      await db.execute('''
        CREATE TABLE IF NOT EXISTS recent_files (
          path TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          file_type TEXT NOT NULL,
          last_page INTEGER DEFAULT 1,
          total_pages INTEGER DEFAULT 1,
          scroll_offset REAL DEFAULT 0.0,
          progress_percent REAL DEFAULT 0.0,
          last_position_label TEXT DEFAULT '',
          opened_at INTEGER NOT NULL,
          removed_from_recent INTEGER DEFAULT 0,
          source_type TEXT DEFAULT 'file',
          source_id INTEGER
        )
      ''');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_recent_files_opened ON recent_files (opened_at)');

      // 6. GK Games Bilingual Questions & Scores
      await db.execute('''
        CREATE TABLE IF NOT EXISTS gk_questions (
          id TEXT PRIMARY KEY,
          question_en TEXT NOT NULL,
          question_hi TEXT DEFAULT '',
          options_en_json TEXT NOT NULL,
          options_hi_json TEXT DEFAULT '[]',
          correct_index INTEGER NOT NULL,
          explanation_en TEXT DEFAULT '',
          explanation_hi TEXT DEFAULT '',
          category TEXT NOT NULL,
          difficulty TEXT DEFAULT 'medium',
          language TEXT DEFAULT 'both',
          is_imported INTEGER DEFAULT 1,
          created_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gk_questions_cat ON gk_questions (category)');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS gk_scores (
          session_id TEXT PRIMARY KEY,
          category TEXT NOT NULL,
          difficulty TEXT NOT NULL,
          language TEXT NOT NULL,
          score INTEGER NOT NULL,
          total_questions INTEGER NOT NULL,
          xp_earned INTEGER NOT NULL,
          avg_seconds REAL NOT NULL,
          created_at INTEGER NOT NULL
        )
      ''');

      // Sanitize invalid 0 foreign keys left by legacy callers so PRAGMA foreign_keys = ON stays safe
      await db.rawUpdate(
          'UPDATE pdfs SET category_id = NULL WHERE category_id = 0');
      await db.rawUpdate('UPDATE pdfs SET exam_id = NULL WHERE exam_id = 0');
      await db.rawUpdate(
          'UPDATE categories SET parent_id = NULL WHERE parent_id = 0');
      await db
          .rawUpdate('UPDATE categories SET exam_id = NULL WHERE exam_id = 0');
      await db.rawUpdate(
          'UPDATE personal_notes SET pdf_id = NULL WHERE pdf_id = 0');
      await db
          .rawUpdate('UPDATE flashcards SET pdf_id = NULL WHERE pdf_id = 0');
    } catch (e) {
      debugPrint('DB upgrade to v12 warning: $e');
    }
  }

  Future<void> _upgradeToV11(Database db) async {
    try {
      final noteCols = await db.rawQuery('PRAGMA table_info(personal_notes)');
      final colNames = noteCols.map((c) => c['name'] as String).toSet();
      if (!colNames.contains('category_id')) {
        await db.execute(
            'ALTER TABLE personal_notes ADD COLUMN category_id INTEGER');
      }
    } catch (_) {}
  }

  Future<void> _upgradeToV10(Database db) async {
    try {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS saved_qr_codes (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          label TEXT NOT NULL,
          content TEXT NOT NULL,
          created_at INTEGER NOT NULL
        )
      ''');
    } catch (_) {}
  }

  Future<void> _upgradeToV9(Database db) async {
    try {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS reasoning_questions (
          id TEXT PRIMARY KEY,
          question TEXT NOT NULL,
          option_a TEXT NOT NULL,
          option_b TEXT NOT NULL,
          option_c TEXT NOT NULL,
          option_d TEXT NOT NULL,
          correct_index INTEGER NOT NULL,
          explanation TEXT DEFAULT '',
          hint TEXT DEFAULT '',
          category TEXT NOT NULL,
          difficulty TEXT DEFAULT 'easy',
          exam_type TEXT DEFAULT 'all',
          time_limit INTEGER DEFAULT 40,
          created_at INTEGER NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS reasoning_scores (
          session_id TEXT PRIMARY KEY,
          category TEXT NOT NULL,
          difficulty TEXT NOT NULL,
          exam_type TEXT NOT NULL,
          score INTEGER NOT NULL,
          total_questions INTEGER NOT NULL,
          xp_earned INTEGER NOT NULL,
          coins_earned INTEGER NOT NULL,
          avg_seconds REAL NOT NULL,
          created_at INTEGER NOT NULL
        )
      ''');
    } catch (_) {}
  }

  Future<void> _upgradeToV8(Database db) async {
    try {
      final catColumns = await db.rawQuery('PRAGMA table_info(categories)');
      final catColNames = catColumns.map((c) => c['name'] as String).toSet();
      if (!catColNames.contains('image_path')) {
        await db.execute(
            "ALTER TABLE categories ADD COLUMN image_path TEXT DEFAULT ''");
      }
    } catch (_) {}
  }

  Future<void> _upgradeToV7(Database db) async {
    try {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS ebooks (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          author TEXT DEFAULT '',
          subject TEXT DEFAULT 'General',
          media_type TEXT NOT NULL,
          file_path TEXT NOT NULL,
          extra_paths_json TEXT DEFAULT '[]',
          cover_path TEXT DEFAULT '',
          total_pages INTEGER DEFAULT 1,
          last_page INTEGER DEFAULT 1,
          is_favorite INTEGER DEFAULT 0,
          notes TEXT DEFAULT '',
          created_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_ebooks_type ON ebooks (media_type)');
    } catch (_) {}
  }

  Future<void> _upgradeToV6(Database db) async {
    try {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS target_exam_reminders (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          exam_date TEXT NOT NULL,
          category TEXT,
          target_score TEXT,
          reminder_time TEXT DEFAULT '08:00',
          is_notification_enabled INTEGER DEFAULT 1,
          color_hex TEXT DEFAULT '#6366F1',
          created_at INTEGER NOT NULL
        )
      ''');

      final fcColumns = await db.rawQuery('PRAGMA table_info(flashcards)');
      final fcColNames = fcColumns.map((c) => c['name'] as String).toSet();
      if (!fcColNames.contains('category')) {
        await db.execute(
            'ALTER TABLE flashcards ADD COLUMN category TEXT DEFAULT "General"');
      }
    } catch (_) {}
  }

  Future<void> _upgradeToV5(Database db) async {
    try {
      final qrColumns = await db.rawQuery('PRAGMA table_info(quiz_results)');
      final qrColNames = qrColumns.map((c) => c['name'] as String).toSet();
      if (!qrColNames.contains('category_name')) {
        await db
            .execute('ALTER TABLE quiz_results ADD COLUMN category_name TEXT');
      }
      if (!qrColNames.contains('category_id')) {
        await db
            .execute('ALTER TABLE quiz_results ADD COLUMN category_id INTEGER');
      }

      final qqColumns = await db.rawQuery('PRAGMA table_info(quiz_questions)');
      final qqColNames = qqColumns.map((c) => c['name'] as String).toSet();
      if (!qqColNames.contains('category_id')) {
        await db.execute(
            'ALTER TABLE quiz_questions ADD COLUMN category_id INTEGER');
      }
    } catch (_) {}
  }

  Future<void> _upgradeToV4(Database db) async {
    try {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS personal_documents (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          doc_type TEXT NOT NULL,
          file_path TEXT NOT NULL,
          file_type TEXT NOT NULL,
          doc_number TEXT,
          notes TEXT,
          is_locked INTEGER DEFAULT 1,
          created_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_personal_docs_type ON personal_documents (doc_type)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_categories_parent ON categories (parent_id)');
    } catch (_) {}
  }

  Future<void> _upgradeToV3(Database db) async {
    try {
      final columns = await db.rawQuery('PRAGMA table_info(quiz_results)');
      final colNames = columns.map((c) => c['name'] as String).toSet();
      if (!colNames.contains('questions_json')) {
        await db
            .execute('ALTER TABLE quiz_results ADD COLUMN questions_json TEXT');
      }
      if (!colNames.contains('user_answers_json')) {
        await db.execute(
            'ALTER TABLE quiz_results ADD COLUMN user_answers_json TEXT');
      }
    } catch (_) {}
  }

  Future<void> _createReadingLogsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reading_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pdf_id INTEGER NOT NULL,
        session_date TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL,
        pages_read INTEGER DEFAULT 0,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (pdf_id) REFERENCES pdfs (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_reading_logs_date ON reading_logs (session_date)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_reading_logs_pdf ON reading_logs (pdf_id)');
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE exams (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        color TEXT DEFAULT '#6366F1',
        icon TEXT DEFAULT 'school',
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        color TEXT DEFAULT '#6366F1',
        icon TEXT DEFAULT 'folder',
        image_path TEXT DEFAULT '',
        parent_id INTEGER,
        exam_id INTEGER,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (parent_id) REFERENCES categories (id) ON DELETE CASCADE,
        FOREIGN KEY (exam_id) REFERENCES exams (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE pdfs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        local_path TEXT NOT NULL,
        file_size INTEGER NOT NULL,
        total_pages INTEGER DEFAULT 1,
        last_page INTEGER DEFAULT 1,
        category_id INTEGER,
        exam_id INTEGER,
        is_completed INTEGER DEFAULT 0,
        is_favorite INTEGER DEFAULT 0,
        is_deleted INTEGER DEFAULT 0,
        deleted_at INTEGER,
        created_at INTEGER NOT NULL,
        last_opened_at INTEGER NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE CASCADE,
        FOREIGN KEY (exam_id) REFERENCES exams (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE quiz_questions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_text TEXT NOT NULL,
        option_a TEXT NOT NULL,
        option_b TEXT NOT NULL,
        option_c TEXT NOT NULL,
        option_d TEXT NOT NULL,
        correct_option_index INTEGER NOT NULL,
        explanation TEXT,
        subject TEXT DEFAULT 'General',
        exam_id INTEGER,
        category_id INTEGER,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE quiz_results (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        quiz_title TEXT NOT NULL,
        category_name TEXT,
        category_id INTEGER,
        total_questions INTEGER NOT NULL,
        correct_answers INTEGER NOT NULL,
        score_percentage INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL,
        questions_json TEXT,
        user_answers_json TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE study_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        duration_minutes INTEGER NOT NULL,
        session_type TEXT DEFAULT 'pomodoro',
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE bookmarks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pdf_id INTEGER NOT NULL,
        page_number INTEGER NOT NULL,
        title TEXT,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (pdf_id) REFERENCES pdfs (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE flashcards (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pdf_id INTEGER,
        question TEXT NOT NULL,
        answer TEXT NOT NULL,
        page_number INTEGER DEFAULT 1,
        repetition INTEGER DEFAULT 0,
        interval INTEGER DEFAULT 1,
        ease_factor REAL DEFAULT 2.5,
        due_date TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (pdf_id) REFERENCES pdfs (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE personal_notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pdf_id INTEGER,
        category_id INTEGER,
        page_number INTEGER DEFAULT 1,
        note_text TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (pdf_id) REFERENCES pdfs (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE personal_documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        doc_type TEXT NOT NULL,
        file_path TEXT NOT NULL,
        file_type TEXT NOT NULL,
        doc_number TEXT,
        notes TEXT,
        is_locked INTEGER DEFAULT 1,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE target_exam_reminders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        exam_date TEXT NOT NULL,
        category TEXT,
        target_score TEXT,
        reminder_time TEXT DEFAULT '08:00',
        is_notification_enabled INTEGER DEFAULT 1,
        color_hex TEXT DEFAULT '#6366F1',
        created_at INTEGER NOT NULL
      )
    ''');

    // Create indexes for instant queries
    await db.execute(
        'CREATE INDEX idx_personal_docs_type ON personal_documents (doc_type)');
    await db
        .execute('CREATE INDEX idx_categories_exam ON categories (exam_id)');
    await db.execute(
        'CREATE INDEX idx_categories_parent ON categories (parent_id)');
    await db.execute('CREATE INDEX idx_pdfs_category ON pdfs (category_id)');
    await db.execute('CREATE INDEX idx_pdfs_exam ON pdfs (exam_id)');
    await db.execute('CREATE INDEX idx_pdfs_fav ON pdfs (is_favorite)');
    await db.execute('CREATE INDEX idx_pdfs_del ON pdfs (is_deleted)');
    await db.execute(
        'CREATE INDEX idx_quiz_questions_exam ON quiz_questions (exam_id)');
    await db
        .execute('CREATE INDEX idx_flashcards_due ON flashcards (due_date)');

    await _createReadingLogsTable(db);
    await _upgradeToV6(db);
    await _upgradeToV7(db);
    await _upgradeToV9(db);
    await _upgradeToV10(db);
    await _upgradeToV12(db);
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
