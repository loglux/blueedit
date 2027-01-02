// Formulas that would not typeset (LatexCheck.cs, #192): shown as errors the way a language server's are, so they are
// underlined, walked through with Shift+F7 and explained by F7. The rules of writing (LatexCheck.Style) are warnings
// with a fix F7 puts in. Found again after each edit, for the whole file: a pass over its formulas without any server
// or model.
partial class EditorView
{
    /// <summary>Check the formulas of Markdown and LaTeX files (setting "latexCheck").</summary>
    public bool LatexCheckOn { get; set; } = true;

    /// <summary>Also the rules of writing (LatexCheck.Style) as warnings (setting "latexStyle"); a rule in
    /// <see cref="IgnoredRules"/> is not shown.</summary>
    public bool LatexStyleOn { get; set; } = true;

    (List<string> Lines, int Version, bool Style, IReadOnlySet<string> Ignored, IReadOnlyList<LspDiagnostic> Found)? _latexFound;

    // What each formula's text was found to have, from the last pass: a formula not edited is not checked again
    // (checking every formula of a 2,000-line file after each key was most of a Markdown frame, docs/tech/tui.md).
    // Only the texts met in the last pass are kept, so it holds as many as the file has, and is never cleared at once.
    Dictionary<string, (LatexCheck.Problem[] Errors, LatexCheck.Problem[] Style)> _latexChecked = new();

    /// <summary>The errors (and warnings) of the file's formulas, as diagnostics with the source "LaTeX".</summary>
    internal IReadOnlyList<LspDiagnostic> LatexDiagnostics()
    {
        if (!LatexCheckOn || !(IsMarkdown || IsLatex)) return Array.Empty<LspDiagnostic>();
        if (_latexFound is { } f && ReferenceEquals(f.Lines, Lines) && f.Version == EditVersion && f.Style == LatexStyleOn
            && ReferenceEquals(f.Ignored, IgnoredRules)) return f.Found;
        var found = new List<LspDiagnostic>();
        var seen = new Dictionary<string, (LatexCheck.Problem[] Errors, LatexCheck.Problem[] Style)>(_latexChecked.Count);
        foreach (var (text, parts) in Formulas())
        {
            if (!seen.TryGetValue(text, out var checkedText))
                seen[text] = checkedText = _latexChecked.TryGetValue(text, out var known) ? known
                    : (LatexCheck.Check(text).ToArray(), LatexCheck.Style(text).ToArray());
            foreach (var p in checkedText.Errors) Report(p, text, parts);      // most formulas have none of either
            if (LatexStyleOn)
                foreach (var p in checkedText.Style)
                    if (!IgnoredRules.Contains(p.Rule)) Report(p, text, parts);
        }
        void Report(LatexCheck.Problem p, string text, (int Line, int Col, int From)[] parts)
        {
            var (l1, c1) = At(parts, Math.Min(p.Offset, text.Length - 1));
            var (l2, c2) = At(parts, Math.Min(p.Offset + Math.Max(p.Length, 1) - 1, text.Length - 1));
            // a fix is for a stretch on one line, and only where the formula's characters are the line's
            bool fixable = p.Fix != null && l1 == l2 && c2 - c1 == Math.Max(p.Length, 1) - 1;
            found.Add(new LspDiagnostic(l1, c1, l2, c2 + 1, p.Rule.Length > 0 ? 2 : 1, p.Message, "LaTeX",
                Rule: p.Rule, Fix: fixable ? p.Fix : null));
        }
        found.Sort((a, b) => a.Line != b.Line ? a.Line.CompareTo(b.Line) : a.Col.CompareTo(b.Col));
        _latexChecked = seen;
        _latexFound = (Lines, EditVersion, LatexStyleOn, IgnoredRules, found);
        return found;
    }

