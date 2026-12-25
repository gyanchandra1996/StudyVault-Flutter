import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../database/category_repo.dart';
import '../database/note_repo.dart';
import '../models/category.dart';
import '../models/personal_note.dart';
import '../providers/settings_provider.dart';
import '../services/voice_service.dart';
import '../theme/app_design.dart';
import '../widgets/audio_recorder_sheet.dart';
import '../widgets/formatted_note_content.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final NoteRepo _noteRepo = NoteRepo();
  final CategoryRepo _categoryRepo = CategoryRepo();
  List<PersonalNote> _notes = [];
  List<Category> _allCategories = [];
  int? _selectedFilterRootId;
  int? _selectedFilterSubId;
  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadNotes(showLoading: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadNotes({String? search, bool showLoading = false}) async {
    if (showLoading || !_hasLoadedOnce) {
      setState(() => _isLoading = true);
    }
    final results = await Future.wait([
      _noteRepo.getAllNotes(search: search),
      _categoryRepo.getAllCategories(),
    ]);
    if (!mounted) return;
    setState(() {
      _notes = results[0] as List<PersonalNote>;
      _allCategories = results[1] as List<Category>;
      _isLoading = false;
      _hasLoadedOnce = true;
    });
  }

  List<Category> get _rootCategories =>
      _allCategories.where((c) => c.parentId == null).toList();

  List<Category> _subcategoriesFor(int? parentId) {
    if (parentId == null) return const [];
    return _allCategories.where((c) => c.parentId == parentId).toList();
  }

  (int?, int?) _resolveRootAndSubForCategoryId(int? categoryId) {
    if (categoryId == null) return (null, null);
    final match = _allCategories.where((c) => c.id == categoryId).toList();
    if (match.isEmpty) return (null, null);
    final cat = match.first;
    if (cat.parentId == null) return (cat.id, null);
    // Walk up if nested deeper than 2 levels
    var current = cat;
    while (current.parentId != null) {
      final parentMatches =
          _allCategories.where((c) => c.id == current.parentId).toList();
      if (parentMatches.isEmpty) break;
      final parent = parentMatches.first;
      if (parent.parentId == null) {
        return (parent.id, cat.id);
      }
      current = parent;
    }
    return (current.id, cat.id);
  }

  void _showAddNoteDialog() {
    final textController = TextEditingController();
    int? chosenRootId = _selectedFilterRootId;
    int? chosenSubId = _selectedFilterSubId;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final roots = _rootCategories;
          final subs = _subcategoriesFor(chosenRootId);
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('New Study Note',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (roots.isNotEmpty) ...[
                    DropdownButtonFormField<int?>(
                      value: roots.any((r) => r.id == chosenRootId)
                          ? chosenRootId
                          : null,
                      isDense: true,
                      decoration: InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                            value: null, child: Text('None / General')),
                        ...roots.map((c) => DropdownMenuItem<int?>(
                              value: c.id,
                              child: Text(c.title,
                                  overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: (val) => setDlgState(() {
                        chosenRootId = val;
                        chosenSubId = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    if (subs.isNotEmpty) ...[
                      DropdownButtonFormField<int?>(
                        value: subs.any((s) => s.id == chosenSubId)
                            ? chosenSubId
                            : null,
                        isDense: true,
                        decoration: InputDecoration(
                          labelText: 'Subcategory',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                              value: null, child: Text('All / None')),
                          ...subs.map((s) => DropdownMenuItem<int?>(
                                value: s.id,
                                child: Text(s.title,
                                    overflow: TextOverflow.ellipsis),
                              )),
                        ],
                        onChanged: (val) =>
                            setDlgState(() => chosenSubId = val),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                  TextField(
                    controller: textController,
                    autofocus: true,
                    maxLines: 6,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: const InputDecoration(
                      hintText:
                          'Write note title on first line, then key points or formulas...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppDesign.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final text = textController.text.trim();
                  if (text.isNotEmpty) {
                    await _noteRepo.addNote(
                      noteText: text,
                      categoryId: chosenSubId ?? chosenRootId,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    _loadNotes(search: _searchController.text);
                  }
                },
                child: const Text('Save Note'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showReadNoteDialog(PersonalNote note, SettingsProvider settings) {
    bool isSpeaking = false;
    final catParts = [
      if ((note.categoryTitle ?? '').trim().isNotEmpty)
        note.categoryTitle!.trim(),
      if ((note.subcategoryTitle ?? '').trim().isNotEmpty)
        note.subcategoryTitle!.trim(),
    ];
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return Dialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 580, maxHeight: 740),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                    decoration: BoxDecoration(
                      color: AppDesign.primary.withOpacity(0.08),
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.menu_book_rounded,
                            color: AppDesign.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                note.pdfTitle ?? 'Study Note',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5),
                              ),
                              if (catParts.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                    catParts.join(' › '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppDesign.accentFor(
                                        Theme.of(ctx).brightness ==
                                            Brightness.dark,
                                      ),
                                    ),
                                  ),
                                ),
                              Text(
                                _formatDate(note.updatedAt),
                                style: TextStyle(
                                    fontSize: 9.5,
                                    color: AppDesign.subtitleColor(
                                      Theme.of(ctx).brightness ==
                                          Brightness.dark,
                                    )),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            isSpeaking
                                ? Icons.stop_circle
                                : Icons.volume_up_outlined,
                            color: isSpeaking ? Colors.red : Colors.teal,
                          ),
                          tooltip: isSpeaking ? 'Stop Reading' : 'Listen',
                          onPressed: () {
                            if (isSpeaking) {
                              VoiceService.instance.stop();
                              setDialogState(() => isSpeaking = false);
                            } else {
                              setDialogState(() => isSpeaking = true);
                              VoiceService.instance.speak(
                                note.noteText,
                                speechRate: settings.ttsSpeechRate,
                                preferredLocale: settings.ttsPreferredLocale,
                                preferredVoiceName:
                                    settings.ttsPreferredVoiceName,
                                onStatusChange: (s) {
                                  if (ctx.mounted && !s) {
                                    setDialogState(() => isSpeaking = false);
                                  }
                                },
                              );
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            VoiceService.instance.stop();
                            Navigator.pop(ctx);
                          },
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(18),
                      child: FormattedNoteContent(
                        data: note.noteText,
                        accentColor: AppDesign.primary,
                        fontSize: 12.5,
                        textColor: isDark
                            ? const Color(0xFFE2E8F0)
                            : const Color(0xFF1E293B),
                      ),
                    ),
                  ),
                  if (settings.canEdit)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Edit Note',
                                style: TextStyle(fontSize: 11.5)),
                            onPressed: () {
                              VoiceService.instance.stop();
                              Navigator.pop(ctx);
                              _showEditNoteDialog(note);
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    ).then((_) => VoiceService.instance.stop());
  }

  void _showEditNoteDialog(PersonalNote note) {
    final textController = TextEditingController(text: note.noteText);
    final resolved = _resolveRootAndSubForCategoryId(note.categoryId);
    int? chosenRootId = resolved.$1;
    int? chosenSubId = resolved.$2;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final roots = _rootCategories;
          final subs = _subcategoriesFor(chosenRootId);
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Edit Study Note',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (roots.isNotEmpty) ...[
                    DropdownButtonFormField<int?>(
                      value: roots.any((r) => r.id == chosenRootId)
                          ? chosenRootId
                          : null,
                      isDense: true,
                      decoration: InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                            value: null, child: Text('None / General')),
                        ...roots.map((c) => DropdownMenuItem<int?>(
                              value: c.id,
                              child: Text(c.title,
                                  overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: (val) => setDlgState(() {
                        chosenRootId = val;
                        chosenSubId = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    if (subs.isNotEmpty) ...[
                      DropdownButtonFormField<int?>(
                        value: subs.any((s) => s.id == chosenSubId)
                            ? chosenSubId
                            : null,
                        isDense: true,
                        decoration: InputDecoration(
                          labelText: 'Subcategory',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                              value: null, child: Text('All / None')),
                          ...subs.map((s) => DropdownMenuItem<int?>(
                                value: s.id,
                                child: Text(s.title,
                                    overflow: TextOverflow.ellipsis),
                              )),
                        ],
                        onChanged: (val) =>
                            setDlgState(() => chosenSubId = val),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                  TextField(
                    controller: textController,
                    maxLines: 6,
                    style: const TextStyle(fontSize: 12.5),
                    decoration:
                        const InputDecoration(border: OutlineInputBorder()),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppDesign.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (note.id != null &&
                      textController.text.trim().isNotEmpty) {
                    await _noteRepo.updateNote(
                      note.id!,
                      textController.text.trim(),
                      categoryId: chosenSubId ?? chosenRootId,
                      updateCategory: true,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    _loadNotes(search: _searchController.text);
                  }
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _deleteNote(int id) async {
    await _noteRepo.deleteNote(id);
    _loadNotes(search: _searchController.text);
  }

  String _formatDate(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roots = _rootCategories;
    final subs = _subcategoriesFor(_selectedFilterRootId);

    final filteredNotes = _notes.where((note) {
      if (_selectedFilterRootId == null) return true;
      final resolved = _resolveRootAndSubForCategoryId(note.categoryId);
      if (resolved.$1 != _selectedFilterRootId) return false;
      if (_selectedFilterSubId != null && resolved.$2 != _selectedFilterSubId) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Consolidated Study Notes'),
        actions: [
          IconButton(
            tooltip: 'Audio Recorder & Voice Memos',
            icon: const Icon(Icons.mic_rounded),
            onPressed: () => showAudioRecorderSheet(context),
          ),
        ],
      ),
      floatingActionButton: settings.canEdit
          ? FloatingActionButton.extended(
              backgroundColor: AppDesign.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.note_add_outlined, size: 18),
              label: const Text('Add Note',
                  style:
                      TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              onPressed: _showAddNoteDialog,
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              controller: _searchController,
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(
                hintText: 'Search notes, categories, topics...',
                hintStyle: const TextStyle(fontSize: 11.5),
                prefixIcon: const Icon(Icons.search, size: 19),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _loadNotes();
                        },
                      )
                    : null,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onChanged: (val) => _loadNotes(search: val),
            ),
          ),
          if (roots.isNotEmpty) ...[
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('All (${_notes.length})',
                          style: const TextStyle(fontSize: 10.5)),
                      selected: _selectedFilterRootId == null,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() {
                        _selectedFilterRootId = null;
                        _selectedFilterSubId = null;
                      }),
                    ),
                  ),
                  ...roots.map((cat) {
                    final isSel = _selectedFilterRootId == cat.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          cat.title,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isSel ? Colors.white : null,
                          ),
                        ),
                        selected: isSel,
                        selectedColor: AppDesign.primary,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() {
                          _selectedFilterRootId = isSel ? null : cat.id;
                          _selectedFilterSubId = null;
                        }),
                      ),
                    );
                  }),
                ],
              ),
            ),
            if (subs.isNotEmpty) ...[
              const SizedBox(height: 4),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('All Subcategories',
                            style: TextStyle(fontSize: 10)),
                        selected: _selectedFilterSubId == null,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) =>
                            setState(() => _selectedFilterSubId = null),
                      ),
                    ),
                    ...subs.map((sub) {
                      final isSel = _selectedFilterSubId == sub.id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            sub.title,
                            style: TextStyle(
                              fontSize: 10,
                              color: isSel ? Colors.white : null,
                            ),
                          ),
                          selected: isSel,
                          selectedColor: AppDesign.primaryLight,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() {
                            _selectedFilterSubId = isSel ? null : sub.id;
                          }),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
          ],
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredNotes.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.edit_note,
                                size: 54, color: Colors.grey[400]),
                            const SizedBox(height: 12),
                            const Text(
                              'No Notes Found',
                              style: TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Notes created here or inside PDFs will appear with their category.',
                              textAlign: TextAlign.center,
                              style:
                                  TextStyle(fontSize: 10.5, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: filteredNotes.length,
                        itemBuilder: (ctx, index) {
                          final note = filteredNotes[index];
                          final hasCategory =
                              (note.categoryTitle ?? '').trim().isNotEmpty;
                          final hasSub =
                              (note.subcategoryTitle ?? '').trim().isNotEmpty;
                          return Card(
                            elevation: 1.5,
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                  color: AppDesign.primary.withOpacity(0.15)),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _showReadNoteDialog(note, settings),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          note.pdfId != null
                                              ? Icons.picture_as_pdf
                                              : Icons.note_alt_outlined,
                                          size: 15,
                                          color: AppDesign.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            note.pdfTitle ?? 'Study Note',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (note.pdfId != null)
                                          Text(
                                            'Page ${note.pageNumber}',
                                            style: const TextStyle(
                                                fontSize: 9.5,
                                                color: Colors.grey),
                                          ),
                                      ],
                                    ),
                                    if (hasCategory || hasSub) ...[
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          if (hasCategory)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2.5),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? Colors.white10
                                                    : AppDesign.purpleBg,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                note.categoryTitle!,
                                                style: const TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppDesign.primary,
                                                ),
                                              ),
                                            ),
                                          if (hasSub)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2.5),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? Colors.white10
                                                    : AppDesign.blueBg,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                note.subcategoryTitle!,
                                                style: const TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppDesign.blueAccent,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                    const Divider(height: 14),
                                    FormattedNoteContent(
                                      data: note.noteText,
                                      accentColor: AppDesign.primary,
                                      fontSize: 11.8,
                                      selectable: false,
                                      maxBlocks: 6,
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _formatDate(note.updatedAt),
                                          style: const TextStyle(
                                              fontSize: 9.5,
                                              color: Colors.grey),
                                        ),
                                        Row(
                                          children: [
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6),
                                              ),
                                              icon: const Icon(
                                                  Icons
                                                      .chrome_reader_mode_outlined,
                                                  size: 14),
                                              label: const Text('Read',
                                                  style: TextStyle(
                                                      fontSize: 10.5)),
                                              onPressed: () =>
                                                  _showReadNoteDialog(
                                                      note, settings),
                                            ),
                                            if (settings.canEdit)
                                              IconButton(
                                                icon: const Icon(Icons.edit,
                                                    size: 17,
                                                    color: Colors.blue),
                                                onPressed: () =>
                                                    _showEditNoteDialog(note),
                                                constraints:
                                                    const BoxConstraints(),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8),
                                              ),
                                            if (settings.canDelete)
                                              IconButton(
                                                icon: const Icon(
                                                    Icons.delete_outline,
                                                    size: 17,
                                                    color: Colors.red),
                                                onPressed: () =>
                                                    _deleteNote(note.id!),
                                                constraints:
                                                    const BoxConstraints(),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
