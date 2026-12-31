/// Nhóm trạng thái của một case, gom từ at_status:
/// Doing / Redo → Pro_Done (đã action, chờ HSE) → Closed (HSE chấm OK).
enum PatrolReportCaseStatus {
  open('Open', 'Action not finished yet (Doing / Redo)', {'Doing', 'Redo'}),
  waitHse('Wait HSE', 'Action done, waiting for HSE check', {'Pro_Done'}),
  closed('Closed', 'Checked OK by HSE, case closed', {'Closed'});

  final String label;
  final String tooltip;

  /// at_status chuẩn của nhóm; dữ liệu cũ có thể có cách viết khác.
  final Set<String> atStatuses;

  const PatrolReportCaseStatus(this.label, this.tooltip, this.atStatuses);

  static PatrolReportCaseStatus of(String? atStatus) =>
      switch ((atStatus ?? '').trim().toLowerCase()) {
        'closed' => closed,
        'pro_done' || 'done' => waitHse,
        _ => open,
      };
}