    /// <summary>Puts a formula rule's fix in place of its stretch (F7 on a LaTeX warning).</summary>
    public void FixLatex(LspDiagnostic d)
    {
        if (ReadOnlyView || d.Fix is not { } fix || d.Line != d.EndLine || d.Line >= Lines.Count || d.EndCol > Lines[d.Line].Length) return;
        Snapshot("latex");
        Lines[d.Line] = Lines[d.Line].Remove(d.Col, d.EndCol - d.Col).Insert(d.Col, fix);
        Row = d.Line; Col = d.Col + fix.Length; _anchor = null;
        Touch(true);
    }

    // Each formula of the file with the line and column of each of its characters: a display formula over several
    // lines is one, its lines joined with '\n'. Not in code blocks or `inline code`. In a LaTeX file only formulas
    // within a line ($…$, \(…\), \[…\]): the environments of its display lines are not checked yet.
    // Where each character is: the formula in pieces, each a run of characters from one line (Line, Col) starting at
    // offset From of the text; one piece for a formula within a line. (A list of every character's place, 16 bytes a
    // character for every formula of the file after each key, was most of what a Markdown key allocated.)
    IEnumerable<(string Text, (int Line, int Col, int From)[] Parts)> Formulas()
    {
        var text = new System.Text.StringBuilder();
        var at = new List<(int Line, int Col, int From)>();
        // the next character of the text comes from (li, col): a new piece unless it goes on the last one (static,
        // and no lambda in the loop: a closure made for every line of the file was the largest allocation left)
        static void Add(List<(int Line, int Col, int From)> at, System.Text.StringBuilder text, int li, int col)
        {
            if (at.Count > 0 && at[^1] is var (l, c, f) && l == li && c + text.Length - f == col) return;
            at.Add((li, col, text.Length));
        }
        bool open = false;                                       // a display formula goes on to the next line
        for (int li = 0; li < Lines.Count; li++)
        {
            var line = Lines[li];
            if (!line.Contains('$', StringComparison.Ordinal) && !line.Contains('\\', StringComparison.Ordinal) && !open) continue;
            List<(int Start, int Length)> spans;
            if (IsLatex)
            {
                if (LatexMathLine(li)) continue;
                spans = LatexMathIn(li);
                spans.RemoveAll(InlineDelimited(line));
            }
            else
            {
                spans = MathIn(li);
                if (_states![li] != 0 && !InMathBlock(_states[li])) continue;               // a code block
            }
            if (open && spans.Count == 0 && IsMarkdown && InMathBlock(_states![li]))   // a blank line inside $$ … $$
            {
                Add(at, text, li, 0); text.Append('\n');
                continue;
            }
            foreach (var (s, n) in spans)
            {
                if (!open && InInlineCode(line, s)) continue;
                if (open && s != 0) { open = false; text.Clear(); at.Clear(); }
                Add(at, text, li, s); text.Append(line, s, n);
                bool goesOn = IsMarkdown && s + n == line.Length && li + 1 < Lines.Count && InMathBlock(_states![li + 1]);
                if (goesOn) { Add(at, text, li, line.Length); text.Append('\n'); open = true; continue; }
                open = false;
                yield return (text.ToString(), at.ToArray());
                text.Clear(); at.Clear();
            }
            if (open && spans.Count == 0) { open = false; text.Clear(); at.Clear(); }
        }
    }

    // not a formula within a line ($…$, \(…\), \[…\]): for RemoveAll, made only in a LaTeX file
    static Predicate<(int Start, int Length)> InlineDelimited(string line) => s =>
        !(line[s.Start] == '$' || line.AsSpan(s.Start).StartsWith(@"\(") || line.AsSpan(s.Start).StartsWith(@"\["));

    static (int Line, int Col) At((int Line, int Col, int From)[] parts, int offset)
    {
        int k = parts.Length - 1;
        while (k > 0 && parts[k].From > offset) k--;
        return (parts[k].Line, parts[k].Col + offset - parts[k].From);
    }

    // whether column `col` is inside `…` on the line: an odd number of backticks before it
    static bool InInlineCode(string line, int col)
    {
        int ticks = 0;
        for (int i = 0; i < col; i++) if (line[i] == '`') ticks++;
        return ticks % 2 == 1;
    }
}
