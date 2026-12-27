#!/usr/bin/env python3
"""assets/data/gemini_models.json에 등록된 모든 Gemini 모델의 API 사용 가능 여부를 조회합니다.

사용 예시:
  uv run python tools/check_gemini_models.py --api-key YOUR_API_KEY
  uv run python tools/check_gemini_models.py  # .env 또는 GEMINI_API_KEY 환경변수 사용
"""

from __future__ import annotations

import argparse
import json
import os
import pathlib
import sys
import urllib.error
import urllib.parse
import urllib.request

DEFAULT_MODELS_JSON = pathlib.Path("assets/data/gemini_models.json")
API_BASE = "https://generativelanguage.googleapis.com/v1beta/models"


def load_env_file(path: pathlib.Path) -> dict[str, str]:
    values: dict[str, str] = {}
    if not path.is_file():
        return values
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("export "):
            line = line[len("export ") :].strip()
        if "=" not in line:
            continue
        key, val = line.split("=", 1)
        key = key.strip()
        val = val.strip()
        if len(val) >= 2 and val[0] == val[-1] and val[0] in {"'", '"'}:
            val = val[1:-1]
        if key:
            values[key] = val
    return values


def resolve_api_key(cli_key: str, env_file: pathlib.Path | None) -> str:
    if cli_key.strip():
        return cli_key.strip()
    env_val = os.environ.get("GEMINI_API_KEY", "").strip()
    if env_val:
        return env_val

    candidates = (
        [env_file]
        if env_file is not None
        else [
            pathlib.Path(".env"),
            pathlib.Path(__file__).resolve().parent.parent / ".env",
        ]
    )
    for candidate in candidates:
        parsed = load_env_file(candidate)
        key = parsed.get("GEMINI_API_KEY", "").strip()
        if key:
            return key
    return ""


def check_model(model_id: str, api_key: str, timeout: float) -> dict[str, object]:
    normalized = model_id.strip()
    if normalized.startswith("models/"):
        normalized = normalized[len("models/") :]

    url = (
        f"{API_BASE}/{urllib.parse.quote(normalized, safe='')}"
        f"?key={urllib.parse.quote(api_key, safe='')}"
    )
    req = urllib.request.Request(url, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            methods = data.get("supportedGenerationMethods") or []
            supports_gen = "generateContent" in methods
            status = "OK" if supports_gen else "NO_GENERATE"
            thinking = data.get("thinking")
            thinking_str = (
                "yes"
                if thinking is True
                else ("no" if thinking is False else "-")
            )
            in_lim = data.get("inputTokenLimit") or "-"
            out_lim = data.get("outputTokenLimit") or "-"
            temp = data.get("temperature")
            max_temp = data.get("maxTemperature")
            if temp is not None and max_temp is not None:
                temp_str = f"{temp}/{max_temp}"
            elif temp is not None:
                temp_str = str(temp)
            else:
                temp_str = "-"
            return {
                "id": normalized,
                "status": status,
                "version": str(data.get("version") or "-"),
                "thinking": thinking_str,
                "limits": f"{in_lim}/{out_lim}",
                "temp": temp_str,
                "displayName": str(data.get("displayName") or "-"),
                "detail": "",
                "raw": data,
            }
    except urllib.error.HTTPError as e:
        body_text = ""
        try:
            body_text = e.read().decode("utf-8", errors="replace")
            err_json = json.loads(body_text)
            msg = err_json.get("error", {}).get("message") or body_text
        except Exception:
            msg = body_text or str(e.reason)
        return {
            "id": normalized,
            "status": f"HTTP {e.code}",
            "version": "-",
            "thinking": "-",
            "limits": "-",
            "temp": "-",
            "displayName": "-",
            "detail": msg.replace("\n", " ")[:100],
            "raw": None,
        }
    except Exception as e:
        return {
            "id": normalized,
            "status": "ERROR",
            "version": "-",
            "thinking": "-",
            "limits": "-",
            "temp": "-",
            "displayName": "-",
            "detail": str(e)[:100],
            "raw": None,
        }


def main() -> int:
    parser = argparse.ArgumentParser(
        description="gemini_models.json의 모든 모델을 Gemini API로 일괄 조회합니다.",
    )
    parser.add_argument(
        "--api-key",
        default="",
        help="Gemini API 키 (미지정 시 GEMINI_API_KEY 환경변수 또는 .env 파일 사용)",
    )
    parser.add_argument(
        "--env-file",
        type=pathlib.Path,
        default=None,
        help="읽을 .env 파일 경로 (기본: 현재 폴더 또는 프로젝트 루트의 .env)",
    )
    parser.add_argument(
        "--models-file",
        type=pathlib.Path,
        default=DEFAULT_MODELS_JSON,
        help="모델 카탈로그 JSON 경로 (기본: assets/data/gemini_models.json)",
    )
    parser.add_argument(
        "--timeout",
        type=float,
        default=10.0,
        help="모델별 요청 타임아웃(초, 기본: 10)",
    )
    parser.add_argument(
        "--raw",
        action="store_true",
        help="각 모델의 API 원시 JSON 응답 전체도 함께 출력",
    )
    args = parser.parse_args()

    api_key = resolve_api_key(args.api_key, args.env_file)
    if not api_key:
        print(
            "오류: --api-key 옵션, GEMINI_API_KEY 환경변수 또는 .env 파일의 GEMINI_API_KEY를 지정하세요.",
            file=sys.stderr,
        )
        return 2

    if not args.models_file.exists():
        print(f"오류: 파일을 찾을 수 없습니다: {args.models_file}", file=sys.stderr)
        return 2

    catalog = json.loads(args.models_file.read_text(encoding="utf-8"))
    models = catalog.get("models") or []
    if not models:
        print("오류: models 목록이 비어 있습니다.", file=sys.stderr)
        return 2

    results: list[dict[str, object]] = []
    for item in models:
        model_id = str(item.get("id") or "").strip()
        if not model_id:
            continue
        results.append(check_model(model_id, api_key, args.timeout))

    print(
        f"{'MODEL ID':<24} {'STATUS':<10} {'VER':<10} {'THINK':<6} {'IN/OUT TOKENS':<16} {'TEMP':<9} {'DISPLAY NAME / DETAIL'}"
    )
    print("-" * 112)
    unavailable = 0
    for r in results:
        if r["status"] != "OK":
            unavailable += 1
        tail = r["displayName"] if r["status"] == "OK" else r["detail"]
        print(
            f"{r['id']:<24} {r['status']:<10} {r['version']:<10} {r['thinking']:<6} {r['limits']:<16} {r['temp']:<9} {tail}"
        )

    print("-" * 112)
    print(f"총 {len(results)}개 중 사용 가능 {len(results) - unavailable}개, 불가 {unavailable}개")
    if args.raw:
        for r in results:
            if r["raw"] is not None:
                print(f"\n=== {r['id']} ===")
                print(json.dumps(r["raw"], ensure_ascii=False, indent=2))
    return 1 if unavailable > 0 else 0


if __name__ == "__main__":
    raise SystemExit(main())
