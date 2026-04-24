# =============================================================================
# A/B Compartment Rules (uses hic_env Python 3)
# Author: HiC Analysis Team
# Date: 2026-04-21
# =============================================================================

GENOME = config["genome"]
CWORLD = config["cworld"]

# =============================================================================
# Rule: Extract Matrix for cworld
# =============================================================================

rule compartment_extract_matrix:
    """Extract Hi-C matrix from mcool for cworld analysis."""
    input:
        mcool = cooler_output("{sample}") / "{sample}.mcool"
    output:
        matrix = compartment_output("{sample}") / "{res}" / "{sample}_{res}.matrix.gz"
    log:
        stdout = LOGS / "compartment" / "compartment_extract_matrix_{sample}_{res}.stdout.log",
        stderr = LOGS / "compartment" / "compartment_extract_matrix_{sample}_{res}.stderr.log"
    params:
        res = "{res}"
    threads: get_threads("compartment_loess")
    shell:
        """
        cooler dump --balanced {input.mcool}::res_{params.res} \
            --matrix --format tab > {output.matrix}
        """

# =============================================================================
# Rule: LOESS Normalization (Perl script)
# =============================================================================

rule compartment_loess:
    """Apply LOESS normalization to Hi-C matrix using cworld perl script."""
    input:
        matrix = rules.compartment_extract_matrix.output.matrix,
        script = CWORLD["perl_path"] + "/matrix2loess.pl"
    output:
        loess = compartment_output("{sample}") / "{res}" / "{sample}_{res}_loess.matrix"
    log:
        stdout = LOGS / "compartment" / "compartment_loess_{sample}_{res}.stdout.log",
        stderr = LOGS / "compartment" / "compartment_loess_{sample}_{res}.stderr.log"
    params:
        res = "{res}",
        span = CWORLD["loess_span"],
        perl5lib = CWORLD["install_path"] + "/lib/perl5"
    threads: get_threads("compartment_loess")
    shell:
        """
        PERL5LIB="{params.perl5lib}:${{PERL5LIB:-}}" perl {input.script} \
            -i {input.matrix} \
            -o {output.loess} \
            --loessSpan {params.span}
        """

# =============================================================================
# Rule: Extract Eigenvectors (Python2)
# =============================================================================

rule compartment_eigen:
    """Extract eigenvectors for A/B compartment identification."""
    input:
        loess = rules.compartment_loess.output.loess,
        script = CWORLD["python_path"] + "/matrix2EigenVectors.py"
    output:
        eigen = compartment_output("{sample}") / "{res}" / "{sample}_E1.txt",
        ab = compartment_output("{sample}") / "{res}" / "{sample}_AB.txt"
    log:
        stdout = LOGS / "compartment" / "compartment_eigen_{sample}_{res}.stdout.log",
        stderr = LOGS / "compartment" / "compartment_eigen_{sample}_{res}.stderr.log"
    params:
        res = "{res}"
    threads: get_threads("compartment_eigen")
    shell:
        """
        python {input.script} \
            -i {input.loess} \
            -o {output.eigen} \
            --cisOnly true
        """

# =============================================================================
# Rule: Annotate Compartment with GC Content
# =============================================================================

rule compartment_annotate:
    """Annotate compartments with gene density and GC content."""
    input:
        eigen = rules.compartment_eigen.output.eigen,
        gff3 = GENOME["gff3"]
    output:
        annotated = compartment_output("{sample}") / "{res}" / "{sample}_compartment.bedGraph"
    log:
        stdout = LOGS / "compartment" / "compartment_annotate_{sample}_{res}.stdout.log",
        stderr = LOGS / "compartment" / "compartment_annotate_{sample}_{res}.stderr.log"
    params:
        res = "{res}"
    threads: get_threads("compartment_annotation")
    script:
        "../../workflow/scripts/compartment_annotate.py"
