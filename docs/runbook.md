# Runbook

## Current state

The source set is build-complete: every subprogram referenced by the orchestrator now exists in `files/` and the static audit (`scripts/audit_workspace.py`) is clean. The scanner has **not** yet been compiled or executed against a live ZMF/SERNET LPAR — that is the next step.

What it already does well:
- defines the main scanner flow
- models component categories and dependency types
- emits a `summary` block in the live JSON (matches the sample's top-level shape)
- repacks 8600 XML into 80-column source via `CMZXMLSRC` so the source scanners can walk the buffer

What is still missing or incomplete:
- the scanner inventories and graphs dependencies but does **not** export each component source to a local file for GitHub migration (out of scope for this round)
- the checked-in `components.json` and `dependency-graph.dot` are richer than the live COBOL emitter and remain marked as **sample artifacts**, not proven output
- the live JSON emitter omits `github_filename`, per-component `dependency_count`, `flags`, and `migration_notes` — see [files/README.md](../files/README.md) for the live schema and [README.md](../README.md) for the delta vs the sample

## How this runs in Reflective Workspace

You will not run this from this macOS folder directly.

You run it in z/OS roughly like this:
1. Upload every `.cbl` member from `files/` and the JCL members into a source PDS on z/OS.
2. Submit [files/CMPLNK.jcl](../files/CMPLNK.jcl) after customising the PDS names. This compiles `CMZSCNR`, `CMZSRCCB`, `CMZSRCJC`, `CMZSRCPL`, `CMZSRCAS`, `CMZXMLPK`, `CMZXMLCP`, and `CMZXMLSRC`, then link-edits them with `SERXMLRQ` into one load module in `YOUR.CMZSCNR.LOADLIB(CMZSCNR)`.
3. Ensure `SERXMLRQ` and the ZMF XML service libraries are available in `STEPLIB` (see the comment block in `CMZSCNR.jcl`).
4. Submit [files/CMZSCNR.jcl](../files/CMZSCNR.jcl) after customising `SYSIN` and `ZMFCONN`.
5. Review `RPTCAT`, `DOTFILE`, and `JSONOUT`. Steps 020/030 in the JCL copy the DOT and JSON output to `/u/zmfadmin/output/` and render the graph with Graphviz.

Reflective Workspace estimate:
- local development and review: yes
- real execution from this folder: no
- real execution on z/OS with SERNET access: yes, once the load module from `CMPLNK.jcl` is built and `STEPLIB`/`ZMFCONN` are customised

## How to get all code local

The current scanner is not enough by itself to migrate everything to GitHub because it only scans dependencies. It does not persist every retrieved component into separate source files.

The clean path is:
1. Keep the current scanner as the inventory/dependency step.
2. Add an export step after service `8600` retrieval that writes each component source to USS or a sequential dataset using its final GitHub path.
3. Download the exported tree with one of these options:
   - `zowe files download all-members ...`
   - SFTP from USS
   - FTP in binary/text mode as appropriate
4. Run a local normalization step to place files into the final repo layout.
5. Initialize Git locally and push to GitHub.

Suggested target layout:

```text
src/
  cobol/
    programs/
    copybooks/
  pli/
    programs/
  assembler/
jcl/
  jobs/
  procs/
docs/
```

## Local to GitHub path

From this folder today:
1. Run `python3 scripts/audit_workspace.py`
2. Run `python3 scripts/stage_prototype_repo.py --name zmf-codebase-scanner`
3. Review the staged tree under `staging/`
4. Run `git init` inside the staged repo
5. Commit locally
6. Create the GitHub repo and push when ready

## Recommended project names

Best fit:
- `zmf-codebase-scanner`

More migration-focused:
- `zmf-dependency-exporter`
- `cobol-migration-scanner`

More Reflective Workspace-specific:
- `reflective-zmf-scanner`
