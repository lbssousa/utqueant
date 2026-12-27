# Instructions for AI agents

UtQueant is a LuaLaTeX package for engraving modern music. These instructions apply to any AI coding agent, whatever its vendor.

## Before changing anything

- Read `docs/STATUS.md` to see where the work stands. Whoever coordinates the roles updates it at the end of every step.
- Read `CONTRIBUTING.md`, and `docs/SPECIFICATION.md` for the rules. The specification prevails.
- Every string in the project is in English. Answer the maintainer in the language they use.
- Commit, push or publish only when the maintainer asks.

## Commands

```sh
just test                  # every test
just unit                  # only the pure Lua tests
just typeset file.tex      # the PDF goes to build/
```

They use the Nix flake, or run directly inside the devcontainer. `README.md` explains both.

## Roles

Changes to code, tests or the specification go through three roles. The full process is in `docs/AI_DEVELOPMENT.md`.

| Role | Instructions |
|---|---|
| Developer | `.agents/skills/developer/SKILL.md` |
| Reviewer | `.agents/skills/reviewer/SKILL.md` |
| Arbiter | `.agents/skills/arbiter/SKILL.md` |

If you were given one of these roles, read its file, follow it, and ignore the next section.

Each role needs a **separate context**: a subagent, or a new session if your tool has no subagents. Never play two roles in the same context. If your tool does not load skills from `.agents/skills/`, tell each agent to read its file.

## Coordinating the roles

1. Give the developer one well-defined task.
2. Give the reviewer the task and the change. Do not add your own opinion or the developer's arguments.
3. Send the findings to the developer, and the answers back to the reviewer, once.
4. If anything is still disputed, give the arbiter the task, the change and both positions, labelled A and B in random order and without saying which role holds which.
5. Show the maintainer the arbiter's brief, together with the original positions, and wait for the decision. Never settle a dispute yourself.
6. Report the outcome, including findings that were withdrawn and checks that could not be run.

Trivial changes, such as a typo, do not need the process. Say so when you skip it.
