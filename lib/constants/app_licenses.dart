import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 앱 정보 메타데이터 상수 및 플랫폼 버전 조회 헬퍼
abstract final class AppInfoMetadata {
  static const String appName = 'PLATE';
  static const String developer = 'agradra';
  static const String sourceRepoUrl = 'https://github.com/agradra/plate-app';
  static const String sourceRepoLabel = 'github.com/agradra/plate-app';

  static const String _fallbackVersion = '1.0.0';
  static const String _fallbackBuildNumber = '1';

  static String _version = _fallbackVersion;
  static String _buildNumber = _fallbackBuildNumber;
  static bool _loaded = false;

  static bool get isLoaded => _loaded;
  static String get version => _version;
  static String get buildNumber => _buildNumber;
  static String get versionWithBuild => '$_version ($_buildNumber)';

  /// 실제 빌드된 플랫폼(Android/iOS 등)의 버전·빌드 번호를 런타임에 조회합니다.
  static Future<void> loadFromPlatform() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) {
        _version = info.version;
      }
      if (info.buildNumber.isNotEmpty) {
        _buildNumber = info.buildNumber;
      }
      _loaded = true;
    } catch (_) {
      // 테스트 환경 등 플랫폼 채널 미지원 시 기본값 유지
    }
  }
}

/// 서드파티 오픈소스 / 디자인 크레딧 라이선스 항목
class ThirdPartyLicenseEntry {
  const ThirdPartyLicenseEntry({
    required this.name,
    required this.licenseBadge,
    required this.url,
    required this.usage,
    required this.licenseText,
  });

  final String name;
  final String licenseBadge;
  final String url;
  final String usage;
  final String licenseText;
}

const List<ThirdPartyLicenseEntry> kThirdPartyLicenses = [
  ThirdPartyLicenseEntry(
    name: 'Lucide',
    licenseBadge: 'ISC',
    url: 'https://lucide.dev',
    usage: '벡터 UI 아이콘 패스',
    licenseText: '''ISC License

Copyright (c) for portions of Lucide are held by Cole Bemis 2013-2023 as part of Feather (MIT).
All other copyright (c) for Lucide are held by Lucide Contributors 2025.

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.''',
  ),
  ThirdPartyLicenseEntry(
    name: 'shadcn/ui',
    licenseBadge: 'MIT',
    url: 'https://ui.shadcn.com',
    usage: 'UI 레이아웃 · 컴포넌트 디자인 참고',
    licenseText: '''MIT License

Copyright (c) 2023 shadcn

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.''',
  ),
  ThirdPartyLicenseEntry(
    name: 'Animate UI',
    licenseBadge: 'MIT + Commons Clause',
    url: 'https://animate-ui.com',
    usage: '인터랙션 · 모션 디자인 참고',
    licenseText: '''MIT License (with Commons Clause)

Copyright (c) Animate UI Contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

Commons Clause Restriction Condition v1.0:
The Software is provided to you by the Licensor under the License, as defined
above, subject to the following condition. Without limiting other conditions
in the License, the grant of rights under the License will not include, and
the License does not grant to you, the right to Sell the Software.''',
  ),
];

bool _licensesRegistered = false;

/// Flutter [LicenseRegistry]에 앱 내 서드파티 크레딧 라이선스를 1회 등록
void registerAppThirdPartyLicenses() {
  if (_licensesRegistered) return;
  _licensesRegistered = true;

  for (final entry in kThirdPartyLicenses) {
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(
        <String>[entry.name],
        '${entry.url}\n${entry.usage}\n\n${entry.licenseText}',
      );
    });
  }
}
