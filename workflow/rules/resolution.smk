# =============================================================================
# Resolution Evaluation Rules
# Author: HiC Analysis Team
# Date: 2026-04-21
# =============================================================================

GENOME = config["genome"]

# =============================================================================
# Rule: Calculate Hi-C Resolution Quality
# =============================================================================

rule resolution_evaluation:
    """Evaluate Hi-C data resolution quality metrics."""
    input:
        mcool = cooler_output("{sample}") / "{sample}.mcool",
        sizes = GENOME["sizes"]
    output:
        metrics = RESULTS / "{sample}" / "resolution" / "{sample}_resolution_metrics.tsv"
    log:
        stdout = LOGS / "resolution" / "resolution_evaluation_{sample}.stdout.log",
        stderr = LOGS / "resolution" / "resolution_evaluation_{sample}.stderr.log"
    threads: get_threads("resolution_calc")
    script:
        "../../workflow/scripts/calculate_resolution.py"
