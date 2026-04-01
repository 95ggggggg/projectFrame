# projectFrame

단일 서버 기준 무중단 배포(Blue/Green) 기본 환경이 포함된 Java 프로젝트입니다.

## 구성

- Java 21 기반 실행 애플리케이션
- Docker 이미지 빌드
- `docker compose` 로 blue/green 슬롯 운영
- Nginx 리버스 프록시 전환
- Let's Encrypt 기반 HTTPS 자동화
- Prometheus, Grafana, Alertmanager 기반 관측성 스택
- 헬스체크 기반 배포 스크립트

## 엔드포인트

- `GET /` : 현재 슬롯과 버전 확인
- `GET /health` : 배포용 헬스체크
- `GET /version` : 현재 배포 버전 확인
- `GET /metrics` : Prometheus 메트릭

## 로컬 빌드

```bash
./gradlew clean build
```

## 초기화

```bash
chmod +x scripts/init-zero-downtime.sh scripts/deploy-zero-downtime.sh scripts/rollback-zero-downtime.sh \
  scripts/render-nginx-config.sh scripts/setup-letsencrypt.sh scripts/renew-letsencrypt.sh \
  scripts/start-monitoring.sh scripts/stop-monitoring.sh
./scripts/init-zero-downtime.sh
```

위 명령은 `.deploy/active_slot`, `.deploy/standby_slot`, 버전 상태 파일과 `.deploy/nginx/upstream.conf` 를 생성합니다.

## 무중단 배포 실행

```bash
APP_VERSION=$(git rev-parse --short HEAD) ./scripts/deploy-zero-downtime.sh
```

배포 흐름은 아래 순서로 동작합니다.

1. 현재 활성 슬롯을 확인합니다.
2. 반대 슬롯에 새 버전을 빌드 및 기동합니다.
3. `http://localhost:8081` 또는 `http://localhost:8082` 의 `/health` 를 검사합니다.
4. Nginx upstream 을 새 슬롯으로 전환하고 reload 합니다.
5. 이전 슬롯 컨테이너를 중지합니다.

레지스트리 이미지를 사용해 서버에서 배포할 때는 아래처럼 실행합니다.

```bash
IMAGE_REPOSITORY=ghcr.io/OWNER/REPOSITORY APP_VERSION=<image-tag> ./scripts/deploy-zero-downtime.sh
```

## 롤백 실행

직전 버전으로 되돌릴 때는 대기 슬롯을 다시 살린 뒤 프록시를 되돌립니다.

```bash
IMAGE_REPOSITORY=ghcr.io/OWNER/REPOSITORY ./scripts/rollback-zero-downtime.sh
```

## HTTPS 설정

도메인이 연결된 뒤 아래 명령으로 Let's Encrypt 인증서를 발급합니다.

```bash
DOMAIN=app.example.com EMAIL=ops@example.com ./scripts/setup-letsencrypt.sh
```

인증서 갱신은 아래처럼 실행합니다.

```bash
./scripts/renew-letsencrypt.sh
```

권장 cron:

```bash
0 3 * * * cd /srv/projectFrame && ./scripts/renew-letsencrypt.sh >> /var/log/projectframe-certbot.log 2>&1
```

## 모니터링 실행

```bash
./scripts/start-monitoring.sh
```

기본 포트:

- Grafana: `3000`
- Prometheus: `9090`
- Alertmanager: `9093`

중지:

```bash
./scripts/stop-monitoring.sh
```

## 파일 구조

- `Dockerfile` : 애플리케이션 이미지
- `deploy/docker-compose.yml` : nginx, blue, green 컨테이너 정의
- `deploy/nginx/default.conf` : 프록시 설정
- `deploy/nginx/http.conf.template` : 인증서 발급 전 HTTP 구성
- `deploy/nginx/https.conf.template` : 인증서 발급 후 HTTPS 구성
- `deploy/.env.example` : 서버 환경 변수 예시
- `deploy/monitoring/` : Prometheus, Grafana, Alertmanager 설정
- `scripts/init-zero-downtime.sh` : 초기 상태 생성
- `scripts/deploy-zero-downtime.sh` : blue/green 배포 자동화
- `scripts/rollback-zero-downtime.sh` : 직전 배포로 롤백
- `scripts/render-nginx-config.sh` : 인증서 상태에 따라 nginx 설정 렌더링
- `scripts/setup-letsencrypt.sh` : 인증서 발급
- `scripts/renew-letsencrypt.sh` : 인증서 갱신
- `scripts/start-monitoring.sh` : 모니터링 스택 기동
- `scripts/stop-monitoring.sh` : 모니터링 스택 중지
- `scripts/bootstrap-deploy-host.sh` : 서버 초기 디렉터리/환경 파일 생성
- `.github/workflows/deploy-template.yml` : 재사용 가능한 GitHub Actions 배포 템플릿
- `.github/workflows/deploy-staging.yml` : staging 배포
- `.github/workflows/deploy-production.yml` : production 배포

## CI/CD 설정

워크플로는 환경별로 분리되어 동작합니다.

1. `develop` push -> `staging` 환경 배포
2. `main` push -> `production` 환경 배포

각 워크플로는 아래 순서로 실행됩니다.

1. Gradle 빌드 및 테스트
2. Docker 이미지 빌드
3. GHCR(`ghcr.io/<owner>/<repo>`) 푸시
4. GitHub Environment 에 연결된 서버로 SSH 접속
5. 서버에서 `deploy-zero-downtime.sh` 실행

필요한 GitHub Environment Secrets:

- `DEPLOY_HOST` : 배포 서버 주소
- `DEPLOY_USER` : SSH 사용자
- `DEPLOY_PATH` : 서버에 체크아웃된 프로젝트 절대 경로
- `DEPLOY_SSH_KEY` : 배포용 개인키

권장 설정:

- `staging` / `production` 두 개의 GitHub Environment 생성
- `production` 에는 승인 규칙(Required reviewers) 적용
- 각 환경에 서로 다른 서버 비밀값 설정

서버 준비 예시:

```bash
chmod +x scripts/bootstrap-deploy-host.sh
./scripts/bootstrap-deploy-host.sh /srv/projectFrame app.example.com
```

그 다음 서버에 이 저장소를 `DEPLOY_PATH` 로 복제하고, `docker login ghcr.io` 또는 적절한 레지스트리 인증을 먼저 완료해야 합니다.

## 운영 전 체크

- 운영 서버에 Docker 와 Docker Compose Plugin 이 설치되어 있어야 합니다.
- 80 포트가 열려 있어야 합니다.
- HTTPS 사용 시 443 포트가 열려 있어야 합니다.
- 원격 배포 시 서버가 컨테이너 레지스트리에서 이미지를 pull 할 수 있어야 합니다.
- Let's Encrypt 발급 전 DNS 가 대상 서버를 가리켜야 합니다.
- 모니터링 스택은 `docker compose --profile monitoring` 기반으로 동작합니다.
- rollback 은 직전 배포 1단계까지만 보장하므로, 장기 보관이 필요하면 이미지 태그 정책과 배포 이력 저장소를 별도로 두는 것이 안전합니다.
- 실서비스에서는 Alertmanager receiver 연동(Slack, Email, PagerDuty)과 외부 로그 수집까지 추가하는 것이 안전합니다.
