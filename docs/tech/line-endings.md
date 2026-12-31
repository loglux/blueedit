# Line endings: LF everywhere (`.gitattributes`)

**The rule:** every text file is LF, in the repository and in every checkout on every machine. `.gitattributes` says
`* text=auto eol=lf`, which git applies whatever `core.autocrlf` is; `.editorconfig` asks editors for LF too. Only
`*.cmd` and `*.bat` would be CRLF (there are none). Pictures, models and archives are marked binary.

**Why** (decided 19 December 2026, after the user asked for one rule instead of fixes as things came up):

- The repository itself was LF already (305 text files, `git ls-files --eol`: `i/lf`), but a checkout on this
  computer was CRLF: Git for Windows' own installer writes `core.autocrlf=true` into its system configuration
  (`C:\Program Files\Git\etc\gitconfig`), so every Windows checkout without a rule of its own gets CRLF.
- That tripped one thing after another: a warning "LF will be replaced by CRLF" on every commit; files written by
  scripts with LF next to files with CRLF (one file was mixed); `export.py`, which reads a clone without autocrlf, took
  a fresh CRLF clone for a changed one and stopped the public release of 0.4.12 and of 0.4.13; and before that, shell
  scripts with CRLF failing in bash (the first rule here, `*.sh eol=lf`).
- `.editorconfig` said `end_of_line = crlf` for C#, against the repository's own LF.
- The tools used here read LF: .NET and its compiler, PowerShell 5.1 and 7, Python, Inno Setup, Windows Terminal, the
  editor itself; bash and the Linux builds need it.

**What keeps it:** `RepoTextTests.Text_files_have_lf_line_endings` fails on a carriage return in any tracked text file of
the checkout, in every `check` and in CI, so a script or an editor that writes CRLF is caught at once.

**A checkout made before the rule** keeps its CRLF files until they are checked out again:
`git add --renormalize .` (the index is LF already, so nothing changes there), then `git rm -r --cached .` and
`git reset --hard` on a clean tree. Done here on 19 December 2026. The CI runner on this computer keeps its workspace
between runs and had such a checkout: `check.yml` does the same there when it finds a CRLF file (found by the new test
on its first run).

**What was checked:** the full `test-all` on the LF checkout (one UI test failed in the parallel run and passed alone,
a timing one); the installer's licence page, which shows `LICENSE`, in Windows Sandbox (`installer-sandbox`): with LF
its lines and paragraphs show as before (19 December 2026, the picture `02-ru-1-licence.png`).
