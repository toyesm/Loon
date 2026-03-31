# Contributing to ClipDrop

Thank you for your interest in contributing to ClipDrop! This document provides guidelines and instructions for contributing.

## Getting Started

1. **Fork** the repository on GitHub.
2. **Clone** your fork locally:
   ```bash
   git clone https://github.com/<your-username>/Loon.git
   cd Loon
   ```
3. **Open** the project in Xcode:
   ```bash
   open ClipDrop/ClipDrop.xcodeproj
   ```
4. See [docs/BUILDING.md](docs/BUILDING.md) for detailed build instructions.

## Development Workflow

1. Create a branch from `main`:
   ```bash
   git checkout -b feature/your-feature-name
   ```
2. Make your changes.
3. Write or update tests.
4. Run the test suite and ensure it passes.
5. Commit with a descriptive message (see below).
6. Push to your fork and open a Pull Request against `main`.

## Branch Naming

| Prefix | Purpose |
|--------|---------|
| `feature/` | New feature or enhancement |
| `fix/` | Bug fix |
| `refactor/` | Code improvement with no behavior change |
| `docs/` | Documentation only |
| `test/` | Test additions or fixes |
| `chore/` | Build scripts, CI, dependency updates |

## Commit Messages

Follow the [Conventional Commits](https://www.conventionalcommits.org/) style:

```
type(scope): short description

Optional longer description explaining the motivation
and any important implementation details.
```

Examples:
- `feat(recording): add pause/resume support`
- `fix(storage): handle missing recordings directory on first launch`
- `docs(readme): add build prerequisites`
- `test(shortid): add uniqueness collision test`

## Code Style

- Follow existing conventions in the codebase.
- Use `// MARK: -` sections to organize files (Properties, Public API, Private Helpers, etc.).
- Prefer `guard` for early returns.
- Use `os.Logger` for runtime logging, not `print`.
- Keep files focused: one primary type per file.
- Use Swift's access control (`private`, `internal`, `public`) intentionally.

## Testing

- **Unit tests** go in `ClipDrop/ClipDropTests/`.
- **UI tests** go in `ClipDrop/ClipDropUITests/`.
- Aim for meaningful test coverage on service and model logic.
- Tests should be deterministic and not depend on network access or real hardware (mock dependencies where needed).

Run all tests:
```bash
xcodebuild test \
    -project ClipDrop/ClipDrop.xcodeproj \
    -scheme ClipDrop \
    -destination "platform=macOS"
```

## Pull Request Guidelines

- Fill out the [PR template](.github/PULL_REQUEST_TEMPLATE.md).
- Keep PRs focused -- one logical change per PR.
- Include screenshots or recordings for UI changes.
- Ensure CI passes before requesting review.
- Be responsive to review feedback.

## Reporting Bugs

Use the [bug report template](.github/ISSUE_TEMPLATE/bug_report.md). Include:
- Steps to reproduce
- Expected vs. actual behavior
- macOS version and ClipDrop version
- Console logs if applicable

## Requesting Features

Use the [feature request template](.github/ISSUE_TEMPLATE/feature_request.md). Describe the problem you are trying to solve, not just the solution you envision.

## Code of Conduct

This project follows the [Contributor Covenant Code of Conduct](CODE_OF_CONDUCT.md). By participating, you are expected to uphold this code. Please report unacceptable behavior to the project maintainers.

## License

By contributing, you agree that your contributions will be licensed under the [MIT License](LICENSE).
