# UtQueant

Modern music engraving inside LuaLaTeX, with the care GregorioTeX gives to square notation: syllables centred on their vowels, bars of any size, and symbols aligned with them.

> **Experimental.** UtQueant is in phase 0. It engraves one voice of free-rhythm chant; commands may still change. See [what works today](docs/SPECIFICATION.md#11-what-works-today).

```latex
\documentclass{article}
\usepackage{fontspec}
\setmainfont{EB Garamond}
\usepackage{utqueant}
\begin{document}
\begin{utqueant}
  \clef{treble}
  \syl{Glo-}{g'} \syl{ri-}{a' b'} \syl{a}{a'}
  \scorebar[above=†]{minima}
  \syl{Pa-}{g'} \syl{tri}{a'} \scorebar{finalis}
\end{utqueant}
\end{document}
```

Compile with `lualatex`. No shell escape, external program or second run is needed. More examples are in [`examples/corpus`](examples/corpus).

## AI-assisted development

**This project is developed with the assistance of AI.** It uses a debate model with three AI agents and a human maintainer:

- the **developer** implements each task;
- the **reviewer** critically analyses the developer's work;
- if they disagree, the **human maintainer** makes the final decision, assisted by the **arbiter**, which checks the facts and recommends but does not decide.

The code of phase 0 was also written with AI assistance, before this process existed, and was reviewed through it afterwards. The roles, the rules and the research behind them are in [AI-assisted development](docs/AI_DEVELOPMENT.md). The instructions for the agents, starting with [`AGENTS.md`](AGENTS.md), do not depend on any AI tool.

## Development

Both environments have the same tools and the same versions of the music fonts.

**With Nix:**

```sh
just test                       # or: nix develop path:. --command tests/all.sh
just typeset my-score.tex       # the PDF goes to build/
```

**Without Nix**, use the devcontainer in an editor that supports it, or directly:

```sh
docker build -t utqueant-dev .devcontainer
docker run --rm -v "$PWD:/work" -w /work utqueant-dev just test
```

With rootless Podman, add `--userns=keep-id:uid=1000,gid=1000 --user 1000` to `podman run`, so that the files in `build/` belong to you. On SELinux systems, write the volume as `"$PWD:/work:Z"`.

## Documentation

- [Specification](docs/SPECIFICATION.md): commands, settings and rules.
- [Plan](docs/PLAN.md): reasons, roadmap and results.
- [AI-assisted development](docs/AI_DEVELOPMENT.md): agents, review process and references.
- [Contributing](CONTRIBUTING.md).

## Licence

GPL-3.0-or-later. The vowel rules come from [Gregorio](https://gregorio-project.github.io/) through the lbssousa/musixtex fork. Bravura and Leland are separate packages under the SIL Open Font License.
