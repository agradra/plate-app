import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/plate_toast.dart';
import 'package:plate_app/components/settings/gemini_settings_card.dart';
import 'package:plate_app/services/app_logger.dart';
import 'package:plate_app/services/gemini_service.dart';
import 'package:plate_app/services/preferences_service.dart';
import 'package:plate_app/state/gemini_settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('GeminiService는 200/400/404 응답에 따라 유효한 키와 운용 중인 모델 여부를 구분한다',
      () async {
    final validService = GeminiService(
      httpGet: (_, {headers = const {}}) async {
        expect(headers['x-goog-api-key'], 'AIzaTestKey');
        return GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'name': 'models/gemini-2.5-flash',
            'displayName': 'Gemini 2.5 Flash',
            'inputTokenLimit': 1048576,
            'outputTokenLimit': 65536,
            'supportedGenerationMethods': ['generateContent'],
          }),
        );
      },
    );

    final okResult = await validService.testConnection(
      apiKey: 'AIzaTestKey',
      model: 'gemini-2.5-flash',
    );
    expect(okResult.status, GeminiTestStatus.valid);
    expect(okResult.detailLog, contains('Gemini 2.5 Flash'));

    final badKeyService = GeminiService(
      httpGet: (_, {headers = const {}}) async => GeminiHttpResponse(
        statusCode: 400,
        body: jsonEncode({
          'error': {
            'code': 400,
            'status': 'INVALID_ARGUMENT',
            'message': 'API key not valid. Please pass a valid API key.',
          },
        }),
      ),
    );
    final badKeyResult = await badKeyService.testConnection(
      apiKey: 'bad-key',
      model: 'gemini-2.5-flash',
    );
    expect(badKeyResult.status, GeminiTestStatus.invalidApiKey);
    expect(badKeyResult.detailLog, contains('API key not valid'));

    final badModelService = GeminiService(
      httpGet: (_, {headers = const {}}) async => GeminiHttpResponse(
        statusCode: 404,
        body: jsonEncode({
          'error': {
            'code': 404,
            'status': 'NOT_FOUND',
            'message': 'models/unknown-model is not found',
          },
        }),
      ),
    );
    final badModelResult = await badModelService.testConnection(
      apiKey: 'AIzaTestKey',
      model: 'unknown-model',
    );
    expect(badModelResult.status, GeminiTestStatus.invalidModel);
    expect(badModelResult.detailLog, contains('unknown-model'));
  });

  test('GeminiService.testApiKey는 200/400/401 응답에 따라 API 키 유효성만 단독 판별한다',
      () async {
    final validService = GeminiService(
      httpGet: (uri, {headers = const {}}) async {
        expect(headers['x-goog-api-key'], 'AIzaTestKey');
        expect(uri.path, '/v1beta/models');
        expect(uri.queryParameters['pageSize'], '1');
        return GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({'models': []}),
        );
      },
    );
    final okResult = await validService.testApiKey(apiKey: 'AIzaTestKey');
    expect(okResult.status, GeminiTestStatus.valid);
    expect(okResult.shortMessage, '유효한 API 키입니다');

    final badKeyService = GeminiService(
      httpGet: (_, {headers = const {}}) async => GeminiHttpResponse(
        statusCode: 400,
        body: jsonEncode({
          'error': {
            'code': 400,
            'status': 'INVALID_ARGUMENT',
            'message': 'API key not valid.',
          },
        }),
      ),
    );
    final badKeyResult = await badKeyService.testApiKey(apiKey: 'bad-key');
    expect(badKeyResult.status, GeminiTestStatus.invalidApiKey);
  });

  testWidgets('GeminiSettingsCard는 API 키만 테스트하고 모델 드롭다운은 표시하지 않는다',
      (tester) async {
    addTearDown(PlateToast.reset);
    addTearDown(AppLogger.clear);

    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();

    final controller = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        httpGet: (_, {headers = const {}}) async => GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({'models': []}),
        ),
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PlateToastHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: GeminiSettingsCard(controller: controller),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('gemini_model_dropdown')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('gemini_api_key_input')),
      'AIzaValidKey123',
    );
    await tester.tap(find.byKey(const Key('gemini_test_btn')));
    await tester.pumpAndSettle();

    expect(controller.apiKey, 'AIzaValidKey123');
    expect(prefs.getString(PreferenceKeys.geminiApiKey), 'AIzaValidKey123');
    expect(find.byKey(const Key('gemini_test_status')), findsOneWidget);
    expect(find.text('유효한 API 키입니다'), findsWidgets);
    expect(find.byKey(const Key('plate_toast_capsule')), findsOneWidget);
    expect(
      AppLogger.entries.any((e) => e.message.contains('Gemini API 키')),
      isTrue,
    );
    // 보안상 원본 API 키는 로그에 남지 않아야 함
    expect(
      AppLogger.entries.any((e) => e.message.contains('AIzaValidKey123')),
      isFalse,
    );
  });
}
