# CMZSCNR — ChangeMan ZMF Codebase Scanner
**GitHub Migration Dependency Analyser | IBM z/OS COBOL**

---

## What It Does

Scans your entire ChangeMan ZMF application via the **SERNET XML services
(Reflective Workspace)**, extracts every component, resolves inter-component
dependencies by parsing source, categorises everything for a clean GitHub
migration, and outputs:

| Output DD   | Content                                                      |
|-------------|--------------------------------------------------------------|
| `RPTCAT`    | 133-char sysout categorisation report + GitHub tree layout   |
| `DOTFILE`   | Graphviz DOT dependency graph (render with `dot -Tsvg`)      |
| `JSONOUT`   | JSON component manifest with migration notes                 |

---

## Component Inventory

| Program       | Type         | Purpose                                      |
|---------------|--------------|----------------------------------------------|
| `CMZSCNR`     | Main program | Orchestrates entire scan                     |
| `CMZSRCCB`    | Subprogram   | COBOL source parser (CALL/COPY/EXEC)         |
| `CMZSRCJC`    | Subprogram   | JCL parser (EXEC PGM / EXEC PROC)            |
| `CMZSRCPL`    | Subprogram   | PL/I parser (CALL / %INCLUDE)                |
| `CMZSRCAS`    | Subprogram   | HLASM parser (CALL / COPY)                   |
| `CMZXMLPK`    | Subprogram   | CMN8700I package list XML parser             |
| `CMZXMLCP`    | Subprogram   | CMN8500I component list XML parser           |
| `CMZXMLSRC`   | Subprogram   | CMN8600I XML → 80-col source repacker        |

**External dependencies (provided by ZMF install):**
- `SERXMLRQ` — SERNET request stub (in `CMN.SERCOMC.LOADLIB`)
- `CEE3ABD`  — Language Environment controlled abend

---

## ZMF SERNET Services Used

| Service | CMn Function       | Purpose                       |
|---------|--------------------|-------------------------------|
| 8700    | CMN8700I           | List packages by application  |
| 8500    | CMN8500I           | List components in a package  |
| 8600    | CMN8600I           | Retrieve component source     |

These are standard ZMF XML services available via the **Reflective Workspace**
port (default 6060). Confirm port with your ZMF admin.

---

## Runtime estimates

Wall-clock time is dominated by **SERNET / Reflective Workspace latency**, not local COBOL CPU. The job is single-threaded and issues one XML request at a time.

### Call pattern

| Phase | SERNET service | Count |
|-------|----------------|-------|
| Connect / disconnect | stub | 2 |
| Package inventory | 8700 | 1 |
| Component inventory | 8500 | 1 per package |
| Source retrieval + parse | 8600 | 1 per scannable component |

Scannable types: `COB`, `JCL`, `PRC`, `PLI`, `ASM`. **Copybooks (`CPY`) are not fetched.**

COBOL/JCL parsing and DOT/JSON generation add some CPU but are minor compared with SERNET waits (typically **0.2–2 s per invoke**, sometimes more for large source members).

### Estimates with `SCANDEPS=Y`

| Codebase size | Packages | Components | ~8600 calls | Estimated runtime |
|---------------|----------|------------|-------------|-------------------|
| Small (demo / single app) | 10–30 | 200–800 | 100–400 | **5–20 min** |
| Standard medium app | 50–150 | 2k–5k | 1k–3k | **30 min – 2 hr** |
| Large enterprise app | 200–500+ | 10k–50k | 5k–25k | **2–10+ hr** |

For a **typical medium application** (~1k–3k components, ~50–100 packages), plan **45–90 minutes**.

### Inventory-only run (`SCANDEPS=N`)

Skips all 8600 source fetches. Runtime is usually **1–15 minutes** for medium apps (8700 + one 8500 per package only).

### Calibrating on your LPAR

1. Submit `CMZSCNR.jcl` with `SCANDEPS=N` first.
2. Note `TOTAL COMPONENTS` on `RPTCAT` / sysout.
3. Estimate scannable count at ~50–70% of total (exclude copybooks).
4. Multiply `(packages + scannable_components)` by your observed average SERNET seconds.

