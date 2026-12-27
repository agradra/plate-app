# 개발자 관리 데이터 폴더 (`assets/data/`)

앱 업데이트 시 주기적으로 편집하는 정적 데이터 파일을 모아두는 폴더입니다.

## `gemini_models.json`
설정 탭의 Gemini 모델 드롭다운 목록과 각 모델의 생각 깊이(thinking) 옵션을 정의합니다.
- 새 모델 추가/삭제 시 `models` 배열을 수정하면 Dart 코드 수정 없이 바로 반영됩니다.
- 기존 사용자가 선택해 둔 모델이 목록에서 제거되면 자동으로 `defaultModelId`로 폴백됩니다.
- 등록된 모든 모델이 실제 Gemini API에서 사용 가능한지 일괄 조회하려면 아래 스크립트를 실행하세요:

```powershell
uv run python tools/check_gemini_models.py
```
