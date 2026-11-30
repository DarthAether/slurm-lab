import argparse
import csv
import json
import re
import subprocess
from pathlib import Path

FIELDS = (
    "qubits",
    "simulation_wall_seconds",
    "slurm_elapsed_seconds",
    "sacct_max_rss_kib",
    "statevector_bytes",
)


def accounting(job):
    output = subprocess.run(
        [
            "sacct",
            "-nP",
            "-j",
            str(job),
            "--units=K",
            "-o",
            "JobID%40,State%32,ElapsedRaw,MaxRSS",
        ],
        check=True,
        text=True,
        capture_output=True,
    ).stdout
    steps = {}
    for line in output.splitlines():
        identifier, state, elapsed, rss = line.split("|")
        match = re.fullmatch(rf"{job}_(\d+)\.batch", identifier)
        if not match:
            continue
        if state != "COMPLETED":
            raise SystemExit(f"{identifier} has state {state}")
        if not rss:
            raise SystemExit(f"{identifier} is missing MaxRSS")
        memory = re.fullmatch(r"(\d+(?:\.\d+)?)K?", rss)
        if not memory:
            raise SystemExit(f"Unexpected MaxRSS unit for {identifier}: {rss}")
        steps[int(match[1])] = (int(elapsed), int(float(memory[1])))
    return steps


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("array_id", type=int)
    args = parser.parse_args()
    directory = Path.home() / "qsim" / str(args.array_id)
    steps = accounting(args.array_id)
    expected = set(range(10, 25))
    if steps.keys() != expected:
        raise SystemExit(
            f"Missing completed batch steps: {sorted(expected - steps.keys())}"
        )

    rows = []
    for qubits, (elapsed, rss) in sorted(steps.items()):
        row = json.loads((directory / f"{qubits}.json").read_text(encoding="utf-8"))
        if row["qubits"] != qubits or row["statevector_bytes"] != 16 * (1 << qubits):
            raise SystemExit(f"Unexpected statevector size for {qubits} qubits")
        if rss <= 0 or elapsed <= 0:
            raise SystemExit(f"Invalid accounting sample for {qubits} qubits")
        row.update(slurm_elapsed_seconds=elapsed, sacct_max_rss_kib=rss)
        rows.append(row)

    path = directory / "qsim.csv"
    with path.open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerows(rows)
    print(path)


if __name__ == "__main__":
    main()
