import '../../../../core/utils/condo_time.dart';

/// A category option returned by `GET /complaints/categories`.
///
/// Labels are provided by the backend in English and displayed verbatim; the
/// stable [code] is what complaints submit as `category_code`.
class ComplaintCategoryOption {
  const ComplaintCategoryOption({
    required this.code,
    required this.label,
    this.id,
    this.sortOrder,
    this.isActive = true,
  });

  factory ComplaintCategoryOption.fromJson(Map<String, dynamic> json) {
    return ComplaintCategoryOption(
      id: _asInt(json['id']),
      code: (json['code'] ?? '').toString().trim(),
      label: (json['label'] ?? '').toString(),
      sortOrder: _asInt(json['sort_order']),
      isActive: json['is_active'] != false,
    );
  }

  final int? id;
  final String code;
  final String label;
  final int? sortOrder;
  final bool isActive;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'code': code,
    'label': label,
    'sort_order': sortOrder,
  };
}

enum ComplaintStatus {
  submitted,
  inReview,
  actionTaken,
  resolved,
  withdrawn;

  static ComplaintStatus fromApi(Object? value) {
    final normalized = (value ?? '').toString().trim().toLowerCase().replaceAll(
      RegExp(r'[\s-]+'),
      '_',
    );
    return switch (normalized) {
      'submitted' => ComplaintStatus.submitted,
      'in_review' || 'inreview' => ComplaintStatus.inReview,
      'action_taken' || 'actiontaken' => ComplaintStatus.actionTaken,
      'resolved' => ComplaintStatus.resolved,
      'withdrawn' => ComplaintStatus.withdrawn,
      _ => ComplaintStatus.submitted,
    };
  }

  static ComplaintStatus? fromNullableApi(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    if (text.isEmpty) return null;
    return ComplaintStatus.fromApi(text);
  }

  String get apiValue {
    switch (this) {
      case ComplaintStatus.submitted:
        return 'submitted';
      case ComplaintStatus.inReview:
        return 'in_review';
      case ComplaintStatus.actionTaken:
        return 'action_taken';
      case ComplaintStatus.resolved:
        return 'resolved';
      case ComplaintStatus.withdrawn:
        return 'withdrawn';
    }
  }
}

extension ComplaintStatusLabel on ComplaintStatus {
  String get label {
    switch (this) {
      case ComplaintStatus.submitted:
        return 'Submitted';
      case ComplaintStatus.inReview:
        return 'In review';
      case ComplaintStatus.actionTaken:
        return 'Action taken';
      case ComplaintStatus.resolved:
        return 'Resolved';
      case ComplaintStatus.withdrawn:
        return 'Withdrawn';
    }
  }

  /// Open statuses are the ones a resident can still converse on.
  bool get isOpen =>
      this == ComplaintStatus.submitted ||
      this == ComplaintStatus.inReview ||
      this == ComplaintStatus.actionTaken;

  bool get isClosed => !isOpen;
}

class ComplaintComment {
  const ComplaintComment({
    required this.id,
    required this.complaintId,
    required this.authorId,
    required this.authorName,
    required this.authorRole,
    required this.message,
    required this.createdAt,
  });

  final int id;
  final int complaintId;
  final int authorId;
  final String authorName;
  final String authorRole;
  final String message;
  final String createdAt;

  String get createdAtDisplay => _displayTimestamp(createdAt);

