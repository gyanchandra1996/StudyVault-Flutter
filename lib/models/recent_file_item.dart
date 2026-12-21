class RecentFileItem {
  final String path;
  final String title;
  final String
      fileType; // 'pdf', 'ebook', 'docx', 'pptx', 'xlsx', 'md', 'txt', etc.
  final int lastPage;
  final int totalPages;
  final double scrollOffset;
  final double progressPercent; // 0..100
  final String lastPositionLabel;
  final int openedAt;
  final bool removedFromRecent;
  final String sourceType; // 'pdf_repo', 'ebook_repo', 'file'
  final int? sourceId;
  final String coverPath;

  const RecentFileItem({
    required this.path,
    required this.title,
    required this.fileType,
    this.lastPage = 1,
    this.totalPages = 1,
    this.scrollOffset = 0.0,
    this.progressPercent = 0.0,
    this.lastPositionLabel = '',
    required this.openedAt,
    this.removedFromRecent = false,
    this.sourceType = 'file',
    this.sourceId,
    this.coverPath = '',
  });

  RecentFileItem copyWith({
    String? path,
    String? title,
    String? fileType,
    int? lastPage,
    int? totalPages,
    double? scrollOffset,
    double? progressPercent,
    String? lastPositionLabel,
    int? openedAt,
    bool? removedFromRecent,
    String? sourceType,
    int? sourceId,
    String? coverPath,
  }) {
    return RecentFileItem(
      path: path ?? this.path,
      title: title ?? this.title,
      fileType: fileType ?? this.fileType,
      lastPage: lastPage ?? this.lastPage,
      totalPages: totalPages ?? this.totalPages,
      scrollOffset: scrollOffset ?? this.scrollOffset,
      progressPercent: progressPercent ?? this.progressPercent,
      lastPositionLabel: lastPositionLabel ?? this.lastPositionLabel,
      openedAt: openedAt ?? this.openedAt,
      removedFromRecent: removedFromRecent ?? this.removedFromRecent,
      sourceType: sourceType ?? this.sourceType,
      sourceId: sourceId ?? this.sourceId,
      coverPath: coverPath ?? this.coverPath,
    );
  }

  Map<String, dynamic> toMap() => {
        'path': path,
        'title': title,
        'file_type': fileType,
        'last_page': lastPage,
        'total_pages': totalPages,
        'scroll_offset': scrollOffset,
        'progress_percent': progressPercent,
        'last_position_label': lastPositionLabel,
        'opened_at': openedAt,
        'removed_from_recent': removedFromRecent ? 1 : 0,
        'source_type': sourceType,
        'source_id': sourceId,
      };

  factory RecentFileItem.fromMap(Map<String, dynamic> map) {
    return RecentFileItem(
      path: map['path']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Document',
      fileType: map['file_type']?.toString() ?? 'file',
      lastPage: (map['last_page'] as num?)?.toInt() ?? 1,
      totalPages: (map['total_pages'] as num?)?.toInt() ?? 1,
      scrollOffset: (map['scroll_offset'] as num?)?.toDouble() ?? 0.0,
      progressPercent: ((map['progress_percent'] as num?)?.toDouble() ?? 0.0)
          .clamp(0.0, 100.0),
      lastPositionLabel: map['last_position_label']?.toString() ?? '',
      openedAt: (map['opened_at'] as num?)?.toInt() ?? 0,
      removedFromRecent: (map['removed_from_recent'] as int? ?? 0) == 1,
      sourceType: map['source_type']?.toString() ?? 'file',
      sourceId: map['source_id'] as int?,
    );
  }
}
