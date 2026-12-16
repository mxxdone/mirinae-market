# 로컬 시연·복구 안내

별도 환경에서 당일 판매·모의 결제·수령을 시연하고 데이터를 복원하는 절차다. 일반 개발은 [README](../README.md), InstaBox 내부 데모는 [배포 안내](../deploy/README.md)를 따른다.

## 1. 준비물과 분리 원칙

- JDK 21, Docker 엔진(리눅스 컨테이너), Node.js 24·npm, PowerShell 7.2 이상.
- 시연용 PostgreSQL과 Redis는 각각 `127.0.0.1:55438`, `127.0.0.1:56379`에 띄운다. 시연 앱은 18087, Vite는 5175를 사용한다.

```powershell
$env:POSTGRES_PASSWORD = Read-Host '시연 PostgreSQL 비밀번호' -MaskInput
docker run --name mirinae-demo `
  --mount source=mirinae-demo-data,target=/var/lib/postgresql/data `
  -e POSTGRES_DB=mirinae_demo `
  -e POSTGRES_USER=mirinae_demo `
  -e POSTGRES_PASSWORD `
  -p 127.0.0.1:55438:5432 `
  -d postgres:17.10
$env:DB_PASSWORD = $env:POSTGRES_PASSWORD
Remove-Item Env:POSTGRES_PASSWORD

docker exec mirinae-demo pg_isready -U mirinae_demo -d mirinae_demo

docker run --name mirinae-demo-redis -p 127.0.0.1:56379:6379 `
  -d redis:7.4-alpine sh -c "exec redis-server --save '' --appendonly no --maxmemory 128mb --maxmemory-policy noeviction"
docker exec mirinae-demo-redis redis-cli ping
```

PostgreSQL이 연결을 받고 Redis가 `PONG`으로 응답하면 같은 터미널에서 아래 값을 설정한다. `AUTH_JWT_SECRET`은 [README의 로컬 실행](../README.md#로컬-실행)에 있는 키 생성 명령으로 설정한다. 새 터미널에서 시연을 재개할 때는 처음 입력한 비밀번호도 `DB_PASSWORD`에 지정한다.

```powershell
$demoDbName = 'mirinae_demo'
$env:DB_URL = "jdbc:postgresql://127.0.0.1:55438/$demoDbName"
$env:DB_USERNAME = 'mirinae_demo'
$env:REDIS_HOST = '127.0.0.1'
$env:REDIS_PORT = '56379'
$env:AUTH_PUBLIC_BASE_URL = 'http://127.0.0.1:5175'
$env:AUTH_COOKIE_SECURE = 'false'
$env:PRODUCT_IMAGE_ROOT = '.local/demo/product-images'
```

## 2. 빌드와 첫 기동

Gradle Wrapper로 실행 파일을 빌드한다. 전체 검사 명령은 [README](../README.md#검사와-빌드)를 따른다.

```powershell
.\gradlew.bat bootJar
```

첫 기동은 데모 계정·시장·매장을 초기화한다. 관리자 시연이 필요할 때는 `ADMIN_BOOTSTRAP_*`도 최초 기동에만 설정한다.

```powershell
# 관리자 시연이 필요한 경우에만 설정
$env:ADMIN_BOOTSTRAP_ENABLED = 'true'
$env:ADMIN_BOOTSTRAP_LOGIN_ID = 'demo_admin'
$env:ADMIN_BOOTSTRAP_PASSWORD = Read-Host '시연 관리자 비밀번호' -MaskInput
$env:ADMIN_BOOTSTRAP_EMAIL = 'demo-admin@example.com'

