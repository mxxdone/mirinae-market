# 미리내 마켓

전통시장 상품을 비교하고 예약 구매한 뒤 당일 매장에서 수령하는 서비스다. 판매자는 당일 판매와 수령을 관리한다. 결제와 환불은 모의로 처리한다.

백엔드는 Java 21·Spring Boot·PostgreSQL·Redis, 프런트엔드는 React·TypeScript·Vite를 사용한다.

## 로컬 실행

JDK 21, Node.js 24, Linux 컨테이너를 실행할 수 있는 Docker와 Compose가 필요하다. 아래 명령은 Windows PowerShell 기준이다.

**백엔드**는 저장소 루트에서 실행한다.

```powershell
$authKeyBytes = [byte[]]::new(32)
$authRng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$authRng.GetBytes($authKeyBytes)
$authRng.Dispose()
$env:AUTH_JWT_SECRET = [Convert]::ToBase64String($authKeyBytes)

docker compose up -d --wait
.\gradlew.bat bootRun --args='--spring.profiles.active=demo'
```

`demo` 프로필은 아래 계정과 시장·매장을 생성한다. 일반 실행에는 `.\gradlew.bat bootRun`을 쓰고, DB 스키마는 Flyway가 적용한다. 종료할 때는 백엔드를 중지한 뒤 `docker compose stop`을 실행하면 되며, PostgreSQL 데이터는 Docker 볼륨에 남는다.

**프런트엔드**는 별도 터미널에서 실행한다.

```powershell
cd frontend
npm ci
npm run dev
```

- 화면: <http://127.0.0.1:5173>
- 백엔드 상태: <http://localhost:8080/actuator/health>
- API 문서: [Swagger UI](http://localhost:8080/swagger-ui/index.html) · [OpenAPI JSON](http://localhost:8080/v3/api-docs)

Vite는 `/api`, `/media`, `/actuator` 요청을 기본 백엔드 `http://127.0.0.1:8080`으로 전달한다. 백엔드 주소를 바꾸려면 Vite를 시작하기 전에 `BACKEND_URL`을 지정한다.

### 데모

로그인 정보는 [데모 초기화 코드](src/main/java/com/mirinae/market/config/DemoDataConfig.java)에서 확인할 수 있다. 당일 판매 상품이나 관리자 시연을 준비하려면 [시연·복구 안내](docs/DEMO.md)를 따른다. 별도 시연 환경에도 백엔드 실행에 필요한 `AUTH_JWT_SECRET`과 Redis 연결을 설정한다.

| 로그인 ID | 역할 | 시장 · 매장 |
| --- | --- | --- |
| `demo_buyer` | 구매자 | — |
| `demo_seller_a` | 판매자 | 미리내시장 · 미리내청과 |
| `demo_seller_b` | 판매자 | 은하시장 · 은하수산 |

<a id="주문-취소수령모의-환불-및-매장-제보-phase-5"></a>

독립 시연 환경에서 모의 환불 실패(일시 오류·지속 실패·응답 유실)를 재현하려면 [시연·복구 안내](docs/DEMO.md)에 따라 `--mirinae.refund.mode`에 `TRANSIENT_FAILURE`·`PERMANENT_FAILURE`·`LOST_RESPONSE` 중 하나를 지정해 백엔드를 실행한다.

### 선택 설정

- **소셜 로그인**: Google은 `OAUTH_GOOGLE_CLIENT_ID`, `OAUTH_GOOGLE_CLIENT_SECRET`을 사용한다. 카카오는 `OAUTH_KAKAO_CLIENT_ID`, `OAUTH_KAKAO_CLIENT_SECRET`, `OAUTH_KAKAO_ADMIN_KEY`가 필요하다. 브라우저 주소를 `AUTH_PUBLIC_BASE_URL`에 지정하고, 제공자에 해당 주소의 `/api/auth/oauth/google/callback` 또는 `/api/auth/oauth/kakao/callback`을 등록한다. HTTPS에서는 `AUTH_COOKIE_SECURE=true`를 설정한다. 비밀값은 서버 환경 변수로 전달한다.
- **네이버 지도**: Maps 앱에 개발·배포 호스트를 등록하고 Dynamic Map·Geocoding·Reverse Geocoding을 활성화한다. `frontend/.env.local`에 `VITE_NAVER_MAP_CLIENT_ID`를 지정한 뒤 Vite를 다시 시작한다.
- **저장소**: PostgreSQL 연결은 `DB_URL`·`DB_USERNAME`·`DB_PASSWORD`로, Redis 연결은 `REDIS_HOST`·`REDIS_PORT`로 바꿀 수 있다. 상품 사진은 기본적으로 `.local/uploads/product-images`에 저장하고 `PRODUCT_IMAGE_ROOT`로 경로를 변경한다. 데이터 복구가 필요할 때는 PostgreSQL과 사진 디렉터리를 함께 백업하며, 인증용 Redis를 재시작하면 다시 로그인해야 한다.

## 검사와 빌드

```powershell
# 저장소 루트에서 실행
.\gradlew.bat check build

# 프런트엔드 검사와 번들 생성
cd frontend
npm ci
npm run check
npm run build
```

Linux에서는 `bash ./gradlew check build`를 실행한다. 백엔드 통합 테스트는 Docker에서 PostgreSQL·Redis 컨테이너를 띄워 실행하며, 빌드한 실행 파일은 `build/libs/`에 생성된다.

### 브라우저 연동 검증

브라우저 E2E는 `frontend/`에서 `npm run test:e2e`로 실행한다. [프런트엔드 CI 설정](.github/workflows/frontend.yml)의 E2E 작업을 기준으로 전용 PostgreSQL·Redis, `demo,e2e` 프로필 백엔드, 고정 시각, 테스트 계정·매장 ID와 SQL fixture를 준비하면 Playwright가 Vite를 함께 실행한다. Chromium은 `npx playwright install chromium`으로 설치하며, 로컬에 설치한 Edge를 쓰려면 `PLAYWRIGHT_CHANNEL=msedge`를 지정한다. 결과는 `frontend/playwright-report/`와 `frontend/test-results/`에서 확인한다.

## 관련 문서

- [프로젝트 맥락](docs/CONTEXT.md): 서비스 목적과 사용자 흐름
- [제품 명세](SPEC.md): 업무 규칙과 수용 기준
- [ADR](docs/ADR.md): 설계 결정과 호환성
- [AGENTS.md](AGENTS.md): 개발 규칙과 검사 기준
- [시연·복구 안내](docs/DEMO.md): 시연 준비와 DB 복원
- [배포 안내](deploy/README.md): InstaBox 내부 데모 배포
