# =============================================================================
# TAD Detection Rules (3DNetMod)
# Author: HiC Analysis Team
# Date: 2026-04-21
# =============================================================================

GENOME = config["genome"]
TDNETMOD = config["tdnetmod"]

# =============================================================================
# Rule: TAD Detection with 3DNetMod
# =============================================================================

rule tad_3dnetmod:
    """Detect TAD boundaries using 3DNetMod."""
    input:
        mcool = cooler_output("{sample}") / "{sample}.mcool",
        sizes = GENOME["sizes"]
    output:
        tad_bed = tad_output("{sample}") / "{res}" / "{sample}_TADs.bed",
        boundaries = tad_output("{sample}") / "{res}" / "{sample}_boundaries.bed",
        domains = tad_output("{sample}") / "{res}" / "{sample}_domains.bed"
    log:
        stdout = LOGS / "tad" / "tad_3dnetmod_{sample}_{res}.stdout.log",
        stderr = LOGS / "tad" / "tad_3dnetmod_{sample}_{res}.stderr.log"
    params:
        res = "{res}",
        script_path = TDNETMOD["script_path"],
        dist_thresh = TDNETMOD["distance_threshold"],
        detect_res = TDNETMOD["detect_resolution"]
    threads: get_threads("tad_3dnetmod")
    script:
        "../../workflow/scripts/run_3dnetmod.py"

# =============================================================================
# Rule: TAD Insulation Score
# =============================================================================

rule tad_insulation:
    """Calculate TAD insulation score using cooltools."""
    input:
        mcool = cooler_output("{sample}") / "{sample}.mcool"
    output:
        insulation = tad_output("{sample}") / "{res}" / "{sample}_insulation.tsv"
    log:
        stdout = LOGS / "tad" / "tad_insulation_{sample}_{res}.stdout.log",
        stderr = LOGS / "tad" / "tad_insulation_{sample}_{res}.stderr.log"
    params:
        res = "{res}"
    threads: get_threads("tad_3dnetmod")
    shell:
        """
        cooltools insulation {input.mcool}::res_{params.res} \
            --view {GENOME[sizes]} \
            -o {output.insulation}
        """
