import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/plate_toast.dart';
import 'package:plate_app/components/diet/ai_meal_analysis_popup.dart';
import 'package:plate_app/components/settings/gemini_settings_card.dart';
import 'package:plate_app/models/ai_meal_models.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/services/app_logger.dart';
import 'package:plate_app/services/gemini_service.dart';
import 'package:plate_app/services/preferences_service.dart';
import 'package:plate_app/state/gemini_settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _geminiSuccessEnvelope(Map<String, dynamic> structured) {
  return jsonEncode({
    'candidates': [
      {
        'content': {
          'role': 'model',
          'parts': [
            {'text': jsonEncode(structured)},
          ],
        },
      },
    ],
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('GeminiThinkingProfile은 모델 계열에 따라 적절한 생각 깊이 파라미터를 반환한다', () {
    final v3Lite = GeminiThinkingProfile.forModel('gemini-3.1-flash-lite');
    expect(v3Lite.type, GeminiThinkingParameterType.level);
    expect(v3Lite.buildThinkingConfig('medium'), {'thinkingLevel': 'medium'});

    final v25Flash = GeminiThinkingProfile.forModel('gemini-2.5-flash');
    expect(v25Flash.type, GeminiThinkingParameterType.budget);
    expect(v25Flash.buildThinkingConfig('low'), {'thinkingBudget': 1024});

    final disabled = GeminiThinkingProfile.forModel(
      'gemini-3.1-flash-lite',
      apiThinkingSupported: false,
    );
    expect(disabled.type, GeminiThinkingParameterType.none);
    expect(disabled.buildThinkingConfig('low'), isNull);
  });

  testWidgets(
      'AI 분석에서 다중 음식 탭·비워두기 모드·설명·수정 답장·최종 저장이 정상 동작한다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);
    addTearDown(AppLogger.clear);

    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'AIzaTestKey',
      PreferenceKeys.geminiModel: 'gemini-3.1-flash-lite',
    });
    final prefs = await PreferencesService.init();

    var callCount = 0;
    final capturedRequests = <Map<String, dynamic>>[];

    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        retryDelay: const Duration(milliseconds: 10),
        httpPost: (_, _, body, {cancelToken}) async {
          callCount++;
          capturedRequests.add(jsonDecode(body) as Map<String, dynamic>);
          if (callCount == 1) {
            return GeminiHttpResponse(
              statusCode: 200,
              body: _geminiSuccessEnvelope({
                'explanation': '닭가슴살 150g과 현미밥 1공기 기준으로 계산했습니다.',
                'foods': [
                  {
                    'name': '닭가슴살',
                    'calories': 165,
                    'carbs': 0,
                    'sugar': null,
                    'protein': 31,
                    'fat': 3.6,
                    'memo': '구이',
                  },
                  {
                    'name': '현미밥',
                    'calories': 310,
                    'carbs': 65,
                    'sugar': null,
                    'protein': 7,
                    'fat': 2.5,
                    'memo': '',
                  },
                ],
              }),
            );
          }

          return GeminiHttpResponse(
            statusCode: 200,
            body: _geminiSuccessEnvelope({
              'explanation': '닭가슴살을 300g 기준으로 두 배로 수정했습니다.',
              'foods': [
                {
                  'name': '닭가슴살',
                  'calories': 330,
                  'carbs': 0,
                  'sugar': null,
                  'protein': 62,
                  'fat': 7.2,
                  'memo': '300g 수정',
                },
                {
                  'name': '현미밥',
                  'calories': 310,
                  'carbs': 65,
                  'sugar': null,
                  'protein': 7,
                  'fat': 2.5,
                  'memo': '',
                },
              ],
            }),
          );
        },
      ),
    );
    addTearDown(geminiController.dispose);

    List<AiMealDraft>? savedFoods;
    var closedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PlateToastHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: AiMealAnalysisPopup(
            geminiController: geminiController,
            dietSettings: DietSettings(),
            onSaveMeals: (foods) async => savedFoods = foods,
            onClose: () => closedCount++,
            onCaptureCameraImage: () async => AiAttachedImage(
              // Valid 1x1 PNG bytes for Image.memory in widget test
              bytes: Uint8List.fromList([
                0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
                0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
                0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
                0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
                0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
                0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
                0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
                0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
                0x42, 0x60, 0x82,
              ]),
              mimeType: 'image/png',
              name: 'cam.png',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 드롭다운에서 비워두기 모드 + 생각 깊이 '최대' 선택 + 카메라 사진 첨부 + 텍스트 입력 후 전송
    await tester.tap(find.byKey(const Key('ai_mode_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai_mode_blank')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ai_thinking_dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('최대'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ai_thinking_high')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ai_camera_btn')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('ai_prompt_input')),
      '닭가슴살이랑 현미밥 먹었어',
    );
    await tester.tap(find.byKey(const Key('ai_send_btn')));
    await tester.pumpAndSettle();

    // 설명 박스, 2개 음식 탭, 비워두기(당류 빈 칸), thinkingLevel 확인
    expect(find.byKey(const Key('ai_explanation_box')), findsOneWidget);
    expect(
      find.text('닭가슴살 150g과 현미밥 1공기 기준으로 계산했습니다.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('ai_food_tab_0')), findsOneWidget);
    expect(find.byKey(const Key('ai_food_tab_1')), findsOneWidget);
    expect(
      capturedRequests.first['generationConfig']['thinkingConfig'],
      {'thinkingLevel': 'high'},
    );
    final systemText =
        capturedRequests.first['systemInstruction']['parts'][0]['text']
            as String;
    expect(systemText, isNot(contains('현재 앱에서 활성화된 영양소')));

    final sugarField = tester.widget<TextField>(
      find.byKey(const Key('ai_field_sugar')),
    );
    expect(sugarField.controller?.text, isEmpty);

    // 2번째 탭으로 전환 확인
    await tester.tap(find.byKey(const Key('ai_food_tab_1')));
    await tester.pumpAndSettle();
    final nameField2 = tester.widget<TextField>(
      find.byKey(const Key('ai_field_name')),
    );
    expect(nameField2.controller?.text, '현미밥');

    // 답장으로 기존 음식 수정 요청 -> 새 탭 추가가 아닌 기존 2개 탭 유지 및 값 갱신
    await tester.enterText(
      find.byKey(const Key('ai_prompt_input')),
      '닭가슴살 300g으로 수정해줘',
    );
    await tester.tap(find.byKey(const Key('ai_send_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ai_food_tab_0')), findsOneWidget);
    expect(find.byKey(const Key('ai_food_tab_1')), findsOneWidget);
    expect(find.byKey(const Key('ai_food_tab_2')), findsNothing);
    final replyContents = capturedRequests[1]['contents'] as List<dynamic>;
    expect(replyContents.length, 1);
    final replyParts = (replyContents.first as Map<String, dynamic>)['parts']
        as List<dynamic>;
    expect(
      replyParts.any((p) => (p as Map).containsKey('inlineData')),
      isFalse,
    );
    final updatedCal = tester.widget<TextField>(
      find.byKey(const Key('ai_field_calories')),
    );
    expect(updatedCal.controller?.text, '330');

    // 최종 저장하기
    await tester.ensureVisible(find.byKey(const Key('ai_save_all_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai_save_all_btn')));
    await tester.pumpAndSettle();

    expect(savedFoods, isNotNull);
    expect(savedFoods!.length, 2);
    expect(savedFoods!.first.calories, 330);
    expect(closedCount, 1);
  });

  testWidgets('무료 API 우선순위 밀림(503/429) 시 대기 안내 후 자동 재시도하고 정지 버튼으로 중단할 수 있다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);
    addTearDown(AppLogger.clear);

    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'AIzaTestKey',
      PreferenceKeys.geminiModel: 'gemini-3.1-flash-lite',
    });
    final prefs = await PreferencesService.init();

    var attempt = 0;
    final gate = Completer<void>();

    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        retryDelay: const Duration(milliseconds: 20),
        httpPost: (_, _, _, {cancelToken}) async {
          attempt++;
          if (attempt == 1) {
            return GeminiHttpResponse(
              statusCode: 503,
              body: jsonEncode({
                'error': {
                  'code': 503,
                  'status': 'UNAVAILABLE',
                  'message': 'The model is overloaded.',
                },
              }),
            );
          }
          await gate.future;
          return GeminiHttpResponse(
            statusCode: 200,
            body: _geminiSuccessEnvelope({
              'explanation': '완료',
              'foods': [
                {'name': '바나나', 'calories': 90},
              ],
            }),
          );
        },
      ),
    );
    addTearDown(geminiController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PlateToastHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: AiMealAnalysisPopup(
            geminiController: geminiController,
            dietSettings: DietSettings(),
            onSaveMeals: (_) async {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('ai_prompt_input')), '바나나');
    await tester.tap(find.byKey(const Key('ai_send_btn')));
    await tester.pump(const Duration(milliseconds: 5));

    // 503 재시도 안내 및 정지 버튼 노출 확인
    expect(find.text('현재 요청이 많아 조금 오래 걸리고 있습니다...'), findsOneWidget);
    expect(find.byKey(const Key('ai_stop_btn')), findsOneWidget);

    // 정지 버튼 클릭 시 중단되고 입력 상태 복귀
    await tester.tap(find.byKey(const Key('ai_stop_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ai_send_btn')), findsOneWidget);
    expect(find.text('AI 분석을 정지했습니다'), findsOneWidget);
  });

  testWidgets('사진 첨부 시 Files API로 1회만 업로드하고 답장에서는 fileUri를 재사용한다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);
    addTearDown(AppLogger.clear);

    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'AIzaTestKey',
      PreferenceKeys.geminiModel: 'gemini-3.1-flash-lite',
    });
    final prefs = await PreferencesService.init();

    var uploadCount = 0;
    Uri? lastUploadUri;
    var generateCount = 0;
    final capturedRequests = <Map<String, dynamic>>[];

    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        retryDelay: const Duration(milliseconds: 10),
        httpPostBytes: (uri, _, _, {cancelToken}) async {
          uploadCount++;
          lastUploadUri = uri;
          return GeminiHttpResponse(
            statusCode: 200,
            body: jsonEncode({
              'file': {
                'name': 'files/meal123',
                'uri':
                    'https://generativelanguage.googleapis.com/v1beta/files/meal123',
                'mimeType': 'image/png',
              },
            }),
          );
        },
        httpPost: (_, _, body, {cancelToken}) async {
          generateCount++;
          capturedRequests.add(jsonDecode(body) as Map<String, dynamic>);
          if (generateCount == 1) {
            return GeminiHttpResponse(
              statusCode: 200,
              body: _geminiSuccessEnvelope({
                'explanation': '닭가슴살 샐러드로 분석했습니다.',
                'foods': [
                  {'name': '닭가슴살 샐러드', 'calories': 280},
                ],
              }),
            );
          }
          return GeminiHttpResponse(
            statusCode: 200,
            body: _geminiSuccessEnvelope({
              'explanation': '방울토마토를 추가 반영했습니다.',
              'foods': [
                {'name': '닭가슴살 샐러드', 'calories': 280},
                {'name': '방울토마토', 'calories': 30},
              ],
            }),
          );
        },
      ),
    );
    addTearDown(geminiController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PlateToastHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: AiMealAnalysisPopup(
            geminiController: geminiController,
            dietSettings: DietSettings(),
            onSaveMeals: (_) async {},
            onClose: () {},
            onCaptureCameraImage: () async => AiAttachedImage(
              bytes: Uint8List.fromList([
                0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
                0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
                0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
                0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
                0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
                0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
                0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
                0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
                0x42, 0x60, 0x82,
              ]),
              mimeType: 'image/png',
              name: 'cam.png',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ai_camera_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai_send_btn')));
    await tester.pumpAndSettle();

    expect(uploadCount, 1);
    expect(lastUploadUri?.path, '/upload/v1beta/files');
    expect(lastUploadUri?.queryParameters['uploadType'], 'media');

    final firstParts = (capturedRequests[0]['contents'] as List)
        .first['parts'] as List<dynamic>;
    expect(
      firstParts.any(
        (p) =>
            p is Map &&
            p['fileData'] is Map &&
            p['fileData']['fileUri'] ==
                'https://generativelanguage.googleapis.com/v1beta/files/meal123',
      ),
      isTrue,
    );

    // 답장 시 재업로드 없이 fileUri 재사용 및 inlineData 미포함 확인
    await tester.enterText(
      find.byKey(const Key('ai_prompt_input')),
      '사진 옆에 방울토마토도 추가해줘',
    );
    await tester.tap(find.byKey(const Key('ai_send_btn')));
    await tester.pumpAndSettle();

    expect(uploadCount, 1);
    expect(generateCount, 2);
    final replyParts = (capturedRequests[1]['contents'] as List)
        .first['parts'] as List<dynamic>;
    expect(
      replyParts.any(
        (p) =>
            p is Map &&
            p['fileData'] is Map &&
            p['fileData']['fileUri'] ==
                'https://generativelanguage.googleapis.com/v1beta/files/meal123',
      ),
      isTrue,
    );
    expect(
      replyParts.any((p) => p is Map && p.containsKey('inlineData')),
      isFalse,
    );
  });

  testWidgets('GeminiSettingsCard의 AI Studio 링크를 탭하면 Google AI Studio URL을 연다',
      (tester) async {
    addTearDown(PlateToast.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final geminiController = GeminiSettingsController(preferences: prefs);
    addTearDown(geminiController.dispose);

    Uri? launchedUri;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PlateToastHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: GeminiSettingsCard(
            controller: geminiController,
            onLaunchUrl: (uri) async {
              launchedUri = uri;
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('gemini_ai_studio_link')));
    await tester.pumpAndSettle();

    expect(launchedUri, Uri.parse('https://aistudio.google.com/apikey'));
  });

  testWidgets('API 키가 비어 있으면 AI 식단 화면을 비활성화하고 가운데 안내문을 표시한다', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    var postCalls = 0;

    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        httpPost: (_, _, _, {cancelToken}) async {
          postCalls++;
          return const GeminiHttpResponse(statusCode: 200, body: '{}');
        },
      ),
    );
    addTearDown(geminiController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PlateToastHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: AiMealAnalysisPopup(
            dietSettings: DietSettings(),
            geminiController: geminiController,
            onClose: () {},
            onSaveMeals: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ai_disabled_notice')), findsOneWidget);
    expect(find.textContaining('Gemini API 키가 입력되지 않았습니다'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ai_send_btn')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(postCalls, 0);
  });

  testWidgets('API 키 또는 모델명이 유효하지 않으면 AI 식단 화면을 비활성화하고 사유별 안내문을 표시한다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(PlateToast.reset);
    addTearDown(AppLogger.clear);

    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'bad-key',
      PreferenceKeys.geminiModel: 'gemini-3.1-flash-lite',
    });
    final prefs = await PreferencesService.init();

    var mockStatusCode = 401;
    var postCalls = 0;
    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        httpGet: (_) async => GeminiHttpResponse(
          statusCode: mockStatusCode,
          body: '{"error": {"message": "invalid"}}',
        ),
        httpPost: (_, _, _, {cancelToken}) async {
          postCalls++;
          return const GeminiHttpResponse(statusCode: 200, body: '{}');
        },
      ),
    );
    addTearDown(geminiController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            PlateToastHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: AiMealAnalysisPopup(
            dietSettings: DietSettings(),
            geminiController: geminiController,
            onClose: () {},
            onSaveMeals: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 401 API 키 오류 -> 비활성화 안내 표시 및 전송 차단
    await geminiController.testConnection();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai_disabled_notice')), findsOneWidget);
    expect(find.textContaining('유효하지 않은 Gemini API 키입니다'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ai_send_btn')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(postCalls, 0);

    // 2. 404 모델 오류 -> 모델명 비활성화 안내 표시
    await geminiController.setApiKey('valid-key');
    mockStatusCode = 404;
    await geminiController.testConnection();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai_disabled_notice')), findsOneWidget);
    expect(find.textContaining('유효하지 않은 Gemini 모델명입니다'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ai_send_btn')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(postCalls, 0);
  });
}
