# Translations

Goonberg Terminal's text stays in English in the code. Whatever it shows goes
through `FI.Tr` (Locale.lua), which looks it up in the player's language:
the game's own, or the one picked in Settings (`/goon language`).

- `strings.txt`: every English text, one per line. The line number is its id.
- `tr/<code>.txt`: `<line>\t<translation>` for each. `=` keeps the English.
  A translation can reorder the parts with `%1$s`, `%2$d`... and can leave a
  part out (an English plural `s`, say) by numbering the ones it uses.
- `Addons/GoonbergTerminal_<code>/` (a load-on-demand add-on per language) is built
  from those: don't edit it by hand.

After adding or changing text in the UI:

    python3 tools/l10n/wrap.py      # wraps new SetText/AddLine calls in FI.Tr
    python3 tools/l10n/extract.py   # adds new text to the end of strings.txt
    # translate the new lines in tr/zhCN.txt, tr/deDE.txt, tr/esES.txt
    python3 tools/l10n/build.py     # writes Addons/GoonbergTerminal_<code>/

Text with no translation shows in English. Item names come from the game.
