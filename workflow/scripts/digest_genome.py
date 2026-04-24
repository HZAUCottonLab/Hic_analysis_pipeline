#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Digest Genome with Restriction Enzyme

Create restriction fragment BED file from FASTA genome.

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
from pathlib import Path
import gzip


def digest_genome(fasta_path, enzyme="dpnii", output_bed=None, output_sizes=None):
    """Digest genome with restriction enzyme.
    
    Restriction enzymes and their cut sites:
    - dpnii: GATC
    - hindiii: AAGCTT
    - mboi: GATC
    
    Args:
        fasta_path: Path to genome FASTA file
        enzyme: Restriction enzyme name
        output_bed: Output BED file path
        output_sizes: Output fragment sizes file path
        
    Returns:
        Dictionary with output file paths
    """
    # Define cut sites for common enzymes
    cut_sites = {
        "dpnii": "GATC",
        "mboi": "GATC", 
        "hindiii": "AAGCTT",
        "ecorv": "GATATC",
        "ncoi": "CCATGG"
    }
    
    if enzyme.lower() not in cut_sites:
        print(f"Warning: Unknown enzyme {enzyme}, using DpnII site (GATC)")
        cut_site = "GATC"
    else:
        cut_site = cut_sites[enzyme.lower()]
    
    results = {}
    
    # Read genome
    print(f"Reading genome from: {fasta_path}")
    chromosomes = {}
    current_chrom = None
    current_seq = []
    
    is_gzipped = fasta_path.endswith('.gz')
    opener = gzip.open if is_gzipped else open
    
    with opener(fasta_path, 'rt') as f:
        for line in f:
            line = line.strip()
            if line.startswith('>'):
                if current_chrom:
                    chromosomes[current_chrom] = ''.join(current_seq)
                current_chrom = line[1:].split()[0]
                current_seq = []
            else:
                current_seq.append(line)
    
    if current_chrom:
        chromosomes[current_chrom] = ''.join(current_seq)
    
    print(f"Loaded {len(chromosomes)} chromosomes")
    
    # Digest with restriction enzyme
    print(f"Digesting with {enzyme} (cut site: {cut_site})")
    fragments = []
    
    for chrom, seq in chromosomes.items():
        seq_upper = seq.upper()
        chrom_length = len(seq)
        
        # Find all cut sites
        pos = 0
        frag_start = 0
        frag_id = 1
        
        while pos < chrom_length:
            cut_pos = seq_upper.find(cut_site, pos)
            
            if cut_pos == -1:
                # No more cut sites
                fragments.append((chrom, frag_start, chrom_length, frag_id))
                break
            
            # Fragment spans from frag_start to cut_pos + len(cut_site)
            frag_end = cut_pos + len(cut_site)
            fragments.append((chrom, frag_start, frag_end, frag_id))
            
            frag_start = frag_end
            frag_id += 1
            pos = cut_pos + 1
    
    print(f"Found {len(fragments)} restriction fragments")
    
    # Write BED file
    if output_bed:
        os.makedirs(os.path.dirname(output_bed), exist_ok=True)
        with open(output_bed, 'w') as f:
            for chrom, start, end, frag_id in fragments:
                f.write(f"{chrom}\t{start}\t{end}\tfrag_{frag_id}\t0\t+\n")
        results['bed'] = output_bed
        print(f"Wrote BED file: {output_bed}")
    
    # Write fragment sizes
    if output_sizes:
        os.makedirs(os.path.dirname(output_sizes), exist_ok=True)
        with open(output_sizes, 'w') as f:
            f.write("chrom\tstart\tend\tsize\n")
            for chrom, start, end, frag_id in fragments:
                size = end - start
                f.write(f"{chrom}\t{start}\t{end}\t{size}\n")
        results['sizes'] = output_sizes
        print(f"Wrote fragment sizes: {output_sizes}")
    
    return results


def main():
    parser = argparse.ArgumentParser(
        description="Digest genome with restriction enzyme"
    )
    parser.add_argument(
        "--fasta", required=True,
        help="Genome FASTA file"
    )
    parser.add_argument(
        "--enzyme", default="dpnii",
        help="Restriction enzyme (default: dpnii)"
    )
    parser.add_argument(
        "--output-bed",
        help="Output BED file"
    )
    parser.add_argument(
        "--output-sizes",
        help="Output fragment sizes file"
    )
    parser.add_argument(
        "--genome-name",
        help="Genome name (for output naming)"
    )
    
    args = parser.parse_args()
    
    # Set default outputs if not provided
    if not args.output_bed and args.genome_name:
        args.output_bed = f"{args.genome_name}_{args.enzyme}.bed"
    if not args.output_sizes and args.genome_name:
        args.output_sizes = f"{args.genome_name}_{args.enzyme}_fragments.txt"
    
    digest_genome(
        args.fasta,
        enzyme=args.enzyme,
        output_bed=args.output_bed,
        output_sizes=args.output_sizes
    )


if __name__ == "__main__":
    main()
