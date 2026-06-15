# ZMF Codebase Scanner Prototype

This workspace contains a prototype COBOL-based scanner for extracting ChangeMan ZMF package/component metadata, scanning dependencies, and preparing a GitHub migration inventory.

The static audit now passes and the source set is build-complete. The scanner still needs to be compiled, link-edited, and run on z/OS against a live SERNET / Reflective Workspace before it can be considered production-ready.

Recommended GitHub repository name: `zmf-codebase-scanner`

Other good options:
- `zmf-dependency-exporter`
- `cobol-migration-scanner`
- `reflective-zmf-scanner`

What is in this repo:
- [files/CMZSCNR.cbl](files/CMZSCNR.cbl) — main batch orchestrator
- [files/CMZSRCCB.cbl](files/CMZSRCCB.cbl) — COBOL source scanner
- [files/CMZSRCJC.cbl](files/CMZSRCJC.cbl) — JCL source scanner
- [files/CMZSRCPL.cbl](files/CMZSRCPL.cbl) — PL/I source scanner
- [files/CMZSRCAS.cbl](files/CMZSRCAS.cbl) — HLASM source scanner
- [files/CMZXMLPK.cbl](files/CMZXMLPK.cbl) — CMN8700I package list XML parser
- [files/CMZXMLCP.cbl](files/CMZXMLCP.cbl) — CMN8500I component list XML parser
- [files/CMZXMLSRC.cbl](files/CMZXMLSRC.cbl) — CMN8600I source extractor (XML → 80-col records)
- [files/CMZSCNR.jcl](files/CMZSCNR.jcl) — batch execution JCL
- [files/CMPLNK.jcl](files/CMPLNK.jcl) — full compile + link-edit JCL for every module
- [files/components.json](files/components.json) — **sample** manifest, not live scanner output
- [files/dependency-graph.dot](files/dependency-graph.dot) — **sample** Graphviz output
- [docs/runbook.md](docs/runbook.md)
- [scripts/audit_workspace.py](scripts/audit_workspace.py)
- [scripts/stage_prototype_repo.py](scripts/stage_prototype_repo.py)

Useful commands:

```bash
python3 scripts/audit_workspace.py
python3 scripts/stage_prototype_repo.py --name zmf-codebase-scanner
```

## Runtime estimates (z/OS batch)

Wall-clock time is dominated by **SERNET round-trips**, not COBOL parsing or report generation. Each run performs roughly:

```
1 × connect
1 × service 8700 (package list)
P × service 8500 (one per package)
N × service 8600 (one per scannable component)
```

`N` includes COBOL programs, JCL, procs, PL/I, and assembler. **Copybooks are skipped** (no 8600 fetch). Expect **~0.2–2 seconds per SERNET invoke** on a typical LPAR (faster same-LPAR, slower cross-LPAR or under load).

| Codebase size | Packages | Components | ~8600 calls (`SCANDEPS=Y`) | Estimated runtime |
|---------------|----------|------------|----------------------------|-------------------|
| Small (demo / single app) | 10–30 | 200–800 | 100–400 | **5–20 min** |
| Standard medium app | 50–150 | 2k–5k | 1k–3k | **30 min – 2 hr** |
| Large enterprise app | 200–500+ | 10k–50k | 5k–25k | **2–10+ hr** |

**Planning rule of thumb:** for a typical application (~1k–3k components, ~50–100 packages), budget **45–90 minutes** with `SCANDEPS=Y`.

**Inventory only (`SCANDEPS=N`):** only 8700 + one 8500 per package — often **1–15 minutes** even for medium apps.

**Sizing a first run:** submit once with `SCANDEPS=N`, read `TOTAL COMPONENTS` from `RPTCAT`, then estimate:

`runtime ≈ (packages + scannable_components) × avg_SERNET_seconds`

where scannable components are roughly **50–70%** of the total (copybooks excluded). Watch for `U1003` if the estate approaches the **50,000** component table limit.

More detail: [files/README.md](files/README.md#runtime-estimates).

## Live runtime JSON vs sample components.json

`files/components.json` is a hand-curated example showing the richest manifest shape — it includes `github_filename`, per-component `dependency_count`, `flags`, and a `migration_notes` array.

The live JSON emitted by CMZSCNR 900-WRITE-JSON-MANIFEST (after this round) writes:

- top level: `application`, `subsystem`, `scan_date`, `scanner_version`, `total_components`, `total_dependencies`, `github_structure`, `summary`, `components[]`, `dependencies[]`
- per component: `name`, `type`, `category`, `package`, `status`, `github_path`
- per dependency: `from`, `from_type`, `to`, `to_type`, `dep_type`

If you need the richer fields in the migration manifest, post-process the live JSON output on USS or in a downstream Python step rather than expanding the COBOL emitter.
