import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plate_app/components/common/icons/dots_scale_rotate_icon.dart';
import 'package:plate_app/components/common/icons/globe_icon.dart';
import 'package:plate_app/components/common/icons/spinning_globe_icon.dart';
import 'package:plate_app/components/common/plate_toast.dart';
import 'package:plate_app/components/common/plate_tooltip.dart';
import 'package:plate_app/components/diet/ai_bento_composer.dart';
import 'package:plate_app/components/diet/ai_food_editor_form.dart';
import 'package:plate_app/components/diet/ai_meal_analysis_popup.dart';
import 'package:plate_app/components/diet/ai_status_banner.dart';
import 'package:plate_app/components/settings/gemini_settings_card.dart';
import 'package:plate_app/models/ai_meal_models.dart';
import 'package:plate_app/models/diet_settings.dart';
import 'package:plate_app/services/app_logger.dart';
import 'package:plate_app/services/gemini_service.dart';
import 'package:plate_app/services/preferences_service.dart';
import 'package:plate_app/state/gemini_settings_controller.dart';
import 'package:plate_app/theme/app_spacing.dart';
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
    expect(v3Lite.defaultOptionId, 'medium');
    expect(v3Lite.buildThinkingConfig('medium'), {'thinkingLevel': 'medium'});

    final legacyUnknown = GeminiThinkingProfile.forModel('gemini-2.5-flash');
    expect(legacyUnknown.type, GeminiThinkingParameterType.none);
    expect(legacyUnknown.buildThinkingConfig('low'), isNull);

    final disabled = GeminiThinkingProfile.forModel(
      'gemini-3.1-flash-lite',
      apiThinkingSupported: false,
    );
    expect(disabled.type, GeminiThinkingParameterType.none);
    expect(disabled.buildThinkingConfig('low'), isNull);

    final v4Hydrogen = GeminiThinkingProfile.forModel('gemini-4-hydrogen');
    expect(v4Hydrogen.type, GeminiThinkingParameterType.level);
    expect(
      v4Hydrogen.options.map((o) => o.id).toList(),
      ['low', 'medium', 'high', 'xhigh'],
    );
    expect(v4Hydrogen.defaultOptionId, 'medium');
    expect(
      v4Hydrogen.buildThinkingConfig('xhigh'),
      {'thinkingLevel': 'xhigh'},
    );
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
    expect(find.text('최소'), findsOneWidget);
    expect(find.text('높음'), findsOneWidget);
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

  testWidgets('서버 혼잡(503 UNAVAILABLE) 시 자동 재시도 없이 즉시 실패하고 입력 상태가 롤백된다',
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

    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        httpPost: (_, _, _, {cancelToken}) async {
          attempt++;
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
    await tester.pumpAndSettle();

    expect(attempt, 1);
    expect(find.byKey(const Key('ai_send_btn')), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(const Key('ai_prompt_input'))).controller?.text,
      '바나나',
    );
    expect(
      find.text('현재 서버 사용량이 많아 요청을 처리할 수 없습니다. 잠시 후 다시 시도해 주세요'),
      findsOneWidget,
    );
  });

  testWidgets('요청 진행 중 정지 버튼을 누르면 즉시 중단되고 입력 상태가 복원된다',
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

    final gate = Completer<void>();

    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        httpPost: (_, _, _, {cancelToken}) async {
          cancelToken?.onCancel(() {
            if (!gate.isCompleted) {
              gate.completeError(const AiCancelledException());
            }
          });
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

    expect(find.byKey(const Key('ai_stop_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('ai_stop_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ai_send_btn')), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(const Key('ai_prompt_input'))).controller?.text,
      '바나나',
    );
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
        httpGet: (_, {headers = const {}}) async => GeminiHttpResponse(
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

  testWidgets('키보드가 올라와 있어도 AI 입력창의 추측값·생각깊이 드롭다운은 항상 위로 열린다',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'valid-key',
      PreferenceKeys.geminiModel: 'gemini-2.5-flash',
    });
    final prefs = await PreferencesService.init();
    final geminiController = GeminiSettingsController(preferences: prefs);
    addTearDown(geminiController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            viewInsets: const EdgeInsets.only(bottom: 320),
          ),
          child: PlateToastHost(child: child ?? const SizedBox.shrink()),
        ),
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

    // 1. 추측값 처리 드롭다운 -> 트리거 위쪽으로 열림
    final modeTrigger = find.byKey(const Key('ai_mode_dropdown'));
    final modeTriggerRect = tester.getRect(modeTrigger);
    await tester.tap(modeTrigger);
    await tester.pumpAndSettle();

    final modeItem = find.byKey(const Key('ai_mode_blank'));
    expect(modeItem, findsOneWidget);
    expect(tester.getRect(modeItem).bottom, lessThan(modeTriggerRect.top));

    await tester.tap(modeItem);
    await tester.pumpAndSettle();

    // 2. 생각깊이 드롭다운 -> 트리거 위쪽으로 열림
    final thinkingTrigger = find.byKey(const Key('ai_thinking_dropdown'));
    final thinkingTriggerRect = tester.getRect(thinkingTrigger);
    await tester.tap(thinkingTrigger);
    await tester.pumpAndSettle();

    final thinkingItem = find.byKey(const Key('ai_thinking_low'));
    expect(thinkingItem, findsOneWidget);
    expect(
      tester.getRect(thinkingItem).bottom,
      lessThan(thinkingTriggerRect.top),
    );
  });

  test('예측값 모드는 모든 영양소 필드를 required + non-null로, 비워두기 모드는 nullable로 스키마를 구성한다',
      () async {
    final capturedPayloads = <Map<String, dynamic>>[];
    final service = GeminiService(
      httpPost: (_, _, body, {cancelToken}) async {
        capturedPayloads.add(jsonDecode(body) as Map<String, dynamic>);
        return GeminiHttpResponse(
          statusCode: 200,
          body: _geminiSuccessEnvelope({
            'explanation': '분석 완료',
            'foods': [
              {'name': '밥', 'calories': 300},
            ],
          }),
        );
      },
    );

    await service.analyzeMeals(
      apiKey: 'test-key',
      model: 'gemini-3.1-flash-lite',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': '밥'},
          ],
        },
      ],
      mode: AiEstimationMode.estimate,
      enableGoogleSearch: false,
    );

    await service.analyzeMeals(
      apiKey: 'test-key',
      model: 'gemini-3.1-flash-lite',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': '밥'},
          ],
        },
      ],
      mode: AiEstimationMode.leaveBlank,
      enableGoogleSearch: false,
    );

    final estimateSchema = capturedPayloads[0]['generationConfig']
        ['responseSchema'] as Map<String, dynamic>;
    final estimateItem =
        estimateSchema['properties']['foods']['items'] as Map<String, dynamic>;
    expect(estimateSchema['propertyOrdering'], ['explanation', 'foods']);
    expect(estimateItem['propertyOrdering'], containsAll(['name', 'calories', 'carbs']));
    expect(
      estimateItem['required'],
      containsAll(['name', 'calories', 'carbs', 'protein', 'fat', 'sodium']),
    );
    expect(estimateItem['properties']['calories']['nullable'], isFalse);

    final blankSchema = capturedPayloads[1]['generationConfig']
        ['responseSchema'] as Map<String, dynamic>;
    final blankItem =
        blankSchema['properties']['foods']['items'] as Map<String, dynamic>;
    expect(blankItem['required'], ['name']);
    expect(blankItem['properties']['calories']['nullable'], isTrue);
  });

  test('AI 예측값 모드와 생각 깊이는 SharedPreferences에 저장되어 재시작 후에도 유지된다',
      () async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'valid-key',
      PreferenceKeys.geminiModel: 'gemini-3.1-flash-lite',
    });
    final prefs = await PreferencesService.init();

    final controller1 = GeminiSettingsController(preferences: prefs);
    expect(controller1.estimationMode, AiEstimationMode.estimate);
    expect(controller1.selectedThinkingId, 'medium');

    await controller1.setEstimationMode(AiEstimationMode.leaveBlank);
    await controller1.setThinkingId('high');
    controller1.dispose();

    final controller2 = GeminiSettingsController(preferences: prefs);
    addTearDown(controller2.dispose);
    expect(controller2.estimationMode, AiEstimationMode.leaveBlank);
    expect(controller2.selectedThinkingId, 'high');
  });

  testWidgets('SSE 스트리밍 중 생각 요약이 AI 설명창에 실시간 표시되고 완료 후 최종 설명으로 전환된다',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'valid-key',
      PreferenceKeys.geminiModel: 'gemini-3.1-flash-lite',
    });
    final prefs = await PreferencesService.init();

    final streamDone = Completer<void>();
    Uri? capturedUri;
    Map<String, dynamic>? capturedBody;

    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        httpPostStream: (
          uri,
          _,
          body, {
          required onSseData,
          cancelToken,
        }) async {
          capturedUri = uri;
          capturedBody = jsonDecode(body) as Map<String, dynamic>;

          // 1. 생각 요약 청크 스트리밍
          onSseData(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'thought': true, 'text': '**밥과 돈까스 분석 중**\n분량을 추정합니다.'},
                    ],
                  },
                },
              ],
            }),
          );

          await streamDone.future;

          // 2. 최종 구조화 JSON 청크
          onSseData(
            jsonEncode({
              'candidates': [
                {
                  'finishReason': 'STOP',
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'explanation': '밥 1공기와 돈까스 1인분 기준으로 추정했습니다.',
                          'foods': [
                            {'name': '밥', 'calories': 300, 'carbs': 66},
                          ],
                        }),
                      },
                    ],
                  },
                },
              ],
            }),
          );
          return const GeminiHttpResponse(statusCode: 200, body: '');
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

    await tester.enterText(find.byKey(const Key('ai_prompt_input')), '밥이랑 돈까스');
    await tester.tap(find.byKey(const Key('ai_send_btn')));
    await tester.pump();
    // 최대 출력 속도 제어로 프레임별로 점진적 스트리밍되는지 확인
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    // SSE 엔드포인트 & includeThoughts 확인
    expect(capturedUri?.path, contains(':streamGenerateContent'));
    expect(capturedUri?.queryParameters['alt'], 'sse');
    expect(
      capturedBody?['generationConfig']['thinkingConfig']['includeThoughts'],
      isTrue,
    );

    // 스트리밍 중 생각 요약이 설명 배너에 실시간 표시됨
    expect(find.byKey(const Key('ai_thought_stream_box')), findsOneWidget);
    expect(find.textContaining('밥과 돈까스 분석 중'), findsOneWidget);

    // 스트림 종료 후 최종 설명으로 전환
    streamDone.complete();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ai_thought_stream_box')), findsNothing);
    expect(find.byKey(const Key('ai_explanation_box')), findsOneWidget);
    expect(
      find.text('밥 1공기와 돈까스 1인분 기준으로 추정했습니다.'),
      findsOneWidget,
    );
  });

  testWidgets('AI 분석 오류 및 입력 안내는 토스트 대신 상단 설명 배너에 표시된다', (tester) async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'valid-key',
      PreferenceKeys.geminiModel: 'gemini-3.1-flash-lite',
    });
    final prefs = await PreferencesService.init();

    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        httpPost: (_, _, _, {cancelToken}) async => const GeminiHttpResponse(
          statusCode: 500,
          body: '{"error": {"message": "internal error"}}',
        ),
      ),
    );
    addTearDown(geminiController.dispose);
    addTearDown(PlateToast.reset);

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

    // 1. 빈 입력 전송 -> 설명 배너에 경고 표시
    await tester.tap(find.byKey(const Key('ai_send_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai_banner_notice')), findsOneWidget);
    expect(find.text('음식 설명이나 사진을 입력해 주세요'), findsOneWidget);

    // 2. 서버 오류(500) -> 설명 배너에 오류 표시
    await tester.enterText(find.byKey(const Key('ai_prompt_input')), '사과');
    await tester.tap(find.byKey(const Key('ai_send_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai_banner_notice')), findsOneWidget);
    expect(find.text('AI 분석 실패 (HTTP 500)'), findsOneWidget);
  });

  testWidgets('이전 사용자 입력·AI 설명이 모두 누적 전송되고 10회 도달 시 AI 입력창이 비활성화된다',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'valid-key',
      PreferenceKeys.geminiModel: 'gemini-3.1-flash-lite',
    });
    final prefs = await PreferencesService.init();

    final capturedTexts = <String>[];
    var requestCount = 0;

    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: GeminiService(
        httpPost: (_, _, body, {cancelToken}) async {
          requestCount++;
          final decoded = jsonDecode(body) as Map<String, dynamic>;
          final parts = (decoded['contents'] as List).first['parts'] as List;
          final textPart =
              parts.firstWhere((p) => (p as Map).containsKey('text')) as Map;
          capturedTexts.add(textPart['text'] as String);
          return GeminiHttpResponse(
            statusCode: 200,
            body: _geminiSuccessEnvelope({
              'explanation': '응답 설명 #$requestCount',
              'foods': [
                {'name': '밥', 'calories': 300 + requestCount},
              ],
            }),
          );
        },
      ),
    );
    addTearDown(geminiController.dispose);

    await tester.pumpWidget(
      MaterialApp(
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

    // 10회 연속 대화 전송
    for (var turn = 1; turn <= 10; turn++) {
      await tester.enterText(
        find.byKey(const Key('ai_prompt_input')),
        '요청 #$turn',
      );
      await tester.tap(find.byKey(const Key('ai_send_btn')));
      await tester.pumpAndSettle();
    }

    expect(requestCount, 10);

    // 3번째 요청에 1·2번째 사용자 입력과 AI 설명이 모두 포함됨
    expect(capturedTexts[2], contains('[1] 사용자: 요청 #1'));
    expect(capturedTexts[2], contains('[1] AI 설명: 응답 설명 #1'));
    expect(capturedTexts[2], contains('[2] 사용자: 요청 #2'));
    expect(capturedTexts[2], contains('[2] AI 설명: 응답 설명 #2'));

    // 10번째 요청에 1~9번째 대화 기록이 모두 포함됨
    expect(capturedTexts[9], contains('[9] 사용자: 요청 #9'));
    expect(capturedTexts[9], contains('[9] AI 설명: 응답 설명 #9'));

    // 10회 도달 후 안내문 표시 및 AI 입력창 비활성화 확인
    expect(find.byKey(const Key('ai_banner_notice')), findsOneWidget);
    expect(find.textContaining('최대 대화 횟수(10회)에 도달했습니다'), findsOneWidget);

    final promptField = tester.widget<TextField>(
      find.byKey(const Key('ai_prompt_input')),
    );
    expect(promptField.enabled, isFalse);

    // 비활성화 상태에서 전송 버튼 탭해도 11번째 요청이 나가지 않음
    await tester.tap(find.byKey(const Key('ai_send_btn')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(requestCount, 10);
  });

  testWidgets(
      'AI 저장 버튼이 입력 그리드 하단에 배치되고 음식 개수에 따라 라벨과 주변 radius가 동적으로 변경된다',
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

    final geminiService = GeminiService(
      httpPost: (_, _, _, {cancelToken}) async {
        return GeminiHttpResponse(
          statusCode: 200,
          body: _geminiSuccessEnvelope({
            'explanation': '2가지 음식 분석',
            'foods': [
              {'name': '현미밥', 'calories': 300},
              {'name': '된장국', 'calories': 120},
            ],
          }),
        );
      },
    );
    final geminiController = GeminiSettingsController(
      preferences: prefs,
      geminiService: geminiService,
    );
    addTearDown(geminiController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => PlateToastHost(child: child!),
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

    BorderRadius sendButtonRadius() {
      final box = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byKey(const Key('ai_send_btn')),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      return (box.decoration! as BoxDecoration).borderRadius! as BorderRadius;
    }

    // 1. 초기 상태: 저장 버튼 미표시, 전송 버튼 가로 전체 폭 + 하단 양쪽 외곽 radius(20)
    expect(find.byKey(const Key('ai_save_all_btn')), findsNothing);
    expect(
      sendButtonRadius().bottomLeft,
      const Radius.circular(AppSpacing.bentoOuterRadius),
    );
    expect(
      sendButtonRadius().bottomRight,
      const Radius.circular(AppSpacing.bentoOuterRadius),
    );
    final initialSendWidth =
        tester.getRect(find.byKey(const Key('ai_send_btn'))).width;

    // 2. 2개 음식 분석 후: 옵션 행 순서 검증 + 저장/전송 버튼이 같은 가로 라인에 배치
    await tester.enterText(find.byKey(const Key('ai_prompt_input')), '현미밥이랑 된장국');
    await tester.tap(find.byKey(const Key('ai_send_btn')));
    await tester.pumpAndSettle();

    final saveBtn = find.byKey(const Key('ai_save_all_btn'));
    final sendBtn = find.byKey(const Key('ai_send_btn'));
    expect(saveBtn, findsOneWidget);
    expect(find.byKey(const Key('ai_food_editor_top_fade')), findsOneWidget);
    expect(find.byKey(const Key('ai_food_editor_bottom_fade')), findsOneWidget);

    final modeRect = tester.getRect(find.byKey(const Key('ai_mode_dropdown')));
    final modelRect =
        tester.getRect(find.byKey(const Key('gemini_model_dropdown')));
    final thinkingRect =
        tester.getRect(find.byKey(const Key('ai_thinking_dropdown')));
    final webSearchRect =
        tester.getRect(find.byKey(const Key('ai_web_search_toggle')));
    expect(modeRect.left, lessThan(modelRect.left));
    expect(modelRect.left, lessThan(thinkingRect.left));
    expect(thinkingRect.left, lessThan(webSearchRect.left));
    expect((modeRect.center.dy - modelRect.center.dy).abs(), lessThan(1.0));
    expect((modelRect.center.dy - thinkingRect.center.dy).abs(), lessThan(1.0));
    expect(
      (thinkingRect.center.dy - webSearchRect.center.dy).abs(),
      lessThan(1.0),
    );

    final scrollRect = tester.getRect(
      find.descendant(
        of: find.byType(AiFoodEditorForm),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    final composerRect = tester.getRect(find.byType(AiBentoComposer));
    expect(scrollRect.bottom, greaterThanOrEqualTo(composerRect.bottom));
    expect(
      find.descendant(of: saveBtn, matching: find.text('모두 저장하기')),
      findsOneWidget,
    );

    final saveRect = tester.getRect(saveBtn);
    final sendRect = tester.getRect(sendBtn);
    expect((saveRect.center.dy - sendRect.center.dy).abs(), lessThan(1.0));
    expect(saveRect.right, lessThan(sendRect.left));
    expect(sendRect.width, lessThan(initialSendWidth));
    expect(saveRect.width, greaterThan(sendRect.width));
    expect(
      sendButtonRadius().bottomLeft,
      const Radius.circular(AppSpacing.bentoInnerRadius),
    );
    expect(
      sendButtonRadius().bottomRight,
      const Radius.circular(AppSpacing.bentoOuterRadius),
    );

    final saveBox = tester.widget<Container>(
      find.descendant(of: saveBtn, matching: find.byType(Container)).first,
    );
    final saveRadius =
        (saveBox.decoration! as BoxDecoration).borderRadius! as BorderRadius;
    expect(saveRadius.topLeft, const Radius.circular(AppSpacing.bentoInnerRadius));
    expect(saveRadius.topRight, const Radius.circular(AppSpacing.bentoInnerRadius));
    expect(saveRadius.bottomLeft, const Radius.circular(AppSpacing.bentoOuterRadius));
    expect(saveRadius.bottomRight, const Radius.circular(AppSpacing.bentoInnerRadius));

    // 3. 탭 1개 제거(1개 남음): 버튼 문구가 '저장하기'로 변경
    await tester.tap(find.byKey(const Key('ai_food_remove_1')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: saveBtn, matching: find.text('저장하기')),
      findsOneWidget,
    );

    // 4. 마지막 탭 제거(0개): 저장 버튼 사라지고 전송 버튼이 다시 전체 폭 + 하단 양쪽 외곽 radius(20)로 복원
    await tester.tap(find.byKey(const Key('ai_food_remove_0')));
    await tester.pumpAndSettle();
    expect(saveBtn, findsNothing);
    expect(
      sendButtonRadius().bottomLeft,
      const Radius.circular(AppSpacing.bentoOuterRadius),
    );
    expect(
      sendButtonRadius().bottomRight,
      const Radius.circular(AppSpacing.bentoOuterRadius),
    );
    expect(tester.getRect(sendBtn).width, initialSendWidth);
  });

  testWidgets('AI 사진 첨부는 최대 10장, 텍스트 입력은 최대 1000자로 제한된다', (tester) async {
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
    final geminiController = GeminiSettingsController(preferences: prefs);
    addTearDown(geminiController.dispose);

    final png1x1 = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );

    var cameraCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => PlateToastHost(child: child!),
        home: Scaffold(
          body: AiMealAnalysisPopup(
            dietSettings: DietSettings(),
            geminiController: geminiController,
            onClose: () {},
            onSaveMeals: (_) async {},
            onPickGalleryImages: () async => [
              for (var i = 0; i < 12; i++)
                AiAttachedImage(
                  bytes: png1x1,
                  mimeType: 'image/png',
                  name: 'img_$i.png',
                ),
            ],
            onCaptureCameraImage: () async {
              cameraCalls++;
              return AiAttachedImage(
                bytes: png1x1,
                mimeType: 'image/png',
                name: 'cam_$cameraCalls.png',
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 갤러리에서 12장 선택 시 10장만 첨부되고 경고 안내 표시
    await tester.tap(find.byKey(const Key('ai_gallery_btn')));
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsNWidgets(10));
    expect(find.textContaining('사진은 최대 10장까지 첨부할 수 있습니다'), findsOneWidget);

    // 2. 10장 상태에서 카메라 버튼 탭 시 카메라를 열지 않고 차단
    await tester.tap(find.byKey(const Key('ai_camera_btn')));
    await tester.pumpAndSettle();
    expect(cameraCalls, 0);

    // 3. AI 프롬프트 입력창 최대 글자(1000자) 제한 확인
    await tester.enterText(
      find.byKey(const Key('ai_prompt_input')),
      'a' * 1200,
    );
    await tester.pump();
    final promptField = tester.widget<TextField>(
      find.byKey(const Key('ai_prompt_input')),
    );
    expect(
      promptField.controller?.text.length,
      AiBentoComposer.maxPromptLength,
    );
  });

  test('GeminiService는 웹 검색 미지원 모델(400) 시 에러 없이 일반 분석으로 폴백한다', () async {
    final capturedPayloads = <Map<String, dynamic>>[];
    var callCount = 0;

    final service = GeminiService(
      httpPost: (uri, headers, body, {cancelToken}) async {
        callCount++;
        capturedPayloads.add(jsonDecode(body) as Map<String, dynamic>);
        if (callCount == 1) {
          return GeminiHttpResponse(
            statusCode: 400,
            body: jsonEncode({
              'error': {
                'code': 400,
                'status': 'INVALID_ARGUMENT',
                'message': 'google_search tool is not supported on this model',
              },
            }),
          );
        }
        return GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'finishReason': 'STOP',
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'explanation': '일반 식단 기준으로 계산했습니다.',
                        'foods': [
                          {
                            'name': '닭가슴살',
                            'calories': 165,
                            'carbs': 0,
                            'sugar': 0,
                            'protein': 31,
                            'fat': 3.6,
                            'saturatedFat': 1.0,
                            'transFat': 0,
                            'sodium': 74,
                            'cholesterol': 85,
                            'memo': '100g',
                          },
                        ],
                      }),
                    },
                  ],
                },
              },
            ],
          }),
        );
      },
    );

    final result = await service.analyzeMeals(
      apiKey: 'AIzaTestKey',
      model: 'gemini-1.5-flash',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': '닭가슴살 100g'},
          ],
        },
      ],
      mode: AiEstimationMode.estimate,
      enableGoogleSearch: true,
    );

    expect(callCount, 2);
    expect(capturedPayloads[0]['tools'], [
      {'google_search': <String, dynamic>{}},
    ]);
    expect(capturedPayloads[0].containsKey('generationConfig'), isFalse);
    expect(capturedPayloads[1].containsKey('tools'), isFalse);
    expect(capturedPayloads[1]['generationConfig']['responseSchema'], isNotNull);
    expect(result.webSearchUnavailable, isTrue);
    expect(
      result.webSearchFallbackReason,
      AiWebSearchFallbackReason.modelUnsupported,
    );
    expect(result.foods.single.name, '닭가슴살');
  });

  test('웹 검색 활성화 시 2회 호출(google_search → 구조화 JSON)하고, 비활성화 시 1회만 호출한다',
      () async {
    final toolPayloads = <Map<String, dynamic>>[];
    var toolCalls = 0;
    final toolService = GeminiService(
      httpPost: (uri, headers, body, {cancelToken}) async {
        toolCalls++;
        toolPayloads.add(jsonDecode(body) as Map<String, dynamic>);
        if (toolCalls == 1) {
          return GeminiHttpResponse(
            statusCode: 200,
            body: jsonEncode({
              'candidates': [
                {
                  'finishReason': 'STOP',
                  'groundingMetadata': {
                    'webSearchQueries': ['비비고 통새우 만두 영양성분'],
                  },
                  'content': {
                    'parts': [
                      {
                        'text': '비비고 통새우 만두 1팩 기준 320kcal, 탄수화물 45g, 단백질 14g, 지방 9g입니다.',
                      },
                    ],
                  },
                },
              ],
            }),
          );
        }
        return GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'finishReason': 'STOP',
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'explanation': '공식 영양성분표 기준입니다.',
                        'foods': [
                          {'name': '비비고) 통새우 만두', 'calories': 320},
                        ],
                      }),
                    },
                  ],
                },
              },
            ],
          }),
        );
      },
    );

    final toolResult = await toolService.analyzeMeals(
      apiKey: 'AIzaTestKey',
      model: 'gemini-4-hydrogen',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': '비비고 통새우 만두'},
          ],
        },
      ],
      mode: AiEstimationMode.estimate,
      thinkingConfig: const {'thinkingLevel': 'high'},
      enableGoogleSearch: true,
    );

    expect(toolCalls, 2);
    expect(toolPayloads[0]['tools'], [
      {'google_search': <String, dynamic>{}},
    ]);
    expect(toolPayloads[0].containsKey('generationConfig'), isFalse);
    expect(toolPayloads[1].containsKey('tools'), isFalse);
    expect(toolPayloads[1]['generationConfig']['responseSchema'], isNotNull);
    expect(
      toolPayloads[1]['generationConfig']['thinkingConfig'],
      {'thinkingLevel': 'high'},
    );
    final step2UserParts = toolPayloads[1]['contents'][0]['parts'] as List;
    expect(
      step2UserParts.last['text'].toString(),
      contains('[웹 검색으로 조회한 공식 영양성분 참고 자료]'),
    );
    expect(toolResult.webSearchQueries, ['비비고 통새우 만두 영양성분']);
    expect(toolResult.webSearchUnavailable, isFalse);
    expect(toolResult.foods.single.name, '비비고) 통새우 만두');

    final singleStepPayloads = <Map<String, dynamic>>[];
    final singleStepService = GeminiService(
      httpPost: (uri, headers, body, {cancelToken}) async {
        singleStepPayloads.add(jsonDecode(body) as Map<String, dynamic>);
        return GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'finishReason': 'STOP',
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'explanation': '일반 계산 완료',
                        'foods': [
                          {'name': '닭가슴살', 'calories': 165},
                        ],
                      }),
                    },
                  ],
                },
              },
            ],
          }),
        );
      },
    );

    final singleResult = await singleStepService.analyzeMeals(
      apiKey: 'AIzaTestKey',
      model: 'gemini-4-hydrogen',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': '닭가슴살 100g'},
          ],
        },
      ],
      mode: AiEstimationMode.estimate,
      enableGoogleSearch: false,
    );

    expect(singleStepPayloads.length, 1);
    expect(singleStepPayloads[0].containsKey('tools'), isFalse);
    expect(
      singleStepPayloads[0]['generationConfig']['responseSchema'],
      isNotNull,
    );
    expect(singleResult.webSearchQueries, isEmpty);
    expect(singleResult.foods.single.name, '닭가슴살');
  });

  testWidgets('웹 검색 사용 시 스트리밍 중 검색 상태와 완료 후 웹 검색 참고 배지가 표시된다',
      (tester) async {
    final streamedQueries = <List<String>>[];
    var streamCalls = 0;
    final service = GeminiService(
      httpPostStream: (uri, headers, body, {cancelToken, required onSseData}) async {
        streamCalls++;
        if (streamCalls == 1) {
          onSseData(
            jsonEncode({
              'candidates': [
                {
                  'finishReason': 'STOP',
                  'groundingMetadata': {
                    'webSearchQueries': ['스타벅스 카페 라떼 칼로리'],
                  },
                  'content': {
                    'parts': [
                      {'text': '스타벅스 카페 라떼 그란데 180kcal'},
                    ],
                  },
                },
              ],
            }),
          );
          return const GeminiHttpResponse(statusCode: 200, body: '');
        }
        onSseData(
          jsonEncode({
            'candidates': [
              {
                'finishReason': 'STOP',
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'explanation': '스타벅스 공식 영양성분을 참고해 계산했습니다.',
                        'foods': [
                          {
                            'name': '스타벅스) 카페 라떼',
                            'calories': 180,
                            'carbs': 18,
                            'sugar': 14,
                            'protein': 9,
                            'fat': 8,
                            'saturatedFat': 5,
                            'transFat': 0,
                            'sodium': 130,
                            'cholesterol': 25,
                            'memo': '그란데',
                          },
                        ],
                      }),
                    },
                  ],
                },
              },
            ],
          }),
        );
        return const GeminiHttpResponse(statusCode: 200, body: '');
      },
    );

    final result = await service.analyzeMeals(
      apiKey: 'AIzaTestKey',
      model: 'gemini-2.5-flash',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': '스타벅스 카페 라떼'},
          ],
        },
      ],
      mode: AiEstimationMode.estimate,
      enableGoogleSearch: true,
      onWebSearchUpdate: streamedQueries.add,
    );

    expect(streamCalls, 2);
    expect(streamedQueries, [
      ['스타벅스 카페 라떼 칼로리'],
    ]);
    expect(result.webSearchQueries, ['스타벅스 카페 라떼 칼로리']);

    final promptController = TextEditingController();
    addTearDown(promptController.dispose);

    // 1. 스트리밍 중 웹 검색 상태 문구 표시
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiBentoComposer(
            promptController: promptController,
            attachedImages: const [],
            isLoading: true,
            isWebSearching: true,
            hasFoods: false,
            explanation: '',
            mode: AiEstimationMode.estimate,
            thinkingProfile: GeminiThinkingProfile.forModel('gemini-2.5-flash'),
            selectedThinkingId: 'low',
            onRemoveImage: (_) {},
            onModeChanged: (_) {},
            onThinkingChanged: (_) {},
            onCaptureCamera: () {},
            onPickGallery: () {},
            onSend: () {},
            onStop: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('웹에서 영양성분을 검색하고 있습니다...'), findsOneWidget);

    // 2. 완료 후 웹 검색 참고 배지 표시
    var toggleTapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiBentoComposer(
            promptController: promptController,
            attachedImages: const [],
            isLoading: false,
            isWebSearching: false,
            isWebSearchEnabled: false,
            onWebSearchToggle: () => toggleTapped++,
            webSearchQueries: result.webSearchQueries,
            hasFoods: true,
            explanation: result.explanation,
            mode: AiEstimationMode.estimate,
            thinkingProfile: GeminiThinkingProfile.forModel('gemini-2.5-flash'),
            selectedThinkingId: 'low',
            onRemoveImage: (_) {},
            onModeChanged: (_) {},
            onThinkingChanged: (_) {},
            onCaptureCamera: () {},
            onPickGallery: () {},
            onSend: () {},
            onStop: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai_web_search_badge')), findsOneWidget);
    expect(find.text('웹 검색 참고 · 스타벅스 카페 라떼 칼로리'), findsOneWidget);
    expect(tester.widget<GlobeIcon>(find.byType(GlobeIcon)).isOff, isTrue);
    await tester.tap(find.byKey(const Key('ai_web_search_toggle')));
    expect(toggleTapped, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiBentoComposer(
            promptController: promptController,
            attachedImages: const [],
            isLoading: false,
            isWebSearching: false,
            isWebSearchEnabled: true,
            onWebSearchToggle: () {},
            webSearchQueries: result.webSearchQueries,
            hasFoods: true,
            explanation: result.explanation,
            mode: AiEstimationMode.estimate,
            thinkingProfile: GeminiThinkingProfile.forModel('gemini-2.5-flash'),
            selectedThinkingId: 'low',
            onRemoveImage: (_) {},
            onModeChanged: (_) {},
            onThinkingChanged: (_) {},
            onCaptureCamera: () {},
            onPickGallery: () {},
            onSend: () {},
            onStop: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<GlobeIcon>(find.byType(GlobeIcon)).isOff, isFalse);
  });

  test('모델 한도 초과(429 RESOURCE_EXHAUSTED) 시 재시도 없이 즉시 한도 도달 오류를 반환하고, 웹 검색 한도 초과 시에만 도구 없이 재시도한다',
      () async {
    var modelQuotaCalls = 0;
    final modelQuotaService = GeminiService(
      httpPost: (uri, headers, body, {cancelToken}) async {
        modelQuotaCalls++;
        return GeminiHttpResponse(
          statusCode: 429,
          body: jsonEncode({
            'error': {
              'code': 429,
              'status': 'RESOURCE_EXHAUSTED',
              'message': 'Quota exceeded for quota metric RequestsPerMinute',
            },
          }),
        );
      },
    );

    await expectLater(
      () => modelQuotaService.analyzeMeals(
        apiKey: 'AIzaTestKey',
        model: 'gemini-2.5-flash',
        contents: [
          {
            'role': 'user',
            'parts': [
              {'text': '닭가슴살'},
            ],
          },
        ],
        mode: AiEstimationMode.estimate,
      ),
      throwsA(
        isA<GeminiApiException>()
            .having((e) => e.statusCode, 'statusCode', 429)
            .having(
              (e) => e.message,
              'message',
              'API 요청 한도에 도달했습니다. 잠시 후 다시 시도해 주세요',
            ),
      ),
    );
    expect(modelQuotaCalls, 1);

    var searchQuotaCalls = 0;
    final searchPayloads = <Map<String, dynamic>>[];
    final searchQuotaService = GeminiService(
      httpPost: (uri, headers, body, {cancelToken}) async {
        searchQuotaCalls++;
        searchPayloads.add(jsonDecode(body) as Map<String, dynamic>);
        if (searchQuotaCalls == 1) {
          // 1. 웹검색 세션(google_search): 무료 티어 limit=0 429 반환
          return GeminiHttpResponse(
            statusCode: 429,
            body: jsonEncode({
              'error': {
                'code': 429,
                'status': 'RESOURCE_EXHAUSTED',
                'message':
                    'Quota exceeded for metric: generate_content_free_tier_requests, limit: 0',
              },
            }),
          );
        }
        // 2. 웹검색 우회 후 일반 구조화 분석 정상 완료
        return GeminiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'candidates': [
              {
                'finishReason': 'STOP',
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'explanation': '일반 지식으로 추정했습니다.',
                        'foods': [
                          {
                            'name': '비비고) 통새우 만두',
                            'calories': 400,
                          },
                        ],
                      }),
                    },
                  ],
                },
              },
            ],
          }),
        );
      },
    );

    final fallbackResult = await searchQuotaService.analyzeMeals(
      apiKey: 'AIzaTestKey',
      model: 'gemini-3.1-flash-lite',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': '비비고 통새우 만두'},
          ],
        },
      ],
      mode: AiEstimationMode.estimate,
      enableGoogleSearch: true,
    );
    expect(searchQuotaCalls, 2);
    expect(searchPayloads[0]['tools'], [
      {'google_search': <String, dynamic>{}},
    ]);
    expect(searchPayloads[1].containsKey('tools'), isFalse);
    expect(fallbackResult.webSearchUnavailable, isTrue);
    expect(
      fallbackResult.webSearchFallbackReason,
      AiWebSearchFallbackReason.freeTierBlocked,
    );
    expect(fallbackResult.foods.single.name, '비비고) 통새우 만두');
  });

  test('GeminiSettingsController는 웹 검색 토글 상태를 로컬 설정에 저장하고 복원한다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();

    final controller1 = GeminiSettingsController(preferences: prefs);
    expect(controller1.webSearchEnabled, isFalse);

    await controller1.setWebSearchEnabled(true);
    expect(controller1.webSearchEnabled, isTrue);
    expect(prefs.getBool(PreferenceKeys.aiWebSearchEnabled), isTrue);
    controller1.dispose();

    final controller2 = GeminiSettingsController(preferences: prefs);
    expect(controller2.webSearchEnabled, isTrue);
    controller2.dispose();
  });

  test('웹 검색 429 시 일반 분석을 시도해 성공하면 freeTierBlocked, 연속 429면 한도 초과 오류로 정지한다',
      () async {
    // 1. 웹 검색 429 후 2차 일반 분석 성공 -> freeTierBlocked (총 2회 호출)
    var fallbackCalls = 0;
    final fallbackService = GeminiService(
      httpPost: (uri, headers, body, {cancelToken}) async {
        fallbackCalls++;
        if (fallbackCalls == 1) {
          return GeminiHttpResponse(
            statusCode: 429,
            body: jsonEncode({
              'error': {
                'code': 429,
                'status': 'RESOURCE_EXHAUSTED',
                'message': 'Google Search grounding quota exceeded.',
              },
            }),
          );
        }
        return GeminiHttpResponse(
          statusCode: 200,
          body: _geminiSuccessEnvelope({
            'explanation': '무료 등급 API 키 제한으로 일반 분석했습니다.',
            'foods': [
              {'name': '편의점 신상 디저트', 'calories': 280},
            ],
          }),
        );
      },
    );
    final fallbackResult = await fallbackService.analyzeMeals(
      apiKey: 'AIzaTestKey',
      model: 'gemini-3.1-flash-lite',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': '편의점 신상 디저트'},
          ],
        },
      ],
      mode: AiEstimationMode.estimate,
      enableGoogleSearch: true,
    );
    expect(fallbackCalls, 2);
    expect(fallbackResult.webSearchUnavailable, isTrue);
    expect(
      fallbackResult.webSearchFallbackReason,
      AiWebSearchFallbackReason.freeTierBlocked,
    );
    expect(fallbackResult.foods.single.name, '편의점 신상 디저트');

    // 2. 일반 429 후 2차 일반 분석까지 429로 실패 -> 한도 초과 오류로 정지(총 2회 호출)
    var hardLimitCalls = 0;
    final hardLimitService = GeminiService(
      httpPost: (uri, headers, body, {cancelToken}) async {
        hardLimitCalls++;
        return GeminiHttpResponse(
          statusCode: 429,
          body: jsonEncode({
            'error': {
              'code': 429,
              'status': 'RESOURCE_EXHAUSTED',
              'message':
                  'Quota exceeded for metric: generate_content_paid_tier_input_token_count, limit: 100000',
            },
          }),
        );
      },
    );
    await expectLater(
      () => hardLimitService.analyzeMeals(
        apiKey: 'AIzaTestKey',
        model: 'gemini-3.1-flash-lite',
        contents: [
          {
            'role': 'user',
            'parts': [
              {'text': '편의점 신상 디저트'},
            ],
          },
        ],
        mode: AiEstimationMode.estimate,
        enableGoogleSearch: true,
      ),
      throwsA(
        isA<GeminiApiException>()
            .having((e) => e.statusCode, 'statusCode', 429)
            .having(
              (e) => e.message,
              'message',
              'API 요청 한도에 도달했습니다. 잠시 후 다시 시도해 주세요',
            ),
      ),
    );
    expect(hardLimitCalls, 2);
  });

  testWidgets('웹 검색 버튼은 Gemini API 키만으로 바로 토글된다', (tester) async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'AIzaTestKey',
    });
    final prefs = await PreferencesService.init();
    final geminiController = GeminiSettingsController(preferences: prefs);
    addTearDown(geminiController.dispose);

    await tester.pumpWidget(
      MaterialApp(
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

    expect(tester.widget<GlobeIcon>(find.byType(GlobeIcon)).isOff, isTrue);
    await tester.tap(find.byKey(const Key('ai_web_search_toggle')));
    await tester.pumpAndSettle();
    expect(geminiController.webSearchEnabled, isTrue);
    expect(tester.widget<GlobeIcon>(find.byType(GlobeIcon)).isOff, isFalse);
  });

  testWidgets('웹 검색 미지원 모델 선택 시 버튼이 비활성화되고 탭하면 말풍선으로 안내한다',
      (tester) async {
    final catalog = GeminiModelCatalog.fromJson({
      'defaultModelId': 'no-search-model',
      'models': [
        {
          'id': 'no-search-model',
          'label': 'No Search Model',
          'supportsWebSearch': false,
          'thinkingType': 'none',
        },
        {
          'id': 'search-model',
          'label': 'Search Model',
          'supportsWebSearch': true,
          'thinkingType': 'none',
        },
      ],
    });
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiApiKey: 'AIzaTestKey',
      PreferenceKeys.geminiModel: 'no-search-model',
    });
    final prefs = await PreferencesService.init();
    final geminiController = GeminiSettingsController(
      preferences: prefs,
      modelCatalog: catalog,
    );
    addTearDown(geminiController.dispose);

    await tester.pumpWidget(
      MaterialApp(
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

    // 미지원 모델: 버튼 꺼짐 + 탭해도 활성화되지 않고 말풍선 표시
    expect(tester.widget<GlobeIcon>(find.byType(GlobeIcon)).isOff, isTrue);
    await tester.tap(find.byKey(const Key('ai_web_search_toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(geminiController.webSearchEnabled, isFalse);
    expect(tester.widget<GlobeIcon>(find.byType(GlobeIcon)).isOff, isTrue);
    expect(find.byKey(const Key('ai_web_search_tooltip')), findsOneWidget);
    expect(find.text('선택한 모델은 웹 검색을 지원하지 않습니다'), findsOneWidget);

    // 지원 모델로 전환 후 탭하면 말풍선 없이 정상 활성화
    await geminiController.setModel('search-model');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai_web_search_toggle')));
    await tester.pumpAndSettle();
    expect(geminiController.webSearchEnabled, isTrue);
    expect(tester.widget<GlobeIcon>(find.byType(GlobeIcon)).isOff, isFalse);
    expect(find.byKey(const Key('ai_web_search_tooltip')), findsNothing);
  });

  test('GeminiModelCatalog는 JSON 목록을 파싱하고 삭제된 모델 저장 시 기본 모델로 안전 폴백한다',
      () async {
    final catalog = GeminiModelCatalog.fromJson({
      'defaultModelId': 'gemini-4-hydrogen',
      'models': [
        {
          'id': 'gemini-4-hydrogen',
          'label': 'Gemini 4 Hydrogen',
          'supportsWebSearch': false,
          'thinkingType': 'level',
          'defaultThinkingId': 'low',
          'thinkingOptions': [
            {'id': 'low', 'label': '낮음', 'levelValue': 'low'},
            {'id': 'xhigh', 'label': '최대', 'levelValue': 'xhigh'},
          ],
        },
      ],
    });

    expect(catalog.defaultModelId, 'gemini-4-hydrogen');
    expect(catalog.models.single.label, 'Gemini 4 Hydrogen');
    expect(catalog.models.single.supportsWebSearch, isFalse);
    expect(
      catalog.models.single.thinkingProfile.buildThinkingConfig('xhigh'),
      {'thinkingLevel': 'xhigh'},
    );
    expect(catalog.resolveModelId('removed-old-model'), 'gemini-4-hydrogen');

    SharedPreferences.setMockInitialValues({
      PreferenceKeys.geminiModel: 'removed-old-model',
    });
    final prefs = await PreferencesService.init();
    final controller = GeminiSettingsController(
      preferences: prefs,
      modelCatalog: catalog,
    );
    addTearDown(controller.dispose);
    expect(controller.model, 'gemini-4-hydrogen');
    expect(
      controller.thinkingProfile.options.map((o) => o.id).toList(),
      ['low', 'xhigh'],
    );
  });

  testWidgets('AiStatusBanner는 생각·웹 검색 상태에 따라 전용 애니메이션 아이콘을 전환한다',
      (tester) async {
    Future<void> pumpBanner({
      required bool isWebSearching,
      String streamingThought = '',
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AiStatusBanner(
              isLoading: true,
              isWebSearching: isWebSearching,
              hasFoods: false,
              explanation: '',
              streamingThought: streamingThought,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
    }

    // 1. AI 생각 중 -> DotsScaleRotateIcon
    await pumpBanner(
      isWebSearching: false,
      streamingThought: '칼로리를 계산하는 중...',
    );
    expect(find.byType(DotsScaleRotateIcon), findsOneWidget);
    expect(find.byType(SpinningGlobeIcon), findsNothing);
    expect(find.text('AI가 생각하고 있습니다...'), findsOneWidget);

    // 2. 웹 검색 중 -> SpinningGlobeIcon
    await pumpBanner(
      isWebSearching: true,
    );
    expect(find.byType(SpinningGlobeIcon), findsOneWidget);
    expect(find.byType(DotsScaleRotateIcon), findsNothing);
    expect(find.text('웹에서 영양성분을 검색하고 있습니다...'), findsOneWidget);
  });

  testWidgets('AI 입력창의 예측값·생각깊이·웹검색 버튼을 길게 누르면 어두운 블러 안내 말풍선이 표시되고 탭 동작은 실행되지 않는다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final promptController = TextEditingController();
    addTearDown(promptController.dispose);
    final webSearchTooltipController = PlateTooltipController();
    var webSearchToggleCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: AiBentoComposer(
                promptController: promptController,
                attachedImages: const [],
                isLoading: false,
                isWebSearching: false,
                isWebSearchSupported: false,
                webSearchTooltipController: webSearchTooltipController,
                onWebSearchToggle: () {
                  webSearchToggleCount++;
                  webSearchTooltipController.toggle();
                },
                hasFoods: false,
                explanation: '',
                mode: AiEstimationMode.estimate,
                thinkingProfile:
                    GeminiThinkingProfile.forModel('gemini-4-hydrogen'),
                selectedThinkingId: 'medium',
                onRemoveImage: (_) {},
                onModeChanged: (_) {},
                onThinkingChanged: (_) {},
                onCaptureCamera: () {},
                onPickGallery: () {},
                onSend: () {},
                onStop: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 예측값 드롭다운 롱프레스
    await tester.longPress(find.byKey(const Key('ai_mode_dropdown')));
    await tester.pumpAndSettle();
    final modeBubble = find.byKey(const Key('ai_mode_help_tooltip'));
    expect(modeBubble, findsOneWidget);
    expect(
      find.textContaining('영양성분 입력 방식이에요.'),
      findsOneWidget,
    );
    expect(
      find.descendant(of: modeBubble, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );
    expect(find.byKey(const Key('ai_mode_blank')), findsNothing);

    // 2. 생각 깊이 드롭다운 롱프레스 (이전 툴팁 닫기)
    await tester.tap(modeBubble);
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('ai_thinking_dropdown')));
    await tester.pumpAndSettle();
    final thinkingBubble = find.byKey(const Key('ai_thinking_help_tooltip'));
    expect(thinkingBubble, findsOneWidget);
    expect(find.textContaining('AI 추론 깊이예요.'), findsOneWidget);
    expect(
      find.descendant(
        of: thinkingBubble,
        matching: find.byType(BackdropFilter),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('ai_thinking_high')), findsNothing);

    // 3. 웹 검색 토글(미지원 모델) 탭 -> 기존 밝은 안내 말풍선 유지
    await tester.tap(thinkingBubble);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai_web_search_toggle')));
    await tester.pumpAndSettle();
    expect(webSearchToggleCount, 1);
    expect(find.byKey(const Key('ai_web_search_tooltip')), findsOneWidget);

    // 4. 웹 검색 토글 롱프레스 -> 어두운 블러 안내 말풍선 표시 및 기존 미지원 말풍선 닫힘
    await tester.longPress(find.byKey(const Key('ai_web_search_toggle')));
    await tester.pumpAndSettle();
    expect(webSearchToggleCount, 1);
    final webHelpBubble = find.byKey(const Key('ai_web_search_help_tooltip'));
    expect(webHelpBubble, findsOneWidget);
    expect(
      find.textContaining('현재 선택한 모델은 지원하지 않아요.'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: webHelpBubble,
        matching: find.byType(BackdropFilter),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('ai_web_search_tooltip')), findsNothing);
  });

  test('SSE 웹 검색 중 thought 청크가 있으면 onThoughtUpdate가 실시간 호출되고 thinkingConfig가 포함된다',
      () async {
    final payloads = <Map<String, dynamic>>[];
    final streamedThoughts = <String>[];
    var callCount = 0;

    final service = GeminiService(
      httpPostStream: (uri, headers, body, {required onSseData, cancelToken}) async {
        callCount++;
        payloads.add(jsonDecode(body) as Map<String, dynamic>);
        if (callCount == 1) {
          onSseData(jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'thought': true, 'text': '프레드 피자 공식 영양성분표를 검색 중...'},
                  ],
                },
              },
            ],
          }));
          onSseData(jsonEncode({
            'candidates': [
              {
                'finishReason': 'STOP',
                'groundingMetadata': {
                  'webSearchQueries': ['프레드 피자 콤비네이션 영양성분'],
                },
                'content': {
                  'parts': [
                    {'text': '1조각 기준 280kcal'},
                  ],
                },
              },
            ],
          }));
          return const GeminiHttpResponse(statusCode: 200, body: '');
        }
        onSseData(jsonEncode({
          'candidates': [
            {
              'finishReason': 'STOP',
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'explanation': '웹 검색 결과 기준입니다.',
                      'foods': [
                        {'name': '프레드 피자 콤비네이션', 'calories': 280},
                      ],
                    }),
                  },
                ],
              },
            },
          ],
        }));
        return const GeminiHttpResponse(statusCode: 200, body: '');
      },
    );

    final result = await service.analyzeMeals(
      apiKey: 'AIzaTestKey',
      model: 'gemini-4-hydrogen',
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': '프레드 피자 콤비네이션'},
          ],
        },
      ],
      mode: AiEstimationMode.estimate,
      thinkingConfig: const {'thinkingLevel': 'low'},
      enableGoogleSearch: true,
      onThoughtUpdate: streamedThoughts.add,
    );

    expect(callCount, 2);
    expect(
      payloads[0]['generationConfig']['thinkingConfig'],
      {'thinkingLevel': 'low', 'includeThoughts': true},
    );
    expect(streamedThoughts, ['프레드 피자 공식 영양성분표를 검색 중...']);
    expect(result.webSearchQueries, ['프레드 피자 콤비네이션 영양성분']);
    expect(result.foods.single.name, '프레드 피자 콤비네이션');
  });

  testWidgets('AiBentoComposer 내 모델 드롭다운에서 모델을 변경할 수 있다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    final controller = GeminiSettingsController(preferences: prefs);
    addTearDown(controller.dispose);
    final promptController = TextEditingController();
    addTearDown(promptController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => AiBentoComposer(
                promptController: promptController,
                attachedImages: const [],
                isLoading: false,
                hasFoods: false,
                explanation: '',
                mode: controller.estimationMode,
                thinkingProfile: controller.thinkingProfile,
                selectedThinkingId: controller.selectedThinkingId,
                availableModels: controller.availableModels,
                selectedModelId: controller.model,
                onModelChanged: controller.setModel,
                onRemoveImage: (_) {},
                onModeChanged: controller.setEstimationMode,
                onThinkingChanged: controller.setThinkingId,
                onCaptureCamera: () {},
                onPickGallery: () {},
                onSend: () {},
                onStop: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('gemini_model_dropdown')), findsOneWidget);
    await tester.tap(find.byKey(const Key('gemini_model_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('gemini_model_option_gemini-4-hydrogen')),
    );
    await tester.pumpAndSettle();

    expect(controller.model, 'gemini-4-hydrogen');
  });
}
