# Multi-stage build → distroless nonroot runtime.
#
# Bases are pinned by tag here so `make build` works out of the box. For
# production, repin by digest (docker buildx imagetools inspect <image>) and let
# Renovate/Dependabot keep them current.
#
# No HEALTHCHECK: distroless has no shell and kubelet ignores Docker HEALTHCHECK
# anyway. Health is gated by the Kubernetes probes on /healthz (deployment.yaml).

# ---- build stage ----
FROM golang:1.23 AS build
WORKDIR /src
COPY app/go.mod ./
RUN go mod download
COPY app/ ./
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/server .

# ---- runtime stage ----
FROM gcr.io/distroless/static:nonroot
WORKDIR /
COPY --from=build /out/server /server
USER nonroot:nonroot
EXPOSE 8080
ENTRYPOINT ["/server"]
