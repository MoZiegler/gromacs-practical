# Soluble Protein (Hen Egg Lysozyme) Simulation

## 0. Start Docker
    docker compose run --rm --entrypoint bash gromacs

## 1. Remove Water
Take care to not remove active site or tightly bound water!

    cd soluble_protein/
    grep -v HOH 1aki.pdb > 1AKI_clean.pdb

## 2. Download Force Field
Download latest CHARMM36 force field from https://mackerell.umaryland.edu/charmm_ff.shtml#gromacs (non-lipid, noot LJPME). Unarchive&copy to default gmxlib location

    mkdir -p /usr/local/gromacs/share/gromacs/top
    tar -ztvf charmm36-feb2026_cgenff-5.0.ff.tgz 
    tar -xzf /work/soluble_protein/charmm36-feb2026_cgenff-5.0.ff.tgz -C /usr/share/gromacs/top
    ls /usr/share/gromacs/top

## 3. Generate Processed Files with pdb2gmx

1. Molecule Topology (topol.top) 
2. Position Restraint (posre.itp) 
3. Post-Processed Structure (1AKI_processed.gro)

by this command:

    gmx pdb2gmx -f 1AKI_clean.pdb -o 1AKI_processed.gro -water tip3p 

tip3p-water: https://water.lsbu.ac.uk/water/water_models.html

## 4. Define cubic box as the unit cell with editonf

    gmx editconf -f 1AKI_processed.gro -o 1AKI_newbox.gro -c -d 1.2 -bt cubic

"The above command centers the protein in the box (-c), and places it at least 1.2 nm from the box edge (-d 1.2). The box type is defined as a cube (-bt cubic)."

"there are at least 2.4 nm between any two periodic images of a protein"

## 5. Add Water to box

    gmx solvate -cp 1AKI_newbox.gro -cs spc216.gro -o 1AKI_solv.gro -p topol.top

-cs : gromacs-inbuilt solvent configuration. spc216.gro is a generic equilibrated 3-point solvent model, can be used for all 3-point water models (SPC, SPC/E, or TIP3P water).

## 6. Add Ions

Lysozyme has a net charge of +8 (qtot 8 at last atom of topol.top), therefore add ions

### a) generate run input file

generate run input file (atomic-level input .tpr) that contains all the parameters for all of the atoms in the system with grompp (GROMACS pre-processor). This uses a .mdp (molecular dynamics parameter) file to generate an atomic description of the system, downloaded from here: http://www.mdtutorials.com/gmx/lysozyme/Files/ions.mdp

    gmx grompp -f inputs/ions.mdp -c 1AKI_solv.gro -p topol.top -o ions.tpr

### b) replace water with NaCl ions till neutral

use genion and replace 8 water molecules in ions.tpr with Cl, choose group 13 "SOL" for embedding ions: replaces solution, not protein.

    gmx genion -s ions.tpr -o 1AKI_solv_ions.gro -p topol.top -pname NA -nname CL -neutral

## 7. Relaxation through energy minimization

To pervent steric clashes or inappropriate geometry, the structure is relaxed through a process called energy minimization (EM). 

### a) generate run input file

Similar to adding Ions, we need a .mdp file to generate an atomic description of the system, downloaded from here: http://www.mdtutorials.com/gmx/lysozyme/Files/minim.mdp

    gmx grompp -f inputs/minim.mdp -c 1AKI_solv_ions.gro -p topol.top -o em.tpr

### b) EM with mdrun

    gmx mdrun -v -deffnm em

-v makes mdrun verbose: print its progress to the screen at every step
-deffnm flag (define file name) will define the file names of the input and output (here: em.*).

### c) Potential Energy analysis plot of the mdrun

    gmx energy -f em.edr -o potential.xvg

type

    11 0

to select Potential (11); zero (0) terminates input.

PNG:

    gracebat potential.xvg -hdevice PNG -printfile potential.png

SVG:

    gracebat potential.xvg -hdevice SVG -printfile potential.svg -hardcopy
    sed -i -E '/^<svg /{ /xmlns=/!s|<svg |<svg xmlns="http://www.w3.org/2000/svg" |; }; s/(font-size:[0-9.]+)([;"])/\1px\2/g' potential.svg

![Potential energy during energy minimization](potential.svg)

## 8. Equilibration of solvent and ions: Temperature