  factory ComplaintComment.fromJson(Map<String, dynamic> json) {
    return ComplaintComment(
      id: _asInt(json['id']) ?? 0,
      complaintId: _asInt(json['complaint_id']) ?? 0,
      authorId: _asInt(json['author_id']) ?? 0,
      authorName: (json['author_name'] ?? '').toString(),
      authorRole: (json['author_role'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'complaint_id': complaintId,
    'author_id': authorId,
    'author_name': authorName,
    'author_role': authorRole,
    'message': message,
    'created_at': createdAt,
  };
}

class ComplaintStatusHistory {
  const ComplaintStatusHistory({
    required this.id,
    required this.complaintId,
    required this.newStatus,
    required this.changedBy,
    required this.createdAt,
    this.previousStatus,
    this.note,
  });

  final int id;
  final int complaintId;
  final ComplaintStatus? previousStatus;
  final ComplaintStatus newStatus;
  final String changedBy;
  final String? note;
  final String createdAt;

  String get createdAtDisplay => _displayTimestamp(createdAt);

  factory ComplaintStatusHistory.fromJson(Map<String, dynamic> json) {
    final rawNote = json['note'];
    final noteText = rawNote?.toString().trim() ?? '';
    return ComplaintStatusHistory(
      id: _asInt(json['id']) ?? 0,
      complaintId: _asInt(json['complaint_id']) ?? 0,
      previousStatus: ComplaintStatus.fromNullableApi(json['previous_status']),
      newStatus: ComplaintStatus.fromApi(json['new_status']),
      changedBy: (json['changed_by'] ?? '').toString(),
      note: noteText.isEmpty ? null : noteText,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'complaint_id': complaintId,
    'previous_status': previousStatus?.apiValue,
    'new_status': newStatus.apiValue,
    'changed_by': changedBy,
    'note': note,
    'created_at': createdAt,
  };
}

/// A resident-raised complaint as returned by the complaints API.
///
/// List responses return a lean object; detail, create and withdraw responses
/// include the full record with [comments] and [statusHistory]. All fields are
/// optional beyond the identity/subject/status set so the same model safely
/// represents both shapes.
class Complaint {
  const Complaint({
    required this.id,
    required this.reference,
    required this.categoryCode,
    required this.subject,
    required this.status,
    required this.updatedAt,
    this.categoryLabel = '',
    this.description = '',
    this.location = '',
    this.createdAt = '',
    this.canWithdraw = false,
    this.assignedTo,
    this.resolution,
    this.comments = const <ComplaintComment>[],
    this.statusHistory = const <ComplaintStatusHistory>[],
  });

  final int id;
  final String reference;
  final String categoryCode;
  final String categoryLabel;
  final String subject;
  final String description;
  final String location;
  final ComplaintStatus status;
  final String? assignedTo;
  final String? resolution;
  final String createdAt;
  final String updatedAt;
  final bool canWithdraw;
  final List<ComplaintComment> comments;
  final List<ComplaintStatusHistory> statusHistory;

  bool get isOpen => status.isOpen;

  bool get isClosed => status.isClosed;

  bool get canComment => status.isOpen;

  String get createdAtDisplay => _displayTimestamp(createdAt);

  String get updatedAtDisplay => _displayTimestamp(updatedAt);

  factory Complaint.fromJson(Map<String, dynamic> json) {
    var map = json;
    if (map['id'] == null && map['data'] is Map) {
      map = Map<String, dynamic>.from(map['data'] as Map);
    }

    final categoryJson = map['category'];
    final categoryMap = categoryJson is Map
        ? Map<String, dynamic>.from(categoryJson)
        : null;
    final categoryCode =
        (categoryMap?['code'] ??
                map['category_code'] ??
                (categoryJson is String ? categoryJson : null) ??
                '')
            .toString()
            .trim();
    final categoryLabel =
        (map['category_label'] ??
                categoryMap?['label'] ??
                categoryMap?['name'] ??
                '')
            .toString();

    final rawAssigned = map['assigned_to'];
    String? assignedTo;
    if (rawAssigned is String) {
      assignedTo = rawAssigned.trim().isEmpty ? null : rawAssigned.trim();
    } else if (rawAssigned is Map) {
      final name =
          rawAssigned['name'] ??
          rawAssigned['display_name'] ??
          rawAssigned['label'];
      final text = name?.toString().trim() ?? '';
      assignedTo = text.isEmpty ? null : text;
    } else if (rawAssigned != null) {
      final text = rawAssigned.toString().trim();
      assignedTo = text.isEmpty ? null : text;
    }

    final rawResolution = map['resolution'];
    final resolutionText = rawResolution?.toString().trim() ?? '';

    final status = ComplaintStatus.fromApi(map['status']);

    final commentsJson = map['comments'];
    final comments = commentsJson is List
        ? commentsJson
              .whereType<Map>()
              .map(
                (item) =>
                    ComplaintComment.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList(growable: false)
        : const <ComplaintComment>[];

    final historyJson = map['status_history'];
    final statusHistory = historyJson is List
        ? historyJson
              .whereType<Map>()
              .map(
                (item) => ComplaintStatusHistory.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList(growable: false)
        : const <ComplaintStatusHistory>[];

    return Complaint(
      id: _asInt(map['id']) ?? 0,
      reference: (map['reference'] ?? '').toString(),
      categoryCode: categoryCode,
      categoryLabel: categoryLabel,
      subject: (map['subject'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      location: (map['location'] ?? '').toString(),
      status: status,
      assignedTo: assignedTo,
      resolution: resolutionText.isEmpty ? null : resolutionText,
      createdAt: (map['created_at'] ?? '').toString(),
      updatedAt: (map['updated_at'] ?? '').toString(),
      canWithdraw:
          _asBool(map['can_withdraw']) ?? status == ComplaintStatus.submitted,
      comments: comments,
      statusHistory: statusHistory,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'reference': reference,
    'category_code': categoryCode,
    'category_label': categoryLabel,
    'subject': subject,
    'description': description,
    'location': location,
    'status': status.apiValue,
    'assigned_to': assignedTo,
    'resolution': resolution,
    'created_at': createdAt,
    'updated_at': updatedAt,
    'can_withdraw': canWithdraw,
    'comments': comments.map((comment) => comment.toJson()).toList(),
    'status_history': statusHistory.map((entry) => entry.toJson()).toList(),
  };

  Complaint copyWith({
    int? id,
    String? reference,
    String? categoryCode,
    String? categoryLabel,
    String? subject,
    String? description,
    String? location,
    ComplaintStatus? status,
    String? assignedTo,
    String? resolution,
    String? createdAt,
    String? updatedAt,
    bool? canWithdraw,
    List<ComplaintComment>? comments,
    List<ComplaintStatusHistory>? statusHistory,
  }) {
    return Complaint(
      id: id ?? this.id,
      reference: reference ?? this.reference,
      categoryCode: categoryCode ?? this.categoryCode,
      categoryLabel: categoryLabel ?? this.categoryLabel,
      subject: subject ?? this.subject,
      description: description ?? this.description,
      location: location ?? this.location,
      status: status ?? this.status,
      assignedTo: assignedTo ?? this.assignedTo,
      resolution: resolution ?? this.resolution,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      canWithdraw: canWithdraw ?? this.canWithdraw,
      comments: comments ?? this.comments,
      statusHistory: statusHistory ?? this.statusHistory,
    );
  }
}

class ComplaintSummary {
  const ComplaintSummary({this.openCount = 0, this.closedCount = 0});

  final int openCount;
  final int closedCount;

  static const ComplaintSummary empty = ComplaintSummary();

  factory ComplaintSummary.fromJson(Object? json) {
    var map = json is Map
        ? Map<String, dynamic>.from(json)
        : <String, dynamic>{};
    while (map['data'] is Map || map['summary'] is Map) {
      final key = map['data'] is Map ? 'data' : 'summary';
      final nested = Map<String, dynamic>.from(map[key] as Map);
      map.remove(key);
      map.addAll(nested);
    }
    return ComplaintSummary(
      openCount: _asInt(map['open_count']) ?? 0,
      closedCount: _asInt(map['closed_count']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'open_count': openCount,
    'closed_count': closedCount,
  };
}

class ComplaintPageResult {
  const ComplaintPageResult({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
    required this.summary,
    this.hasMoreOverride,
  });

  final List<Complaint> items;
  final int page;
  final int limit;
  final int total;
  final ComplaintSummary summary;
  final bool? hasMoreOverride;

  bool get hasMore => hasMoreOverride ?? page * limit < total;

  static const ComplaintPageResult empty = ComplaintPageResult(
    items: <Complaint>[],
    page: 1,
    limit: 20,
    total: 0,
    summary: ComplaintSummary.empty,
    hasMoreOverride: false,
  );

  factory ComplaintPageResult.fromJson(
    Object? json, {
    int fallbackPage = 1,
    int fallbackLimit = 20,
  }) {
    if (json is List) {
      final items = json
          .whereType<Map>()
          .map((item) => Complaint.fromJson(Map<String, dynamic>.from(item)))
          .toList(growable: false);
      return ComplaintPageResult(
        items: items,
        page: fallbackPage,
        limit: fallbackLimit,
        total: (fallbackPage - 1) * fallbackLimit + items.length,
        summary: ComplaintSummary(
          openCount: items.where((item) => item.isOpen).length,
          closedCount: items.where((item) => item.status.isClosed).length,
        ),
      );
    }

    var map = json is Map
        ? Map<String, dynamic>.from(json)
        : <String, dynamic>{};
    while (map['data'] is Map &&
        map['items'] == null &&
        map['complaints'] == null) {
      final nested = Map<String, dynamic>.from(map['data'] as Map);
      map.remove('data');
      map.addAll(nested);
    }

    final rawItems = map['items'] ?? map['complaints'] ?? map['data'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (item) => Complaint.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList(growable: false)
        : const <Complaint>[];
    final page = _asInt(map['page']) ?? fallbackPage;
    final limit = _asInt(map['limit']) ?? fallbackLimit;
    final total = _asInt(map['total']) ?? ((page - 1) * limit + items.length);
    final summaryRaw = map['summary'];
    final summary = summaryRaw is Map
        ? ComplaintSummary.fromJson(Map<String, dynamic>.from(summaryRaw))
        : ComplaintSummary(
            openCount: items.where((item) => item.isOpen).length,
            closedCount: items.where((item) => item.status.isClosed).length,
          );
    final explicitHasMore = _asBool(map['has_more']);
    return ComplaintPageResult(
      items: items,
      page: page,
      limit: limit,
      total: total,
      summary: summary,
      hasMoreOverride: explicitHasMore,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'items': items.map((item) => item.toJson()).toList(),
    'page': page,
    'limit': limit,
    'total': total,
    'has_more': hasMore,
    'summary': summary.toJson(),
  };
}

/// Response from `POST /complaints/{id}/comments`.
class ComplaintCommentResult {
  const ComplaintCommentResult({
    required this.comment,
    required this.complaintUpdatedAt,
  });

  final ComplaintComment comment;
  final String complaintUpdatedAt;

  factory ComplaintCommentResult.fromJson(Object? json) {
    var map = json is Map
        ? Map<String, dynamic>.from(json)
        : <String, dynamic>{};
    if (map['comment'] == null && map['data'] is Map) {
      map = Map<String, dynamic>.from(map['data'] as Map);
    }
    final commentJson = map['comment'];
    if (commentJson is! Map) {
      throw const FormatException('Complaints API response has no comment.');
    }
    final comment = ComplaintComment.fromJson(
      Map<String, dynamic>.from(commentJson),
    );
    final updatedAt = (map['complaint_updated_at'] ?? comment.createdAt)
        .toString();
    return ComplaintCommentResult(
      comment: comment,
      complaintUpdatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'comment': comment.toJson(),
    'complaint_updated_at': complaintUpdatedAt,
  };
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

bool? _asBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = value?.toString().trim().toLowerCase();
  if (text == 'true' || text == '1') return true;
  if (text == 'false' || text == '0') return false;
  return null;
}

String _displayTimestamp(String value) {
  final text = value.trim();
  if (text.isEmpty) return '';
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return text;
  return formatCondoTime(parsed);
}
