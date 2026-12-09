class AiWritingResult {
  const AiWritingResult({
    required this.text,
    this.plan,
    this.used,
    this.dailyLimit,
  });

  final String text;
  final String? plan;
  final int? used;
  final int? dailyLimit;
}
