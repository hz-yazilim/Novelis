enum AiWritingAction {
  continueWriting,
  rewrite,
  proofread,
  brainstorm,
  outline,
  critique,
  consistencyCheck,
}

extension AiWritingActionDetails on AiWritingAction {
  String get backendValue => switch (this) {
        AiWritingAction.continueWriting => 'continue',
        AiWritingAction.rewrite => 'rewrite',
        AiWritingAction.proofread => 'proofread',
        AiWritingAction.brainstorm => 'brainstorm',
        AiWritingAction.outline => 'outline',
        AiWritingAction.critique => 'critique',
        AiWritingAction.consistencyCheck => 'consistency',
      };

  String get label => switch (this) {
        AiWritingAction.continueWriting => 'Metni devam ettir',
        AiWritingAction.rewrite => 'Yeniden yaz',
        AiWritingAction.proofread => 'Yazım ve dil düzelt',
        AiWritingAction.brainstorm => 'Fikir üret',
        AiWritingAction.outline => 'Bölüm taslağı oluştur',
        AiWritingAction.critique => 'Editör değerlendirmesi',
        AiWritingAction.consistencyCheck => 'Tutarlılık kontrolü',
      };
}
