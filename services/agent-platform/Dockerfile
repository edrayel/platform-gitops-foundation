# syntax=docker/dockerfile:1
FROM golang:1.26.8-bookworm AS build
WORKDIR /src
COPY go.mod ./
RUN go mod download
COPY . .
ARG VERSION=dev
ARG COMMIT=none
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -ldflags "-s -w -X main.version=${VERSION} -X main.commit=${COMMIT}" -o /out/agent-platform ./cmd/agent-platform

FROM gcr.io/distroless/static-debian12:nonroot
WORKDIR /
COPY --from=build /out/agent-platform /agent-platform
EXPOSE 8080
USER nonroot:nonroot
ENTRYPOINT ["/agent-platform"]
