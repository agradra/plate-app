# 개발 가이드

## 로컬 실행 및 테스트

```powershell
# 의존성 설치
mise exec -- flutter pub get

# 앱 실행
mise exec -- flutter run

# 정적 분석 및 테스트
mise exec -- flutter analyze
mise exec -- flutter test

# Android 릴리즈 APK 빌드
mise exec -- flutter build apk --release
```

## Git 훅 활성화

다른 환경에서 새로 클론한 뒤 1회 실행합니다.

```powershell
git config core.hooksPath .githooks
```

- `commit-msg`: Conventional Commits 형식 검사 (`feat:`, `fix:`, `refactor:`, `chore:` 등)
- `pre-push`: `vX.Y.Z` 형식 외의 태그 푸시 차단

## 릴리즈

`vX.Y.Z` 형식의 태그를 푸시하면 GitHub Actions(`.github/workflows/release.yml`)가 자동으로 분석·테스트·APK 빌드·Release 발행 및 `main` 브랜치의 `pubspec.yaml` 버전 동기화를 수행합니다.

```powershell
git tag v1.0.0
git push origin v1.0.0
```

| GitHub Secret | 설명 |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64로 인코딩된 Android 서명 키스토어(`.jks`) |
| `ANDROID_KEYSTORE_PASSWORD` | 키스토어 비밀번호 |
| `ANDROID_KEY_ALIAS` | 키 별칭 |
| `ANDROID_KEY_PASSWORD` | 키 비밀번호 |

## 유틸리티

- `tools/check_gemini_models.py`: `assets/data/gemini_models.json`에 등록된 모델의 API 사용 가능 여부를 일괄 조회
