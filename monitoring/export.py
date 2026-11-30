import subprocess
from collections import Counter
from datetime import date
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def slurm_lines(*command):
    output = subprocess.check_output(command, text=True, timeout=4)
    return output.splitlines()


def counts(name, description, states):
    yield f"# HELP {name} {description}"
    yield f"# TYPE {name} gauge"
    for state, count in sorted(states.items()):
        yield f'{name}{{state="{state}"}} {count}'


def metrics():
    # A worker in two partitions still counts as one node.
    nodes = dict(
        line.split("|", 1) for line in slurm_lines("sinfo", "-Nh", "-o", "%N|%T")
    )
    queue = slurm_lines("squeue", "-hr", "-o", "%T")
    states = slurm_lines(
        "sacct", "-anXP", "-S", date.today().isoformat(), "-o", "State%32"
    )

    yield from counts(
        "slurm_lab_nodes", "Compute nodes by state.", Counter(nodes.values())
    )
    yield "# HELP slurm_lab_queue_jobs Jobs and array tasks in the queue."
    yield "# TYPE slurm_lab_queue_jobs gauge"
    yield f"slurm_lab_queue_jobs {len(queue)}"
    yield from counts(
        "slurm_lab_jobs_today",
        "Today's job allocations by state.",
        Counter(line.split()[0] for line in states if line.strip()),
    )


class Exporter(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/metrics":
            self.send_error(404)
            return
        try:
            body = ("\n".join(metrics()) + "\n").encode()
        except (subprocess.SubprocessError, ValueError):
            self.send_error(503, "Slurm metrics unavailable")
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 9385), Exporter).serve_forever()
