# Source stage
FROM mcr.microsoft.com/azurelinux/base/core:3.0.20261128@sha256:d0364d7a968b9f88631fd0c84b007339d9598b5fcdb2e9bfda0a8c898f7ba742 AS source

RUN tdnf update -y && tdnf install -y golang gcc make binutils glibc-devel kernel kernel-headers ca-certificates tar awk curl curl-libs krb5 gcc build-essential jq && tdnf remove -y patch && go version

WORKDIR /src

# Copy go mod files first for better caching
COPY go.mod go.sum ./
RUN go mod download

# Copy source code
COPY . .

# Test stage — run with: docker build --target test .
FROM source AS test
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
RUN mkdir -p /out && \
    go test -v -coverprofile=/out/coverage.txt ./... 2>&1 | tee /out/test-report.txt

# Build stage
FROM source AS build
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /out/kube-state-logs .

# Runtime stage
FROM mcr.microsoft.com/azurelinux/distroless/base:3.0.20261128@sha256:84b96d08965f8a5ecd638076e9dc2e3e11ba306b980a6ab8882dd8110b08170a

COPY --from=build /out/kube-state-logs /kube-state-logs

USER nonroot:nonroot

ENTRYPOINT ["/kube-state-logs"]
