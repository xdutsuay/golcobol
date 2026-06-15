#!/usr/bin/env python3
from __future__ import annotations

import argparse
import shutil
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
FILES = ROOT / "files"


def write_text(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


def copy_file(source: Path, target: Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, target)


def stage_repo(repo_name: str) -> Path:
    target_root = ROOT / "staging" / repo_name
    if target_root.exists():
        shutil.rmtree(target_root)

    copy_file(FILES / "CMZSCNR.cbl", target_root / "src" / "mainframe" / "cobol" / "CMZSCNR.cbl")
    copy_file(FILES / "CMZSRCCB.cbl", target_root / "src" / "mainframe" / "cobol" / "CMZSRCCB.cbl")
    copy_file(FILES / "CMZSRCJC.cbl", target_root / "src" / "mainframe" / "cobol" / "CMZSRCJC.cbl")
    copy_file(FILES / "CMZSCNR.jcl", target_root / "jcl" / "CMZSCNR.jcl")
    copy_file(FILES / "components.json", target_root / "docs" / "components.json")
    copy_file(FILES / "dependency-graph.dot", target_root / "docs" / "dependency-graph.dot")
    copy_file(FILES / "README.md", target_root / "docs" / "scanner-design.md")
    if (ROOT / "files.zip").exists():
        copy_file(ROOT / "files.zip", target_root / "archive" / "files.zip")

    write_text(
        target_root / "README.md",
        "\n".join(
            [
                f"# {repo_name}",
                "",
                "Prototype workspace staged from the local scanner folder.",
                "",
                "Contents:",
                "- COBOL scanner sources under `src/mainframe/cobol/`",
                "- JCL under `jcl/`",
                "- Sample migration artifacts under `docs/`",
                "- Original bundle under `archive/`",
                "",
                "Suggested next steps:",
                "1. Run a compile/test cycle on z/OS after adding the missing parser modules.",
                "2. Add a real source-export step so each component is written as a file.",
                "3. Initialize Git and push this staged tree to GitHub.",
                "",
            ]
        ),
    )

    write_text(
        target_root / ".gitignore",
        "\n".join(
            [
                "__pycache__/",
                ".DS_Store",
                "*.png",
                "*.svg",
                "*.pdf",
                "*.log",
                "*.lst",
                "*.sysout",
                "",
            ]
        ),
    )

    return target_root


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Stage the current prototype into a GitHub-friendly repo layout."
    )
    parser.add_argument(
        "--name",
        default="zmf-codebase-scanner",
        help="Repository directory name to create under staging/",
    )
    args = parser.parse_args()

    target = stage_repo(args.name)
    print(target)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
