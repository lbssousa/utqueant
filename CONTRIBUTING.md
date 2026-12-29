# Contributing

- **Language.** Every string in the project is in English: names, macros, comments, messages, documentation and file names (except established Latin chant and psalmody terms decided in the specification, such as `minima`, `finalis`, `intonatio`, `flexa`, `mediatio`, `terminatio`, `tonus`). Lyrics and vowel rules keep their own languages.
- **Decisions.** The [specification](docs/SPECIFICATION.md) prevails. Record new design decisions there.
- **Tests.** Run `just test` before proposing a change. A new geometric rule needs a check in the PDF, not only in the JSON report.
- **Environments.** `flake.nix` and `.devcontainer/` must offer the same TeX packages and font revisions. Change them together. The workflow of the tests has no versions of these: it uses both as they are.
- **Tests on GitHub.** [`tests.yml`](.github/workflows/tests.yml) runs the full suite with Nix and in the container, on every push to `main` and every pull request, and by hand. A failed job keeps its logs and PDFs for 5 days. To reproduce it, run `just test` with Nix, or the two container commands of the [README](README.md#development), in a clean clone. The suite needs no network once the environment is ready; the container job runs without it. The job on ARM (`aarch64-linux`) is an experiment and may fail. The actions are pinned to the commit of a release: update the commit and the comment together.
- **Layers.** Only `lyrics.lua`, `render.lua` and `latex.lua` may call the TeX API.
- **Credits.** Keep the authorship and licence notices of ported code.
- **AI assistance.** Disclose it, and name the model in the commit. Whoever submits a change answers for it. Changes made by the project's agents follow the [review process](docs/AI_DEVELOPMENT.md).
