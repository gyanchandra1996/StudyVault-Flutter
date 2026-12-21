import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/category.dart';
import 'app_database.dart';

class CategoryStats {
  final int directSubcategoryCount;
  final int totalSubcategoryCount;
  final int pdfCount;
  final int questionCount;

  const CategoryStats({
    this.directSubcategoryCount = 0,
    this.totalSubcategoryCount = 0,
    this.pdfCount = 0,
    this.questionCount = 0,
  });
}

class CategoryRepo {
  final AppDatabase dbProvider = AppDatabase.instance;

  Future<List<Category>> getCategoriesByExam(int? examId) async {
    final db = await dbProvider.database;
    final res = await db.query(
      'categories',
      where: examId == null
          ? 'parent_id IS NULL'
          : '(exam_id = ? OR exam_id IS NULL) AND parent_id IS NULL',
      whereArgs: examId == null ? null : [examId],
      orderBy: 'id ASC',
    );
    return res.map((m) => Category.fromMap(m)).toList();
  }

  Future<List<Category>> getSubcategories(int parentId) async {
    final db = await dbProvider.database;
    final res = await db.query(
      'categories',
      where: 'parent_id = ?',
      whereArgs: [parentId],
      orderBy: 'id ASC',
    );
    return res.map((m) => Category.fromMap(m)).toList();
  }

  Future<List<Category>> getAllCategories() async {
    final db = await dbProvider.database;
    final res = await db.query('categories', orderBy: 'id ASC');
    return res.map((m) => Category.fromMap(m)).toList();
  }

  /// Returns all categories (including subcategories) belonging to [examId] (or untagged).
  Future<List<Category>> getCategoriesFlatByExam(int? examId) async {
    final all = await getAllCategories();
    if (examId == null) return all;
    return all.where((c) => c.examId == null || c.examId == examId).toList();
  }

  /// Finds an existing category matching [title], [parentId], and [examId]
  /// (case-insensitive) or inserts a new one and returns it with a valid `id`.
  Future<Category> ensureCategory({
    required String title,
    int? parentId,
    int? examId,
    String description = '',
  }) async {
    final clean = title.trim().isEmpty ? 'General' : title.trim();
    final lower = clean.toLowerCase();
    final all = await getAllCategories();

    // Prefer exact examId match first, then fallback to examId == null
    Category? fallback;
    for (final c in all) {
      if (c.parentId != parentId) continue;
      if (c.title.trim().toLowerCase() != lower) continue;
      if (examId == null || c.examId == examId) {
        return c;
      }
      if (c.examId == null) {
        fallback ??= c;
      }
    }
    if (fallback != null) return fallback;

    final insertedId = await insertCategory(
      Category(
        title: clean,
        description: description,
        parentId: parentId,
        examId: examId,
      ),
    );
    return Category(
      id: insertedId,
      title: clean,
      description: description,
      parentId: parentId,
      examId: examId,
    );
  }

  /// Resolves or creates a category (and optional subcategory) and returns the leaf [Category].
  Future<Category> ensureCategoryByPath({
    required String categoryTitle,
    String? subcategoryTitle,
    int? examId,
  }) async {
    final parent = await resolveCategoryForImport(
      categoryTitle: categoryTitle,
      examId: examId,
    );
    final sub = subcategoryTitle?.trim() ?? '';
    if (sub.isEmpty) return parent;
    return ensureCategory(
      title: sub,
      parentId: parent.id,
      examId: examId ?? parent.examId,
    );
  }

  /// Finds an existing category by [title] across root and nested levels for [examId],
  /// preferring exact [examId] and root categories first, then untagged/nested ones.
  Future<Category?> findCategoryByTitle(String title, {int? examId}) async {
    final clean = title.trim();
    if (clean.isEmpty) return null;
    final lower = clean.toLowerCase();
    final all = await getAllCategories();

    Category? bestMatch;
    int bestScore = -1;
    for (final c in all) {
      if (c.title.trim().toLowerCase() != lower) continue;
      if (examId != null && c.examId != null && c.examId != examId) continue;

      int score = 0;
      if (examId != null && c.examId == examId) score += 4;
      if (c.examId == null) score += 2;
      if (c.parentId == null) score += 1;

      if (score > bestScore) {
        bestScore = score;
        bestMatch = c;
      }
    }
    return bestMatch;
  }

