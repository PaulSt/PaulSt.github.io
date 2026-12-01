Title: NGSTrefftz on the cluster in Göttingen
Date:  2021-11-01

There are some very nice [instructions for logging in to the HPC cluster in Göttingen](https://docs.hpc.gwdg.de/start_here/connecting/index.html).
You can use the following script to [install NGSolve]({static}/downloads/install-ngsolve.sh) and [NGSTrefftz]({static}/downloads/install-ngstrefftz.sh) on the HPC.
Use the same GCC, Python and Intel library modules for both builds and for the job itself.

The scripts use the following directory structure. By default, `$BASEDIR` is your home directory.

```text
$BASEDIR
├── src
├── build
├── packages
└── modules
```

With this, only a simple `run.sh` script is missing to get your code started. The script takes care of choosing the correct hardware and loading the modules.
A list of hardware can be found [here](https://docs.hpc.gwdg.de/how_to_use/compute_partitions/cpu_partitions/index.html), most important choices are the partition `-p`, allowed runtime `-t`, thread `-n`, nodes `-N`, and memory `--mem`.

```bash
#!/bin/bash -l
#SBATCH -p medium
#SBATCH -t 24:00:00
#SBATCH -N 1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=24
#SBATCH --mem=128G

set -e
module use "${BASEDIR:-$HOME}/modules"
module load gcc/9.3.0
module load python/3.9.0
module load intel-parallel-studio/cluster.2020.4
module load ngsolve/serial
module load ngstrefftz/serial

export NGS_NUM_THREADS="$SLURM_CPUS_PER_TASK"
time python3 -u example.py
```

Here `example.py` is one Python process on one node.
Slurm reserves 24 CPUs for it, and `NGS_NUM_THREADS` tells NGSolve how many threads to use when running `with TaskManager():`.
Submit with `sbatch run.sh`, check your jobs with `squeue -u "$USER"` and cancel one with `scancel JOBID`.

Once a job has disappeared from the queue run `sacct -j JOBID --format=JobID,State,Elapsed,MaxRSS`.
The `.batch` row shows how long the script ran and its peak memory use.
That can help deciding how much memory to ask for next time.
