# 4-bit Synchronous BCD Counter — Cadence Virtuoso and Innovus on GPDK045

**A 45 nm decade counter implemented with standard cells in Innovus, alongside a transistor-level study of the flip-flops that store a counter’s state.**

![Three-row BCD counter with clock, reset, output pins and supply rings](docs/images/innovus_layout.png)

*The routed counter occupies an 18.00 × 13.11 µm die. Its three rows of standard cells fit inside a 10.00 × 5.13 µm core.*

## Table of Contents

- [Project overview](#project-overview)
- [RTL and functional verification](#rtl-and-functional-verification)
- [Full-custom design in Virtuoso](#full-custom-design-in-virtuoso)
- [Clock-to-Q delay after RC extraction](#clock-to-q-delay-after-rc-extraction)
- [Synthesis and physical design](#synthesis-and-physical-design)
- [Physical verification](#physical-verification)
- [Reproducing the project](#reproducing-the-project)
- [Repository structure](#repository-structure)
- [Final status](#final-status)

---

## Project overview

The counter advances from 0 through 9 on rising clock edges. Its four state bits provide a common starting point for two design questions.

- **At the block level**, how much timing margin does the routed counter have at 100 MHz? Genus maps the Verilog into GSCLIB045 standard cells. Innovus reports **+8.513 ns setup slack** and **+48 ps hold slack** after routing.
- **At the transistor level**, how does sizing affect the delay of a transmission-gate flip-flop? In the extracted Virtuoso testbench, the optimized cell reduces falling clock-to-Q delay from **173.9 ps to 136.6 ps**.

The routed counter uses two `DFFHQX1` and two `DFFQXL` library cells. The custom flip-flops have their own schematics, layouts and measurements. Their delay figures apply to the cell testbench.

> **Verification scope** — The four custom cells below passed Pegasus DRC and LVS. The standard-cell counter passed Innovus routing DRC and connectivity. The merged counter layout also passed [Pegasus LVS](results/innovus/lvs/bcd_counter.rep.cls) and [DRC](results/innovus/lvs/merged_drc.sum).

## RTL and functional verification

![Counter next-state logic and four-bit register](docs/images/architecture.png)

The [RTL](innovus/rtl/bcd_counter.v) combines a four-bit incrementer with a synchronous clear. Within the valid BCD sequence, only 9 has both `q3` and `q0` high. The next rising edge clears the register when that condition holds or when `rst` is high.

| Input at rising edge | Current state | Next state |
|:--|:--|:--|
| `rst = 1` | Any | 0 |
| `rst = 0` | 0 through 8 | Current state + 1 |
| `rst = 0` | 9 | 0 |

![GTKWave simulation with a close-up of the transition from 9 to 0](docs/images/waveform.png)

The [self-checking testbench](innovus/verification/tb_bcd_counter.v) checks 23 count steps, including two rollovers. It then asserts reset between rising edges and checks that the count stays at 3 until the next rising edge. It also checks that counting resumes at 1 after reset is released.

[Simulation transcript](results/simulation/simulation.txt) · [VCD waveform](results/simulation/bcd_counter.vcd)

---

## Full-custom design in Virtuoso

The [BCD_CMOS OpenAccess library](virtuoso/BCD_CMOS) contains the custom cells, testbenches, sizing variants and saved ADE setups. The inverter generates complementary signals. A transmission gate uses complementary controls to pass data between storage nodes.

| Cell | Schematic | Layout |
|:--|:--:|:--:|
| Inverter | ![Inverter schematic](docs/images/inv_schematic.png) | ![Inverter layout](docs/images/inv_layout.png) |
| Transmission gate | ![Transmission gate schematic](docs/images/tg_schematic.png) | ![Transmission gate layout](docs/images/tg_layout.png) |

### Master–slave D flip-flop

![Transmission-gate flip-flop schematic](docs/images/virtuoso/dff_cmos_schematic.png)

*Complementary clock phases control the master and slave latches. The output updates at the rising clock edge.*

![Baseline transmission-gate DFF layout](docs/images/virtuoso/dff_cmos_layout.png)

[Functional waveform](docs/images/virtuoso/S33_02_ViVA_functional.png) · [Setup sweep](docs/images/virtuoso/S34_04_ViVA_setup_pass_fail.png) · [Hold waveform](docs/images/virtuoso/B_HOLD_01_ViVA_TG_pre_Drise.png)

### Load sweeps and transistor sizing

The load sweeps cover 2, 5, 10 and 20 fF. At 10 fF the static CMOS slave test gives a rising delay of 92.05 ps, while the pass-transistor logic test gives 1,748.47 ps. These measurements cover the selected signal paths. The full flip-flop has a separate clock-to-Q test.

![Delay versus capacitive load in ViVA](docs/images/virtuoso/S48_03_ViVA_LE_load_curves.png)

[Static CMOS and PTL data](virtuoso/measurements/phase_d_static_ptl_sweep.csv) · [Transmission-gate data](virtuoso/measurements/phase_d_tg_sweep.csv) · [Five sizing pairs](docs/images/virtuoso/S50_01_ADE_I1_five_sizing_pairs.png)

## Clock-to-Q delay after RC extraction

![Optimized DFF layout in Virtuoso](docs/images/virtuoso/S51_01_TG_opt_layout.png)

*The optimized cell changes the inverter sizing. Quantus extraction supplies the RC views for the two ADE tests.*

| Nominal ADE measurement | Baseline DFF | Optimized DFF | Change |
|:--|--:|--:|--:|
| Rising clock-to-Q | 128.0 ps | 117.5 ps | −8.2% |
| Falling clock-to-Q | 173.9 ps | 136.6 ps | −21.4% |
| Average power | 10.76 nW | 10.04 nW | −6.7% |

![ADE Assembler comparison of the baseline and optimized extracted DFFs](docs/images/virtuoso/S52_01_ADE_base_vs_opt_post_RC.png)

The falling transition remains slower in both cells. The rise-to-fall delay difference narrows from 45.9 ps to 19.1 ps.

[Extracted hierarchy](docs/images/virtuoso/S51_06_Hierarchy_opt_RC.png) · [ViVA markers](docs/images/virtuoso/S52_02_ViVA_opt_post_RC_markers.png) · [Setup and hold results](docs/images/virtuoso/S52_03_ADE_post_RC_setup_hold.png)

---

## Synthesis and physical design

### 1. Genus synthesis

The [10 ns SDC](innovus/constraints/bcd_counter.sdc) assigns 1 ns maximum delay to reset and the four outputs. Genus maps the design to 13 logic cells with a total cell area of 35.568 µm² at the slow corner.

![Genus cell count and area report](docs/images/genus_area.png)

[Mapped netlist](results/genus/bcd_counter_gpdk045.v) · [Timing report](results/genus/timing.rpt)

### 2. Three-row floorplan and routing

The [three-row Tcl flow](innovus/scripts/innovus_gpdk045_3rows.tcl) creates a fixed-size core, builds the power grid, places the cells, synthesizes the clock tree, inserts fillers and routes the block. The routed DEF contains 26 components including physical cells. Density reaches 69.333% before counting fillers.

| Parameter | Value |
|:--|--:|
| Core area | 51.30 µm² |
| Die area | 235.98 µm² |
| Rows × sites per row | 3 × 50 |
| Signal routing | Metal1–Metal9 |
| Functional ports | 2 inputs, 4 outputs |

[Routed DEF](results/innovus/bcd_gpdk045.def) · [Powered netlist](results/innovus/bcd_gpdk045_powered.v) · [Design summary](results/innovus/design_summary.rpt)

### 3. Post-route static timing analysis

The [MMMC configuration](innovus/scripts/gp45_mmmc.tcl) pairs the slow library with setup analysis and the fast library with hold analysis. Both views share the GPDK045 QRC technology file.

| Check | Worst slack | Total negative slack | Violating paths |
|:--|--:|--:|--:|
| [Setup](results/innovus/postRoute_setup/bcd_counter_postRoute.summary) | +8.513 ns | 0 ns | 0 |
| [Hold](results/innovus/postRoute_hold/bcd_counter_postRoute_hold.summary) | +0.048 ns | 0 ns | 0 |

![Post-route setup, hold and electrical checks](docs/images/sta.png)

The 100 MHz target leaves 48 ps of hold margin on the shortest checked path. The electrical summary reports zero maximum capacitance, transition, fanout and length violations.

## Physical verification

### Custom cells

Pegasus ran 562 DRC checks on each listed layout. Each report link opens the corresponding DRC summary or LVS log excerpt.

| Virtuoso cell | DRC violations | LVS |
|:--|--:|:--|
| [inv_cmos](virtuoso/BCD_CMOS/inv_cmos) | [0](results/virtuoso/inv_cmos/inv_cmos.sum) | [MATCH](results/virtuoso/inv_cmos/lvs.txt) |
| [tg_cmos](virtuoso/BCD_CMOS/tg_cmos) | [0](results/virtuoso/tg_cmos/tg_cmos.sum) | [MATCH](results/virtuoso/tg_cmos/lvs.txt) |
| [dff_cmos](virtuoso/BCD_CMOS/dff_cmos) | [0](results/virtuoso/dff_cmos/dff_cmos.sum) | [MATCH](results/virtuoso/dff_cmos/lvs.txt) |
| [dff_cmos_opt](virtuoso/BCD_CMOS/dff_cmos_opt) | [0](results/virtuoso/dff_cmos_opt/dff_cmos_opt.sum) | [MATCH](results/virtuoso/dff_cmos_opt/lvs.txt) |

### Standard-cell counter

| Innovus DRC | Innovus connectivity |
|:--:|:--:|
| ![Zero routing violations](docs/images/drc.png) | ![Connectivity check](docs/images/connectivity.png) |

The [routing DRC report](results/innovus/06_route_drc.rpt) and [connectivity report](results/innovus/06_route_all.conn.rpt) cover the Innovus database. Pegasus 26.10-p012 verified the merged GDSII independently.

#### Restoring VDD and VSS connectivity

The routed DEF uses Metal10 and Metal11 for the power grid. The old stream-out map stopped at Metal9, leaving both supplies open in GDSII. Re-exporting the same checkpoint restored the four missing layers. A geometry comparison confirmed that all other layers were unchanged.

| Layer | GDS layer / datatype | Shapes restored |
|:--|:--|--:|
| Via9 | 151/0 | 24 |
| Metal10 | 152/0 | 40 |
| Via10 | 161/0 | 48 |
| Metal11 | 162/0 | 20 |

Both comparisons used the same reference Verilog, cell CDL and GPDK045 LVS deck.

| Check | Original export | Corrected export |
|:--|:--|:--|
| Pegasus LVS | [MISMATCH](results/innovus/lvs/before.cls) | [MATCH](results/innovus/lvs/bcd_counter.rep.cls) |
| Layout / schematic nets | 44 / 42 | 42 / 42 |
| Substrate soft checks | 1 conflict | [0 conflicts](results/innovus/lvs/extraction.rpt) |

The corrected layout matches all six pins and 154 initial devices. [Pegasus DRC](results/innovus/lvs/merged_drc.sum) reported zero violations across 562 checks. The [design-only GDSII](results/innovus/lvs/bcd_counter_design_only.gds.gz) contains the top and via structures. The merged file on Rocky includes local standard-cell geometry and has SHA-256 `b5ee70b08da40337bddc2e45c819f3a31c53c8740a7b96294dbd16945d58f30b`.

---

## Reproducing the project

### RTL simulation

Run from the repository root with Icarus Verilog and GTKWave.

```bash
iverilog -g2012 -s tb_bcd_counter -o bcd.vvp \
  innovus/rtl/bcd_counter.v innovus/verification/tb_bcd_counter.v
vvp bcd.vvp
gtkwave bcd_counter.vcd
```

The testbench prints `PASS: count, wraparound, and synchronous reset` on success.

### Virtuoso

Load the Cadence environment, set `CDSHOME` to the Virtuoso installation root and point `GPDK045_TECH` at the technology package containing the `gpdk045` library.

```bash
cd virtuoso
export GPDK045_TECH=/path/to/gpdk045_v_6_0
virtuoso &
```

1. Open `BCD_CMOS` in Library Manager. Inspect the schematic, layout and `av_extracted` views of `dff_cmos` and `dff_cmos_opt`.
2. Open the `tb_dff` testbench and select the `maestro_p22_post_cmp` setup for the extracted comparison.
3. Check local Spectre model paths and view bindings before running ADE. Simulation histories are regenerated locally.

The [SKILL scripts](virtuoso/skill) capture project-specific characterization and demonstration steps. Some recreate existing demo views or refer to the original simulation directory. Run them on a working copy after reviewing the paths.

### Genus and Innovus

From the repository root, point `GPDK045_ROOT` at the digital training kit. The [input script](innovus/scripts/gp45_inputs.tcl) lists the required Liberty, technology LEF, cell LEF and QRC files.

```bash
cd innovus
export GPDK045_ROOT=/path/to/counter_design_database_45nm
genus -legacy_ui -f scripts/genus_gpdk045.tcl
```

After synthesis, launch a fresh Innovus session from the same directory.

```bash
innovus -legacy_ui -files scripts/innovus_gpdk045_3rows.tcl
```

The flow writes new results under `genus_out/` and `innovus_out/`. The archived results below come from the three-row implementation. PDK files, vendor standard-cell libraries and tool installations are supplied locally.

### Eleven-metal stream-out and Pegasus verification

From `innovus/`, select a routed checkpoint and set `PDK_DIR` to the parent of `gpdk045_v_6_0` and `gsclib045_svt_v4.8`. The [export script](innovus/scripts/export_11m.tcl) extends the nine-metal map in a fresh run directory. The [LVS script](innovus/scripts/run_lvs.sh) checks for MATCH.

```bash
export PDK_DIR=/path/to/pdk45
export ROUTE_ENC=/absolute/path/to/06_route.enc
scripts_dir="$PWD/scripts"
run_dir=$(mktemp -d "$PWD/innovus_out/signoff.XXXXXXXX") || exit 1
cd "$run_dir" || exit 1
innovus -no_gui -init "$scripts_dir/export_11m.tcl"
bash "$scripts_dir/run_lvs.sh" bcd_counter.gds bcd_counter.v lvs
mkdir drc && cd drc || exit 1
pegasus -drc -run_dir . -ui_data -gds "$run_dir/bcd_counter.gds" \
  -top_cell bcd_counter "$PDK_DIR/gpdk045_v_6_0/pvs/pvlDRC.rul"
```

The [exported netlist](results/innovus/lvs/bcd_counter.v) has the same module body as the original LVS reference. Report paths are abbreviated for portability.

## Repository structure

```text
bcd-counter-45nm/
├── innovus/
│   ├── rtl/                 Counter RTL
│   ├── verification/        Self-checking testbench
│   ├── constraints/         Clock and I/O constraints
│   └── scripts/             Genus, MMMC and Innovus Tcl
├── virtuoso/
│   ├── BCD_CMOS/            OpenAccess cells and ADE setups
│   ├── measurements/        Input capacitance and delay sweeps
│   ├── skill/               Characterization scripts
│   └── cds.lib              Library definitions
├── results/
│   ├── simulation/          Icarus transcript and VCD
│   ├── virtuoso/            Custom GDSII, SPICE, DRC and LVS
│   ├── genus/               Mapped netlist and reports
│   └── innovus/             DEF, physical netlist, STA and verification
└── docs/images/             Layouts, schematics and waveforms
```

[Browse all figures](docs/images) · [Virtuoso characterization gallery](docs/images/virtuoso)

## Final status

| Check | Result |
|:--|:--|
| RTL count, rollover and synchronous reset | ✅ PASS |
| Four custom cells, Pegasus DRC and LVS | ✅ 0 violations and MATCH |
| Baseline and optimized DFF RC extraction | ✅ Completed |
| Counter setup and hold at 100 MHz | ✅ PASS |
| Innovus routing DRC and connectivity | ✅ PASS |
| Counter Pegasus LVS | ✅ [MATCH](results/innovus/lvs/bcd_counter.rep.cls) |
| Counter Pegasus DRC on merged GDSII | ✅ [0 violations across 562 checks](results/innovus/lvs/merged_drc.sum) |
