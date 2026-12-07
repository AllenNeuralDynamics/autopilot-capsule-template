# feynman-capsule

This is a base capsule for running the [Feynman](https://feynman.is) research agent (built on [Pi](https://pi.dev)) one time, non-interactively, in a Code Ocean Reproducible Run.

Input a prompt (or a workflow argument), and collect anything the agent generates in `/root/capsule/results`, with no expectation of human intervention.

Feynman adds research-specific tooling on top of a general coding agent: paper search (alphaXiv, Semantic Scholar, OpenAlex, PubMed), web search/fetch, PDF parsing, and multi-step workflows with `researcher`/`reviewer`/`verifier`/`writer` subagents.

## Quickstart
1. **Project context**: put project-wide rules in [code/AGENTS.md](code/AGENTS.md): where the data is, how to access it, report format, conventions. Attach any data assets the agent needs to the capsule.
2. **Prompt**: write your prompt in [code/PROMPT.md](code/PROMPT.md) (the default `input`), or type it straight into the `input` field.
3. **Size the job.** There's no dynamic scaling yet: the model, the thinking level, and the machine are fixed for the whole run, so pick them for the biggest thing the agent will have to do:
   - **model**: defaults to `opus`, an extremely capable but reasonably expensive model. `sonnet` is much cheaper and fine for some well-scoped tasks with less emphasis on discovery and interpretation. `fable`, if available, is currently the top model, but very expensive. Its stricter safeguards can refuse or silently end runs on some bio, neuro and ML topics.
   - **thinking**: defaults to `max`. Lower it (`high`/`medium`) for routine tasks to save tokens and time.
   - **machine**: the capsule defaults to `xsmall`, the same as the other agent capsules. That's enough for literature, review and summarization workflows, which are mostly network-bound. If the agent will load large datasets or fit models itself, choose a bigger machine in the capsule's resource settings *before* the run; it can't be changed mid-run, and running out of memory kills the whole session.
4. Click **Run With Parameters**. Follow the live transcript in the run log, and find the outputs in `results/`.
5. **Follow up** (needs a read-only `CODE_OCEAN_API_TOKEN`):
   - **non-interactive**: run again with the computation ID in `resume` and a new `input` to continue working, or in `previous` to start a fresh session that has access to the earlier runs' outputs.
   - **interactive**: set `INTERACTIVE_COMPUTATION_ID=<computation id>` in `code/.env` and open a Cloud Workstation terminal. You'll be dropped into that run's Feynman session to chat with the agent directly.

## Authentication
Feynman needs credentials for at least one model provider:
- **Amazon Bedrock (default)**: the `aind-codeocean-user` AWS assumable role is listed in `.codeocean/secrets.json`, so Code Ocean attaches it to the capsule. Feynman picks up its credentials and uses Bedrock, so nothing else needs configuring.
- **API key (optional)**: to use a provider directly, set e.g. `ANTHROPIC_API_KEY` (or `OPENAI_API_KEY`, `GEMINI_API_KEY`, `OPENROUTER_API_KEY`, ...) in `code/.env`, or add it to your Code Ocean account as a "Custom Key" (see Code Ocean's docs [here](https://docs.codeocean.com/user-guide/compute-capsule-basics/secret-management-guide/adding-editing-a-secret-in-the-account-settings-page#adding-a-new-secret)) and attach it to the capsule.

### `code/.env`
Copy [code/.env.template](code/.env.template) to `code/.env` and fill in what you need. It's git-ignored, so keys don't end up in the capsule's history. `code/run` (and the resume/interactive scripts) sources it before Feynman starts, so it holds API keys and runtime defaults: `FEYNMAN_MODEL`, `FEYNMAN_THINKING`, research-tool keys that raise rate limits, and so on. Values in `.env` override Code Ocean secrets with the same name.

## App Panel parameters

| Parameter | Description |
|---|---|
| `input` | The prompt text, or the workflow argument (topic, file path, URL, ...). The literal value `PROMPT.md` means "use the contents of [code/PROMPT.md](code/PROMPT.md)", which is easier to edit for long prompts. The file is also copied to `results/`. |
| `workflow` | `prompt` is a general one-shot prompt. The others are Feynman's research workflows (see below). |
| `model` | `provider/model`, a bare ID, or a short name (`opus`, `sonnet`, `haiku`). Default `opus`. Empty means `FEYNMAN_MODEL` or Feynman's default. |
| `thinking` | `off` \| `minimal` \| `low` \| `medium` \| `high` \| `xhigh` \| `max`. Default `max`. Blank means `FEYNMAN_THINKING` or Feynman's default. |
| `resume` | Computation ID of an earlier run of this capsule. See [Continuing earlier work](#continuing-earlier-work). |
| `previous` | Computation IDs of earlier runs to use as read-only sources. See [Continuing earlier work](#continuing-earlier-work). |

## Continuing earlier work

| | `resume` | `previous` | interactive mode |
|---|---|---|---|
| Use it to | carry on the same conversation ("now make a PDF report of that") | start a new line of work that builds on earlier outputs | chat with the agent from an earlier run yourself |
| Trigger | `resume` parameter | `previous` parameter (+ bullets in `code/PREVIOUS.md`) | open a Cloud Workstation terminal with `INTERACTIVE_COMPUTATION_ID` set |
| What's downloaded | the computation's entire `results/`, incl. `.feynman/sessions` | each computation's `results/`, excluding dot-folders (no session internals) | as for `resume` (+ `INTERACTIVE_PREVIOUS`) |
| Where it goes | `results/` | merged into `results/` (later runs win conflicts; `PROMPT.md` and agent config are copied in after, so they always win) | `results/` |
| Agent context | the newest session continues, with full history | new, empty session; it finds the prior work in its working directory | the newest (or `INTERACTIVE_SESSION`) session, in Feynman's own terminal UI |

`resume` sends `input` as the next message in the session, or runs a workflow in it if `workflow` isn't `prompt` (e.g. `log` to write a session log). `resume` and `previous` can be combined. [code/PREVIOUS.md](code/PREVIOUS.md) explains the `name = <id>` format and lets you keep a list of earlier runs alongside your notes on them. That list is only read when `previous` is non-empty.

Interactive mode runs from a hook in `~/.bashrc` (added in `environment/postInstall`). If `INTERACTIVE_COMPUTATION_ID` isn't set, it does nothing and the terminal is a plain shell. `code/interactive_mode.sh --list` lists the sessions in a computation without launching anything.

The shared logic is in [code/resume_feynman.sh](code/resume_feynman.sh), [code/previous_runs.sh](code/previous_runs.sh) and [code/computation_download.sh](code/computation_download.sh).

### Why these need a Code Ocean API token
Every Reproducible Run starts in a fresh container with an empty `results/` folder. Feynman's state (config, skills, and the session transcripts in `.feynman/sessions/`) lives in `results/.feynman/`. So once a run ends, the only copy of what it did is in that computation's results on Code Ocean.

There are two ways to get those files into a new run:
- turn the earlier results into a data asset and attach it: manual, slow, and it clutters your assets.
- download them at the start of the run with the Code Ocean API: list the result files, then fetch each one through a signed download URL. This is what `computation_download.sh` does.

A running capsule isn't given any API access of its own, so it needs an access token, provided by the `CODE_OCEAN_API_TOKEN` secret listed in `.codeocean/secrets.json`. Set `CODE_OCEAN_DOMAIN` if you're not on `codeocean.allenneuraldynamics.org`. The token is only used when `resume`, `previous` or interactive mode is used; plain runs don't need it.

### Use a read-only token
**Create the token with read-only access** (in Code Ocean under **Account > Access Tokens**, give Capsules read permission only; Data Assets access isn't needed). The agent runs fully autonomously with unrestricted shell access, and it can read every environment variable, including the token. With a read/write token, a confused or prompt-injected agent could modify, run or delete your capsules and data assets. Prompt injection is a real risk because Feynman reads arbitrary web pages and papers. A read-only token limits the worst case to reading anything you have access to.

Only read access is needed: results are downloaded, and nothing is ever written back to Code Ocean.

Notes:
- The computations must be finished and have results. They're normally earlier runs of this capsule: other capsules' results work with `previous`, but `resume` needs Feynman session files.
- `resume` doesn't re-attach the data assets the earlier run used. Keep the assets the agent needs attached to the capsule.
- With `resume`, `code/AGENTS.md` and `code/.agents/` are re-copied, so edits to them since the earlier run take effect.

## Workflow types
More info can be found in the docs: https://feynman.is/docs/workflows/deep-research

| Workflow | Input | What it does |
|---|---|---|
| `prompt` | free text | Runs one research prompt and then exits. |
| `deepresearch` | topic | Does a thorough investigation across many sources and produces a cited research brief. |
| `lit` | topic / lab / author | Produces a literature review built from paper search and primary sources. |
| `compare` | topic | Produces a source-comparison matrix showing agreements, disagreements, and confidence. |
| `review` | artifact | Writes an internal critique of the artifact, covering likely objections, their severity, and a revision plan. |
| `audit` | paper | Checks a paper's claims against its public code and reports mismatches and reproducibility risks. |
| `replicate` | paper / claim / benchmark | Plans a replication. Execution happens only after an explicit environment choice. |
| `autoresearch` | idea | Runs a bounded experiment loop: try a hypothesis, measure, keep what works, repeat. |
| `recipe` | task / paper | Finds implementable ML training recipes and ranks them, with backing from papers, datasets, and code. |
| `draft` | topic | Turns research findings into a paper-style draft. |
| `summarize` | source / path / URL | Summarizes a paper, report, repo, or PDF. The source stays on disk and is not loaded into context. |
| `log` | (none) | Writes a session log (work done, findings, open questions, next steps) to `notes/`. Most useful with `resume`. |

## Outputs (`results/`)
Feynman's working directory is `results/`, so everything it writes lands there:

- `outputs/`: final reports (e.g. PDFs) end up here
- `.feynman/`: agent config, skills, and session transcripts (`sessions/*.jsonl`). This is what `resume` restores.

The run log (`output`) is a live transcript of the agent's thinking and answers, rendered from Feynman's `--mode json` event stream by [code/stream_events.py](code/stream_events.py). Tool calls aren't printed. The complete record is the session `.jsonl`.

## Config
`code/run` sets `FEYNMAN_HOME=/root/capsule/results`, so Feynman's whole home (`~/.feynman`) is kept in the results. At the start of each run, `code/.agents/` (skills) and `code/AGENTS.md` are copied into `results/.feynman/agent/`.

A Code Ocean "skill" is bundled which *should* guide the agent on the conventions for working in a Reproducible Run (e.g. writing to `results/`, using `scratch/` for large temporary files).

`AGENTS.md` can be used for other general rules that you want the agent to follow regardless of the prompt: coding style, tools to use, where to find project data, report formats etc.

Feynman is installed in `environment/postInstall` (latest release at build time); rebuild the environment to update it.

## References
Feynman docs: https://feynman.is/docs

CLI commands and flags: https://feynman.is/docs/reference/cli-commands/

Configuration and environment variables: https://feynman.is/docs/getting-started/configuration/
