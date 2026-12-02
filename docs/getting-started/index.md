# Getting started

network-incomp is a set of MATLAB functions with no installer. To use it, you need MATLAB, a copy of the repository, and the `scr/` folder as your current folder. The solvers find each other there and write their results to `scr/Data/`.

## Requirements

You need a MATLAB installation. The code uses only functions from core MATLAB:

| Used in the code | Where |
| --- | --- |
| `arguments` blocks for input validation and defaults | all solver and coupling functions |
| `decomposition` (factorise the edge matrices once) | `global_netnondc_hf.m`, `global_netnondc_m.m`, `ex0_netnondc_hf.m` |
| `fminsearch`, `optimset` (optimise the Robin parameters) | `global_netnondc_hf.m`, `global_netnondc_m.m` |
| `linsolve` and `\` (solve the coupling systems) | `couplinghf.m`, `couplingm.m` |
| `speye`, `spdiags` (sparse system matrices) | `global_netnondc_hf.m`, `global_netnondc_m.m`, `ex0_netnondc_hf.m` |

!!! note "MATLAB version"
    `arguments` blocks are only available in MATLAB R2019b and later. Older releases cannot parse the function files.

## Get the code

Clone the repository:

```bash
git clone https://github.com/industrial-math/network-incomp.git
```

All MATLAB code is in the `scr/` folder:

```text
network-incomp/
└── scr/
    ├── Data/
    │   └── dummy                  # placeholder so the output folder exists
    ├── setup_network_topology.m   # built-in network examples
    ├── couplinghf.m               # node coupling, half-moment approximation
    ├── couplingm.m                # node coupling, Maxwellian node conditions
    ├── kinetic_net_non.m          # kinetic BGK reference solver
    ├── global_netnondc_hf.m       # macroscopic solver with couplinghf
    ├── ex0_netnondc_hf.m          # macroscopic solver for example 0 with couplinghf
    └── global_netnondc_m.m        # macroscopic solver with couplingm
```

The solvers call the other files directly:

| Solver | Calls |
| --- | --- |
| `kinetic_net_non` | `setup_network_topology`, `couplinghf` |
| `global_netnondc_hf` | `setup_network_topology`, `couplinghf` |
| `ex0_netnondc_hf` | `setup_network_topology`, `couplinghf` |
| `global_netnondc_m` | `setup_network_topology`, `couplingm` |

## Work from the `scr/` folder

Each solver saves its results with a relative path that starts with `Data/`, for example:

```matlab
dataname = "Data/min_non_hfex" + example + "t" + t_end + ...;
save(dataname, ...);
```

MATLAB resolves this path against the current folder. Make `scr/` your current folder before you run anything:

```matlab
cd path/to/network-incomp/scr
```

From `scr/`, MATLAB also finds `setup_network_topology.m`, `couplinghf.m` and `couplingm.m` without changing the path.

!!! warning "Keep the `Data/` folder"
    The solvers do not create `Data/`. The repository keeps `scr/Data/` with a `dummy` file, so it exists after cloning. If you delete it, or run a solver from another folder, `save` fails at the end of the run. For `kinetic_net_non`, it can also fail at the first checkpoint. Adding `scr/` to the MATLAB path with `addpath` is not enough, because `Data/` is still resolved against the current folder.

## Check the setup

From `scr/`, load one of the built-in networks:

```matlab
[nE, nN] = setup_network_topology(1)
isfolder("Data")
```

Example 1 is a single junction of three edges, so this returns `nE = 3` and `nN = 1`. `isfolder("Data")` should return `1` (true).

## Next steps

- [First run](first-run.md): run a macroscopic solver and the kinetic reference on the same network and plot the results.
- [Running the solvers](../usage/index.md): choose between the three solvers.
- [Network examples](../reference/examples.md): the built-in topologies you can pass as `example`.
- [Output files](../reference/output-files.md): what is written to `Data/`.
- [Troubleshooting](../troubleshooting.md): known errors and warnings.
