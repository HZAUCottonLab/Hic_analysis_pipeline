#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""ATA (Aggregate TAD Analysis) Plotting"""
import argparse, os, numpy as np, matplotlib, matplotlib.pyplot as plt, cooler
matplotlib.use('Agg')

def ata_plot(boundaries_bed, mcool_path, output_pdf, resolution=20000, window_size=20):
    print("Generating ATA plot for: {}".format(boundaries_bed))
    boundaries = []
    with open(boundaries_bed) as f:
        for line in f:
            if line.startswith('#'): continue
            parts = line.strip().split()
            if len(parts) >= 3:
                try:
                    boundaries.append({'chrom': parts[0], 'start': int(parts[1]), 'end': int(parts[2])})
                except ValueError: continue
    if not boundaries:
        print("No boundaries found"); return None
    print("Processing {} boundaries...".format(len(boundaries)))
    clr = cooler.Cooler("{}::res_{}".format(mcool_path, resolution))
    matrices = []
    for b in boundaries[:200]:
        try:
            chrom, pos = b['chrom'], b['start']
            ls = pos - window_size * resolution
            if ls < 0: continue
            mat = clr.matrix(sparse=True).fetch((chrom, ls, pos), (chrom, pos, pos + window_size * resolution))
            if mat.shape[0] > 0 and mat.shape[1] > 0: matrices.append(mat.toarray())
        except Exception: continue
    if not matrices:
        print("Failed to extract matrices"); return None
    avg = np.mean(matrices, axis=0)
    fig, ax = plt.subplots(figsize=(8, 8))
    ax.imshow(np.log1p(avg), cmap='YlOrRd', extent=[-window_size, window_size, window_size, -window_size])
    ax.set_xlabel('Distance (bins)'); ax.set_ylabel('Distance (bins)')
    ax.set_title('ATA (n={} boundaries)'.format(len(matrices)))
    ax.axvline(0, color='black', lw=0.5, ls='--'); ax.axhline(0, color='black', lw=0.5, ls='--')
    plt.colorbar(ax.images[0], ax=ax, label='log(contact+1)')
    plt.tight_layout()
    os.makedirs(os.path.dirname(output_pdf), exist_ok=True)
    plt.savefig(output_pdf, dpi=300); plt.close()
    print("Saved: {}".format(output_pdf)); return output_pdf

p = argparse.ArgumentParser()
p.add_argument("--boundaries", required=True); p.add_argument("--mcool", required=True)
p.add_argument("--output", required=True); p.add_argument("--resolution", type=int, default=20000)
p.add_argument("--window", type=int, default=20)
ata_plot(**vars(p.parse_args()))