  /// Resolves or creates a category (and optional subcategory) for Excel/CSV imports.
  /// When only [categoryTitle] is provided, matches existing categories at ANY level
  /// (root or subcategory) before creating a new root category, preventing duplicate
  /// top-level folders for existing subcategories.
  Future<Category> resolveCategoryForImport({
    required String categoryTitle,
    String? subcategoryTitle,
    int? examId,
  }) async {
    String catClean = categoryTitle.trim();
    String subClean = subcategoryTitle?.trim() ?? '';
    if (catClean.isEmpty && subClean.isNotEmpty) {
      catClean = subClean;
      subClean = '';
    }
    if (catClean.isEmpty) {
      throw ArgumentError('Category title cannot be empty during import.');
    }

    final existingParent = await findCategoryByTitle(catClean, examId: examId);
    final parent =
        existingParent ?? await ensureCategory(title: catClean, examId: examId);

    if (subClean.isEmpty) return parent;

    return ensureCategory(
      title: subClean,
      parentId: parent.id,
      examId: examId ?? parent.examId,
    );
  }

  Future<int> insertCategory(Category category) async {
    final db = await dbProvider.database;
    return await db.insert('categories', category.toMap());
  }

  Future<int> updateCategory(Category category) async {
    final db = await dbProvider.database;
    final previous =
        category.id != null ? await getCategoryById(category.id!) : null;
    final updatedRows = await db.transaction((txn) async {
      final count = await txn.update(
        'categories',
        category.toMap(),
        where: 'id = ?',
        whereArgs: [category.id],
      );
      if (category.id != null &&
          previous != null &&
          previous.title.trim() != category.title.trim()) {
        await txn.update(
          'quiz_questions',
          {'subject': category.title.trim()},
          where: 'category_id = ?',
          whereArgs: [category.id],
        );
        await txn.update(
          'quiz_results',
          {'category_name': category.title.trim()},
          where: 'category_id = ?',
          whereArgs: [category.id],
        );
      }
      return count;
    });

    if (category.id != null &&
        previous != null &&
        previous.title.trim() != category.title.trim()) {
      await _syncSavedCategoryQuizName(category.id!, category.title.trim());
    }
    return updatedRows;
  }

