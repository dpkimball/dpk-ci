.PHONY: help build-base-fastapi build-base-dagster build-base-frontend build-base-all push-base-fastapi push-base-dagster push-base-frontend push-base-all

# Local registry configuration
LOCAL_REGISTRY ?= localhost:30500
FASTAPI_BASE_IMAGE = keepsake-fastapi
DAGSTER_BASE_IMAGE = keepsake-dagster
FRONTEND_BASE_IMAGE = keepsake-frontend-base

help:
	@echo "Keepsake Base Images Makefile"
	@echo ""
	@echo "Available targets:"
	@echo "  build-base-fastapi    - Build FastAPI base image locally"
	@echo "  build-base-dagster    - Build Dagster base image locally"
	@echo "  build-base-frontend   - Build frontend base image locally"
	@echo "  build-base-all       - Build all base images"
	@echo "  push-base-fastapi    - Push FastAPI base image to local registry"
	@echo "  push-base-dagster    - Push Dagster base image to local registry"
	@echo "  push-base-frontend   - Push frontend base image to local registry"
	@echo "  push-base-all        - Push all base images to local registry"
	@echo ""
	@echo "Local registry: $(LOCAL_REGISTRY)"
	@echo ""
	@echo "Example:"
	@echo "  make build-base-fastapi push-base-fastapi"

# Build FastAPI base image
build-base-fastapi:
	@echo "🐳 Building FastAPI base image..."
	@cd base-images/fastapi && \
		docker build -f Dockerfile.base \
		-t $(FASTAPI_BASE_IMAGE):latest \
		-t $(LOCAL_REGISTRY)/$(FASTAPI_BASE_IMAGE):latest \
		.
	@echo "✅ FastAPI base image built: $(FASTAPI_BASE_IMAGE):latest"

# Build Dagster base image
build-base-dagster:
	@echo "🐳 Building Dagster base image..."
	@cd base-images/dagster && \
		docker build -f Dockerfile.base \
		-t $(DAGSTER_BASE_IMAGE):latest \
		-t $(LOCAL_REGISTRY)/$(DAGSTER_BASE_IMAGE):latest \
		.
	@echo "✅ Dagster base image built: $(DAGSTER_BASE_IMAGE):latest"

# Build frontend base image
build-base-frontend:
	@echo "🐳 Building frontend base image..."
	@echo "⚠️  Note: Frontend base image requires package.json from keepsake repo"
	@if [ ! -f base-images/frontend/package.json ]; then \
		echo "❌ package.json not found. Copy from keepsake/frontend/package.json first"; \
		exit 1; \
	fi
	@cd base-images/frontend && \
		docker build -f Dockerfile.base \
		-t $(FRONTEND_BASE_IMAGE):latest \
		-t $(LOCAL_REGISTRY)/$(FRONTEND_BASE_IMAGE):latest \
		.
	@echo "✅ Frontend base image built: $(FRONTEND_BASE_IMAGE):latest"

# Build all base images
build-base-all: build-base-fastapi build-base-dagster build-base-frontend
	@echo "✅ All base images built!"

# Push FastAPI base image to local registry
push-base-fastapi:
	@echo "📤 Pushing FastAPI base image to local registry..."
	@docker push $(LOCAL_REGISTRY)/$(FASTAPI_BASE_IMAGE):latest || \
		(echo "❌ Failed to push. Is registry running at $(LOCAL_REGISTRY)?"; exit 1)
	@echo "✅ FastAPI base image pushed to $(LOCAL_REGISTRY)/$(FASTAPI_BASE_IMAGE):latest"

# Push Dagster base image to local registry
push-base-dagster:
	@echo "📤 Pushing Dagster base image to local registry..."
	@docker push $(LOCAL_REGISTRY)/$(DAGSTER_BASE_IMAGE):latest || \
		(echo "❌ Failed to push. Is registry running at $(LOCAL_REGISTRY)?"; exit 1)
	@echo "✅ Dagster base image pushed to $(LOCAL_REGISTRY)/$(DAGSTER_BASE_IMAGE):latest"

# Push frontend base image to local registry
push-base-frontend:
	@echo "📤 Pushing frontend base image to local registry..."
	@docker push $(LOCAL_REGISTRY)/$(FRONTEND_BASE_IMAGE):latest || \
		(echo "❌ Failed to push. Is registry running at $(LOCAL_REGISTRY)?"; exit 1)
	@echo "✅ Frontend base image pushed to $(LOCAL_REGISTRY)/$(FRONTEND_BASE_IMAGE):latest"

# Push all base images to local registry
push-base-all: push-base-fastapi push-base-dagster push-base-frontend
	@echo "✅ All base images pushed to local registry!"

# =============================================================================
# GITHUB ACTIONS WORKFLOW MANAGEMENT
# =============================================================================

# Clean up old failed workflow runs
clean-workflows:
	@echo "Cleaning up old failed workflow runs..."
	@gh run list --limit 75 | grep "X" | awk '{print $$6}' | while read run_id; do \
		if [ -n "$$run_id" ]; then \
			echo "Deleting failed run $$run_id..."; \
			gh run delete $$run_id; \
		fi; \
	done
	@echo "Workflow cleanup complete!"

# Alternative method: clean up failed runs with explicit IDs
clean-failed-workflows:
	@echo "Cleaning up failed workflow runs..."
	@echo "This will delete all failed runs (marked with X) from the last 75 workflow runs"
	@read -p "Are you sure? (y/N): " confirm && [ "$$confirm" = "y" ] || exit 1
	@gh run list --limit 275 | grep "X" | awk '{print $$6}' | xargs -I {} sh -c 'echo "Deleting run {}..." && gh run delete {}'
	@echo "Failed workflow runs cleanup complete!"

# Clean up ALL workflow runs (DESTRUCTIVE - removes everything)
clean-all-workflows:
	@echo "Deleting all workflow runs..."
	@gh run list --limit 1000 --json databaseId | jq -r '.[].databaseId' | while read run_id; do \
		if [ -n "$$run_id" ]; then \
			echo "Deleting run $$run_id..."; \
			gh run delete $$run_id; \
		fi; \
	done
	@echo "All workflow runs deleted!"

# Clean up workflow runs older than 10 minutes
clean-old-workflows:
	@echo "Cleaning up workflow runs older than 10 minutes..."
	@gh run list --limit 1000 --json databaseId,createdAt | jq -r '.[] | select((.createdAt | strptime("%Y-%m-%dT%H:%M:%SZ") | mktime) < (now - 600)) | .databaseId' | while read run_id; do \
		if [ -n "$$run_id" ]; then \
			echo "Deleting old run $$run_id..."; \
			gh run delete $$run_id; \
		fi; \
	done
	@echo "Old workflow runs cleanup complete!"

# List recent workflow runs
list-workflows:
	@echo "Recent workflow runs:"
	@gh run list --limit 20