The solvent and ions need to be brought to working temperature/pressure.
The position restraints (posre.itp) we generated before allow equilibration while restraing every non-H atom to stay mostly in place.
We use the NVT ensemble (constant <u>N</u>umber of particles, Volume, and Temperature). This ensemble is also referred to as "isothermal-isochoric" or "canonical." until temperature converges, from http://www.mdtutorials.com/gmx/lysozyme/Files/nvt.mdp slow on CPU, fast on GPU.

    gmx grompp -f inputs/nvt.mdp -c em.gro -r em.gro -p topol.top -o nvt.tpr

    gmx mdrun -v -deffnm nvt

plot:

    gmx energy -f nvt.edr -o temperature.xvg

type

    16 0

    gracebat temperature.xvg -hdevice PNG -printfile temperature.png

    gracebat temperature.xvg -hdevice SVG -printfile temperature.svg -hardcopy

    sed -i -E '/^<svg /{ /xmlns=/!s|<svg |<svg xmlns="http://www.w3.org/2000/svg" |; }; s/(font-size:[0-9.]+)([;"])/\1px\2/g' temperature.svg


## 9. Equilibration of pressure

We must also stabilize the pressure (and thus also the density) of the system, under the NPT ensemble (Number of particles, Pressure, and Temperature are all constant) from http://www.mdtutorials.com/gmx/lysozyme/Files/npt.mdp
The coordinate file (-c) is the final output of the NVT simulation.


    gmx grompp -f inputs/npt.mdp -c nvt.gro -r nvt.gro -t nvt.cpt -p topol.top -o npt.tpr

    gmx mdrun -v -deffnm npt

plot:

    gmx energy -f npt.edr -o pressure.xvg

type

    17 0

    gracebat pressure.xvg -hdevice PNG -printfile pressure.png

    gracebat pressure.xvg -hdevice SVG -printfile pressure.svg -hardcopy

    sed -i -E '/^<svg /{ /xmlns=/!s|<svg |<svg xmlns="http://www.w3.org/2000/svg" |; }; s/(font-size:[0-9.]+)([;"])/\1px\2/g' pressure.svg

## 10. density plot of Pressure Equibrilation

    gmx energy -f npt.edr -o density.xvg

type

    23 0

    gracebat density.xvg -hdevice PNG -printfile density.png

    gracebat density.xvg -hdevice SVG -printfile density.svg -hardcopy

    sed -i -E '/^<svg /{ /xmlns=/!s|<svg |<svg xmlns="http://www.w3.org/2000/svg" |; }; s/(font-size:[0-9.]+)([;"])/\1px\2/g' density.svg


## 11. Production Molecular Dynamics: release the position restraints and run

After Equilibration of Temperature/Pressure, the MD Simulation can run freely for data collection. 10ns Simulation from here http://www.mdtutorials.com/gmx/lysozyme/Files/md.mdp

    gmx grompp -f inputs/md.mdp -c npt.gro -t npt.cpt -p topol.top -o md_0_10.tpr

    gmx mdrun -v -deffnm md_0_10

## Analysis: Correct for periodicity effects



    gmx trjconv -s md_0_10.tpr -f md_0_10.xtc -o md_0_10_noPBC.xtc -pbc mol -center

select 10 protein as group to be centered, 0 as output.

## Analysis: Root-Mean-Square Deviation

of the run:

    gmx rms -s md_0_10.tpr -f md_0_10_noPBC.xtc -o rmsd.xvg -tu ns

choose 4 Backbone

    gracebat rmsd.xvg -hdevice PNG -printfile rmsd.png

    gracebat rmsd.xvg -hdevice SVG -printfile rmsd.svg -hardcopy

    sed -i -E '/^<svg /{ /xmlns=/!s|<svg |<svg xmlns="http://www.w3.org/2000/svg" |; }; s/(font-size:[0-9.]+)([;"])/\1px\2/g' rmsd.svg


of the X-Ray crystal structure

    gmx rms -s em.tpr -f md_0_10_noPBC.xtc -o rmsd_xtal.xvg -tu ns

    gracebat rmsd_xtal.xvg -hdevice PNG -printfile rmsd_xtal.png

    gracebat rmsd_xtal.xvg -hdevice SVG -printfile rmsd_xtal.svg -hardcopy

    sed -i -E '/^<svg /{ /xmlns=/!s|<svg |<svg xmlns="http://www.w3.org/2000/svg" |; }; s/(font-size:[0-9.]+)([;"])/\1px\2/g' rmsd_xtal.svg
