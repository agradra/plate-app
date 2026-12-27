import '../../models/ai_meal_models.dart';

/// Gemini 식단 분석용 시스템 프롬프트, JSON 스키마, 참고 자료 주입 빌더
abstract final class GeminiPrompts {
  static const String webSearchInstruction =
      '당신은 한국 식품·프랜차이즈·편의점·시판 가공식품의 공식 영양성분표를 조사하는 리서치 도우미입니다. '
      '사용자가 입력한 음식이나 사진에 대해 반드시 Google Search를 사용해 각 제품의 공식 1회 제공량(또는 총 내용량) 기준 '
      '열량(kcal), 탄수화물(g), 당류(g), 단백질(g), 지방(g), 포화지방(g), 트랜스지방(g), 나트륨(mg), 콜레스테롤(mg)과 '
      '제품명·브랜드·용량을 한국어 텍스트로 간결하게 정리하세요. '
      '공식 영양성분표를 찾지 못한 항목은 "검색 결과 없음"으로 표시하세요.';

  static String buildSystemInstruction({
    required AiEstimationMode mode,
  }) {
    final modeRule = mode == AiEstimationMode.estimate
        ? '분량이나 조리법이 정확히 명시되지 않아도 일반적인 1인분(한국 식단 기준) 평균 영양성분을 바탕으로 모든 영양소 필드를 합리적으로 추정해 채워 넣으세요. 실제로 0에 가까운 성분이 아닌 이상, 모른다는 이유로 0을 채우지 마세요.'
        : '특정 영양소 수치가 애매하거나 확실하지 않을 때는 0으로 채우지 말고 해당 필드를 반드시 null로 비워 두세요.';

    return '''
<core_rules>
당신은 한국 식단 전문 영양 분석 도우미입니다. 사용자가 입력한 음식 설명이나 사진을 분석해 반드시 지정된 JSON 스키마로만 응답하세요.
- [웹 검색으로 조회한 공식 영양성분 참고 자료가 함께 제공된 경우] 해당 공식 영양성분 수치를 최우선 근거로 반영하고, 확인되지 않은 항목만 아래 규칙에 따라 처리하세요.
- 음식은 한 개 이상일 수 있으며, 여러 음식이 포함된 경우 foods 배열에 음식별로 각각 항목을 나누어 담으세요.
- 각 음식의 재료와 조리법에 맞게 음식별 고유한 영양소를 개별적으로 추정하세요. 서로 다른 음식에 동일한 영양소 수치를 복사해 넣지 마세요.
- 모든 음식은 영양학적 일관성을 지켜야 합니다: calories ≈ carbs*4 + protein*4 + fat*9, sugar <= carbs, saturatedFat + transFat <= fat.
- 사용자가 기존 입력된 음식의 수정이나 보완을 요청하는 답장을 보낸 경우, 최초 사용자 입력과 수정 요청을 반영한 전체 foods 배열을 반환하세요. 기존 목록에 비현실적이거나 누락된 수치가 있다면 그대로 복사하지 말고 올바르게 다시 계산하세요.
- $modeRule
- 특정 기업·프랜차이즈·유명 카페/식당(예: 스타벅스, 맥도날드, 서브웨이 등)의 제품이나 메뉴인 경우 음식 이름은 "브랜드명) 메뉴명" 형식으로 작성하세요(예: "스타벅스) 카페 라떼"). 브랜드가 특정되지 않는 일반 음식은 메뉴명만 작성하세요.
- explanation에는 분석 근거, 가정한 분량, 안내 사항을 한국어로 1~3문장으로 간결하게 작성하세요.
- memo는 "…입니다", "…기준입니다" 같은 서술형 문장을 쓰지 말고, 분량·조리법·옵션 등 핵심 정보만 아주 짧은 단어나 구(예: "150g", "불에 튀김", "1공기", "아이스 그란데")로 작성하세요. 불필요하면 빈 문자열로 두세요.
</core_rules>
''';
  }

  static Map<String, dynamic> buildResponseSchema({
    required AiEstimationMode mode,
  }) {
    final isEstimate = mode == AiEstimationMode.estimate;
    Map<String, dynamic> numberField(String description) => {
          'type': 'NUMBER',
          'nullable': !isEstimate,
          'description': description,
        };

    return {
      'type': 'OBJECT',
      'propertyOrdering': ['explanation', 'foods'],
      'properties': {
        'explanation': {
          'type': 'STRING',
          'description': '사용자에게 보여줄 간결한 분석 설명, 가정한 분량 및 안내',
        },
        'foods': {
          'type': 'ARRAY',
          'items': {
            'type': 'OBJECT',
            'propertyOrdering': [
              'name',
              'calories',
              'carbs',
              'sugar',
              'protein',
              'fat',
              'saturatedFat',
              'transFat',
              'sodium',
              'cholesterol',
              'memo',
            ],
            'properties': {
              'name': {
                'type': 'STRING',
                'description': '음식 이름',
              },
              'calories':
                  numberField('총 열량 (kcal, carbs*4 + protein*4 + fat*9와 일관)'),
              'carbs': numberField('탄수화물 (g)'),
              'sugar': numberField('당류 (g, 탄수화물 이하)'),
              'protein': numberField('단백질 (g)'),
              'fat': numberField('지방 (g)'),
              'saturatedFat': numberField('포화지방 (g, 지방 이하)'),
              'transFat': numberField('트랜스지방 (g, 지방 이하)'),
              'sodium': numberField('나트륨 (mg)'),
              'cholesterol': numberField('콜레스테롤 (mg)'),
              'memo': {
                'type': 'STRING',
                'nullable': true,
                'description': '선택적 초간단 키워드 메모',
              },
            },
            'required': isEstimate
                ? [
                    'name',
                    'calories',
                    'carbs',
                    'sugar',
                    'protein',
                    'fat',
                    'saturatedFat',
                    'transFat',
                    'sodium',
                    'cholesterol',
                  ]
                : ['name'],
          },
        },
      },
      'required': ['explanation', 'foods'],
    };
  }

  static List<Map<String, dynamic>> appendReferenceContextToContents(
    List<Map<String, dynamic>> contents,
    String referenceText,
  ) {
    final trimmed = referenceText.trim();
    if (trimmed.isEmpty || contents.isEmpty) return contents;
    final cloned = [
      for (final item in contents) Map<String, dynamic>.from(item),
    ];
    final targetIndex = cloned.lastIndexWhere((c) => c['role'] == 'user');
    final idx = targetIndex >= 0 ? targetIndex : cloned.length - 1;
    final existingParts = cloned[idx]['parts'];
    final nextParts = existingParts is List
        ? List<dynamic>.from(existingParts)
        : <dynamic>[];
    nextParts.add({
      'text':
          '[웹 검색으로 조회한 공식 영양성분 참고 자료]\n$trimmed\n\n위 공식 참고 자료를 최우선 근거로 사용해 최종 JSON 식단 분석 결과를 작성하세요.',
    });
    cloned[idx]['parts'] = nextParts;
    return cloned;
  }
}
