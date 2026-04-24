# =============================================================================
# Differential Loop Analysis Rules
# Author: HiC Analysis Team
# Date: 2026-04-22
#
# Activated only when comparison.loop.enable == true
# and comparison.loop.sample_pairs is set in config.yaml.
# =============================================================================

wildcard_constraints:
    sample1="[^/]+",
    sample2="[^/]+"

# =============================================================================
# Rule: Find Differential Loops
# =============================================================================

rule diff_loop:
    """Find differential chromatin loops between two conditions."""
    input:
        loops_1 = loop_output("{sample1}") / "{sample1}_loops.bedpe",
        loops_2 = loop_output("{sample2}") / "{sample2}_loops.bedpe",
        mcool_1 = cooler_output("{sample1}") / "{sample1}.mcool",
        mcool_2 = cooler_output("{sample2}") / "{sample2}.mcool"
    output:
        diff_loops = RESULTS / "comparison" / "loop" / "{sample1}_vs_{sample2}" / "differential_loops.bedpe"
    log:
        stdout = LOGS / "diff_loop" / "diff_loop_{sample1}_vs_{sample2}.stdout.log",
        stderr = LOGS / "diff_loop" / "diff_loop_{sample1}_vs_{sample2}.stderr.log"
    params:
        p_threshold = config["comparison"]["loop"]["p_value_threshold"],
        fc_threshold = config["comparison"]["loop"]["log2_fc_threshold"]
    threads: get_threads("diff_loop")
    script:
        "../../workflow/scripts/diff_loop.py"
