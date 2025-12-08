.PHONY: help clean-workflows list-workflows

help:
	@echo "Available targets:"
	@echo "  list-workflows     - List recent workflow runs"
	@echo "  clean-workflows    - Clean up old failed workflow runs"

# List recent workflow runs
list-workflows:
	@echo "Recent workflow runs:"
	@gh run list --repo dpkimball/keepsake-images --limit 20

# Clean up old failed workflow runs
clean-workflows:
	@echo "Cleaning up old failed workflow runs..."
	@gh run list --repo dpkimball/keepsake-images --limit 100 --json status,databaseId --jq '.[] | select(.status == "completed") | .databaseId' | while read run_id; do \
		if [ -n "$$run_id" ]; then \
			echo "Deleting completed run $$run_id..."; \
			gh run delete $$run_id --repo dpkimball/keepsake-images 2>/dev/null || true; \
		fi; \
	done
	@echo "Workflow cleanup complete!"
