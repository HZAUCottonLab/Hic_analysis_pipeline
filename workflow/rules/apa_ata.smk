# =============================================================================
# APA/ATA Analysis Rules
# Author: HiC Analysis Team
# Date: 2026-04-21
# =============================================================================

GENOME = config["genome"]

# =============================================================================
# Rule: Aggregate Pixels Analysis (APA)
# =============================================================================

rule apa:
    """Perform Aggregate Peak Analysis around loop anchors."""
    input:
        loops = loop_output("{sample}") / "{sample}_loops.bedpe",
        mcool = cooler_output("{sample}") / "{sample}.mcool"
    output:
        apa_plot = RESULTS / "{sample}" / "apa" / "{sample}_APA.pdf"
    log:
        stdout = LOGS / "apa_ata" / "apa_{sample}.stdout.log",
        stderr = LOGS / "apa_ata" / "apa_{sample}.stderr.log"
    params:
        res = config["resolutions"]["loop"][0]
    threads: get_threads("apa_ata")
    script:
        "../../workflow/scripts/apa_ata_plot.py"

# =============================================================================
# Rule: Aggregate TAD Analysis (ATA)
# =============================================================================

rule ata:
    """Perform Aggregate TAD Analysis around TAD boundaries."""
    input:
        boundaries = tad_output("{sample}") / "{res}" / "{sample}_boundaries.bed",
        mcool = cooler_output("{sample}") / "{sample}.mcool"
    output:
        ata_plot = RESULTS / "{sample}" / "ata" / "{res}" / "{sample}_ATA.pdf"
    log:
        stdout = LOGS / "apa_ata" / "ata_{sample}_{res}.stdout.log",
        stderr = LOGS / "apa_ata" / "ata_{sample}_{res}.stderr.log"
    params:
        res = "{res}"
    threads: get_threads("apa_ata")
    script:
        "../../workflow/scripts/ata_plot.py"
