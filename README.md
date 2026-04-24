# Plant Hi-C Analysis Pipeline

三维基因组一体化 Snakemake 分析框架，整合 HiC-Pro、cooler、cworld、3DNetMod、Mustache 等工具，覆盖从原始测序文库到 A/B Compartment、TAD、Loop 鉴定的全流程。

## 框架总览

```
Hi-C Raw FASTQ → HiC-Pro → pairs/validPairs → cooler → mcool
                                                      ↓
                                         ┌─────────────┴─────────────┐
                                         ↓                           ↓
                                    compartment                    TAD
                                    (cworld)                  (3DNetMod)
                                                              ↓
                                                            loop
                                                         (mustache)
```

**注意**: compartment、TAD、loop 三个模块从 cooler 输出开始并行执行。

## 目录结构

```
HiC_analysis_pipeline/
├── Snakefile                          # 主入口
├── config/
│   ├── config.yaml                   # 唯一配置文件（包含所有参数）
│   └── samples.csv                    # 样本信息表
├── workflow/
│   ├── rules/                         # Snakemake rules
│   │   ├── common.smk
│   │   ├── genome_prep.smk            # bowtie2 索引 + 酶切图谱
│   │   ├── hicpro.smk
│   │   ├── cooler.smk
│   │   ├── compartment.smk
│   │   ├── tad.smk
│   │   ├── loop.smk
│   │   ├── compartment_compare.smk    # 差异 compartment（需配置启用）
│   │   └── diff_loop.smk              # 差异 loop（需配置启用）
│   └── scripts/                       # 辅助脚本
├── environments/                       # Conda 环境定义
│   └── hic_env.yaml
├── input_files/                        # 输入文件（必须，用户提供）
│   ├── hic/                           # Hi-C 文库（FASTQ）
│   └── genome/                        # 参考基因组
├── biosoft/                           # 软件安装（由 setup.sh 生成）
├── results/                           # 分析结果（相对于运行目录）
└── logs/                              # 日志目录
```

## 快速开始

### 1. 准备输入文件

在 `input_files/` 下放置你的数据：

```
input_files/
├── hic/                              # Hi-C 文库（FASTQ.gz）
│   ├── L158A_20D/
│   │   ├── L158A_20D_R1.fastq.gz
│   │   └── L158A_20D_R2.fastq.gz
│   └── L021A_20D/
│       ├── L021A_20D_R1.fastq.gz
│       └── L021A_20D_R2.fastq.gz
│
└── genome/                           # 参考基因组
    └── L128/
        ├── L128.chr.fa               # 基因组 FASTA（必须）
        └── L128.gff3               # 基因注释（用于 compartment 注释）

# 可选，以下文件由 pipeline 自动生成（已有可跳过）：
#   L128.chr.fa.fai      — 由 samtools faidx 生成
#   L128.chr.size        — 由 samtools faidx 生成
#   L128_dpnii.bed       — 由 pipeline 自动酶切生成
#   bowtie2/L128.*.bt2   — 由 pipeline 自动构建索引
```

> **关于 bowtie2 索引**：pipeline 默认从 FASTA 自动构建索引到 `input_files/genome/{name}/bowtie2/`。
> 如需使用已有的 bowtie2 索引，在 `config.yaml` 中取消 `genome.custom_bowtie2_index` 的注释。

### 2. 配置样本

编辑 `config/samples.csv`，每个 Hi-C 文库一行：

```csv
sample,replicate,fastq_dir,read1_suffix,read2_suffix,sequencing_type,description
L158A_20D,L158A_20D,input_files/hic/L158A_20D,L158A_20D_R1.fastq.gz,L158A_20D_R2.fastq.gz,PE,L158A 20D fiber-seq sample
L021A_20D,L021A_20D,input_files/hic/L021A_20D,L021A_20D_R1.fastq.gz,L021A_20D_R2.fastq.gz,PE,L021A 20D fiber-seq sample
```

`fastq_dir` 列填写相对于 pipeline 目录的路径，**不需要以 `/` 开头**。

### 3. 安装软件环境

```bash
cd /share/home/yjwang25/HiC_analysis_pipeline

# 检查依赖是否满足
./setup.sh --check

# 安装所有软件（conda 环境 + HiC-Pro + cworld-dekker）
./setup.sh --all
```

软件默认安装到 `biosoft/`（pipeline 目录下）。如需指定其他位置：

```bash
./setup.sh --all --prefix /path/to/install
```

### 4. 运行分析

```bash
# 干跑验证
snakemake -n --configfile config/config.yaml

# 本地运行
snakemake -s Snakefile --configfile config/config.yaml -j 8

# 提交到 HPC 集群（使用 dsub）
snakemake \
  -s Snakefile --configfile config/config.yaml \
  --executor cluster-generic \
  -j 500 \
  --cluster-generic-submit-cmd 'bash workflow/profile/dsub_submit.sh {threads} {rulename} {jobscript}' \
  --cluster-generic-cancel-cmd dkill \
  --rerun-incomplete --keep-going --latency-wait 60
```

