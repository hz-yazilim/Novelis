class AiContext {
  const AiContext({
    required this.projectId,
    required this.projectTitle,
    required this.projectType,
    required this.contextText,
    required this.includedChapterCount,
    required this.truncated,
  });

  final String projectId;
  final String projectTitle;
  final String projectType;
  final String contextText;
  final int includedChapterCount;
  final bool truncated;
}
