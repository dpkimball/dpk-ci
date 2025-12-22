.PHONY: help clean-workflows list-workflows build-fastapi-base build-dagster-base build-frontend-base

help:
	@echo "Available targets:"
	@echo "  build-fastapi-base  - Build FastAPI base image locally (keepsake-fastapi:latest)"
	@echo "  build-dagster-base  - Build Dagster base image locally (keepsake-dagster:latest)"
	@echo "  build-frontend-base - Build frontend base image locally (keepsake-frontend-base:latest)"
	@echo "  list-workflows     - List recent workflow runs"
	@echo "  clean-workflows    - Clean up old failed workflow runs"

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

# =============================================================================
# BUILD BASE IMAGES LOCALLY
# =============================================================================

# Build FastAPI base image locally (only if needed)
build-fastapi-base:
	@echo "🔍 Checking if FastAPI base image needs rebuilding..."
	@if docker inspect keepsake-fastapi:latest >/dev/null 2>&1; then \
		IMAGE_DATE=$$(docker inspect keepsake-fastapi:latest --format='{{.Created}}' 2>/dev/null | cut -d'T' -f1); \
		SOURCE_DATE=$$(stat -f "%Sm" -t "%Y-%m-%d" base-images/fastapi/Dockerfile.base 2>/dev/null || stat -c "%y" base-images/fastapi/Dockerfile.base 2>/dev/null | cut -d' ' -f1); \
		if [ "$$IMAGE_DATE" \< "$$SOURCE_DATE" ] || [ -z "$$IMAGE_DATE" ]; then \
			echo "🔄 Base image is older than source files, rebuilding..."; \
			cd base-images/fastapi && docker build -f Dockerfile.base -t keepsake-fastapi:latest .; \
			echo "✅ FastAPI base image rebuilt: keepsake-fastapi:latest"; \
		else \
			echo "✅ FastAPI base image is up to date: keepsake-fastapi:latest"; \
		fi; \
	else \
		echo "🐳 Building FastAPI base image locally (image doesn't exist)..."; \
		cd base-images/fastapi && docker build -f Dockerfile.base -t keepsake-fastapi:latest .; \
		echo "✅ FastAPI base image built: keepsake-fastapi:latest"; \
	fi

# Build Dagster base image locally
build-dagster-base:
	@echo "🐳 Building Dagster base image locally..."
	@cd base-images/dagster && \
		docker build -f Dockerfile.base -t keepsake-dagster:latest .
	@echo "✅ Dagster base image built: keepsake-dagster:latest"

# Build frontend base image locally
build-frontend-base:
	@echo "🐳 Building frontend base image locally..."
	@cd base-images/frontend && \
		docker build -f Dockerfile.base -t keepsake-frontend-base:latest .
	@echo "✅ Frontend base image built: keepsake-frontend-base:latest"
