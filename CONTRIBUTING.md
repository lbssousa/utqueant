# Contributing

- **Language.** Every string in the project is in English: names, macros, comments, messages, documentation and file names. Lyrics and vowel rules keep their own languages.
- **Decisions.** The [specification](docs/SPECIFICATION.md) prevails. Record new design decisions there.
- **Tests.** Run `just test` before proposing a change. A new geometric rule needs a check in the PDF, not only in the JSON report.
- **Environments.** `flake.nix` and `.devcontainer/` must offer the same TeX packages and font revisions. Change them together.
- **Layers.** Only `lyrics.lua`, `render.lua` and `latex.lua` may call the TeX API.
- **Credits.** Keep the authorship and licence notices of ported code.
- **AI assistance.** Disclose it, and name the model in the commit. Whoever submits a change answers for it. Changes made by the project's agents follow the [review process](docs/AI_DEVELOPMENT.md).
