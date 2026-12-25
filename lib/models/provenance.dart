import 'package:material_ui/material_ui.dart';
import '../theme/bayt_theme.dart';

/// Five-tier source transparency classification required across research outputs.
enum SourceTier {
  primary('A. Primary Source', Color(0xFF1E6F50)),
  classical('B. Classical Scholarly', Color(0xFF2A5F7E)),
  modernAcademic('C. Modern Academic', Color(0xFF4C5E8C)),
  historicalReport('D. Historical Report', Color(0xFF8C6B32)),
  disputedReport('E. Disputed / Weak Report', Color(0xFF9E4738));

  final String label;
  final Color color;
  const SourceTier(this.label, this.color);

  static SourceTier fromString(String? s) {
    switch ((s ?? '').toLowerCase()) {
      case 'primary':
        return SourceTier.primary;
      case 'classical':
        return SourceTier.classical;
      case 'modern_academic':
      case 'academic':
        return SourceTier.modernAcademic;
      case 'disputed':
      case 'weak':
        return SourceTier.disputedReport;
      default:
        return SourceTier.historicalReport;
    }
  }
}

enum ContentStatus {
  verified,
  reviewed,
  pending,
  disputed,
  unavailable,
  corrected;

  static ContentStatus fromString(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'verified':
        return ContentStatus.verified;
      case 'reviewed':
        return ContentStatus.reviewed;
      case 'pending':
      case 'pending verification':
        return ContentStatus.pending;
      case 'disputed':
        return ContentStatus.disputed;
      case 'corrected':
        return ContentStatus.corrected;
      case 'unavailable':
      default:
        return ContentStatus.unavailable;
    }
  }

  String get label {
    switch (this) {
      case ContentStatus.verified:
        return 'Verified';
      case ContentStatus.reviewed:
        return 'Reviewed';
      case ContentStatus.pending:
        return 'Pending verification';
      case ContentStatus.disputed:
        return 'Disputed';
      case ContentStatus.unavailable:
        return 'Unavailable';
      case ContentStatus.corrected:
        return 'Corrected';
    }
  }

  String get description {
    switch (this) {
      case ContentStatus.verified:
        return 'Checked against an identified authoritative source.';
      case ContentStatus.reviewed:
        return 'Reviewed against documented references by an editorial check.';
      case ContentStatus.pending:
        return 'Awaiting qualified human specialist review.';
      case ContentStatus.disputed:
        return 'Scholarly or textual disagreement exists.';
      case ContentStatus.unavailable:
        return 'Verified licensed source material is not available yet.';
      case ContentStatus.corrected:
        return 'A previous version has been corrected and logged.';
    }
  }

  Color get color {
    switch (this) {
      case ContentStatus.verified:
        return BaytColors.verified;
      case ContentStatus.reviewed:
        return BaytColors.reviewed;
      case ContentStatus.pending:
        return BaytColors.pending;
      case ContentStatus.disputed:
        return BaytColors.disputed;
      case ContentStatus.unavailable:
        return BaytColors.unavailable;
      case ContentStatus.corrected:
        return BaytColors.corrected;
    }
  }

  IconData get icon {
    switch (this) {
      case ContentStatus.verified:
        return Icons.verified_rounded;
      case ContentStatus.reviewed:
        return Icons.fact_check_rounded;
      case ContentStatus.pending:
        return Icons.hourglass_top_rounded;
      case ContentStatus.disputed:
        return Icons.balance_rounded;
      case ContentStatus.unavailable:
        return Icons.info_outline_rounded;
      case ContentStatus.corrected:
        return Icons.published_with_changes_rounded;
    }
  }
}

class CorrectionReport {
  final int? id;
  final String contentType;
  final String reference;
  final String issueDescription;
  final String suggestedSource;
  final String status; // pending, reviewed, approved, rejected
  final String createdAt;

  CorrectionReport({
    this.id,
    required this.contentType,
    required this.reference,
    required this.issueDescription,
    required this.suggestedSource,
    this.status = 'pending',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'content_type': contentType,
        'reference': reference,
        'issue_description': issueDescription,
        'suggested_source': suggestedSource,
        'status': status,
        'created_at': createdAt,
      };

  factory CorrectionReport.fromMap(Map<String, dynamic> m) => CorrectionReport(
        id: m['id'] as int?,
        contentType: m['content_type'] as String? ?? '',
        reference: m['reference'] as String? ?? '',
        issueDescription: m['issue_description'] as String? ?? '',
        suggestedSource: m['suggested_source'] as String? ?? '',
        status: m['status'] as String? ?? 'pending',
        createdAt: m['created_at'] as String? ?? '',
      );
}

class AuditEntry {
  final int? id;
  final String actor;
  final String action;
  final String targetRef;
  final String details;
  final String timestamp;

  AuditEntry({
    this.id,
    required this.actor,
    required this.action,
    required this.targetRef,
    required this.details,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'actor': actor,
        'action': action,
        'target_ref': targetRef,
        'details': details,
        'timestamp': timestamp,
      };

  factory AuditEntry.fromMap(Map<String, dynamic> m) => AuditEntry(
        id: m['id'] as int?,
        actor: m['actor'] as String? ?? '',
        action: m['action'] as String? ?? '',
        targetRef: m['target_ref'] as String? ?? '',
        details: m['details'] as String? ?? '',
        timestamp: m['timestamp'] as String? ?? '',
      );
}
