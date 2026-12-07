# Previous runs

Earlier computations containing Feynman runs listed here are downloaded directly
into the results folder, which is also the agent's working directory, so their
output and this run's output form one merged tree. Existing files are always
overwritten, and the merge happens before the capsule's own `PROMPT.md` and
agent instructions are copied in, so those always win a conflict. Nothing is
injected into the agent instructions: Feynman detects the prior work from the
working directory itself. This is for
*reading* earlier output; to carry on a previous session instead, use the
`resume` parameter.

List one computation per line, as a bullet starting at the left margin. A name is optional: whatever text sits before the ID labels that run in the log, and a line holding only an ID is labelled by the ID. For example:

    - neurons = 34081339-cf54-4268-bd87-7a669b168dd3
    - mouse = aa960008-212e-415e-b875-49f975a5509d
    - combi-simple-report = 89d5a19d-25a4-4804-9f67-43aaa4b7e21d

Only left-margin bullets are read, so indented lines like those stay examples.
Every other line is free text, and the whole file travels with the results as
`PREVIOUS.md`.

Where two runs produced the same file path, the one listed later wins.

The `previous` parameter accepts the same shapes, comma-separated, and is merged
with this list.

This file is only read when the `previous` parameter names at least one
computation. Leaving `previous` empty does nothing: no prior runs are
downloaded, whatever is listed below.

## Runs

<!-- add your bullets below -->
