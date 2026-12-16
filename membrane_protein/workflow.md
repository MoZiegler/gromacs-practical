# Membrane Protein Simulation

This is a reproduction of the KALP15 model transmembrane peptide ( Ac-GKK(LA)4LKKA-NH2 ) of Kandasamy, S.K., Larson, R.G., 2006. Molecular Dynamics Simulations of Model Trans-Membrane Peptides in Lipid Bilayers: A Systematic Investigation of Hydrophobic Mismatch. Biophysical Journal 90, 2326–2343. https://doi.org/10.1529/biophysj.105.073395

Berger lipids were withdrawn in 2023 following concerns about their scientific validity.

Alternative tutorial:
https://tutorials.gromacs.org/membrane-protein.html

https://zenodo.org/records/10952993

## 0. Start Docker
    docker compose run --rm --entrypoint bash gromacs

## 1. Download prepared KALP peptide

From http://www.mdtutorials.com/gmx/membrane_protein/Files/KALP-15_princ.pdb

## 2. Generate Processed Files with pdb2gmx

    gmx pdb2gmx -f KALP-15_princ.pdb -o KALP-15_processed.gro -ignh -ter -water spc

Choose the GROMOS96 53A6 parameter set. Choose "None" for the termini.

## 3. Download Berger lipid parameters

- dppc128.pdb - the structure of a 128-lipid DPPC bilayer
- dppc.itp - the [moleculetype] definition for DPPC
- lipid.itp - Berger lipid parameters 

from https://github.com/fuentesdt/MembraneProtein
(original source withdrawn because of scientific concern)

## 4. Prepare/download lipid-ready force field

### a) Modify gromos53a6 force field by:

1. Copy [atomtypes] from lipid.itp to ffnonbonded.itp and add a column for atomic number
2. Copy [nonbond_params] from lipid.itp to ffnonbonded.itp
3. Remove the ;; parameters for lipid-GROMOS interactions and all subsequent lines in the [nonbond_params] section in ffnonbonded.itp
4. Remove all lines containing "HW" in [nonbond_params] or otherwise rename them to "H"
5. Copy [pairtypes] from lipid.itp to ffnonbonded.itp
6. Copy [dihedraltypes] from lipid.itp to ffbonded.itp

Or download already prepared from https://github.com/fuentesdt/MembraneProtein

### b) Modify topol.top

Change the #include statement (at multiple positons) in topol.top from:

    #include "gromos53a6.ff/forcefield.itp"

to:

    #include "gromos53a6_lipid.ff/forcefield.itp"

add the line #include "dppc.itp" in topol.top, somewhere after the position restraints section for the protein, which defines the end of the protein [moleculetype] definition.

    ; Include Position restraint file
    #ifdef POSRES
    #include "posre.itp"
    #endif

    <b>; Include DPPC chain topology
    #include "dppc.itp"</b>

    ; Include water topology
    #include "gromos53a6_lipid.ff/spc.itp"

## 5. Orient the protein and membrane

### a) grompp, generate tpr file for DPPC membrane

MDP from here http://www.mdtutorials.com/gmx/membrane_protein/Files/minim.mdp
Topology from here http://www.mdtutorials.com/gmx/membrane_protein/Files/topol_dppc.top

    gmx grompp -f minim.mdp -c dppc128.pdb -p topol_dppc.top -o dppc.tpr -maxwarn 1

### b) trjconv to remove peridicity

    gmx trjconv -s dppc.tpr -f dppc128.pdb -o dppc128_whole.gro -pbc mol -ur compact

select "0" system for output

orient KALP in coordinate frame and place center of mass in center of box. The center of the system now lies at (3.20920, 3.22175, 3.29825), half of each box vector. This is a GROMACS convention.

    gmx editconf -f KALP-15_processed.gro -o KALP_newbox.gro -c -box 6.41840 6.44350 6.59650

Other systems: "gmx editconf -f protein.gro -o protein_newbox.gro -box (membrane box vectors) -center x y z", use own center of mass x, y, z by your reasoning

## Pack lipids around protein

Use this method:

Kandt, C., Ash, W.L., Peter Tieleman, D., 2007. Setting up and running molecular dynamics simulations of membrane proteins. Methods, Structural Biology of Membrane Proteins 41, 475–488. https://doi.org/10.1016/j.ymeth.2006.08.006

with own script: http://www.mdtutorials.com/gmx/membrane_protein/Files/inflategro.pl

    cat KALP_newbox.gro dppc128_whole.gro > system.gro

!!! remove KALP footers, DPPC headers, correct atom count (sum at top) !!!

add strong position restraint for InflateGRO to topol.top

; Include Position restraint file
#ifdef POSRES
#include "posre.itp"
#endif

<b>; Strong position restraints for InflateGRO
#ifdef STRONG_POSRES
#include "strong_posre.itp"
#endif</b>

; Include DPPC chain topology
#include "dppc.itp"

; Include water topology
#include "gromos53a6_lipid.ff/spc.itp"

also add 128 DPPC [molecules] to the bottom of tot

generate this position restraint (select 0 = system?):

    gmx genrestr -f KALP_newbox.gro -o strong_posre.itp -fc 100000 100000 100000

(add to minimizing .mdp   define = -DSTRONG_POSRES), download here:
http://www.mdtutorials.com/gmx/membrane_protein/Files/minim_inflategro.mdp

### With InflateGRO scale the lipid positions by a factor of 4:

    perl inflategro.pl system.gro 4 DPPC 14 system_inflated.gro 5 area.dat

### run all

    gmx grompp -f minim_inflategro.mdp -c system_inflated.gro -p topol.top -r system_inflated.gro -o system_inflated_em.tpr -maxwarn 1

    gmx mdrun -v -deffnm system_inflated_em

### reconstruct

    gmx trjconv -s system_inflated_em.tpr -f system_inflated_em.gro -o tmp.gro -pbc mol
    
    mv tmp.gro system_inflated_em.gro