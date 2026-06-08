# Runner-agnostic build/scan/push/bump targets. CI (GitHub Actions, GitLab CI,
# Jenkins) just calls these, so the pipeline logic lives in one place.
#
# Override on the command line, e.g.:
#   make build IMAGE=harbor.localtest.me/library/myapp

IMAGE        ?= harbor.localtest.me/library/myapp
TAG          ?= dev-$(shell git rev-parse --short HEAD)
CHART_VALUES ?= helm/app/values.yaml

.PHONY: build scan push bump print-tag all

## build: build the container image
build:
	docker build -t $(IMAGE):$(TAG) .

## scan: fail the build on HIGH/CRITICAL vulns (security gate, runs before push)
scan:
	trivy image --severity HIGH,CRITICAL --exit-code 1 --ignore-unfixed $(IMAGE):$(TAG)

## push: push the image to the registry (run `docker login` first)
push:
	docker push $(IMAGE):$(TAG)

## bump: rewrite image.tag in the chart values (the GitOps trigger)
bump:
	yq -i '.image.tag = "$(TAG)"' $(CHART_VALUES)

## print-tag: echo the computed tag
print-tag:
	@echo $(TAG)

## all: build → scan → push → bump
all: build scan push bump
