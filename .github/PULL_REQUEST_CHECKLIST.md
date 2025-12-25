# Pull Request Checklist

Use this checklist before creating or updating a pull request to ensure quality and consistency.

## Pre-PR Steps

- [ ] **Pull from master**: `git fetch origin master && git pull origin master --rebase` (or merge if rebase conflicts)
- [ ] **Run local tests**: Ensure all tests pass locally
- [ ] **Check for linting errors**: Run linters and fix any issues
- [ ] **Review your changes**: `git diff origin/master` to see what you're changing

## Code Quality

- [ ] **Code follows project conventions**: Matches existing code style and patterns
- [ ] **No hardcoded values**: Use environment variables or configuration files
- [ ] **Error handling**: Appropriate error handling and logging
- [ ] **No debug code**: Remove `console.log`, `print()`, `debugger`, etc.

## Documentation

- [ ] **PR description is clear**: Explains what, why, and how
- [ ] **Breaking changes documented**: If applicable, document breaking changes
- [ ] **Comments added**: Complex logic has explanatory comments
- [ ] **README updated**: If workflow or process changes, update docs

## Testing

- [ ] **Tests pass**: All existing tests pass
- [ ] **New tests added**: If adding features, add corresponding tests
- [ ] **Edge cases considered**: Test error scenarios and edge cases
- [ ] **Manual testing done**: Test the changes manually if applicable

## Workflow/CI Specific

- [ ] **Workflow syntax valid**: YAML is valid and follows GitHub Actions patterns
- [ ] **Secrets not exposed**: No secrets or tokens in code/logs
- [ ] **Permissions reviewed**: Check that workflow has correct permissions
- [ ] **Dependencies updated**: If using actions, ensure versions are current
- [ ] **Reusable workflows tested**: If modifying reusable workflows, test with callers

## Final Checks

- [ ] **Branch is up to date**: Latest changes from master are included
- [ ] **Commits are logical**: Each commit represents a complete, logical change
- [ ] **Commit messages are clear**: Follow conventional commit format if project uses it
- [ ] **No merge conflicts**: Branch can be merged cleanly
- [ ] **PR is ready for review**: All checks pass and PR is complete

## Post-Creation

- [ ] **Link related issues**: Reference any related issues or PRs
- [ ] **Request reviewers**: Tag appropriate reviewers
- [ ] **Monitor CI**: Watch for CI failures and fix promptly
- [ ] **Respond to feedback**: Address review comments promptly

---

**Note**: This checklist is a guide. Adjust based on your project's specific needs and requirements.

