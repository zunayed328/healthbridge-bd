import '../../core/services/health_chat_service.dart';

List<Map<String, dynamic>> _maps(Object? value) =>
    (value as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();

List<String> _strings(Object? value) =>
    (value as List<dynamic>? ?? []).map((item) => item.toString()).toList();

bool hasBengali(String text) => text.contains(RegExp('[\u0980-\u09ff]'));

class FirstAidCardData {
  final String titleBn;
  final String titleEn;
  final List<String> stepsBn;
  final List<String> stepsEn;
  final String? warningBn;
  final String? warningEn;
  final bool emergency;

  FirstAidCardData.fromJson(Map<String, dynamic> json)
      : titleBn = json['title_bn']?.toString() ?? '',
        titleEn = json['title_en']?.toString() ?? '',
        stepsBn = _strings(json['steps_bn']),
        stepsEn = _strings(json['steps_en']),
        warningBn = json['warning_bn']?.toString(),
        warningEn = json['warning_en']?.toString(),
        emergency = json['emergency'] == true;
}

class ChatEntry {
  final String message;
  final bool isUser;
  final bool emergency;
  final String? source;
  final List<FirstAidCardData> cards;
  final List<String> quickReplies;
  final List<Map<String, dynamic>> medicines;
  final List<Map<String, dynamic>> doctors;
  final String disclaimer;

  /// Set on the user's own messages, and kept when one is sent again.
  final String clientId;
  final bool failed;

  ChatEntry.user(this.message, {String? clientId, this.failed = false})
      : isUser = true,
        emergency = false,
        source = null,
        cards = const [],
        quickReplies = const [],
        medicines = const [],
        doctors = const [],
        disclaimer = '',
        clientId = clientId ?? HealthChatService.newMessageId();

  /// A reply from a saved chat, or the older answer without history.
  ChatEntry.reply(Map<String, dynamic> json, {this.disclaimer = ''})
      : isUser = false,
        message = (json['text'] ?? json['answer'])?.toString() ?? '',
        emergency = json['emergency'] == true,
        source = json['source']?.toString(),
        cards = _maps(json['first_aid_cards'])
            .map(FirstAidCardData.fromJson)
            .toList(),
        quickReplies = _strings(json['quick_replies']),
        medicines = _maps(json['matched_medicines']),
        doctors = _maps(json['matched_doctors']),
        clientId = '',
        failed = false;

  ChatEntry asFailed({required bool failed}) =>
      ChatEntry.user(message, clientId: clientId, failed: failed);
}
