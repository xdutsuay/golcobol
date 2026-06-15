#!/usr/bin/env python3
from __future__ import annotations

import json
import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
FILES = ROOT / "files"


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def count_call_args(source: str, program_name: str) -> int | None:
    lines = source.splitlines()
    for index, line in enumerate(lines):
        if f"CALL '{program_name}' USING" not in line:
            continue
        count = 0
        current = line.split("USING", 1)[1].strip()
        if current.rstrip().endswith("."):
            current = current.rstrip()[:-1].strip()
            if current:
                count += 1
            return count
        if current:
            count += 1
        for follow in lines[index + 1 :]:
            stripped = follow.strip()
            if not stripped:
                return count
            if re.match(r"^[0-9]{3}-[A-Z0-9-]+\.$", stripped):
                return count
            if re.match(
                r"^(IF|MOVE|PERFORM|CALL|EVALUATE|DISPLAY|SET|ADD|SUBTRACT|COMPUTE|STRING|OPEN|READ|WRITE|CLOSE|EXIT|GOBACK|STOP)\b",
                stripped,
            ):
                return count
            if stripped.endswith("."):
                count += 1
                return count
            count += 1
        return count
    return None


def count_using_params(source: str) -> int | None:
    match = re.search(r"PROCEDURE DIVISION USING(.*?)[.]", source, re.S)
    if not match:
        return None
    tokens = [token for token in re.split(r"\s+", match.group(1).strip()) if token]
    return len(tokens)


def audit() -> int:
    findings: list[str] = []

    main_path = FILES / "CMZSCNR.cbl"
    cobol_parser_path = FILES / "CMZSRCCB.cbl"
    jcl_parser_path = FILES / "CMZSRCJC.cbl"
    json_path = FILES / "components.json"
    readme_path = FILES / "README.md"

    main_source = read_text(main_path)
    cobol_parser_source = read_text(cobol_parser_path)
    jcl_parser_source = read_text(jcl_parser_path)
    sample_readme = read_text(readme_path)

    for program, source in (
        ("CMZSRCCB", cobol_parser_source),
        ("CMZSRCJC", jcl_parser_source),
    ):
        if "STOP RUN" in source:
            findings.append(
                f"{program} still contains STOP RUN; subprograms should return with GOBACK."
            )

    expected = {
        "CMZSRCCB": count_using_params(cobol_parser_source),
        "CMZSRCJC": count_using_params(jcl_parser_source),
    }
    actual = {
        name: count_call_args(main_source, name)
        for name in expected
    }
    for name, expected_count in expected.items():
        actual_count = actual.get(name)
        if expected_count is None or actual_count is None:
            findings.append(f"Could not verify CALL interface for {name}.")
            continue
        if expected_count != actual_count:
            findings.append(
                f"{name} CALL argument mismatch: main passes {actual_count}, subprogram defines {expected_count}."
            )

    missing_modules = [
        module
        for module in ("CMZXMLPK", "CMZXMLCP", "CMZSRCPL", "CMZSRCAS")
        if module in sample_readme and not (FILES / f"{module}.cbl").exists()
    ]
    if missing_modules:
        findings.append(
            "Documented modules are missing from the workspace: "
            + ", ".join(missing_modules)
            + "."
        )

    data = json.loads(read_text(json_path))
    component_count = len(data.get("components", []))
    dependency_count = len(data.get("dependencies", []))
    if data.get("total_components") != component_count:
        findings.append(
            "components.json total_components does not match the listed component entries "
            f"({data.get('total_components')} vs {component_count})."
        )
    if data.get("total_dependencies") != dependency_count:
        findings.append(
            "components.json total_dependencies does not match the listed dependency entries "
            f"({data.get('total_dependencies')} vs {dependency_count})."
        )

    if "summary" in data and component_count < data.get("total_components", 0):
        findings.append(
            "components.json looks like a curated sample artifact rather than the direct output of the checked-in scanner."
        )

    print("Workspace audit")
    print(f"Root: {ROOT}")
    print(f"Findings: {len(findings)}")
    for finding in findings:
        print(f"- {finding}")

    if findings:
        return 1

    print("No issues detected by the static audit.")
    return 0


if __name__ == "__main__":
    sys.exit(audit())
