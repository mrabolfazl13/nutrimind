import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'ai_settings.dart';

class AiConsentRequiredException implements Exception {
  const AiConsentRequiredException();

  @override
  String toString() => 'رضایت برای ارسال داده به سرویس بیرونی ثبت نشده است.';
}

class AiRequestFailedException implements Exception {
  const AiRequestFailedException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class AiChatClient {
  Future<String> complete({
    required String systemPrompt,
    required String userPrompt,
  });
}

/// OpenAI-compatible chat completions adapter.
///
/// The app never calls this unless the user explicitly enabled online AI and
/// granted consent. Prompts contain only the text the user typed plus a short,
/// locally computed nutrition summary; no identifier is sent.
class OpenAiCompatibleClient implements AiChatClient {
  OpenAiCompatibleClient({
    required this.baseUrl,
    required this.modelId,
    required this.apiKey,
    this.timeout = const Duration(seconds: 30),
  });

  final String baseUrl;
  final String modelId;
  final String apiKey;
  final Duration timeout;

  @override
  Future<String> complete({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final trimmed = baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl;
      final uri = Uri.parse(trimmed + '/chat/completions');
      final request = await client.postUrl(uri);
      request.headers
        ..contentType = ContentType.json
        ..set(HttpHeaders.authorizationHeader, 'Bearer ' + apiKey);
      request.write(
        jsonEncode(<String, Object?>{
          'model': modelId,
          'messages': <Map<String, String>>[
            <String, String>{'role': 'system', 'content': systemPrompt},
            <String, String>{'role': 'user', 'content': userPrompt},
          ],
          'temperature': 0.4,
          'max_tokens': 500,
        }),
      );
      final response = await request.close().timeout(timeout);
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiRequestFailedException(
          'سرویس بیرونی پاسخ ' + response.statusCode.toString() + ' داد.',
        );
      }
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final choices = decoded['choices'] as List<dynamic>? ?? <dynamic>[];
      if (choices.isEmpty) {
        throw const AiRequestFailedException('پاسخ سرویس خالی بود.');
      }
      final message = (choices.first as Map<String, dynamic>)['message']
          as Map<String, dynamic>?;
      final content = message?['content'] as String?;
      if (content == null || content.trim().isEmpty) {
        throw const AiRequestFailedException('پاسخ سرویس قابل خواندن نبود.');
      }
      return content.trim();
    } on TimeoutException {
      throw const AiRequestFailedException('سرویس بیرونی پاسخ نداد.');
    } on SocketException {
      throw const AiRequestFailedException('اتصال به سرویس بیرونی برقرار نشد.');
    } finally {
      client.close(force: true);
    }
  }
}

class AiService {
  AiService(this._settings, this._keys);

  final AiSettingsRepository _settings;
  final SecureKeyStore _keys;

  Future<AiChatClient> client() async {
    final config = await _settings.load();
    if (!config.consentGranted) throw const AiConsentRequiredException();
    if (!config.onlineEnabled || !config.isConfigured) {
      throw const AiRequestFailedException('هوش مصنوعی آنلاین فعال نیست.');
    }
    final key = await _keys.read();
    if (key == null || key.isEmpty) {
      throw const AiRequestFailedException('کلید سرویس ذخیره نشده است.');
    }
    return OpenAiCompatibleClient(
      baseUrl: config.baseUrl,
      modelId: config.modelId,
      apiKey: key,
    );
  }
}
