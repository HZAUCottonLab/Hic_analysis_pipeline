# brainstorm: snakemake HiC pipeline optimization + dsub execution

## Goal

优化 Plant Hi-C Snakemake v8+ 流程，通过 `--executor cluster-generic` + `dsub_submit.sh` 提交到 HPC 服务器，目标：**HiC-Pro 成功跑完并生成 .mcool 文件**。成功标准 = HiC-Pro 输出 `allValidPairs.gz` + cooler zoomify 生成 `{sample}.mcool`。

## What I already know

### 管道结构（已审阅）
- **Snakemake v8+**，通过 `cluster-generic` + `dsub` 提交到 HPC
- 主入口: `Snakefile` (`min_version("8.0")`)
- 配置: `config/config.yaml`（集中管理所有参数）
- 11 个 `.smk` 规则模块，`workflow/rules/`
- 10 个辅助 Python 脚本，`workflow/scripts/`
- 基础设施脚本: `setup.sh`、`lib/conda_utils.sh`

### 关键分析模块
```
genome_prep → hicpro → cooler → compartment/tad/loop (并行)
                                   ↓
                          apa_ata / comparison (条件启用)
```

### 已知严重问题（必须修复才能成功）
1. **`ata_plot.py` 脚本不存在** — `apa_ata.smk` 第39行引用了不存在的脚本
2. **`rule all` 缺少 APA/ATA/comparison 输出** — 模块被定义但 `rule all` 不要求执行
3. **`loop_filter` 是死代码** — 输出从未被引用
4. **`tad_insulation` 使用了错误的 cooltools 子命令** — `dots` 应为 `insulation`
5. **dsub CPU/内存换算逻辑存在隐式依赖** — 依赖 1 thread ≈ 1GB 的隐式约定
6. **`compartment_eigen` 的 conda_utils 路径硬编码** — `/share/home/yjwang25/...` 无法跨用户迁移
7. **PERL5LIB 未配置** — cworld perl 模块可能找不到 `@INC`
8. **失败时静默创建占位符文件** — 3DNetMod/mustache 失败后创建空文件，Snakemake 误判成功

### 成功标准
- **目标1**: HiC-Pro 成功生成 `results/{sample}/hicpro/{sample}_allValidPairs.gz`
- **目标2**: cooler zoomify 成功生成 `results/{sample}/cooler/{sample}.mcool`
- **目标3**: `cooler balance` 成功生成 `results/{sample}/cooler/{sample}_balanced.mcool`
- 可选: compartment/tad/loop（不在 MVP 范围）

## Assumptions (temporary)

- HiC-Pro 二进制文件和 conda 环境已通过 `setup.sh --all` 安装
- 参考基因组 FASTQ 文件位于 `input_files/hic/{sample}/`
- dsub 命令和队列已配置（x86 队列）
- samples.csv 已配置两个样本: L158A_20D, L021A_20D

## Open Questions

- [Q1] 当前流程中哪些模块应作为 MVP 目标？
  - **仅 hicpro → cooler（到 mcool 生成）**？还是包含 compartment/tad/loop？
  - 当前 `apa_ata.enable: false`，`compartment_compare.enable: false`，`diff_loop.enable: false`
  - → **决策**: MVP = genome_prep + hicpro + cooler（到 mcool），其余模块作为 Phase 2

- [Q2] dsub 提交时如何管理 conda 环境？
  - 方式A: 计算节点激活 base conda，`conda run -n hic_env` 执行工具
  - 方式B: 使用 `--use-conda` 让 Snakemake 管理环境
  - 方式C: 预设镜像含所有依赖（需要管理员权限）
  - → **决策**: 方式A（当前实现），jobscript 中激活 conda

- [Q3] 如果 HiC-Pro 执行失败，容错策略？
  - 当前 `hicpro.smk` 无 conda 环境（rule 级别有但不统一）
  - HiC-Pro 本身非常复杂，失败点多样
  - → **决策**: 先解决 P0/P1 问题确保流程可执行，再通过 dsub 日志监控错误

## Requirements (evolving)

### MVP 范围（必须完成）
- [ ] 修复 `ata_plot.py` 缺失问题（创建脚本或从 `apa_ata.smk` 中删除引用）
- [ ] 在 `rule all` 中条件加入 APA/ATA 输出（即使默认 false，保持一致性）
- [ ] 修复 `tad_insulation` cooltools 命令（`dots` → `insulation`）
- [ ] 修复 `compartment_eigen` conda_utils 硬编码路径（改用相对 Snakefile 的路径）
- [ ] 配置 PERL5LIB 确保 cworld perl 模块可被找到
- [ ] 修复失败时静默创建占位符文件（改为显式 `sys.exit(1)`）
- [ ] 统一 conda 环境使用方式（hicpro 用 `conda:` 字段，其他 rule 用 shell `conda run`）
- [ ] 修复 `genome_prep.smk` 中 `wildcard_constraints` 冗余定义
- [ ] 在 `rule all` 中条件加入 `loop_filter` 输出引用（或删除死代码）
- [ ] 验证 `cool2cool.py` 的 HiC-Pro pairs → cooler 转换逻辑
- [ ] 配置正确的 `log:` 字段便于调试
- [ ] 执行 `snakemake -n` dry-run 验证 DAG 无错误
- [ ] 执行 dry-run 成功后，通过 dsub 提交到 HPC 并监控

