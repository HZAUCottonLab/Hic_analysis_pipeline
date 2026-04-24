# =============================================================================
# Genome Preparation Rules
# Author: HiC Analysis Team
# Date: 2026-04-22
# =============================================================================

import os
from pathlib import Path

GENOME = config["genome"]

# Use custom bowtie2 index if provided, otherwise auto-generate under input_files/
_custom_idx = str(GENOME.get("custom_bowtie2_index", "")).strip()
USE_CUSTOM_IDX = bool(_custom_idx)

# The index prefix used by downstream rules (hicpro)
BOWTIE2_INDEX = _custom_idx if USE_CUSTOM_IDX else GENOME["bowtie2_index"]

_idx_files = expand(BOWTIE2_INDEX + ".{idx}.bt2", idx=[0, 1, 2, 3, 4, "rev.1", "rev.2"])

# =============================================================================
# Rule: Build Bowtie2 Index
# =============================================================================

rule build_bowtie2_index:
    """Build Bowtie2 index for the reference genome.

    Skipped automatically if custom_bowtie2_index is set in config.yaml
    and the index files already exist.
    """
    input:
        fasta = GENOME["fasta"]
    output:
        expand(BOWTIE2_INDEX + ".{idx}.bt2", idx=[0, 1, 2, 3, 4, "rev.1", "rev.2"])
    log:
        stdout = LOGS / "genome_prep" / "build_bowtie2_index.stdout.log",
        stderr = LOGS / "genome_prep" / "build_bowtie2_index.stderr.log"
    params:
        prefix = BOWTIE2_INDEX,
        fasta = lambda wildcards, input: input.fasta
    threads: get_threads("bowtie2_index")
    shell:
        """
        bowtie2-build --threads {threads} {params.fasta} {params.prefix}
        """

# =============================================================================
# Rule: Digest Genome with Restriction Enzyme
# =============================================================================

rule digest_genome:
    """Digest genome with restriction enzyme (DpnII)."""
    input:
        fasta = GENOME["fasta"]
    output:
        bed = GENOME["digest_bed"],
        frag_size = RESULTS / "genome" / "fragment_sizes.txt"
    log:
        stdout = LOGS / "genome_prep" / "digest_genome.stdout.log",
        stderr = LOGS / "genome_prep" / "digest_genome.stderr.log"
    params:
        enzyme = GENOME["restriction_enzyme"],
        genome_name = GENOME["name"]
    threads: get_threads("digest_genome")
    script:
        "../../workflow/scripts/digest_genome.py"

# =============================================================================
# Rule: Chromosome Sizes
# =============================================================================

rule chrom_sizes:
    """Generate chromosome sizes file from FASTA index."""
    input:
        fai = GENOME["fai"]
    output:
        sizes = GENOME["sizes"]
    log:
        stdout = LOGS / "genome_prep" / "chrom_sizes.stdout.log",
        stderr = LOGS / "genome_prep" / "chrom_sizes.stderr.log"
    threads: get_threads("chrom_sizes")
    shell:
        """
        cut -f1,2 {input.fai} > {output.sizes}
        """