java -jar build\libs\mirinae-market-0.0.1-SNAPSHOT.jar --server.port=18087 --spring.profiles.active=demo
```

- 관리자는 같은 ID가 이미 있으면 재기동으로 비밀번호·이메일을 덮어쓰지 않는다. 다른 역할의 ID나 다른 관리자가 이미 있으면 기동이 실패한다.
- `demo` 프로필은 `demo_buyer`, `demo_seller_a`, `demo_seller_b`와 두 시장·매장을 생성한다. 재기동해도 중복 생성하지 않으며, 기존 계정·이름이 초기값과 충돌하면 해당 데이터를 바꾸지 않고 기동을 실패시킨다. 프로필을 끄는 것은 데이터 삭제가 아니다. 계정·비밀번호는 [README의 데모](../README.md#데모)를 참조한다.

첫 기동 로그에서 마이그레이션 성공을 확인하고 [백엔드 상태](http://localhost:18087/actuator/health)가 `UP`이면 서버를 중지한다. 아래처럼 bootstrap 설정을 해제하고 기본 프로필로 다시 실행한다. 초기화된 계정·시장·매장 이름을 수정한 뒤 `demo`로 기동하면 초기값과 충돌할 수 있다.

```powershell
$env:ADMIN_BOOTSTRAP_ENABLED = 'false'
Remove-Item Env:ADMIN_BOOTSTRAP_PASSWORD, Env:ADMIN_BOOTSTRAP_EMAIL, Env:ADMIN_BOOTSTRAP_LOGIN_ID -ErrorAction SilentlyContinue
```

서버를 계속 띄운 채 소스를 다시 빌드할 때는 실행 중인 jar를 덮어쓰지 않는다. jar를 별도 경로로 복사해 그 사본으로 재시작한다.

```powershell
New-Item -ItemType Directory -Force .local\demo | Out-Null
Copy-Item build\libs\mirinae-market-0.0.1-SNAPSHOT.jar .local\demo\mirinae-demo.jar -Force
java -jar .local\demo\mirinae-demo.jar --server.port=18087
```

## 3. 화면 연결

프런트는 별도 터미널에서 실행하고 `BACKEND_URL`을 시연 백엔드로 지정한다. Vite를 다시 시작해야 반영된다.

```powershell
cd frontend
npm ci
$env:BACKEND_URL = 'http://127.0.0.1:18087'
npm run dev -- --host 127.0.0.1 --port 5175 --strictPort
```

[시연 화면](http://127.0.0.1:5175)은 실제 시각으로 동작한다. 고정 시각과 전용 fixture가 필요한 자동 E2E는 [README의 브라우저 연동 검증](../README.md#브라우저-연동-검증)을 따른다.

## 4. 시연 순서

1. **준비(관리자 또는 데모 계정)**: 관리자로 시장·매장·판매자를 준비하거나, 이미 초기화된 `demo_seller_a`·`demo_seller_b`·`demo_buyer`를 사용한다. 관리자 등록 시 판매자는 첫 로그인 후 본인 비밀번호로 변경해야 판매 업무를 사용할 수 있다.
2. **오늘 판매 등록(판매자)**: 상품을 등록하고 오늘 판매 표에서 공통 주문 마감·수령 시작·수령 마감, 가격, 온라인 수량을 **한 번에 적용**한다. 한국 시간 기준 오늘이며 `현재 시각 < 주문 마감 ≤ 수령 시작 < 수령 마감`이어야 한다. 주문 마감이 이미 지났다면 오늘은 공개할 수 없으므로, 다음 시연일에 당일 판매로 다시 준비한다(예약 판매는 이번 범위가 아니다). 오늘 판매 중단·재공개는 같은 표에서 상품별 판매 여부 지정으로 수행한다.
3. **검색·결제(구매자)**: 시장을 선택해 상품을 검색하고 장바구니에 담은 뒤 통합 모의 결제를 실행한다. 확정 결과에서 통합 주문 번호·총액·매장별 상품·수령 시간을 확인한다. 실제 금액은 청구하지 않는다.
4. **모의 결제 내역서(구매자)**: 주문 내역에서 본인의 확정 주문을 열고 내역서를 인쇄한다. 상품·총액·조회 시점의 취소·환불 상태를 확인한다. 상세 계약은 [Spec의 결제 내역서 계약](../SPEC.md#관리자-운영결제-내역서-추가-계약)과 [Swagger UI](http://localhost:18087/swagger-ui/index.html)를 따른다.
5. **수령·대시보드(판매자)**: 수령 시작 이후 수령 코드로 수령 처리하고, 대시보드를 새로고침해 준비·수령·취소·환불 현황과 금액이 원본과 일치하는지 확인한다. 수령 가능 시간 경계를 지킨다.

### 재현할 예외 흐름

- **일괄 적용 전체 미적용**: 한 행의 가격·수량·시간이 잘못되면 통합 표 전체가 저장되지 않고 오류 행이 표시되는지 확인한다.
- **판매 중단·재공개**: 중단 시 구매자 검색에서 빠지고 기존 주문·기록은 유지되는지, 재공개 시 같은 판매 제안이 다시 노출되는지 확인한다.
- **가격 변경 재확인**: 장바구니 담은 뒤 판매자가 가격을 바꾸면 결제가 `CONDITIONS_CHANGED`로 실패하고, 구매자가 변경 조건을 재확인해야 진행되는지 확인한다.
- **품절 충돌**: 마지막 수량을 두 구매자가 동시에 결제하면 한 건만 확정되고 나머지는 품절 실패하며 재고가 음수가 되지 않는지 확인한다.
- **판매 실패·부분/전체 환불**: 판매 실패 등록 후 해당 상품 취소·모의 환불이 별도 상태로 보이고, 부분 환불과 전체 환불 금액이 원결제 총액과 구분되는지 확인한다.
- **다른 매장 수령/미수령**: 한 매장만 수령해도 다른 매장 주문은 영향받지 않는지, 미수령은 자동 환불이 아니며 수령 마감 이후 상태로 표시되는지 확인한다.
- **모의 환불 실패 모드**: 로컬 시연 앱을 시작할 때 `--mirinae.refund.mode`에 `TRANSIENT_FAILURE`, `PERMANENT_FAILURE`, `LOST_RESPONSE` 중 하나를 지정하면 일시 오류·지속 실패·응답 유실을 재현할 수 있다.

## 5. 종료와 재개

```powershell
# 앱과 프런트엔드를 종료한 뒤 실행
docker stop mirinae-demo mirinae-demo-redis

