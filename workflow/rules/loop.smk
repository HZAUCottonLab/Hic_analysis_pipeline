# =============================================================================
# Loop Detection Rules (Mustache)
# Author: HiC Analysis Team
# Date: 2026-04-21
# =============================================================================

GENOME = config["genome"]
MUSTACHE = config["mustache"]

# =============================================================================
# Rule: Loop Detection with Mustache
# =============================================================================

rule loop_mustache:
    """Detect chromatin loops using Mustache."""
    input:
        mcool = cooler_output("{sample}") / "{sample}.mcool",
        sizes = GENOME["sizes"]
    output:
        loops = loop_output("{sample}") / "{sample}_loops.bedpe",
        peaks = loop_output("{sample}") / "{sample}_loops_peaks.bed"
    log:
        stdout = LOGS / "loop" / "loop_mustache_{sample}.stdout.log",
        stderr = LOGS / "loop" / "loop_mustache_{sample}.stderr.log"
    params:
        resolution = MUSTACHE["resolution"],
        search_res = MUSTACHE["search_resolution"],
        p_value = MUSTACHE["p_value_threshold"],
        peak_width = MUSTACHE["peak_width"],
        max_dist = MUSTACHE["max_distance"],
        threads = lambda wildcards, threads: threads
    threads: get_threads("loop_mustache")
    script:
        "../../workflow/scripts/run_mustache.py"

# =============================================================================
# Rule: Filter Mustache Loops
# =============================================================================

rule loop_filter:
    """Filter and annotate mustache loops."""
    input:
        loops = rules.loop_mustache.output.loops,
        gff3 = GENOME["gff3"]
    output:
        filtered = loop_output("{sample}") / "{sample}_loops_filtered.bedpe"
    log:
        stdout = LOGS / "loop" / "loop_filter_{sample}.stdout.log",
        stderr = LOGS / "loop" / "loop_filter_{sample}.stderr.log"
    threads: get_threads("loop_mustache")
    script:
        "../../workflow/scripts/filter_loops.py"
