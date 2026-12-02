class AiMessage {
  AiMessage({required this.id, required this.role, required this.content, this.createdAt, this.pending = false});

  final int id;
  final String role; // user | assistant
  final String content;
  final DateTime? createdAt;
  final bool pending;

  bool get isUser => role == 'user';

  factory AiMessage.fromJson(Map<String, dynamic> j) => AiMessage(
        id: j['id'] as int,
        role: j['role'] as String,
        content: (j['content'] ?? '') as String,
        createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'] as String) : null,
      );
}

class AiConversationSummary {
  AiConversationSummary({required this.id, this.title, this.updatedAt});

  final int id;
  final String? title;
  final DateTime? updatedAt;

  factory AiConversationSummary.fromJson(Map<String, dynamic> j) => AiConversationSummary(
        id: j['id'] as int,
        title: j['title'] as String?,
        updatedAt: j['updated_at'] != null ? DateTime.tryParse(j['updated_at'] as String) : null,
      );
}
