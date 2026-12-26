# gig_beeswarm

Points for Giggly set side by side where they would lie on one another, as a Giggly plugin after R's
ggbeeswarm: on `GigBeeswarm`, `geom_quasirandom/3`, Giggly's points moved by a position of its own,
`GigBeeswarm.Quasirandom`, and `geom_beeswarm/3`, points packed side by side by a geom of its own once
the panel's size is known. It takes Giggly from Hex (`mix.exs`); Giggly is worked on in its own
session, never edited from here. The scope, its decisions and what is built next are in
`~/.claude/plans/gig-beeswarm.md`.

## Working here

- The commit gate and its hooks are wired by this repository's own `.claude/settings.json`, so
  they fire only for a session whose working directory is this repository; a commit made from
  another repository's session is judged by that repository's gate, not this one.
- **Run `mix quality` bare before every commit** — never piped or filtered, so its failure is
  seen. It stops at the first failing step: format check, `hex.audit`, compile and test with
  warnings as errors, `credo --strict`.
- **The passes, and when:**
  - before a commit touching `test/`: the `elixir-code-review` skill, then `docs-sync`;
  - after every commit that changes `lib/` code: the `mutation-testing` skill, over that commit,
    before anything else is committed.

  Each skill's last step records its mark under `.git/claude-skill-marks/`, in a call of its own;
  `.claude/hooks/commit-gate.sh` denies the commit until the marks are current. A mark is made only
  by finishing its skill, never to get past the gate.
- **Commit, push and tag only on Steve's word**, a release in [RELEASE.md](RELEASE.md)'s order.
  Publishing to Hex needs Steve's keys, and is never done by an agent.

## ggbeeswarm

ggbeeswarm and vipor are GPL: their code is never read or ported here, the image's installed `R/` and
`libs/` included, and none of their code, text or data is copied. The same is kept to for beeswarm,
whose licence is Artistic-2.0. Each layout is built from their manuals' description of it, and its
numbers and drawings are observed by running them, the Docker image
`giggly-r:ggplot2-4.0.3-ggbeeswarm` (ggbeeswarm 0.7.3, beeswarm 0.4.0, vipor 0.4.7). Where a layout is
deterministic, every point's place is matched to within round-off; where it is random, only what must
hold is. An oddity of ggbeeswarm's drawing is copied, but for a clear bug, which is fixed and named in
the README's "Relationship to ggbeeswarm" and the module's opening comment.
