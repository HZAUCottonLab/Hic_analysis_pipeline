# =============================================================================
# Cooler Conversion Rules
# Author: HiC Analysis Team
# Date: 2026-04-21
# =============================================================================

GENOME = config["genome"]

# =============================================================================
# Rule: Convert validPairs to Cooler
# =============================================================================

rule cooler_cload:
    """Convert HiC-Pro validPairs to cooler format at specified resolution."""
    input:
        pairs = hicpro_output("{sample}") / "{sample}_allValidPairs.gz",
        sizes = GENOME["sizes"]
    output:
        cool = cooler_output("{sample}") / "{sample}_{res}.cool"
    log:
        stdout = LOGS / "cooler" / "cooler_cload_{sample}_{res}.stdout.log",
        stderr = LOGS / "cooler" / "cooler_cload_{sample}_{res}.stderr.log"
    params:
        res = "{res}"
    threads: get_threads("cooler_cload")
    shell:
        """
        python ../../workflow/scripts/cool2cool.py \
            --pairs {input.pairs} \
            --sizes {input.sizes} \
            --output {output.cool} \
            --resolution {params.res}
        """

# =============================================================================
# Rule: Zoomify Cooler to mcool
# =============================================================================

rule cooler_zoomify:
    """Generate multi-resolution mcool file from individual cool files."""
    input:
        cool_files = expand(
            cooler_output("{{sample}}") / "{{sample}}_{res}.cool",
            res=config["resolutions"]["hicpro"]
        )
    output:
        mcool = cooler_output("{sample}") / "{sample}.mcool"
    log:
        stdout = LOGS / "cooler" / "cooler_zoomify_{sample}.stdout.log",
        stderr = LOGS / "cooler" / "cooler_zoomify_{sample}.stderr.log"
    params:
        resolutions = " ".join(map(str, config["resolutions"]["hicpro"]))
    threads: get_threads("cooler_zoomify")
    shell:
        """
        # Use the highest resolution cool file as base
        cooler zoomify \
            -r {params.resolutions} \
            -o {output.mcool} \
            {input.cool_files[0]} \
            -p {threads}
        """

# =============================================================================
# Rule: Balance Cooler Matrix
# =============================================================================

rule cooler_balance:
    """Apply ICE balancing to cooler matrix."""
    input:
        mcool = cooler_output("{sample}") / "{sample}.mcool"
    output:
        balanced_mcool = cooler_output("{sample}") / "{sample}_balanced.mcool"
    log:
        stdout = LOGS / "cooler" / "cooler_balance_{sample}.stdout.log",
        stderr = LOGS / "cooler" / "cooler_balance_{sample}.stderr.log"
    threads: get_threads("cooler_balance")
    shell:
        """
        # cooler balance modifies in-place; work on a copy to preserve input
        cp {input.mcool} {output.balanced_mcool}
        cooler balance {output.balanced_mcool}
        """