### Phase 2（可选）
- [ ] compartment A/B 分析（需要 cworld perl + python2）
- [ ] TAD 检测（3DNetMod）
- [ ] Loop 检测（Mustache）
- [ ] APA/ATA 分析
- [ ] 比较分析模块

## Acceptance Criteria

- [ ] `snakemake -n -s Snakefile --configfile config/config.yaml` 无报错
- [ ] dsub 作业成功提交（`smk_genome_prep_*` / `smk_hicpro_*` / `smk_cooler_*` 等）
- [ ] `results/{sample}/hicpro/{sample}_allValidPairs.gz` 文件存在且非空
- [ ] `results/{sample}/cooler/{sample}.mcool` 文件存在且非空
- [ ] `results/{sample}/cooler/{sample}_balanced.mcool` 文件存在且非空
- [ ] dsub 日志中无 ERROR（检查 `logs/dsub/*.err`）

## Definition of Done (team quality bar)

- dry-run 无任何 ERROR/WARNING
- HiC-Pro 规则输出文件存在
- mcool 文件存在
- balanced mcool 文件存在（或 cooler balance 被正确跳过）
- 无静默失败（所有错误都体现在日志中）

## Out of Scope (explicit)

- compartment A/B 分析（cworld 配置复杂，Phase 2）
- TAD 检测（3DNetMod 配置，Phase 2）
- Loop 检测（Mustache 配置，Phase 2）
- APA/ATA 分析（Phase 2）
- 比较分析模块（Phase 2）
- HiC-Pro 输入 FASTQ 文件的生成（假设已存在）
- 参考基因组 FASTA 文件的下载（假设已存在于 `input_files/genome/`）
- conda 环境本身的安装（假设 `setup.sh --all` 已执行）

## Technical Notes

### 项目约束
- Snakemake >= 8.0，Python >= 3.10
- HPC: dsub on x86 队列，提交方式 `--executor cluster-generic`
- conda 环境: `hic_env`（Python 3.10，含 cooler, cooltools, bowtie2, samtools 等）
- HiC-Pro: 源码安装位于 `biosoft/HiC-Pro-v3.1.0/`（非 conda 包）
- cworld-dekker: 源码安装位于 `biosoft/cworld-dekker/`（perl + python2）
- 3DNetMod: 源码位于 `biosoft/3DNetMod/`
- 参考基因组: `input_files/genome/L128/L128.chr.fa`（植物基因组）

### 关键文件
- `Snakefile` — 主入口，条件 include 规则
- `workflow/rules/hicpro.smk` — HiC-Pro 核心规则（需要验证 conda 环境）
- `workflow/rules/cooler.smk` — cooler 转换规则
- `workflow/rules/common.smk` — 全局函数和 wildcard constraints
- `workflow/rules/compartment.smk` — cworld perl/python 调用
- `workflow/rules/tad.smk` — cooltools dots 命令错误
- `workflow/rules/apa_ata.smk` — ata_plot.py 缺失
- `workflow/profile/dsub_submit.sh` — dsub 提交脚本
- `workflow/profile/jobscript.sh` — 计算节点执行脚本
- `config/config.yaml` — 集中配置

### 成功执行命令
```bash
# Dry-run
snakemake -n -s Snakefile --configfile config/config.yaml

# 实际提交（从 pipeline 根目录）
snakemake \
  --executor cluster-generic \
  -j 100 \
  -s Snakefile \
  --configfile config/config.yaml \
  --rerun-incomplete \
  --keep-going \
  --latency-wait 60 \
  --cluster-generic-submit-cmd 'bash workflow/profile/dsub_submit.sh {jobscript}' \
  --cluster-generic-cancel-cmd dkill \
  --cluster-generic-cancel-nargs 1
```

### Snakemake v9 cluster-generic 接口说明
- Snakemake 9.x 的 cluster-generic 接口调用: `submit_cmd "{jobscript}"`
- `{jobscript}` 是 Snakemake 生成的 shell 脚本，第一行是 `# properties = {...}`
- **注意**: submit_cmd 模板中不能直接使用 `{threads}`、`{resources}`（这些只用于文件路径替换）
- 必须从 jobscript 的 `# properties` 行解析 threads 和 mem_mb
- 当前 `dsub_submit.sh` 正确地从 jobscript 解析 JSON properties

## Decision (ADR-lite)

**Context**: 需要修复多个 P0/P1 问题才能让流程成功执行到 mcool 生成，且需要持续监控 dsub 提交和日志。

**Decision**: 
1. MVP 范围 = genome_prep + hicpro + cooler（到 mcool），其余模块 Phase 2
2. 修复所有 P0/P1 问题（基于全面审阅报告）
3. 执行 dry-run 验证 DAG 正确性
4. 通过 dsub 提交到 HPC，监控 `logs/dsub/*.err` 和 `logs/dsub/*.out`
5. 如遇错误，迭代修复直到 mcool 成功生成

**Consequences**:
- 流程将变得稳定可重复
- 所有模块的输出都将在 `rule all` 中声明
- 日志可追踪
- Phase 2 可安全添加 compartment/tad/loop 模块
