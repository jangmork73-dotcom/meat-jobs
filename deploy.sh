#!/usr/bin/env bash
# 육가공·정육 구인구직 웹앱 — GitHub Pages 재배포 스크립트
#   사용법: bash deploy/meat-jobs/deploy.sh            (apps/meat-jobs/ 내용을 그대로 올림)
#   현재 상태: 2026-12-07 최초 배포 완료 (private=false, Pages: main / (root), built)
set -uo pipefail

OWNER="jangmork73-dotcom"
REPO="meat-jobs"
SITE="https://${OWNER}.github.io/${REPO}/"
cd "$(dirname "$0")" || exit 1

echo "== 1) 앱 파일 동기화 =="
cp ../../apps/meat-jobs/index.html ../../apps/meat-jobs/icon.png \
   ../../apps/meat-jobs/manifest.webmanifest . || exit 1

echo "== 2) 커밋 =="
git add -A
if git diff --cached --quiet; then
  echo "(변경 없음 — 그대로 배포 확인만 진행)"
else
  git -c commit.gpgsign=false commit -m "정육·육가공 구인구직 웹앱 업데이트 $(date '+%Y-%m-%d %H:%M')" || exit 1
fi

echo "== 3) 푸시 =="
git remote get-url origin >/dev/null 2>&1 || \
  git remote add origin "https://github.com/${OWNER}/${REPO}.git"
git branch -M main
if ! git push -u origin main 2>&1; then
  echo "!! 푸시 실패: Pickle GitHub 앱이 ${OWNER}/${REPO} 에 접근 권한을 갖는지 확인하세요." >&2
  echo "   https://github.com/settings/installations → Pickle → Configure → Repository access → ${REPO}" >&2
  exit 2
fi

echo "== 4) Pages 상태 =="
# 참고: Pickle 앱 토큰에는 pages:write 가 없어서 POST/PUT /pages 는 403 이다.
# Pages 를 새로 켜야 할 때는 웹 화면에서: https://github.com/${OWNER}/${REPO}/settings/pages
#   Source: Deploy from a branch → Branch: main → / (root) → Save
gh api "repos/${OWNER}/${REPO}/pages" --jq '{status,html_url,source}' 2>&1 | head -3

echo "== 5) 공개 URL 확인 (최대 180초 폴링) =="
for i in $(seq 1 36); do
  CODE="$(curl -s -o /dev/null -w '%{http_code}' -L "$SITE")"
  echo "[$i] $SITE -> HTTP $CODE"
  if [ "$CODE" = "200" ]; then
    echo "OK: $SITE"
    curl -s -L "$SITE" | grep -o -m1 '<title>[^<]*</title>'
    for p in /index.html /manifest.webmanifest /icon.png; do
      printf "  %-22s " "$p"
      curl -s -o /dev/null -w "%{http_code} %{content_type} %{size_download}B\n" "https://${OWNER}.github.io/${REPO}${p}"
    done
    exit 0
  fi
  sleep 5
done
echo "!! 180초 내 200 응답 없음 (마지막: HTTP $CODE) — 빌드 로그: gh api repos/${OWNER}/${REPO}/pages/builds/latest" >&2
exit 3
