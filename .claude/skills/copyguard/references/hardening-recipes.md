# Hardening Recipes — 실제 보호 스니펫

생성 시 사용자 스택(Apache/Nginx/Next.js/정적)에 맞춰 변형. **서버 설정은 자동 적용 금지 — 사용자 검토 후 배포.**

## 1. AI 크롤러 옵트아웃 (레버 큼·부작용 적음)

`/robots.txt`:
```
User-agent: GPTBot
Disallow: /
User-agent: CCBot
Disallow: /
User-agent: Google-Extended
Disallow: /
User-agent: anthropic-ai
Disallow: /
User-agent: ClaudeBot
Disallow: /
User-agent: PerplexityBot
Disallow: /
```
`/ai.txt` (신생 표준, 보조):
```
# AI usage policy
User-Agent: *
Disallow: /
```
`<head>`: `<meta name="robots" content="noai, noimageai">`
※ 한계: 준수는 자율. 악성 스크래퍼는 무시 → WAF(2번)와 병행.

## 2. 핫링크 차단

Apache `.htaccess`:
```apache
RewriteEngine On
RewriteCond %{HTTP_REFERER} !^$
RewriteCond %{HTTP_REFERER} !^https?://(www\.)?MYDOMAIN\.com [NC]
RewriteRule \.(jpg|jpeg|png|gif|webp|svg|mp4)$ - [F,NC,L]
```
Nginx:
```nginx
location ~* \.(jpg|jpeg|png|gif|webp|svg|mp4)$ {
  valid_referers none blocked MYDOMAIN.com *.MYDOMAIN.com;
  if ($invalid_referer) { return 403; }
}
```

## 3. 프레이밍/임베드 차단 (클릭재킹·무단 iframe)

응답 헤더:
```
Content-Security-Policy: frame-ancestors 'self'
X-Frame-Options: SAMEORIGIN
```
Next.js `next.config` headers()에 추가. (단, 의도적 임베드 페이지는 예외.)

## 4. 콘텐츠 카나리 토큰 (탐지·입증의 핵심)

각 페이지에 *보이지 않는 고유 표식*을 심고, 주기적으로 웹 전체에서 검색해 클론을 잡는다.
- zero-width 표식(본문 사이에 삽입, 화면엔 안 보임):
```html
<span style="display:none">cg-7f3a-9b21</span>
```
또는 zero-width chars(​‌‍) 시퀀스로 문장에 인코딩.
- hidden meta: `<meta name="cg-canary" content="cg-7f3a-9b21">`
- 모니터링: Google Alerts / 검색에 고유 문구·`cg-7f3a-9b21` 등록 → 복제본이 같이 긁히면 알림.
※ 효과: 차단이 아니라 **발견 + 소유 입증**. DMCA의 증거가 됨.

## 5. 이미지 워터마크
- 가시: 모서리 로고/도메인 텍스트.
- 비가시(스테가노) + EXIF 저작권/소유자 필드 기입.
- 표지용 1장은 저해상도 공개, 원본은 보호.

## 6. 코드 노출 최소화
- 프로덕션 소스맵 비활성(또는 비공개 업로드). 빌드시 `productionBrowserSourceMaps:false`(Next).
- HTML 주석에서 내부경로·관리자·TODO 제거. 디렉토리 리스팅 off.
- 번들에 비밀 금지(서버 전용 키는 서버에서만).

## 7. DMCA 준비 (입증→테이크다운)
- 푸터에 저작권 고지 + 이용약관(무단복제 금지) + 연락 경로.
- 저작물 등록(미: USPTO/Copyright Office, 한: 한국저작권위원회) — 분쟁 시 강력.
- 테이크다운 템플릿:
```
To: [호스트/플랫폼 DMCA agent]
Subject: DMCA Takedown Notice

저는 [원저작물 URL]의 저작권자입니다. 아래 URL이 제 콘텐츠를 무단 복제했습니다: [침해 URL].
원본 식별: [카나리/등록번호/게시일]. 선의로 무단사용임을 믿으며, 본 통지 내용이 정확함을 (위증 시 처벌 감수하에) 확인합니다.
연락처: [이름/이메일/서명/날짜]
```
주요 채널: 호스팅사 abuse, Cloudflare, Google(검색 결과 제거), 도메인 등록사.

## 9. 노출 데이터 엔드포인트 잠그기 (★ 유일한 진짜 100% 차단)
브라우저에 *렌더된* 건 못 막지만, **인증 뒤 엔드포인트는 서버가 안 주면 100% 안 나간다.** 그래서 지킬 데이터는 클라로 보내지 말고 서버 뒤에 둔다.
- **민감 엔드포인트에 인증/인가 강제**: 세션·토큰·역할 검사. 없으면 401/403. (UI 게이트만 믿지 말 것 — API도 게이트.)
  ```ts
  // 예: Next route handler
  export async function GET(req: Request) {
    const user = await getSession(req);
    if (!user) return new Response("Unauthorized", { status: 401 });
    return Response.json(scopeToUser(data, user)); // 본인 것만, 최소 필드
  }
  ```
- **최소 필드만 반환**: 이메일·내부 ID·비공개 컬럼 빼고 필요한 것만(over-fetch 금지).
- **페이지네이션/limit 강제**: 전체 덤프 방지(한 번에 N개·커서).
- **rate limit**: IP/계정당 분당 요청 상한.
- **공개여야 하는 데이터**(블로그 목록 등)는 어차피 공개이므로 카나리(4)+AI옵트아웃(1)으로, *민감*만 인증 뒤로.
- 점검: UI에서 막힌 데이터를 주는 엔드포인트를 토큰 없이 curl → 데이터 나오면 ❌.

## 8. 복사 마찰 (⚠️ 보안 아님 — 신중히)
원하면 제공하되 **반드시 경고**: 1초면 우회(개발자도구·소스보기·JS off), SEO·스크린리더·정상 사용자 복사 불편. "약한 마찰"로만.
```css
/* 특정 보호 영역에만, 전체 본문엔 비권장 */
.cg-noselect { user-select: none; -webkit-user-select: none; }
```
```js
el.addEventListener("contextmenu", (e) => e.preventDefault());
```
권장: 본문 전체엔 적용하지 말 것. 차라리 4(카나리)+1(AI옵트아웃)+7(DMCA)에 투자.
