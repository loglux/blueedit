using Tui;

sealed partial class App
{
    // The right-click menu (docs/tech/editing.md, "The right-click menu"). The labels live here, not in App.Menus.cs,
    // whose `new MenuItem(T(...))` lines UiTests reads as the menu bar's.
    internal static readonly string[] ContextLabels = [FixLabel, NoSuggestions, "Add to dictionary", "Ignore", "Cu_t", "_Copy", "_Paste", "Select _all"];
    const string FixLabel = "_Fix…", NoSuggestions = "No suggestions";

    // EditorView.ContextMenu: posted, so the frame with the caret moved to the click is drawn before the menu opens
    void ContextMenuAt(int x, int y) => app.Post(() => ShowContextMenu(x, y));

    void ShowContextMenu(int x, int y)
    {
        var items = new List<MenuItem>();
        // as F7: in code the server's finding comes before the speller (a name such as "StringBuilder" is no typo)
        bool diagnostics = editor.DiagnosticsAtCaret().Count > 0;
        if ((diagnostics && !editor.IsProseFile ? null : TypoAtCaret()) is { } w)
        {
            // the speller's words to take with a click, then the dictionary and Ignore: F7's window without the window
            var fixedWord = Lookalike.IsMixed(w.Word) ? Lookalike.Fix(w.Word) : null;
            if (spell.Name != "Windows") { Note(Tf("Asking {0}...", spell.Name)); app.Render(); }
            var words = (fixedWord != null ? new[] { fixedWord } : Array.Empty<string>()).Concat(spell.Suggest(w.Word)).Distinct().Take(6);
            // a suggestion has no letter of its own to press (speller words have no "_", the hotkey mark)
            foreach (var s in words) items.Add(new MenuItem(s, "", () => editor.ReplaceWord(w.Start, w.Length, s)));
            if (items.Count == 0) items.Add(new MenuItem(T(NoSuggestions), "", () => { }));
            items.Add(new MenuItem(T("Add to dictionary"), "", () => spell.AddToDictionary(w.Word)));
            items.Add(new MenuItem(T("Ignore"), "", () => spell.Ignore(w.Word)));
            items.Add(MenuItem.Separator);
        }
        else if (diagnostics || editor.GrammarIssuesAtCaret() != null)
        {
            items.Add(new MenuItem(T(FixLabel), "F7", SpellFix));
            items.Add(MenuItem.Separator);
        }
        items.Add(new MenuItem(T("Cu_t"), "Ctrl+X", () => editor.Cut()));
        items.Add(new MenuItem(T("_Copy"), "Ctrl+C", () => editor.Copy()));
        items.Add(new MenuItem(T("_Paste"), "Ctrl+V", () => editor.Paste()));
        items.Add(new MenuItem(T("Select _all"), "Ctrl+A", () => editor.SelectAll()));
        app.RunModal(new PopupMenu(items, x, y)).Chosen?.Run();
    }

    /// <summary>The misspelled word at the caret, as F7 finds it: not in a formula, in a language being checked, and
    /// known to be wrong (still being checked counts as not wrong).</summary>
    (int Start, int Length, string Word)? TypoAtCaret()
    {
        if (!editor.SpellOn || !spell.Available || editor.WordAtCursor() is not { } w) return null;
        if (editor.MathIn(editor.Row).Any(m => editor.Col >= m.Start && editor.Col <= m.Start + m.Length)) return null;
        if (Lookalike.IsMixed(w.Word)) return w;
        return Scripts.Readable(spell.Languages, w.Word) && spell.IsCorrect(w.Word) == false ? w : null;
    }
}
