# =============================================================================
# HiC-Pro Pipeline Rules
# Author: HiC Analysis Team
# Date: 2026-04-22
# =============================================================================

import os
from pathlib import Path

GENOME = config["genome"]
HICPRO = config["hicpro"]
INPUT_FILES = config.get("input_files", {})

# HiC-Pro binary path (installed by setup.sh)
_ver = HICPRO.get("version", "v3.1.0")
_ver_dir = _ver.lstrip("v")
HICPRO_BIN = Path(HICPRO.get("install_path", "biosoft")) \
    / f"HiC-Pro-{_ver_dir}" / "bin" / "HiC-Pro"

# Bowtie2 index prefix (may be custom or auto-generated)
_custom_idx = str(GENOME.get("custom_bowtie2_index", "")).strip()
BOWTIE2_INDEX = _custom_idx if _custom_idx else GENOME["bowtie2_index"]

# =============================================================================
# Rule: Generate HiC-Pro Configuration
# =============================================================================

rule hicpro_config_generator:
    """Generate HiC-Pro configuration file from template.

    Depends on build_bowtie2_index to ensure bowtie2 genome index is ready.
    If genome.custom_bowtie2_index is set in config.yaml, the index is assumed
    to already exist and build_bowtie2_index becomes a no-op (touches outputs).
    """
    input:
        config_yaml = "config/config.yaml",
        samples_csv = config["samples_file"],
        # Ensure bowtie2 index is built before generating HiC-Pro config
        bowtie2_index = expand(BOWTIE2_INDEX + ".{idx}.bt2",
                                idx=[0, 1, 2, 3, 4, "rev.1", "rev.2"])
    output:
        hicpro_config = RESULTS / "hicpro_configure.txt"
    log:
        stdout = LOGS / "hicpro" / "hicpro_config_generator.stdout.log",
        stderr = LOGS / "hicpro" / "hicpro_config_generator.stderr.log"
    params:
        bin_sizes = " ".join(map(str, config["resolutions"]["hicpro"])),
        idx_path = lambda wildcards: os.path.dirname(BOWTIE2_INDEX)
    threads: get_threads("hicpro_config_generator")
    script:
        "../../workflow/scripts/hicpro_config_generator.py"

# =============================================================================
# Rule: HiC-Pro Execution
# =============================================================================

rule hicpro:
    """Run HiC-Pro pipeline for all samples.

    FASTQ files are read from the paths specified in samples.csv (fastq_dir column).
    By default, place your Hi-C FASTQ files under:
      input_files/hic/{sample_name}/{sample_name}_R1.fastq.gz
      input_files/hic/{sample_name}/{sample_name}_R2.fastq.gz
    """
    input:
        config = rules.hicpro_config_generator.output.hicpro_config,
        fastq_1 = lambda wildcards: os.path.join(
            get_sample_info(wildcards.sample, "fastq_dir"),
            get_sample_info(wildcards.sample, "read1_suffix")
        ),
        fastq_2 = lambda wildcards: os.path.join(
            get_sample_info(wildcards.sample, "fastq_dir"),
            get_sample_info(wildcards.sample, "read2_suffix")
        )
    output:
        valid_pairs = hicpro_output("{sample}") / "{sample}_allValidPairs.gz",
        bowtie_bam = hicpro_output("{sample}") / "bowtie_results" / "bwt2" / "{sample}" / "{sample}.sort.bam"
    log:
        stdout = LOGS / "hicpro" / "hicpro_{sample}.stdout.log",
        stderr = LOGS / "hicpro" / "hicpro_{sample}.stderr.log"
    params:
        sample = "{sample}",
        outdir = hicpro_output("{sample}"),
        workdir = os.getcwd(),
        bin_sizes = " ".join(map(str, config["resolutions"]["hicpro"])),
        hicpro_bin = str(HICPRO_BIN)
    threads: get_threads("hicpro_mapping")
    shell:
        """
        set -euo pipefail

        # Verify HiC-Pro binary exists
        if [ ! -f "{params.hicpro_bin}" ]; then
            echo "[hicpro] ERROR: HiC-Pro not found at {params.hicpro_bin}" >&2
            echo "[hicpro] Please run: ./setup.sh --hicpro" >&2
            exit 1
        fi

        echo "[hicpro] Using HiC-Pro: {params.hicpro_bin}"

        # Create sample-specific output directory
        mkdir -p {params.outdir}

        # Get absolute paths
        RAW_DIR=$(dirname {input.fastq_1})

        # Run HiC-Pro
        {params.hicpro_bin} \
            -c {input.config} \
            -i $RAW_DIR \
            -o {params.outdir} \
            -n {params.sample} \
            -b {params.bin_sizes} \
            -p
        """
