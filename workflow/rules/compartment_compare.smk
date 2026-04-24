# =============================================================================
# Compartment Comparison Rules
# Author: HiC Analysis Team
# Date: 2026-04-22
#
# Activated only when comparison.compartment.enable == true
# and comparison.compartment.reference_sample is set in config.yaml.
# =============================================================================

wildcard_constraints:
    sample1="[^/]+",
    sample2="[^/]+",
    res="\d+"

# =============================================================================
# Rule: Compare Compartments Between Samples
# =============================================================================

rule compartment_compare:
    """Compare A/B compartments between two samples."""
    input:
        eigen_1 = compartment_output("{sample1}") / "{res}" / "{sample1}_E1.txt",
        eigen_2 = compartment_output("{sample2}") / "{res}" / "{sample2}_E1.txt"
    output:
        comparison = RESULTS / "comparison" / "compartment" / "{sample1}_vs_{sample2}" / "{res}" / "comparison.bedGraph"
    log:
        stdout = LOGS / "compartment_compare" / "compartment_compare_{sample1}_vs_{sample2}_{res}.stdout.log",
        stderr = LOGS / "compartment_compare" / "compartment_compare_{sample1}_vs_{sample2}_{res}.stderr.log"
    params:
        res = "{res}"
    threads: get_threads("compartment_compare")
    script:
        "../../workflow/scripts/compartment_compare.py"