# 다음 시연 때 같은 데이터로 재개
docker start mirinae-demo mirinae-demo-redis
```

PostgreSQL 데이터는 `mirinae-demo-data` 볼륨에 남는다. 재개할 때 현재 DB 이름과 연결 설정을 적용하고 기본 프로필로 시작한다. Redis 재시작 후에는 다시 로그인한다.

## 6. 백업과 복원

시연 앱을 중지한 상태에서 PostgreSQL 덤프와 상품 사진을 함께 백업한다. PostgreSQL 컨테이너는 켜 둔다. 별도 DB와 사진 폴더에 복원하고 검증한 뒤 연결을 전환한다.

```powershell
New-Item -ItemType Directory -Force .local\backups | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$restoreDbName = "mirinae_restore_$stamp"
$imageBackup = ".local/backups/demo-images-$stamp"
$restoreImages = ".local/demo/restored-images-$stamp"
if ($env:DB_URL -ne "jdbc:postgresql://127.0.0.1:55438/$demoDbName") {
  throw '현재 앱의 DB_URL과 백업 원본 DB 이름을 먼저 일치시켜 주세요.'
}

# 1) 서버를 중지한 뒤(또는 쓰기가 없는 시점에) 일관된 덤프 생성
docker exec mirinae-demo pg_dump -U mirinae_demo -d $demoDbName -Fc -f /tmp/mirinae-demo-$stamp.dump
if ($LASTEXITCODE -ne 0) { throw 'pg_dump 실패: 이후 단계를 진행하지 않는다.' }
docker cp mirinae-demo:/tmp/mirinae-demo-$stamp.dump .local\backups\mirinae-demo-$stamp.dump
if ($LASTEXITCODE -ne 0) { throw 'docker cp 실패: 덤프 파일을 확인한 뒤 다시 시도한다.' }
Get-Item .local\backups\mirinae-demo-$stamp.dump | Select-Object FullName, Length
if (Test-Path -LiteralPath $env:PRODUCT_IMAGE_ROOT) {
  Copy-Item -LiteralPath $env:PRODUCT_IMAGE_ROOT -Destination $imageBackup -Recurse -ErrorAction Stop
  Copy-Item -LiteralPath $imageBackup -Destination $restoreImages -Recurse -ErrorAction Stop
}

