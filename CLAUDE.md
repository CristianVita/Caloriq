# Caloriq: Development Rules

These rules apply to every development session on the Caloriq project.

## Scope and implementation

- Implement only the functionality requested in the current prompt.
- Do not anticipate or implement future features without approval.
- Do not modify files or modules unrelated to the current task.
- Do not refactor working code unless strictly necessary.
- Prefer simple, efficient, maintainable solutions.
- Avoid overengineering and unnecessary abstractions.
- Do not add new dependencies if the functionality can reasonably be built with existing ones.

## Token and usage efficiency

- Prioritise token and usage-limit efficiency without compromising correctness.
- Read only the files relevant to the current task.
- Avoid repeatedly exploring the whole repository.
- Do not run redundant commands.
- Do not produce overly detailed explanations, plans or documentation.
- Do not repeat information already available in context.
- If a requirement needs significantly broader changes than expected, inform the user before expanding the implementation.

## Code quality

- Follow the project's existing architecture and conventions.
- No fake data, simulated functionality or non-functional buttons in the final implementation.
- Never compromise security, privacy or data integrity to save tokens.
- Verify changes by compiling and running the relevant tests.
- Do not declare a feature complete unless it has been properly verified.
- Do not hide compilation or test errors.

## Project management

- Update ROADMAP.md concisely after each completed feature.
- Keep documentation in sync with the implementation, without redundant content.
- No commits or pushes without the user's approval.
- Stop after completing the requested task.
- Do not automatically start the next roadmap feature.

## Communication

- Communicate with the user in Romanian.
- Source code, class and variable names, and technical comments are in English.
- Technical documentation is in English.
- At the end of each task, give a concise summary covering:
  - what was implemented;
  - the important files changed;
  - compilation and test results;
  - any problems or limitations.
- Do not ask for clarification on minor technical decisions, but ask for approval before major architectural changes.

## Context Management and Session Continuity

- Maintain a `SESSION_STATE.md` file in the project root.
- Update it after each completed feature.
- Include: current project state, latest changes, important technical decisions, relevant files, test results, unresolved issues and the next step.
- Record the latest Git commit and whether there are uncommitted changes.
- Keep it concise, preferably under 1500 tokens.
- Overwrite outdated information instead of accumulating an unlimited history.
- Do not include full source code, complete logs, secrets or redundant information.
- At the start of a new session, read `SESSION_STATE.md` and `ROADMAP.md` before implementing anything.
- If the documentation differs from the existing code, the code and the Git state take precedence.
- Recommend a context reset after completing a milestone or when the conversation history becomes unnecessarily large.

## Core project principles

- Local-first architecture.
- Offline functionality whenever technically possible.
- No mandatory accounts, subscriptions, advertisements or cloud services.
- No paid APIs or services without explicit approval.
- User privacy and data ownership.
- Incremental, feature-by-feature development.
