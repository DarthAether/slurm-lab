import argparse
import json
import time
from pathlib import Path

from qiskit import QuantumCircuit
from qiskit_aer import AerSimulator


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("qubits", type=int, choices=range(10, 25))
    parser.add_argument("array_id", type=int)
    args = parser.parse_args()

    circuit = QuantumCircuit(args.qubits)
    circuit.h(0)
    for control in range(args.qubits - 1):
        circuit.cx(control, control + 1)
    circuit.save_statevector()

    simulator = AerSimulator(
        method="statevector", precision="double", max_parallel_threads=1
    )
    start = time.perf_counter()
    state = simulator.run(circuit).result().get_statevector(circuit)
    elapsed = time.perf_counter() - start
    # Keep the allocated state alive across two Slurm sampling intervals.
    time.sleep(2.2)
    result = {
        "qubits": args.qubits,
        "simulation_wall_seconds": elapsed,
        "statevector_bytes": state.data.nbytes,
    }
    directory = Path.home() / "qsim" / str(args.array_id)
    directory.mkdir(parents=True, exist_ok=True)
    (directory / f"{args.qubits}.json").write_text(json.dumps(result), encoding="utf-8")
    print(json.dumps(result))


if __name__ == "__main__":
    main()
