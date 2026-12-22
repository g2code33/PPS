# PPS UI skills

These skills are kept in the repository for future UI work in PPS.

| Skill | Location | Source |
| --- | --- | --- |
| `game-ui-ux` | `.agents/skills/game-ui-ux/` | `gamedev-skills/awesome-gamedev-agent-skills` at `4a1a306d4edd3b7668012d3f5a2849246ed5be10` |
| `godot-ui-control` | `.agents/skills/godot-ui-control/` | Same gamedev-skills source commit |
| `game-feel` | `.agents/skills/game-feel/` | Same gamedev-skills source commit |
| `oil-ui` | `.agents/skills/oil-ui/` | `oil-oil/oil-ui` at `456e6cf29db8a19c5d709aaedd8f11e5b03448c0` |

The PPS-specific `aaa-modern-game-ui` skill is at
`docs/skills/aaa-modern-game-ui/SKILL.md`. Reference that path explicitly in
future UI prompts so the project's broadcast-glass, theme-token, readability,
and Intel HD 520 motion requirements are applied.

The installer initially populated additional skills and mirror directories.
Only the four downloaded skills above are retained; the nested companion skills
inside the oil-ui package were not requested and are excluded. Installer mirror
directories were removed. `skills-lock.json` is filtered to the four downloaded
skills and their source commits; the PPS-specific skill is local to this
repository and is not an upstream lock entry.

## Licenses and attribution

- The three gamedev-skills packages are distributed under Apache License 2.0;
  see `.agents/skills/LICENSE`.
- `oil-ui` is distributed under the MIT License; see
  `.agents/skills/oil-ui/LICENSE`. Its font and other bundled assets retain
  their own upstream notices.

The skill files are guidance for future work, not permission to change Godot
project settings or import metadata. Do not modify `project.godot` or `.import`
files when applying these skills.
