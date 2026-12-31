# The template's repository settings sensor reads no Dependabot setting

A finding about the template
([NUC-template-learns-from-projects §1](../adr/NUC-template-learns-from-projects.md)), observed on
2026-12-26 in `.github/scripts/sensor-repo-settings.sh`, which the project carried from NUC v0.15.0.
Template release v0.19.0 replaced the script by `nuc sense repo-settings`, which keeps its points,
so the finding holds for the command.

The sensor reads the ruleset on `main`, push protection, and private vulnerability reporting. It
does not read Dependabot alerts or Dependabot security updates, though a derived project that
pins its actions and locks its dependencies relies on both, and no file of the repository holds
them. The project reads them with a sensor of its own,
`.github/scripts/sensor-dependabot-settings.sh`, since a take-up can replace the template's.
The settings walk of the template's `normalize` skill names only the template's sensor, so a take-up
that follows it does not run the project's. A proposal: the template's sensor reads both, as a
fourth point of its list.

Drafted: 2026-12-27
