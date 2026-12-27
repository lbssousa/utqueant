# AI-assisted development

UtQueant is developed with the help of AI agents, under the responsibility of a human maintainer. This document explains who does what, and why the process has this shape.

## Roles

| Role | Does | Does not |
|---|---|---|
| **Developer** (AI) | Implements a task with its tests; answers the review | Change design decisions |
| **Reviewer** (AI) | Critically analyses the work and gives evidence for each finding | Edit the work |
| **Arbiter** (AI) | Checks the facts of a dispute and writes a brief with a recommendation | Decide |
| **Maintainer** (human) | Sets the tasks and the design, settles every dispute, accepts the result | Delegate the final decision |

The instructions do not depend on any vendor. They use two open formats:

- [`AGENTS.md`](../AGENTS.md), in the [AGENTS.md](https://agents.md) format, has the general instructions and says how to coordinate the roles.
- [`.agents/skills/`](../.agents/skills) has one file per role, in the [Agent Skills](https://agentskills.io/specification) format.

We found no common format for defining subagents, so the way to start each role depends on the tool. A tool that does not load `.agents/skills/` can still be told to read the role's file.

## Process

```
task ─> developer ─> reviewer ─> developer answers ─> reviewer, second round
                                                          │
                              agreement, with evidence <──┴──> dispute
                                         │                        │
                                         │                     arbiter
                                         │                        │ brief
                                         └────> maintainer <──────┘
```

1. The developer delivers the change and the test results.
2. The reviewer reads the change with a fresh context and lists numbered findings.
3. The developer accepts, disputes or refers each finding to the maintainer.
4. The reviewer closes, withdraws or keeps each finding. **There is no third round.**
5. If a dispute remains, the arbiter investigates it and the maintainer decides.

The maintainer also decides, without waiting for a dispute, anything that changes a rule marked **[D]** in the [specification](SPECIFICATION.md), the licence, the public commands or what is published.

## Records

A dispute settled by the maintainer is recorded in `docs/debates/NNNN-short-title.md`, with the question, both positions, the arbiter's brief, the decision and its reason. If the decision sets a rule, the specification is updated too.

Commits made with AI assistance name the model in a trailer, such as `Co-Authored-By`.

## Why this shape

Research on debate between language models is encouraging but mixed, so the process borrows its safeguards as well as the idea.

| Finding | Consequence here |
|---|---|
| Debate between two models helped a less informed judge find the right answer: 76% for model judges and 88% for humans, against 48% and 60% without debate [1]. The original proposal already had a human as the judge [2] | A human decides, after seeing both positions |
| Models struggle to correct their own reasoning without external feedback [3] | Another agent reviews, and tests and measurements count as evidence |
| In a code-review protocol with a main agent, a reviewer and a critic, disagreement was useful when it was minimal, structured and based on evidence. Without constraints, agents reached a false consensus [4] | Few roles, numbered findings, and evidence required to approve as well as to object |
| Agents often abandon correct answers to agree with others, and debate can then do worse than a single agent [5][6] | Two rounds at most; no agent may give in just to close a discussion |
| Model judges favour answers because of their position [7] or because they recognise their own text [8] | The arbiter gets the positions as A and B, in random order, and only advises |
| Adversarial review improved code generation and security audits, but made requirements analysis worse, with a bias toward simplification [9] | The reviewer checks completeness explicitly |

A survey of 1,000 popular GitHub repositories found 118 policies on AI contributions; 51% require disclosure and 74% require a human in the loop [10]. This project does both.

## Limits

- The studies used other tasks and models. None of them shows that this exact process works for music engraving.
- If the three agents run on the same model, they can share blind spots. When the tool allows it, use different models of similar capability.
- That the reviewer and the arbiter do not change the project is an instruction, not a technical barrier. Tools that can restrict permissions should give them read access plus the commands needed to build and test.
- Agreement between agents is not proof. The automatic tests, printed proofs and human reviewers remain necessary.
- The code of phase 0 was written with AI assistance **before** this process existed. It was reviewed through the process afterwards, on 2026-12-26 and 2026-12-27. The design documents written before it were used as the reference for that review, not debated in the same way.

## References

The summaries above rely on the abstracts of these papers.

1. Khan et al., [Debating with More Persuasive LLMs Leads to More Truthful Answers](https://arxiv.org/abs/2402.06782), 2024.
2. Irving, Christiano and Amodei, [AI safety via debate](https://arxiv.org/abs/1805.00899), 2018.
3. Huang et al., [Large Language Models Cannot Self-Correct Reasoning Yet](https://arxiv.org/abs/2310.01798), 2023.
4. Qiu and Gill, [Adversarial Review: Cooperative Code Review through Structured Disagreement](https://icml.cc/virtual/2026/76905), ICML 2026 workshop.
5. Wynn, Satija and Hadfield, [Talk Isn't Always Cheap: Understanding Failure Modes in Multi-Agent Debate](https://arxiv.org/abs/2509.05396), 2025.
6. Yao et al., [Peacemaker or Troublemaker: How Sycophancy Shapes Multi-Agent Debate](https://arxiv.org/abs/2509.23055), 2025.
7. Shi et al., [Judging the Judges: A Systematic Study of Position Bias in LLM-as-a-Judge](https://arxiv.org/abs/2406.07791), 2024.
8. Panickssery, Bowman and Feng, [LLM Evaluators Recognize and Favor Their Own Generations](https://arxiv.org/abs/2404.13076), 2024.
9. Zhou, Dai and Ling, [TriAdReview: Triangular Adversarial Review Architecture for Multi-Model Technical Document Generation](https://arxiv.org/abs/2606.15074), 2026.
10. Hora and Robbes, [AI Policy, Disclosure, and Human in the Loop](https://arxiv.org/abs/2605.16706), 2026.
