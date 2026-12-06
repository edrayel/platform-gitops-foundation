SHELL := /usr/bin/bash
IMAGE ?= local/agent-platform:dev
VERSION ?= dev
COMMIT ?= $(shell git rev-parse --short HEAD 2>/dev/null || echo none)

.PHONY: test vet build docker-build
test:
	go test ./...

vet:
	go vet ./...

build:
	go build -o bin/agent-platform ./cmd/agent-platform

docker-build:
	docker build --build-arg VERSION=$(VERSION) --build-arg COMMIT=$(COMMIT) -t $(IMAGE) .