  Future<void> _syncSavedCategoryQuizName(
      int categoryId, String newTitle) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('category_quizzes_v1');
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List<dynamic>;
      bool changed = false;
      final updated = list.map((item) {
        if (item is Map && item['categoryId'] == categoryId) {
          changed = true;
          return {...item, 'categoryName': newTitle};
        }
        return item;
      }).toList();
      if (changed) {
        await prefs.setString('category_quizzes_v1', jsonEncode(updated));
      }
    } catch (_) {}
  }

  Future<Category?> getCategoryById(int id) async {
    final db = await dbProvider.database;
    final res = await db.query('categories', where: 'id = ?', whereArgs: [id]);
    if (res.isNotEmpty) return Category.fromMap(res.first);
    return null;
  }

  Future<int> getSubcategoryCount(int parentId) async {
    final db = await dbProvider.database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) as count FROM categories WHERE parent_id = ?',
      [parentId],
    );
    return (res.first['count'] as int?) ?? 0;
  }

  Future<int> getQuestionCountForCategory(int categoryId,
      {bool recursive = true}) async {
    final db = await dbProvider.database;
    if (!recursive) {
      final res = await db.rawQuery(
        'SELECT COUNT(*) as count FROM quiz_questions WHERE category_id = ?',
        [categoryId],
      );
      return (res.first['count'] as int?) ?? 0;
    }

    final allCatIds = await getAllDescendantIds(categoryId);
    final placeholders = List.filled(allCatIds.length, '?').join(',');
    final res = await db.rawQuery(
      'SELECT COUNT(*) as count FROM quiz_questions WHERE category_id IN ($placeholders)',
      allCatIds.toList(),
    );
    return (res.first['count'] as int?) ?? 0;
  }

  Future<Set<int>> getAllDescendantIds(int categoryId) async {
    final db = await dbProvider.database;
    final Set<int> allCatIds = {categoryId};
    List<int> currentLevel = [categoryId];
    while (currentLevel.isNotEmpty) {
      final placeholders = List.filled(currentLevel.length, '?').join(',');
      final childRes = await db.rawQuery(
        'SELECT id FROM categories WHERE parent_id IN ($placeholders)',
        currentLevel,
      );
      currentLevel = childRes.map((r) => r['id'] as int).toList();
      allCatIds.addAll(currentLevel);
    }
    return allCatIds;
  }

  Future<int> getPdfCountForCategory(int categoryId,
      {bool recursive = true}) async {
    final db = await dbProvider.database;
    if (!recursive) {
      final res = await db.rawQuery(
        'SELECT COUNT(*) as count FROM pdfs WHERE category_id = ? AND is_deleted = 0',
        [categoryId],
      );
      return (res.first['count'] as int?) ?? 0;
    }

    final allCatIds = await getAllDescendantIds(categoryId);
    final placeholders = List.filled(allCatIds.length, '?').join(',');
    final res = await db.rawQuery(
      'SELECT COUNT(*) as count FROM pdfs WHERE category_id IN ($placeholders) AND is_deleted = 0',
      allCatIds.toList(),
    );
    return (res.first['count'] as int?) ?? 0;
  }

  /// Computes recursive subcategory, PDF, and question counts for all categories in 3 fast queries.
  Future<Map<int, CategoryStats>> getAllCategoryStats() async {
    final db = await dbProvider.database;
    final catRows = await db.rawQuery('SELECT id, parent_id FROM categories');
    final pdfRows = await db.rawQuery(
      'SELECT category_id, COUNT(*) as c FROM pdfs WHERE is_deleted = 0 AND category_id IS NOT NULL GROUP BY category_id',
    );
    final qRows = await db.rawQuery(
      'SELECT category_id, COUNT(*) as c FROM quiz_questions WHERE category_id IS NOT NULL GROUP BY category_id',
    );

    final Set<int> allIds = {};
    final Map<int, List<int>> children = {};
    for (final row in catRows) {
      final id = row['id'] as int?;
      if (id == null) continue;
      allIds.add(id);
      children.putIfAbsent(id, () => []);
      final parentId = row['parent_id'] as int?;
      if (parentId != null) {
        children.putIfAbsent(parentId, () => []).add(id);
      }
    }

    final Map<int, int> directPdfs = {};
    for (final row in pdfRows) {
      final cid = row['category_id'] as int?;
      final c = (row['c'] as int?) ?? 0;
      if (cid != null) directPdfs[cid] = c;
    }

    final Map<int, int> directQuestions = {};
    for (final row in qRows) {
      final cid = row['category_id'] as int?;
      final c = (row['c'] as int?) ?? 0;
      if (cid != null) directQuestions[cid] = c;
    }

    final Map<int, CategoryStats> memo = {};
    CategoryStats compute(int id, Set<int> visiting) {
      if (memo.containsKey(id)) return memo[id]!;
      if (visiting.contains(id)) return const CategoryStats();
      visiting.add(id);

      final directSubs = children[id] ?? const <int>[];
      int totalSubs = directSubs.length;
      int pdfs = directPdfs[id] ?? 0;
      int questions = directQuestions[id] ?? 0;

      for (final childId in directSubs) {
        final childStats = compute(childId, visiting);
        totalSubs += childStats.totalSubcategoryCount;
        pdfs += childStats.pdfCount;
        questions += childStats.questionCount;
      }

      visiting.remove(id);
      final stats = CategoryStats(
        directSubcategoryCount: directSubs.length,
        totalSubcategoryCount: totalSubs,
        pdfCount: pdfs,
        questionCount: questions,
      );
      memo[id] = stats;
      return stats;
    }

    for (final id in allIds) {
      compute(id, <int>{});
    }
    return memo;
  }

  Future<List<Category>> getCategoryHierarchyPath(int categoryId) async {
    final List<Category> path = [];
    int? currentId = categoryId;
    while (currentId != null) {
      final cat = await getCategoryById(currentId);
      if (cat != null) {
        path.insert(0, cat);
        currentId = cat.parentId;
      } else {
        break;
      }
    }
    return path;
  }

  Future<int> deleteCategory(int id, {bool movePdfsToBin = true}) async {
    final db = await dbProvider.database;
    final descendants = await getAllDescendantIds(id);
    final placeholders = List.filled(descendants.length, '?').join(',');
    final ids = descendants.toList();
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      await txn.update(
        'quiz_questions',
        {'category_id': null},
        where: 'category_id IN ($placeholders)',
        whereArgs: ids,
      );
      await txn.update(
        'personal_notes',
        {'category_id': null},
        where: 'category_id IN ($placeholders)',
        whereArgs: ids,
      );
      await txn.update(
        'pdfs',
        movePdfsToBin
            ? {'category_id': null, 'is_deleted': 1, 'deleted_at': nowMs}
            : {'category_id': null},
        where: 'category_id IN ($placeholders)',
        whereArgs: ids,
      );
      await txn.delete(
        'categories',
        where: 'id IN ($placeholders)',
        whereArgs: ids,
      );
    });

    // Clean up saved CategoryQuizItems linked to any deleted category
    try {
      final prefs = await SharedPreferences.getInstance();
      final quizKey = AppDatabase.profileScopedKey('category_quizzes_v1');
      final raw = prefs.getString(quizKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        final filtered = list.where((item) {
          if (item is Map && item['categoryId'] is int) {
            return !descendants.contains(item['categoryId'] as int);
          }
          return true;
        }).toList();
        if (filtered.length != list.length) {
          await prefs.setString(quizKey, jsonEncode(filtered));
        }
      }
    } catch (_) {}

    return descendants.length;
  }

  Future<void> seedDefaultHierarchicalCategories(int? examId) async {
    final db = await dbProvider.database;
    final prefs = await SharedPreferences.getInstance();
    final hasMigratedSingleDefault =
        prefs.getBool('migrated_single_default_category_v1') ?? false;

    final countRes = await db.rawQuery('SELECT COUNT(*) as c FROM categories');
    final total = (countRes.first['c'] as int?) ?? 0;

    if (total > 0) {
      // One-time cleanup on upgrade: delete old extra seeded root categories if they have no user PDFs/questions
      if (!hasMigratedSingleDefault) {
        const legacyDefaultRoots = [
          'Quantitative Aptitude',
          'Reasoning & Mental Ability',
          'General Studies & GK',
        ];
        for (final legacyTitle in legacyDefaultRoots) {
          final matches = await db.query(
            'categories',
            where: 'title = ? AND parent_id IS NULL',
            whereArgs: [legacyTitle],
          );
          for (final row in matches) {
            final id = row['id'] as int?;
            if (id == null) continue;
            final pdfs = await getPdfCountForCategory(id, recursive: true);
            final qs = await getQuestionCountForCategory(id, recursive: true);
            if (pdfs == 0 && qs == 0) {
              await deleteCategory(id);
            }
          }
        }
        await prefs.setBool('migrated_single_default_category_v1', true);
      }

      // Check remaining root categories; if none left, seed the single default category
      final remainingRes = await db.rawQuery(
          'SELECT COUNT(*) as c FROM categories WHERE parent_id IS NULL');
      final remainingRoots = (remainingRes.first['c'] as int?) ?? 0;
      if (remainingRoots > 0) {
        // Ensure Computer Science has its default subcategories if empty
        final csCats = await db.query('categories',
            where: 'title LIKE ? AND parent_id IS NULL',
            whereArgs: ['%Computer Science%']);
        if (csCats.isNotEmpty) {
          final csId = csCats.first['id'] as int;
          final subCount = await getSubcategoryCount(csId);
          if (subCount == 0) {
            await _seedCsHierarchy(csId, examId);
          }
        }
        return;
      }
    }

    // By default, seed ONE category: Computer Science (with its subcategories)
    await prefs.setBool('migrated_single_default_category_v1', true);
    final csId = await insertCategory(Category(
      title: 'Computer Science',
      description:
          'Core CS Subjects, Algorithms, Operating Systems & Engineering',
      color: '#2563EB',
      icon: 'computer',
      examId: examId,
    ));
    await _seedCsHierarchy(csId, examId);
  }

  Future<void> _seedCsHierarchy(int csId, int? examId) async {
    // Subcategory 1: Data Structures
    final dsId = await insertCategory(Category(
      title: 'Data Structures',
      description:
          'Linear & Non-linear data structures, Algorithms & Complexity',
      color: '#2563EB',
      icon: 'folder',
      parentId: csId,
      examId: examId,
    ));

    // Topics under Data Structures: Stack, Queue, Linked List, Trees
    await insertCategory(Category(
      title: 'Stack',
      description: 'LIFO, Push/Pop, Infix to Postfix, Recursion call stack',
      color: '#3B82F6',
      icon: 'menu_book',
      parentId: dsId,
      examId: examId,
    ));
    await insertCategory(Category(
      title: 'Queue',
      description: 'FIFO, Circular Queue, Priority Queue, Deque',
      color: '#3B82F6',
      icon: 'menu_book',
      parentId: dsId,
      examId: examId,
    ));
    await insertCategory(Category(
      title: 'Linked List',
      description: 'Singly, Doubly, Circular Linked List operations',
      color: '#3B82F6',
      icon: 'menu_book',
      parentId: dsId,
      examId: examId,
    ));
    await insertCategory(Category(
      title: 'Trees & Binary Search Trees',
      description: 'Traversals (Inorder, Preorder, Postorder), AVL, Heap',
      color: '#3B82F6',
      icon: 'menu_book',
      parentId: dsId,
      examId: examId,
    ));

    // Subcategory 2: Operating Systems
    final osId = await insertCategory(Category(
      title: 'Operating Systems',
      description: 'Process Scheduling, Memory Management, Deadlocks, Paging',
      color: '#6366F1',
      icon: 'folder',
      parentId: csId,
      examId: examId,
    ));

    // Topics under Operating Systems
    await insertCategory(Category(
      title: 'Process Management & Scheduling',
      description: 'FCFS, SJF, Round Robin, Context Switch, PCB',
      color: '#6366F1',
      icon: 'menu_book',
      parentId: osId,
      examId: examId,
    ));
    await insertCategory(Category(
      title: 'Memory Management & Paging',
      description: 'Virtual Memory, Page Fault, FIFO, LRU, Segmentation',
      color: '#6366F1',
      icon: 'menu_book',
      parentId: osId,
      examId: examId,
    ));
    await insertCategory(Category(
      title: 'Deadlocks & Concurrency',
      description: 'Mutual Exclusion, Banker Algorithm, Semaphores',
      color: '#6366F1',
      icon: 'menu_book',
      parentId: osId,
      examId: examId,
    ));

    // Subcategory 3: Database Management Systems
    final dbmsId = await insertCategory(Category(
      title: 'Database Management (DBMS)',
      description: 'Relational Model, Normalization, SQL, Transactions & ACID',
      color: '#0D9488',
      icon: 'folder',
      parentId: csId,
      examId: examId,
    ));
    await insertCategory(Category(
      title: 'SQL & Relational Algebra',
      description: 'Queries, Joins, Subqueries, Constraints',
      color: '#0D9488',
      icon: 'menu_book',
      parentId: dbmsId,
      examId: examId,
    ));
    await insertCategory(Category(
      title: 'Normalization (1NF to BCNF)',
      description: 'Functional dependencies, Candidate keys, Lossless join',
      color: '#0D9488',
      icon: 'menu_book',
      parentId: dbmsId,
      examId: examId,
    ));
  }
}
