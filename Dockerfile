### Stage 1 - Build SOPS
FROM --platform=$BUILDPLATFORM golang:1.26.12-alpine3.24@sha256:331a6c8bb44067c328e5bf9b1dece056b1583432ece8f14fd160166c12fc98ef AS sops-build

ARG SOPS_VERSION=v3.13.3
ARG TARGETOS
ARG TARGETARCH

WORKDIR /src

# Clone SOPS and upgrade vulnerable dependencies
RUN apk add --no-cache git && \
    git clone --depth 1 --branch ${SOPS_VERSION} \
    https://github.com/getsops/sops.git . && \
    go get golang.org/x/crypto@v0.60.0 \
    golang.org/x/net@v0.64.0 \
    google.golang.org/grpc@v1.83.2 \
    github.com/go-jose/go-jose/v4@v4.1.6

# Build the actual SOPS CLI for the target architecture
RUN CGO_ENABLED=0 \
    GOOS=${TARGETOS} \
    GOARCH=${TARGETARCH} \
    go build \
    -trimpath \
    -ldflags="-s -w" \
    -o /usr/local/bin/sops \
    ./cmd/sops && \
    chmod 755 /usr/local/bin/sops

### Stage 2 - Runtime
FROM alpine:3.23@sha256:469c9ea410b9215eaee7976ba6c0639039b444be8e5d638f7abbada189971eb2 AS runtime

RUN apk add --no-cache \
    'python3=3.12.16-r0' \
    'python3-pyc=3.12.16-r0' \
    'bash=5.3.3-r1' \
    'ca-certificates=20261020-r0' \
    'tar=1.35-r4' \
    'git=2.52.1-r0' \
    'libffi=3.8.3-r0' \
    'openssl=3.5.10-r0' \
    'zip=3.0-r13'

RUN addgroup ci && adduser -D -h /module/ -s /bin/bash -G ci ci

COPY --from=sops-build /usr/local/bin/sops /usr/local/bin/sops

RUN chmod 755 /usr/local/bin/sops && \
    mkdir -p /__w/_temp/_runner_file_commands /github/workspace /github/home /builds /cache && \
    chmod 777 /__w/_temp/_runner_file_commands /github/workspace /github/home /builds /cache

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1
