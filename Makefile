.PHONY: help clean-workflows list-workflows

help:
	@echo "Available targets:"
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
