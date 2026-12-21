import 'app_database.dart';
import '../models/personal_note.dart';

class NoteRepo {
  final AppDatabase _db = AppDatabase.instance;

  Future<int> addNote({
    int? pdfId,
    int? categoryId,
    int pageNumber = 1,
    required String noteText,
  }) async {
    final db = await _db.database;
    final note = PersonalNote(
      pdfId: pdfId,
      categoryId: categoryId,
      pageNumber: pageNumber,
      noteText: noteText,
    );
    return await db.insert('personal_notes', note.toMap());
  }

  Future<List<PersonalNote>> getNotesForPdf(int pdfId) async {
    final db = await _db.database;
    final maps = await db.query(
      'personal_notes',
      where: 'pdf_id = ?',
      whereArgs: [pdfId],
      orderBy: 'updated_at DESC',
    );
    return maps.map((m) => PersonalNote.fromMap(m)).toList();
  }

  Future<List<PersonalNote>> getAllNotes({String? search}) async {
    final db = await _db.database;
    String query = '''
      SELECT n.*,
             p.title AS pdf_title,
             COALESCE(n.category_id, p.category_id) AS effective_category_id,
             CASE WHEN pc.id IS NOT NULL THEN pc.title ELSE c.title END AS category_title,
             CASE WHEN pc.id IS NOT NULL THEN c.title ELSE NULL END AS subcategory_title
      FROM personal_notes n
      LEFT JOIN pdfs p ON n.pdf_id = p.id
      LEFT JOIN categories c ON COALESCE(n.category_id, p.category_id) = c.id
      LEFT JOIN categories pc ON c.parent_id = pc.id
    ''';
    List<dynamic> args = [];
    if (search != null && search.trim().isNotEmpty) {
      final like = '%${search.trim()}%';
      query +=
          ' WHERE (n.note_text LIKE ? OR c.title LIKE ? OR pc.title LIKE ?)';
      args.addAll([like, like, like]);
    }
    query += ' ORDER BY n.updated_at DESC';

    final maps = await db.rawQuery(query, args);
    return maps.map((m) => PersonalNote.fromMap(m)).toList();
  }

  Future<int> updateNote(int id, String newText,
      {int? categoryId, bool updateCategory = false}) async {
    final db = await _db.database;
    final values = <String, dynamic>{
      'note_text': newText,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
    if (updateCategory) {
      values['category_id'] = categoryId;
    }
    return await db.update(
      'personal_notes',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteNote(int id) async {
    final db = await _db.database;
    return await db.delete('personal_notes', where: 'id = ?', whereArgs: [id]);
  }
}
