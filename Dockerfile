FROM debian:trixie-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates gcc libopenmpi-dev munge openmpi-bin procps python3-venv \
        slurm-client slurmctld slurmd slurmdbd slurm-wlm-basic-plugins slurm-wlm-mysql-plugin \
    && rm -rf /var/lib/apt/lists/*

RUN rm -f /etc/munge/munge.key \
    && mungekey --create \
    && chown munge:munge /etc/munge/munge.key \
    && chmod 0400 /etc/munge/munge.key \
    && groupadd --gid 2000 labusers \
    && useradd --uid 2001 --gid labusers --home-dir /shared/alice --shell /bin/bash alice \
    && useradd --uid 2002 --gid labusers --home-dir /shared/bob --shell /bin/bash bob

COPY requirements.txt /tmp/requirements.txt
RUN python3 -m venv /opt/lab-venv \
    && /opt/lab-venv/bin/pip install --no-cache-dir -r /tmp/requirements.txt \
    && rm /tmp/requirements.txt

ENV PATH="/opt/lab-venv/bin:$PATH" LANG=C.UTF-8
COPY config/slurm.conf config/cgroup.conf /etc/slurm/
COPY compose-entrypoint.sh /usr/local/bin/lab-start
RUN chmod 0755 /usr/local/bin/lab-start

COPY jobs /lab/jobs
RUN mpicc -Wall -Wextra -Werror /lab/jobs/mpi.c -o /usr/local/bin/lab-mpi
COPY monitoring/export.py /lab/monitoring/export.py

WORKDIR /shared
ENTRYPOINT ["/usr/local/bin/lab-start"]
