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
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id'] ?? ''}'),
      code: (json['code'] ?? '').toString().trim(),
      label: (json['label'] ?? '').toString(),
      sortOrder: json['sort_order'] is int
          ? json['sort_order'] as int
          : int.tryParse('${json['sort_order'] ?? ''}'),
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

enum ComplaintStatus { submitted, inReview, actionTaken, resolved, withdrawn }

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
}

enum ComplaintPriority { low, medium, high }

extension ComplaintPriorityLabel on ComplaintPriority {
  String get label {
    switch (this) {
      case ComplaintPriority.low:
        return 'Low';
      case ComplaintPriority.medium:
        return 'Medium';
      case ComplaintPriority.high:
        return 'High';
    }
  }
}

class ComplaintComment {
  const ComplaintComment({
    required this.author,
    required this.authorRole,
    required this.message,
    required this.postedOn,
  });

  final String author;
  final String authorRole;
  final String message;
  final String postedOn;
}

/// A complaint is a resident raised grievance. It is tracked separately from
/// community rule violations, which are issued by management.
class Complaint {
  const Complaint({
    required this.id,
    required this.reference,
    required this.categoryCode,
    required this.subject,
    required this.description,
    required this.location,
    required this.priority,
    required this.status,
    required this.createdOn,
    required this.updatedOn,
    required this.comments,
    this.categoryLabel,
    this.isAnonymous = false,
    this.assignedTo,
    this.resolution,
  });

  final String id;
  final String reference;
  final String categoryCode;
  final String? categoryLabel;
  final String subject;
  final String description;
  final String location;
  final ComplaintPriority priority;
  final ComplaintStatus status;
  final String createdOn;
  final String updatedOn;
  final List<ComplaintComment> comments;
  final bool isAnonymous;
  final String? assignedTo;
  final String? resolution;

  bool get isOpen =>
      status != ComplaintStatus.resolved && status != ComplaintStatus.withdrawn;

  bool get canWithdraw => status == ComplaintStatus.submitted;

  Complaint copyWith({
    ComplaintStatus? status,
    String? updatedOn,
    String? categoryLabel,
    List<ComplaintComment>? comments,
    String? resolution,
  }) {
    return Complaint(
      id: id,
      reference: reference,
      categoryCode: categoryCode,
      categoryLabel: categoryLabel ?? this.categoryLabel,
      subject: subject,
      description: description,
      location: location,
      priority: priority,
      status: status ?? this.status,
      createdOn: createdOn,
      updatedOn: updatedOn ?? this.updatedOn,
      comments: comments ?? this.comments,
      isAnonymous: isAnonymous,
      assignedTo: assignedTo,
      resolution: resolution ?? this.resolution,
    );
  }
}
