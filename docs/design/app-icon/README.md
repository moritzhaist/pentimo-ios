# App icon

Motif: a single tree on a hill, drawn twice. The filled tree is today's photo, the shifted
outline is the earlier photo lying over it, like Pentimo's reference overlay.

- `AppIcon-light.svg`, `AppIcon-dark.svg`, `AppIcon-tinted.svg`: vector sources, 1024 × 1024.
- The PNGs in `Pentimo/Resources/Assets.xcassets/AppIcon.appiconset` are rendered from these
  files (opaque, no alpha channel). The tinted variant is grayscale; iOS applies the tint.
- Colours follow the accent colour: petrol `#00687A` (light), `#2BA3B5` (dark).
- iOS applies the rounded mask itself, so the artwork fills the whole square.

To change the icon, edit the SVGs, export each one as a 1024 × 1024 PNG without transparency
and replace the matching file in the asset catalog.
