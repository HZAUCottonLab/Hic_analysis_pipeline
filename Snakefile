# =============================================================================
# Plant Hi-C Analysis Pipeline - Main Snakefile
# name: Plant Hi-C Snakemake Framework
# version: 1.0.0
# min_version: 8.0
# Author: HiC Analysis Team
# Date: 2026-04-22
# =============================================================================

from pathlib import Path
from snakemake.utils import min_version
import yaml
import os

# Minimum Snakemake version
min_version("8.0")

# Work directory (must be set before include)
workdir: config.get("workdir", ".")

# Results directory — relative to snakemake's CWD
RESULTS = Path(config.get("outdir", "results"))

# Log directory
LOGS = Path("logs")

# Resolve relative paths in config to be absolute relative to Snakefile's directory.
# This makes the pipeline portable: install_path="biosoft" becomes
# /path/to/pipeline/biosoft regardless of where snakemake is invoked.
import inspect as _inspect
_smk_file = _inspect.getfile(_inspect.currentframe())
_wd = Path(_smk_file).parent.resolve()

def _resolve(p):
    """Resolve p to absolute path if it is relative (not starting with /)."""
    if isinstance(p, str) and not p.startswith("/"):
        return str(_wd / p)
    return p

def _resolve_dict(d):
    """Recursively resolve relative paths in dict values."""
    result = {}
    for k, v in d.items():
        if isinstance(v, dict):
            result[k] = _resolve_dict(v)
        elif isinstance(v, list):
            result[k] = [_resolve(x) for x in v]
        elif isinstance(v, str):
            result[k] = _resolve(v)
        else:
            result[k] = v
    return result

# Resolve relative install paths for: hicpro, cworld, tdnetmod, genome
for section in ["hicpro", "cworld", "tdnetmod"]:
    if section in config:
        config[section] = _resolve_dict(config[section])

# genome.* paths
if "genome" in config:
    config["genome"] = _resolve_dict(config["genome"])

# Resolve input_files root path
if "input_files" in config:
    config["input_files"] = _resolve_dict(config["input_files"])

# Import common functions
include: "workflow/rules/common.smk"

# =============================================================================
# Build comparison targets from config
# =============================================================================

_COMPARISON_TARGETS = []

# Compartment comparison
comp_cfg = config.get("comparison", {}).get("compartment", {})
if comp_cfg.get("enable") and comp_cfg.get("reference_sample"):
    ref = comp_cfg["reference_sample"]
    # Compare every other sample against the reference
    other_samples = [s for s in SAMPLES["sample"].tolist() if s != ref]
    _COMPARISON_TARGETS.extend(
        expand(
            RESULTS / "comparison" / "compartment" / f"{{s}}_vs_{ref}" / "{{res}}" / "comparison.bedGraph",
            s=other_samples,
            res=comp_cfg.get("resolution", config["resolutions"]["compartment"])
        )
    )

# Diff loop
loop_comp_cfg = config.get("comparison", {}).get("loop", {})
if loop_comp_cfg.get("enable") and loop_comp_cfg.get("sample_pairs"):
    for s1, s2 in loop_comp_cfg.get("sample_pairs", []):
        _COMPARISON_TARGETS.append(
            RESULTS / "comparison" / "loop" / f"{s1}_vs_{s2}" / "differential_loops.bedpe"
        )

# =============================================================================
# Target Definitions
# =============================================================================

rule all:
    """Main entry point - define all final outputs."""
    input:
        # cworld-dekker source installation marker (created by ./setup.sh --cworld)
        ".markers/.cworld.installed" if config["modules"].get("cworld", {}).get("enable", True) else [],
        # HiC-Pro outputs
        expand(
            RESULTS / "{sample}" / "hicpro" / "{sample}_allValidPairs.gz",
            sample=SAMPLES["sample"].tolist()
        ) if config["modules"]["hicpro"]["enable"] else [],
        # Cooler outputs
        expand(
            RESULTS / "{sample}" / "cooler" / "{sample}.mcool",
            sample=SAMPLES["sample"].tolist()
        ) if config["modules"]["cooler"]["enable"] else [],
        # Compartment outputs
        expand(
            RESULTS / "{sample}" / "compartment" / "{res}" / "{sample}_compartment.bedGraph",
            sample=SAMPLES["sample"].tolist(),
            res=config["modules"]["compartment"]["resolution"]
        ) if config["modules"]["compartment"]["enable"] else [],
        # TAD outputs
        expand(
            RESULTS / "{sample}" / "tad" / "{res}" / "{sample}_boundaries.bed",
            sample=SAMPLES["sample"].tolist(),
            res=config["modules"]["tad"]["resolution"]
        ) if config["modules"]["tad"]["enable"] else [],
        # Loop outputs
        expand(
            RESULTS / "{sample}" / "loop" / "{sample}_loops_filtered.bedpe",
            sample=SAMPLES["sample"].tolist()
        ) if config["modules"]["loop"]["enable"] else [],
        # APA/ATA outputs
        expand(
            RESULTS / "{sample}" / "apa" / "{sample}_APA.pdf",
            sample=SAMPLES["sample"].tolist()
        ) if config["modules"]["apa_ata"]["enable"] else [],
        expand(
            RESULTS / "{sample}" / "ata" / "{sample}_ATA.pdf",
            sample=SAMPLES["sample"].tolist()
        ) if config["modules"]["apa_ata"]["enable"] else [],
        # Comparison outputs (only if configured)
        _COMPARISON_TARGETS,

# =============================================================================
# Include Module Rules
# =============================================================================

# Genome preparation
if config["modules"]["genome_prep"]["enable"]:
    include: "workflow/rules/genome_prep.smk"

# HiC-Pro pipeline
if config["modules"]["hicpro"]["enable"]:
    include: "workflow/rules/hicpro.smk"

# Cooler conversion
if config["modules"]["cooler"]["enable"]:
    include: "workflow/rules/cooler.smk"

# A/B Compartment
if config["modules"]["compartment"]["enable"]:
    include: "workflow/rules/compartment.smk"

# TAD detection
if config["modules"]["tad"]["enable"]:
    include: "workflow/rules/tad.smk"

# Loop detection
if config["modules"]["loop"]["enable"]:
    include: "workflow/rules/loop.smk"

# Resolution evaluation
if config["modules"]["resolution_eval"]["enable"]:
    include: "workflow/rules/resolution.smk"

# APA/ATA analysis
if config["modules"]["apa_ata"]["enable"]:
    include: "workflow/rules/apa_ata.smk"

# Compartment comparison
comp_cfg = config.get("comparison", {}).get("compartment", {})
if comp_cfg.get("enable") and comp_cfg.get("reference_sample"):
    include: "workflow/rules/compartment_compare.smk"

# Differential loop analysis
loop_comp_cfg = config.get("comparison", {}).get("loop", {})
if loop_comp_cfg.get("enable") and loop_comp_cfg.get("sample_pairs"):
    include: "workflow/rules/diff_loop.smk"