### Limits that affect large runs

- `WS-COMP-MAX` = 50,000 components — abend `U1003` if exceeded.
- `WS-XML-RESPONSE` = 32,768 bytes — very large members may truncate; does not materially change runtime.
- JCL `REGION=512M` is sufficient; memory is rarely the bottleneck.

---

## Setup & Compile

### 1. Compile all programs (JCL pattern)

```jcl
//COMPILE EXEC PGM=IGYCRCTL,
//  PARM='RENT,RMODE(ANY),AMODE(31),NODYNAM,LIST'
//SYSLIB  DD DSN=CMN.CMNZMF.COPYLIB,DISP=SHR   ← ZMF copybooks
//        DD DSN=SYS1.MACLIB,DISP=SHR
//SYSIN   DD DSN=YOUR.SOURCE.PDS(CMZSCNR),DISP=SHR
//SYSLIN  DD DSN=YOUR.OBJ.PDS(CMZSCNR),DISP=SHR
```

Repeat for every other source member: `CMZSRCCB`, `CMZSRCJC`, `CMZSRCPL`, `CMZSRCAS`, `CMZXMLPK`, `CMZXMLCP`, `CMZXMLSRC`.

A ready-to-run compile+link job is shipped as [CMPLNK.jcl](CMPLNK.jcl) — customise the PDS names and submit it instead of hand-rolling the steps.

### 2. Link-edit

```jcl
//LKED EXEC PGM=IEWL,PARM='RENT,RMODE(ANY),AMODE(31),LIST,MAP,XREF'
//SYSLIB  DD DSN=CMN.SERCOMC.LOADLIB,DISP=SHR
//SYSLMOD DD DSN=YOUR.CMZSCNR.LOADLIB(CMZSCNR),DISP=SHR
//OBJLIB  DD DSN=YOUR.OBJ.PDS,DISP=SHR
//SYSLIN  DD *
  INCLUDE OBJLIB(CMZSCNR)
  INCLUDE OBJLIB(CMZSRCCB)
  INCLUDE OBJLIB(CMZSRCJC)
  INCLUDE OBJLIB(CMZSRCPL)
  INCLUDE OBJLIB(CMZSRCAS)
  INCLUDE OBJLIB(CMZXMLPK)
  INCLUDE OBJLIB(CMZXMLCP)
  INCLUDE OBJLIB(CMZXMLSR)
  INCLUDE SYSLIB(SERXMLRQ)
  ENTRY   CMZSCNR
  NAME    CMZSCNR(R)
/*
```

### 3. Customise CMZSCNR.jcl

Edit `SYSIN` and `ZMFCONN` inline parms:

```
APPL=XXXX       ← your 4-char ZMF application code
SUBSYS=ZMFS     ← your SERNET subsystem name
LPAR=SYSA       ← target LPAR
PORT=06060      ← SERNET port
USERID=ZMFADM   ← ZMF admin userid with read access
PASSWORD=XXXXX  ← (consider RACF passticket instead)
```

---

## Output: Graphviz DOT Graph

After the job runs, the DOT file lands in USS at:
```
/u/zmfadmin/output/dependency-graph.dot
```

Render it locally after FTP or via USS if Graphviz is installed:

```bash
# SVG (recommended — scalable, opens in browser)
dot -Tsvg dependency-graph.dot -o dependency-graph.svg

# PNG
dot -Tpng -Gdpi=150 dependency-graph.dot -o dependency-graph.png

# PDF
dot -Tpdf dependency-graph.dot -o dependency-graph.pdf

# Graphify / D3 compatible JSON
python3 dot2json.py dependency-graph.dot > graph.json
```

### Node shapes by type

