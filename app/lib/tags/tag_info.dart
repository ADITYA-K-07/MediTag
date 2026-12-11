// One of the citizen's tags (tags/{tagId}, where ownerUid == me). Written only by the server.
class TagInfo {
  const TagInfo({required this.id, required this.label, this.kind = 'nfc', required this.status, this.createdAt, this.writtenAt, this.revokedAt});

  final String id;
  final String label;

  /// "nfc" or "qr". Tags made before QR codes existed have no kind: they're NFC.
  final String kind;

  /// "pending", "active" or "revoked".
  final String status;
  final DateTime? createdAt;
  final DateTime? writtenAt;
  final DateTime? revokedAt;

  bool get isQr => kind == 'qr';
  bool get isActive => status == 'active';
  bool get isRevoked => status == 'revoked';

  /// [toDate] turns a Firestore Timestamp into a DateTime (kept out of this pure model).
  factory TagInfo.fromMap(String id, Map<String, dynamic> m, DateTime? Function(Object?) toDate) => TagInfo(
        id: id,
        label: m['label'] as String? ?? 'Tag',
        kind: m['kind'] as String? ?? 'nfc',
        status: m['status'] as String? ?? 'pending',
        createdAt: toDate(m['createdAt']),
        writtenAt: toDate(m['writtenAt']),
        revokedAt: toDate(m['revokedAt']),
      );

  /// "Written 3 Dec 2026", "Made 3 Dec 2026", "Revoked …" or "Not written yet".
  String get when {
    String fmt(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
    if (isRevoked && revokedAt != null) return 'Revoked ${fmt(revokedAt!.toLocal())}';
    if (writtenAt != null) return 'Written ${fmt(writtenAt!.toLocal())}';
    if (isQr && createdAt != null) return 'Made ${fmt(createdAt!.toLocal())}';
    if (status == 'pending') return 'Not written yet';
    return createdAt == null ? '' : 'Made ${fmt(createdAt!.toLocal())}';
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Newest first.
List<TagInfo> sortTags(List<TagInfo> tags) =>
    [...tags]..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
