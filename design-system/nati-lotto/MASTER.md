# Nati Lotto — Official Forest Green + Sage Design System

> Brand identity anchored in **Deep Forest (`#243423`)**, **Olive Green (`#698247`)**, **Soft Sage (`#D8DED8`)**, **Warm Off-White (`#F0F0EC`)**, **Pure White (`#FFFFFF`)**, **Soft Black (`#080A08`)**, **Warm Amber (`#E6A34A`)**, and **Coral (`#E85D58`)**—paired with editorial serif headlines and clean sans-serif tabular numerals.

---

## 1. Official Color System (`NatiColors`)

All screens consume centralized tokens via `Theme.of(context)` and `context.natiColors`. Zero unrelated purple, blue, or gold palettes are used anywhere.

### Light Theme (Primary)
| Token | Hex | Role |
|---|---|---|
| `deepForest` | `#243423` | Primary brand surfaces, featured auction stage, bid ledger banner (`#FFFFFF` text -> 13.5:1) |
| `oliveGreen` | `#698247` | Secondary accents, verified highlights, subtle toggle/tag accents |
| `softSage` | `#D8DED8` | Hairline borders, muted surface pills, subtle separators |
| `sageTint` | `#E6EBE5` | Accepted `CURRENTLY UNIQUE` badge fill (`#243423` text -> 10.1:1) |
| `background` | `#F0F0EC` | Main Warm Off-White scaffold canvas |
| `surface` | `#FFFFFF` | Clean Pure White product cards, ledger cards, sheets, and bottom bar |
| `softBlack` | `#080A08` | Primary text & high-priority action buttons (`#FFFFFF` text -> 19.9:1) |
| `warmAmber` | `#E6A34A` | Premium highlights & countdown tiles (`#080A08` Soft Black text -> 9.3:1) |
| `amberTint` | `#F6E7CE` | Active nav icon pill & sealed notice tint (`#4E3107` text -> 8.2:1) |
| `coral` | `#E85D58` | Error / duplicate warning borders & danger accent (`#080A08` text -> 6.1:1) |
| `coralTint` | `#FCE9E8` | `DUPLICATE` badge & error banner surface (`#751D1A` text -> 8.5:1) |

### Dark Theme (Complete Parity)
- Canvas: `#080A08` (`softBlack`)
- Card Surface: `#121A12`, Elevated Forest Banner: `#243423`
- Borders: `#2A3929`, Text: `#F0F0EC` & `#D8DED8`
- Accents: Olive `#8AA862`, Warm Amber `#E6A34A`, Coral `#E85D58`

---

## 2. Typography Pairing (`NatiTypography`)
- **Display Serif (`NatiSerif` / bundled `Amiri-Regular.ttf`):** Editorial headlines (`Live right now`, `Every bid, in one ledger.`, `Choose your bid carefully.`)
- **UI Sans (`Roboto` Regular / Medium / Bold):** Body copy, labels, buttons, and `FontFeature.tabularFigures()` for ETB amounts, bid entries (`0.01–99.99 ETB`), ticket codes, and countdown tiles.

---

## 3. Accessibility & Domain Rules
- `48dp` Android / `44pt` iOS touch targets, `4/8dp` spacing rhythm, `MediaQuery.textScalerOf(context)` and `MediaQuery.disableAnimationsOf(context)` respected.
- Status indicators always pair semantic color with Lucide vector icons and explicit text labels.
- Uniqueness (`CURRENTLY UNIQUE` or `DUPLICATE`) is disclosed strictly **after** server payment verification and bid acceptance.
