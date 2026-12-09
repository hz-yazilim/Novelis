import 'ai_writing_action.dart';

class AiWritingRequest {
  const AiWritingRequest({
    required this.projectId,
    required this.action,
    required this.contextText,
    this.instruction = '',
    this.selectedText = '',
  });

  final String projectId;
  final AiWritingAction action;
  final String contextText;
  final String instruction;
  final String selectedText;
}
