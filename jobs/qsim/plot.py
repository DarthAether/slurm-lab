import argparse
import csv
from pathlib import Path

import matplotlib

matplotlib.use("Agg")

from matplotlib import pyplot as plt


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("csv", type=Path)
    args = parser.parse_args()
    with args.csv.open(newline="", encoding="utf-8") as file:
        rows = list(csv.DictReader(file))

    qubits = [int(row["qubits"]) for row in rows]
    rss = [int(row["sacct_max_rss_kib"]) / 1024 for row in rows]
    statevector = [int(row["statevector_bytes"]) / 1024**2 for row in rows]
    fig, axis = plt.subplots(figsize=(8, 4.5), layout="constrained")
    axis.plot(qubits, rss, "o-", label="Slurm batch-step MaxRSS")
    axis.plot(qubits, statevector, "s--", label="Saved complex128 statevector")
    axis.set(
        title="Aer statevector memory",
        xlabel="Qubits",
        ylabel="Memory (MiB, log scale)",
        xticks=qubits[::2],
    )
    axis.set_yscale("log", base=2)
    axis.grid(axis="y", alpha=0.25)
    axis.legend()
    fig.savefig(args.csv.with_suffix(".png"), dpi=160)


if __name__ == "__main__":
    main()
