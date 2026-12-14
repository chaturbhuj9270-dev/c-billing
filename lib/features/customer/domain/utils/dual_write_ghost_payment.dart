/// Pure helpers for identifying dual-write ghost RECEIVED rows.
///
/// A ghost is the full cloud payment that duplicated already-split local
/// per-bill credits. Never match on amount+time alone.
bool looksLikeDualWriteGhostPayment({
  required String? description,
  required String? referenceId,
}) {
  // Bill-linked allocate rows are never ghosts.
  if (referenceId != null && referenceId.trim().isNotEmpty) return false;

  final d = (description ?? '').trim();
  if (d.isEmpty) return true;

  final lower = d.toLowerCase();
  // Generic receive-payment defaults used when a single full RECEIVED was
  // dual-written alongside offline allocateToBills splits.
  if (lower == 'payment received') return true;
  if (lower.startsWith('payment received (')) return true;
  if (lower.contains('dual-write')) return true;
  if (lower.contains('(full payment)')) return true;

  // Explicit per-bill / billing descriptions are real credits — keep them.
  if (lower.startsWith('payment for bill')) return false;
  if (lower.startsWith('payment during billing')) return false;
  if (lower.startsWith('bill #')) return false;

  return false;
}
