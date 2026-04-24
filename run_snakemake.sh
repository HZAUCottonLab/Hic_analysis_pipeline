#!/bin/bash
#DSUB -R 'cpu=10'
#DSUB -e %J.err
#DSUB -o %J.out
#DSUB -n hic_pipeline
#DSUB -aa
#DSUB -q x86

# HiC Analysis Pipeline
# Time: 2026-04-24
# Purpose: Submission script for Plant Hi-C Analysis Pipeline

set -euo pipefail

WORKDIR="$(cd "$(dirname "$0")" && pwd)"
cd "${WORKDIR}"

# Activate base conda environment (snakemake + cluster-generic plugin live here)
source "$(dirname "$0")/lib/conda_utils.sh"
activate_conda
conda activate base

SNAKEFILE="${SNAKEFILE:-Snakefile}"
CONFIG="${CONFIG:-config/config.yaml}"

mkdir -p logs/dsub
for f in workflow/rules/*.smk; do
    r="$(basename "$f" .smk)"
    mkdir -p "logs/dsub/${r}"
done

snakemake \
    --executor cluster-generic \
    -j 500 \
    -s "${SNAKEFILE}" \
    --configfile "${CONFIG}" \
    --rerun-incomplete \
    --keep-going \
    --latency-wait 60 \
    --default-resources 'tmpdir=/tmp' \
    --jobscript workflow/profile/jobscript.sh \
    --conda-base-path /share/home/yjwang25/miniconda3 \
    --cluster-generic-submit-cmd 'bash workflow/profile/dsub_submit.sh "{jobscript}"'
