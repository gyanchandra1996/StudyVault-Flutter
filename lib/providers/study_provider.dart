import 'package:flutter/material.dart';
import '../models/exam.dart';
import '../models/category.dart';
import '../models/pdf_document.dart';
import '../database/exam_repo.dart';
import '../database/category_repo.dart';
import '../database/pdf_repo.dart';

class StudyProvider extends ChangeNotifier {
  final ExamRepo _examRepo = ExamRepo();
  final CategoryRepo _categoryRepo = CategoryRepo();
  final PdfRepo _pdfRepo = PdfRepo();

  List<Exam> _exams = [];
  Exam? _selectedExam;
  List<Category> _categories = [];
  Map<int, int> _categoryPdfCounts = {};
  Map<int, CategoryStats> _categoryStats = {};
  List<PdfDocument> _recentPdfs = [];
  bool _isLoading = false;
  Future<void>? _inFlightLoad;
  int _dataVersion = 0;
  final ValueNotifier<int> eduSpaceTabNotifier = ValueNotifier<int>(0);

  void requestEduSpaceTab(int tabIndex) {
    eduSpaceTabNotifier.value = tabIndex;
  }

  List<Exam> get exams => _exams;
  Exam? get selectedExam => _selectedExam;
  List<Category> get categories => _categories;
  Category? get selectedCategory => _categories.isNotEmpty ? _categories.first : null;
  Map<int, int> get categoryPdfCounts => _categoryPdfCounts;
  Map<int, CategoryStats> get categoryStats => _categoryStats;
  CategoryStats statsFor(int? categoryId) =>
      categoryId != null ? (_categoryStats[categoryId] ?? const CategoryStats()) : const CategoryStats();
  List<PdfDocument> get recentPdfs => _recentPdfs;
  bool get isLoading => _isLoading;
  int get dataVersion => _dataVersion;

  void notifyDataChanged() {
    _dataVersion++;
    notifyListeners();
  }

  Future<void> resetAndReloadForProfile() async {
    _inFlightLoad = null;
    _exams = [];
    _selectedExam = null;
    _categories = [];
    _categoryPdfCounts = {};
    _categoryStats = {};
    _recentPdfs = [];
    _isLoading = true;
    _dataVersion++;
    notifyListeners();
    await loadInitialData(force: true);
  }

  Future<void> loadInitialData({bool force = false}) {
    if (_inFlightLoad != null && !force) return _inFlightLoad!;
    final future = _performLoadInitialData(force: force);
    _inFlightLoad = future.whenComplete(() => _inFlightLoad = null);
    return _inFlightLoad!;
  }

  Future<void> _performLoadInitialData({bool force = false}) async {
    if (!force && _exams.isNotEmpty && _categories.isNotEmpty) {
      _recentPdfs = await _pdfRepo.getRecentPdfs();
      _categoryStats = await _categoryRepo.getAllCategoryStats();
      _categoryPdfCounts = _categoryStats.map((k, v) => MapEntry(k, v.pdfCount));
      notifyListeners();
      return;
    }

    if (_categories.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }

    _exams = await _examRepo.getAllExams();
    if (_exams.isEmpty) {
      final defaultExamId = await _examRepo.insertExam(Exam(
        title: 'General Competition & Govt Exams',
        description: 'DSSSB, SSC, EMRS, Railway & State Exams',
        color: '#6366F1',
        icon: 'school',
      ));
      final defaultExam = await _examRepo.getExamById(defaultExamId);
      if (defaultExam != null) {
        _exams = [defaultExam];
        _selectedExam = defaultExam;
      }
    } else if (_selectedExam == null) {
      _selectedExam = _exams.first;
    }

    await _categoryRepo.seedDefaultHierarchicalCategories(_selectedExam?.id);
    await loadCategoriesForSelectedExam();

    _recentPdfs = await _pdfRepo.getRecentPdfs();

    _isLoading = false;
    _dataVersion++;
    notifyListeners();
  }

  void selectExam(Exam? exam) async {
    _selectedExam = exam;
    await loadCategoriesForSelectedExam();
  }

  Future<void> loadCategoriesForSelectedExam() async {
    _categories = await _categoryRepo.getCategoriesByExam(_selectedExam?.id);
    _categoryStats = await _categoryRepo.getAllCategoryStats();
    _categoryPdfCounts = _categoryStats.map((k, v) => MapEntry(k, v.pdfCount));
    _dataVersion++;
    notifyListeners();
  }

  Future<void> addExam(Exam exam) async {
    final id = await _examRepo.insertExam(exam);
    final created = Exam(
      id: id,
      title: exam.title,
      description: exam.description,
      color: exam.color,
      icon: exam.icon,
      createdAt: exam.createdAt,
    );
    _exams.add(created);
    if (_selectedExam == null) {
      _selectedExam = created;
      await loadCategoriesForSelectedExam();
    }
    notifyListeners();
  }

  Future<void> deleteExam(int examId) async {
    await _examRepo.deleteExam(examId);
    _exams.removeWhere((e) => e.id == examId);
    if (_selectedExam?.id == examId) {
      _selectedExam = _exams.isNotEmpty ? _exams.first : null;
      await loadCategoriesForSelectedExam();
    }
    notifyListeners();
  }

  Future<void> addCategory(Category category) async {
    await _categoryRepo.insertCategory(category);
    await loadCategoriesForSelectedExam();
  }

  Future<void> updateCategory(Category category) async {
    await _categoryRepo.updateCategory(category);
    await loadCategoriesForSelectedExam();
  }

  Future<void> deleteCategory(int catId) async {
    await _categoryRepo.deleteCategory(catId);
    await loadCategoriesForSelectedExam();
  }

  Future<void> refreshRecentPdfs() async {
    _recentPdfs = await _pdfRepo.getRecentPdfs();
    _categoryStats = await _categoryRepo.getAllCategoryStats();
    _categoryPdfCounts = _categoryStats.map((k, v) => MapEntry(k, v.pdfCount));
    _dataVersion++;
    notifyListeners();
  }
}