# 2) 별도 DB 생성 후 복원. 각 단계가 실패하면 다음 명령을 실행하지 않는다.
docker exec mirinae-demo createdb -U mirinae_demo $restoreDbName
if ($LASTEXITCODE -ne 0) { throw 'createdb 실패: DB 이름 중복·권한을 확인한다.' }
docker exec mirinae-demo pg_restore -U mirinae_demo --exit-on-error --no-owner -d $restoreDbName /tmp/mirinae-demo-$stamp.dump
if ($LASTEXITCODE -ne 0) { throw 'pg_restore 실패: 복원 DB를 검증 대상으로 사용하지 않는다.' }
```

`pg_restore`는 `--exit-on-error`로 첫 오류에서 중단한다. 명령을 하나씩 실행하며 각 단계의 종료 코드와 출력을 확인하고, 실패한 복원 DB는 앱 연결에 사용하지 않는다.

3. **검증**: Flyway 이력과 업무 데이터 건수·내용, 로그인 smoke를 확인한다.

```powershell
docker exec mirinae-demo psql -U mirinae_demo -d $restoreDbName -c "SELECT installed_rank, version, success FROM flyway_schema_history ORDER BY installed_rank;"
docker exec mirinae-demo psql -U mirinae_demo -d $restoreDbName -c "SELECT (SELECT count(*) FROM accounts) AS accounts, (SELECT count(*) FROM checkouts) AS checkouts, (SELECT count(*) FROM store_orders) AS store_orders, (SELECT count(*) FROM order_items) AS order_items, (SELECT count(*) FROM refunds) AS refunds;"
```

원본(`$demoDbName`)과 복원 DB(`$restoreDbName`)의 건수와 주요 행 내용(주문·주문 항목·환불 상태·금액)이 일치하는지 비교한다. 원본 접속 설정을 유지한 채 시연용 Redis를 재시작해 이전 로그인 상태를 지우고, 복원 DB를 별도 포트에서 확인한다.

```powershell
docker restart mirinae-demo-redis
if ($LASTEXITCODE -ne 0) { throw '시연 Redis 재시작 실패' }
java -jar .local\demo\mirinae-demo.jar --server.port=18088 `
  --spring.datasource.url="jdbc:postgresql://127.0.0.1:55438/$restoreDbName" `
  --product.images.root="$restoreImages"
```

기동 로그와 [복원 앱 상태](http://localhost:18088/actuator/health)를 확인한다. `BACKEND_URL=http://127.0.0.1:18088`로 Vite를 재시작한 뒤 기존 구매자로 로그인해 주문·내역서와 등록한 상품 사진을 확인한다. 검증 앱은 완료 후 종료한다. 실패하면 원본 DB와 사진 설정을 유지한다.

4. **전환**: 검증이 끝나면 복원 DB와 사진 폴더를 지정해 **같은 버전의 앱**을 재시작한다.

```powershell
$demoDbName = $restoreDbName
$env:DB_URL = "jdbc:postgresql://127.0.0.1:55438/$demoDbName"
$env:PRODUCT_IMAGE_ROOT = $restoreImages
java -jar .local\demo\mirinae-demo.jar --server.port=18087
```

Vite의 `BACKEND_URL`을 18087로 되돌린 뒤 재시작한다. 이후 백업에는 갱신한 DB 이름과 사진 경로를 사용한다. 스키마가 바뀌는 버전의 복원은 [ADR](ADR.md)의 관련 호환성 결정을 확인한다.