| Shape          | Colour  | Meaning           |
|----------------|---------|-------------------|
| Box            | Blue    | COBOL Program     |
| Note           | Green   | Copybook          |
| Parallelogram  | Orange  | JCL Job           |
| Hexagon        | Purple  | JCL Proc          |
| Diamond        | Red     | PL/I Program      |
| Octagon        | Grey    | Assembler         |
| Cylinder       | Grey    | DB2 dependency    |
| Component      | Grey    | CICS dependency   |

### Edge styles by dependency type

| Style          | Colour  | Meaning           |
|----------------|---------|-------------------|
| Solid bold     | Blue    | CALL              |
| Dashed         | Green   | COPY              |
| Solid bold     | Orange  | EXEC PGM / PROC   |
| Dotted         | Grey    | EXEC SQL/CICS     |

---

## Output: JSON Manifest

The checked-in `files/components.json` is a **sample artifact** (top-level
`"_artifact_kind": "sample"`) and shows the richest possible manifest. The live
JSON written by CMZSCNR 900-WRITE-JSON-MANIFEST has the following shape:

```json
{
  "application": "ACCT",
  "subsystem":   "ZMFS",
  "scan_date":   "2026-06-15",
  "scanner_version": "1.0.0",
  "total_components": 8,
  "total_dependencies": 6,
  "github_structure": { "cobol_programs": "src/cobol/programs", ... },
  "summary": { "COBOL_PROGRAMS": 4, "COPYBOOKS": 2, ... },
  "components": [
    { "name": "ACCTMAIN", "type": "COB", "category": "COBOL PROGRAM",
      "package": "ACCT000001", "status": "BASELINE",
      "github_path": "src/cobol/programs" }
  ],
  "dependencies": [
    { "from": "ACCTMAIN", "from_type": "COB",
      "to":   "ACCTINQ",  "to_type":   "COB", "dep_type": "CALL" }
  ]
}
```

Schema delta vs the sample (`files/components.json`) — fields the live emitter
does **not** produce:

- per-component: `github_filename`, `dependency_count`, `flags { cics, db2 }`
- top-level: `migration_notes`

If the migration tooling needs the richer fields, derive them in a downstream
Python step that reads the live JSON output rather than expanding the COBOL
emitter.

---

## Extending the Scanner

### Add PL/I parsing (`CMZSRCPL`)

Scan for:
- `CALL pgmname(...)` → program call
- `%INCLUDE membername` → include dependency

### Add Assembler parsing (`CMZSRCAS`)

Scan for:
- `CALL  pgmname` → program call
- `COPY  membername` → macro dependency

### Add DB2 stored proc scanning

Extend `CMZSRCCB` to extract `CALL` statements inside `EXEC SQL` blocks.

### Transitive dependency depth

The `MAXDEPTH` parm controls recursive depth. Set to `99` for full transitive
graph (warning: large codebases may hit table limits — increase `WS-DEP-MAX`).

---

## GitHub Migration Path (post-scan)

```
ZMF Codebase                    GitHub
──────────────────────────────────────────────────────
src/ACCT.COBOL(ACCTMAIN)  →  src/cobol/programs/ACCTMAIN.cbl
src/ACCT.COPY(ACCTCPY)    →  src/cobol/copybooks/ACCTCPY.cpy
src/ACCT.JCL(ACCTBAT1)    →  jcl/jobs/ACCTBAT1.jcl
src/ACCT.PROC(ACCTPROC)   →  jcl/procs/ACCTPROC.proc
dependency-graph.dot       →  docs/dependency-graph.dot
components.json            →  docs/components.json
```

Automate the file move with a Python migration script that reads `components.json`
and calls the GitHub API to create blobs/trees in the target repo.

---

## Abend Codes

| Code  | Cause                          | Action                          |
|-------|--------------------------------|---------------------------------|
| U1000 | SERNET connection failed       | Check LPAR/PORT/USERID in ZMFCONN |
| U1001 | Invalid/missing parameter      | Check SYSIN APPL= value         |
| U1002 | Package list retrieval failed  | Check ZMF service 8700 is active |
| U1003 | Component table overflow       | Increase WS-COMP-MAX, recompile |