## 配置说明

所有配置集中在 `config/config.yaml` 一个文件中，不再拆分。

### 基因组配置

```yaml
genome:
  name: "L128"
  species: "plant"
  fasta: "input_files/genome/L128/L128.chr.fa"
  # 如需使用已有 bowtie2 索引（不需要重新构建）：
  # custom_bowtie2_index: "/path/to/your/bowtie2/index/L128"
  bowtie2_index: "input_files/genome/L128/bowtie2/L128"
  restriction_enzyme: "dpnii"
  ligation_site: "GATCGATC"
```

### 模块开关

默认全部启用（compartment、TAD、loop 并行）：

```yaml
modules:
  genome_prep:  { enable: true }   # 自动构建索引 + 酶切图谱
  hicpro:       { enable: true }
  cooler:       { enable: true }
  compartment:  { enable: true }   # A/B Compartment
  tad:          { enable: true }   # TAD 鉴定
  loop:         { enable: true }   # Loop 鉴定
```

### 样本间比较（默认关闭）

若需要比对两个样本间的差异，在 `config.yaml` 底部设置：

```yaml
comparison:
  # ---- Compartment 比较 -------------------------------------------------------
  compartment:
    enable: true
    reference_sample: "L158A_20D"    # 指定对照样本
    resolution: [100000]

  # ---- 差异 Loop 分析 --------------------------------------------------------
  loop:
    enable: true
    # 格式：[条件1样本, 条件2样本]，可添加多对
    sample_pairs:
      - ["L158A_20D", "L021A_20D"]
    p_value_threshold: 0.05
    log2_fc_threshold: 1.0
```

不设置 `comparison` 则不生成任何比较输出。

### 线程配置

在 `config.yaml` 的 `threads:` 部分调整，默认如下：

| 步骤 | 线程数 |
|------|--------|
| bowtie2 索引构建 | 36 |
| HiC-Pro mapping | 36 |
| HiC-Pro ICE | 16 |
| Cooler balance | 16 |
| 其他 | 4–16 |

## 输出结果

```
results/                              # 相对于运行 snakemake 的目录
├── L158A_20D/
│   ├── hicpro/
│   │   ├── L158A_20D_allValidPairs.gz
│   │   └── bowtie_results/...
│   ├── cooler/
│   │   ├── L158A_20D.mcool
│   │   └── L158A_20D_*.cool
│   ├── compartment/100kb/
│   │   └── L158A_20D_compartment.bedGraph
│   ├── tad/
│   │   ├── 20kb/L158A_20D_boundaries.bed
│   │   └── 4kb/L158A_20D_boundaries.bed
│   └── loop/
│       └── L158A_20D_loops.bedpe
└── L021A_20D/
    └── ...
```

## 环境说明

| 工具 | Conda 环境 | 说明 |
|------|-----------|------|
| HiC-Pro | hic_env | 主比对流程 |
| Cooler | hic_env | 矩阵格式转换 |
| cworld | hic_env | Compartment 分析（Perl + Python3）|
| Mustache | hic_env | Loop 鉴定 |
| 3DNetMod | hic_env | TAD 鉴定 |

## 输入文件清单

`input_files/` 是 pipeline 的唯一数据入口，结构如下：

```
input_files/
├── hic/                          # Hi-C 文库（FASTQ.gz，pipeline 自动扫描所有子目录）
│   ├── SampleA/
│   │   ├── SampleA_R1.fastq.gz
│   │   └── SampleA_R2.fastq.gz
│   └── SampleB/
│       ├── SampleB_R1.fastq.gz
│       └── SampleB_R2.fastq.gz
│
└── genome/                       # 参考基因组
    └── {genome_name}/            # 与 config.yaml 中 genome.name 对应
        ├── {name}.chr.fa         # 必须：基因组 FASTA 文件
        ├── {name}.chr.fa.fai     # 可选：已有则不重新生成
        ├── {name}.chr.size      # 可选：已有则不重新生成
        ├── {name}.gff3          # 必须（用于 compartment annotation）
        ├── {name}_dpnii.bed     # 可选：已有则不重新生成
        └── bowtie2/             # 可选：有索引则不重新构建
            └── {name}.*.bt2
```

> **文件缺失时**：pipeline 会自动生成 `.fai`、`.size`、`_dpnii.bed` 和 bowtie2 索引。
> 只需确保 `{genome_name}.chr.fa` 和 `{genome_name}.gff3` 存在即可。

## 联系方式

如有问题，请联系 HiC 分析团队。
