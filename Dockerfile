FROM debian:forky-slim

RUN apt-get update && \
    apt-get install -y --no-install-recommends 'gromacs=2026.4-*' grace && \
    rm -rf /var/lib/apt/lists/*

RUN --mount=type=bind,source=soluble_protein/charmm36-feb2026_cgenff-5.0.ff.tgz,target=/work/soluble_protein/charmm36-feb2026_cgenff-5.0.ff.tgz \
    mkdir -p /usr/local/gromacs/share/gromacs/top && \
    tar -xzf /work/soluble_protein/charmm36-feb2026_cgenff-5.0.ff.tgz -C /usr/share/gromacs/top

WORKDIR /work
ENTRYPOINT ["gmx"]
CMD ["--version"]
